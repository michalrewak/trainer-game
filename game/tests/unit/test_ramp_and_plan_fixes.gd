extends TestCase
## Poprawki z nocnego przeglądu: Rytuał Progu (koniec testu, pad, zapis wyniku przy przerwaniu
## i po awarii), krok „jazda swobodna” w planie, następna sesja po ukończonej kampanii
## i pamięć planów w watach po zmianie FTP.

const DT := 0.25

var DIR := "user://test_saves/%d/ramp_fixes" % OS.get_process_id()

# Stan autoloadu App podmieniany na czas testu – nic nie trafia do prawdziwego zapisu gracza.
var _saved := {}


func _sandbox(test_name: String) -> String:
	var dir := DIR.path_join(test_name)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	_saved = {
		"options": App.options, "progress": App.progress, "settings": App.settings,
		"settings_path": App.settings_path, "plan_path": App.selected_plan_path,
		"run_id": App.run_id, "active_run": App.active_run, "plan_cache": App._plan_cache,
		"rider_ftp": UpgradeCatalog.rider_ftp_w,
	}
	var o := LaunchOptions.new()
	o.save_path = dir.path_join("progress.json")
	App.options = o
	App.progress = ProgressStore.new(o.save_path)
	App.settings = {"ftp": 200.0}
	App.settings_path = dir.path_join("settings.json")
	App.selected_plan_path = ""
	App.run_id = ""
	App._plan_cache = {}
	return dir


func _restore() -> void:
	App.options = _saved["options"]
	App.progress = _saved["progress"]
	App.settings = _saved["settings"]
	App.settings_path = _saved["settings_path"]
	App.selected_plan_path = _saved["plan_path"]
	App.run_id = _saved["run_id"]
	App.active_run = _saved["active_run"]
	App._plan_cache = _saved["plan_cache"]
	UpgradeCatalog.rider_ftp_w = _saved["rider_ftp"]


func _ramp_summary(source: String, new_ftp: int) -> Dictionary:
	var e := Expedition.new(120.0)
	e.add_scrap(12)
	e.tick(120.0, 200.0, 8.6, 1030.0)
	var s := e.to_summary(false)
	s["source"] = source
	s["sets_records"] = source != "auto"
	s["new_ftp_w"] = new_ftp
	s["old_ftp_w"] = 200
	s["run_id"] = "ramp-%s-%d" % [source, new_ftp]
	return s


# --- B1: test przejechany do końca planu ---------------------------------------

func test_ramp_passed_to_the_end_finishes_before_the_expedition() -> void:
	var plan := CampaignCatalog.ramp_test_plan()
	var total := plan.total_duration_s()
	var ramp := RampTest.new(plan, 200.0)
	var e := Expedition.new(total)
	var ended_at := -1.0
	var guard := 0
	while not e.finished and guard < 100000:
		guard += 1
		var p := plan.target_watts_at(e.elapsed_s + DT, 200.0)
		e.tick(DT, p if p > 0.0 else 80.0, 8.0, e.elapsed_s * 8.0)
		var t := e.elapsed_s
		if ramp.step(DT, t, p, e.metrics):
			assert_false(e.finished, "test kończy się, zanim wyprawa dojedzie do końca planu")
			ended_at = t
			e.duration_s = maxf(t + 1.0, plan.total_duration_s())
	assert_true(ramp.done)
	assert_true(ended_at > 0.0 and ended_at < total, "koniec wykryty przed ostatnią sekundą planu (%.2f z %.0f)" % [ended_at, total])
	assert_eq(ramp.steps_done, CampaignCatalog.RAMP_STEPS, "wszystkie stopnie ukończone")
	assert_true(e.elapsed_s >= ended_at + RampTest.COOLDOWN_S - 1.0, "schłodzenie przejechane (%.0f s)" % e.elapsed_s)


func test_pad_ramp_hits_a_ceiling_instead_of_riding_the_whole_plan() -> void:
	assert_near(RampTest.erg_target(500.0, 200.0, false), 200.0 * RampTest.SIM_ERG_CAP, 0.01, "symulacja ERG ma sufit")
	assert_near(RampTest.erg_target(500.0, 200.0, true), 500.0, 0.01, "prawdziwy trenażer dostaje cel planu")
	assert_near(RampTest.erg_target(150.0, 200.0, false), 150.0, 0.01, "poniżej sufitu bez zmian")
	# Pad bez dotykania triggera: tempomat trzyma symulowany ERG, jak w kontrolerze wyprawy.
	var plan := CampaignCatalog.ramp_test_plan()
	var ramp := RampTest.new(plan, 200.0)
	var pad := GamepadPowerSource.new()
	var metrics := TrainingMetrics.new(200.0)
	var t := 0.0
	var last := -1
	while t < plan.total_duration_s() and not ramp.done:
		t += DT
		var i := plan.step_index_at(t)
		if i != last:
			last = i
			pad.set_erg_target(RampTest.erg_target(plan.target_watts_at(t, 200.0), 200.0, pad.supports_resistance_control()))
		pad.model.step(DT, 0.0)
		var p := pad.get_power_watts()
		metrics.tick(DT, p)
		ramp.step(DT, t, p, metrics)
	assert_true(ramp.done, "test na padzie ma koniec")
	assert_true(ramp.steps_done < CampaignCatalog.RAMP_STEPS, "nie przejeżdża wszystkich stopni (%d)" % ramp.steps_done)
	assert_true(ramp.result_ftp_w <= 200.0 * RampTest.SIM_ERG_CAP * RampTest.FTP_FACTOR + 1.0, "wynik ograniczony sufitem (%d W)" % roundi(ramp.result_ftp_w))


# --- B7: wynik testu z pada nie zmienia FTP ----------------------------------

func test_only_trainer_ramp_result_changes_ftp() -> void:
	assert_near(ProgressStore.ramp_ftp_result(_ramp_summary("trainer", 260)), 260.0, 0.01)
	assert_near(ProgressStore.ramp_ftp_result(_ramp_summary("pad", 262)), 0.0, 0.01, "pad to symulacja – FTP bez zmian")
	assert_near(ProgressStore.ramp_ftp_result(_ramp_summary("auto", 250)), 0.0, 0.01, "autopilot nie zmienia FTP")
	assert_near(ProgressStore.ramp_ftp_result(_ramp_summary("trainer", 0)), 0.0, 0.01, "test za krótki")
	assert_near(ProgressStore.ramp_ftp_result({"scrap": 3}), 0.0, 0.01, "zwykła wyprawa")


# --- B6: zamknięcie okna w trakcie schłodzenia ---------------------------------

func test_interrupted_run_keeps_the_ramp_result() -> void:
	_sandbox("interrupted")
	assert_true(App.save_interrupted_run(_ramp_summary("trainer", 260)), "zapis")
	assert_near(App.ftp_w(), 260.0, 0.01, "nowe FTP z testu mimo zamknięcia okna")
	assert_true(FileAccess.file_exists(App.settings_path), "ustawienia zapisane")
	App.settings = {"ftp": 200.0}
	App.save_interrupted_run(_ramp_summary("pad", 262))
	assert_near(App.ftp_w(), 200.0, 0.01, "test z pada nie zmienia FTP")
	_restore()


# --- B3: odzyskanie wyprawy z checkpointu --------------------------------------

func test_recovered_checkpoint_keeps_the_ramp_result() -> void:
	_sandbox("recovered")
	assert_true(SafeJsonFile.write(App._checkpoint_path(), _ramp_summary("trainer", 255), false, ""))
	App._recover_checkpoint()
	assert_eq(App.progress.runs().size(), 1, "wyprawa odzyskana")
	assert_near(App.ftp_w(), 255.0, 0.01, "nowe FTP z odzyskanego testu")
	# Ten sam checkpoint drugi raz (wyprawa już w historii) – nic się nie zmienia.
	App.settings = {"ftp": 200.0}
	assert_true(SafeJsonFile.write(App._checkpoint_path(), _ramp_summary("trainer", 255), false, ""))
	App._recover_checkpoint()
	assert_near(App.ftp_w(), 200.0, 0.01, "dubel nie ustawia FTP drugi raz")
	_restore()


# --- B4: „NASTĘPNA SESJA” po ukończonej kampanii --------------------------------

func test_next_session_after_finished_campaign_starts_it_over() -> void:
	_sandbox("campaign_restart")
	var id := CampaignCatalog.ORDER[0]
	var done: Array = []
	for i in CampaignCatalog.session_count(id):
		done.append({"index": i, "date": "2026-11-01"})
	App.progress.data["campaigns"] = {id: {"done": done, "completions": 1}}
	App.progress.set_campaign_active(id)
	App.selected_plan_path = App.CAMPAIGN_PLAN
	assert_true(bool(App.campaign_session()["finished"]))
	App.prepare_campaign_start()
	var s := App.campaign_session()
	assert_eq(int(s["index"]), 0, "kampania od pierwszej sesji, nie powtórka testu FTP")
	assert_false(bool(s["finished"]))
	assert_eq(App.progress.campaign_completions(id), 1, "ukończenie zostaje w historii")
	assert_true(FileAccess.file_exists(App.options.save_path), "zapisane")
	_restore()


# --- B5: plan w watach po zmianie FTP --------------------------------------------

func test_plan_in_watts_keeps_its_watts_after_ftp_change() -> void:
	var dir := _sandbox("plan_cache")
	var path := dir.path_join("waty.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"name": "Waty", "absolute_watts": true, "steps": [{"type": "work", "duration": 600, "power": 200}]}))
	f.close()
	App.selected_plan_path = path
	assert_near(WorkoutRunner.new(App.selected_plan(), App.ftp_w()).target_w(10.0), 200.0, 0.5)
	App.settings["ftp"] = 250.0
	assert_near(WorkoutRunner.new(App.selected_plan(), App.ftp_w()).target_w(10.0), 200.0, 0.5, "200 W z pliku zostaje 200 W przy FTP 250")
	_restore()


# --- B2: krok „jazda swobodna” w planie -----------------------------------------

func test_free_ride_step_of_a_plan_uses_free_ride_band() -> void:
	var controller: GDScript = load("res://scripts/run/run_controller.gd")
	var sim := RunSimulation.new(600.0, 3)
	assert_eq(controller.band_tolerances(sim, true, 0.0), Vector2(TargetBand.FREE_RIDE_LOW, TargetBand.FREE_RIDE_HIGH), "krok bez celu = widełki jazdy swobodnej")
	assert_eq(controller.band_tolerances(sim, true, 180.0), Vector2(TargetBand.WORKOUT_TOL, TargetBand.WORKOUT_TOL), "krok z celem = widełki treningu")
	assert_eq(controller.band_tolerances(sim, false, 0.0), Vector2(TargetBand.FREE_RIDE_LOW, TargetBand.FREE_RIDE_HIGH))
