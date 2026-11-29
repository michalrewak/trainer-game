extends TestCase
## Deska rozdzielcza (CombatModel: „CEL x–y W”) i panel planu pokazują cel i widełki tego
## samego, bieżącego kroku planu – także w klatce zmiany stopnia Rytuału Progu i kroku
## zwykłego planu. Płynnie zmienia się tylko cel ERG idący do trenażera (straż ERG).

const FTP := 200.0

var _controller: GDScript = load("res://scripts/run/run_controller.gd")


## Klatka jak w RunController._process: cel deski przed krokiem symulacji, krok, plan, cel po kroku.
func _frame(sim: RunSimulation, runner: WorkoutRunner, dt: float, power_w: float) -> void:
	_controller.sync_combat_target(sim, runner, 130.0)
	sim.step(dt, power_w)
	runner.step(sim.expedition.elapsed_s, dt, power_w)
	_controller.sync_combat_target(sim, runner, 130.0)


func _dashboard_text(sim: RunSimulation) -> String:
	return TargetBand.range_text(sim.combat.target_power_w, sim.combat.target_low_tol, sim.combat.target_high_tol)


## Przejazd przez granicę kroku `index` dużymi klatkami (jak przy --time-scale): w każdej
## klatce tekst widełek na desce = tekst widełek w panelu planu.
func _cross_boundary(plan: WorkoutPlan, index: int, dt: float) -> void:
	var sim := RunSimulation.new(plan.total_duration_s() + 60.0, 3)
	sim.combat.set_first_encounter(1e9)
	var runner := WorkoutRunner.new(plan, FTP)
	var boundary := plan.step_start_s(index)
	var crossed := false
	var guard := 0
	while sim.expedition.elapsed_s < boundary + 3.0 * dt and guard < 100000:
		guard += 1
		var before := sim.expedition.elapsed_s
		_frame(sim, runner, dt, runner.target_w(before))
		if sim.expedition.elapsed_s < boundary - 3.0 * dt:
			continue
		var info := runner.info(sim.expedition.elapsed_s)
		var label := str(info.get("step_label", ""))
		assert_true(label.ends_with(_dashboard_text(sim)), "t=%.2f: panel planu „%s”, deska „CEL %s”" % [sim.expedition.elapsed_s, label, _dashboard_text(sim)])
		assert_eq(sim.combat.target_power_w, runner.target_w(sim.expedition.elapsed_s), "cel deski = cel planu")
		if before < boundary and sim.expedition.elapsed_s >= boundary:
			crossed = true
	assert_true(crossed, "przejazd przez granicę kroku %d" % index)


func test_ramp_step_change_dashboard_matches_plan_panel() -> void:
	var plan := CampaignCatalog.ramp_test_plan()
	# Stopień 11 (indeks 11, rozgrzewka to krok 0) – miejsce rozbieżności ze zrzutów.
	_cross_boundary(plan, 11, 0.5)
	_cross_boundary(CampaignCatalog.ramp_test_plan(), 3, 1.0 / 30.0)


func test_regular_plan_step_change_dashboard_matches_plan_panel() -> void:
	var plan := WorkoutPlan.new()
	plan.add_step(WorkoutStep.new(WorkoutStep.Kind.WARMUP, 60.0, 0.5, 0.7, 0.0, "Rozgrzewka"))
	plan.add_step(WorkoutStep.new(WorkoutStep.Kind.WORK, 120.0, 1.1, -1.0, 0.0, "Interwał"))
	plan.add_step(WorkoutStep.new(WorkoutStep.Kind.RECOVERY, 60.0, 0.55, -1.0, 0.0, "Regeneracja"))
	_cross_boundary(plan, 1, 0.5)
	_cross_boundary(plan, 2, 0.5)


## Kolejność w kontrolerze: cel deski odświeżany także po _tick_workout (po kroku symulacji).
## Bez tego deska w klatce zmiany kroku pokazuje cel poprzedniego stopnia (zrzuty rytual3/4).
func test_controller_refreshes_dashboard_target_after_plan_tick() -> void:
	var code := FileAccess.get_file_as_string("res://scripts/run/run_controller.gd")
	var tick := code.find("_tick_workout(delta, p)")
	assert_true(tick > 0, "kontroler woła _tick_workout")
	var after := code.find("sync_combat_target(sim, workout", tick)
	var hud := code.find("_update_views(delta, p)", tick)
	assert_true(after > tick and after < hud, "cel deski odświeżony po kroku planu, przed HUD")


## Straż ERG płynnie prowadzi trenażer do nowego celu; deska i zgodność z planem liczą od celu planu.
func test_erg_ramp_does_not_leak_into_dashboard_or_compliance() -> void:
	var plan := CampaignCatalog.ramp_test_plan()
	var sim := RunSimulation.new(plan.total_duration_s(), 5)
	sim.combat.set_first_encounter(1e9)
	var runner := WorkoutRunner.new(plan, FTP)
	var guard := ErgGuard.new()
	guard.smoothing = true
	var t0 := plan.step_start_s(4) - 0.5
	guard.set_target(runner.target_w(t0))
	guard.update(30.0, 90.0, runner.target_w(t0))
	sim.expedition.elapsed_s = plan.step_start_s(4) + 0.5
	var plan_w := runner.target_w(sim.expedition.elapsed_s)
	guard.set_target(plan_w)
	guard.update(0.5, 90.0, plan_w)
	assert_true(guard.ramped_target() < plan_w - 0.5, "trenażer dochodzi do nowego celu płynnie")
	_controller.sync_combat_target(sim, runner, 130.0)
	assert_eq(sim.combat.target_power_w, plan_w, "deska: cel planu, nie rampa ERG")
	# Zgodność: moc równa celowi planu jest w widełkach, moc z rampy ERG (poprzedni stopień) – nie.
	runner.step(sim.expedition.elapsed_s, 1.0, plan_w)
	runner.step(sim.expedition.elapsed_s, 1.0, guard.ramped_target() * 0.9)
	assert_near(runner.compliance(), 0.5, 0.001, "zgodność liczona od celu planu")
