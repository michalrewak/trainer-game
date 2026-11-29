extends TestCase
## C1: mostek z --sim nie zmienia FTP ani rekordów; C2: Rytuał Progu z ważnym wynikiem
## zalicza sesję kampanii także po „Zakończ” w schłodzeniu albo z checkpointu.

const DT := 0.25


class NullTransport:
	extends WebSocketPowerSource.Transport

	func open(_url: String) -> Error:
		return OK

	func get_state() -> int:
		return WebSocketPeer.STATE_CLOSED

	func receive() -> PackedStringArray:
		return PackedStringArray()

	func send_text(_text: String) -> Error:
		return ERR_UNCONFIGURED

	func close() -> void:
		pass


func _status(state: String) -> String:
	return JSON.stringify({"type": "status", "state": state, "device": "SUITO 12345", "erg": null, "grade": null})


func _source() -> WebSocketPowerSource:
	var s := WebSocketPowerSource.new("ws://127.0.0.1:9", NullTransport.new())
	s.use_real_clock = false
	return s


# --- C1 ------------------------------------------------------------------------------

func test_real_trainer_sets_records() -> void:
	var s := _source()
	s.handle_message(_status("connected"))
	assert_true(s.sets_records(), "prawdziwy trenażer liczy się do rekordów i FTP")


func test_sim_bridge_does_not_set_records() -> void:
	var s := _source()
	s.handle_message(_status("sim"))
	assert_false(s.sets_records(), "symulator mostka to nie nogi gracza")
	s.close()
	s.handle_message(_status("connected"))
	assert_false(s.sets_records(), "wyprawa, w której mostek był symulatorem, nie liczy się już do końca")


func test_sim_bridge_ramp_result_does_not_change_ftp() -> void:
	var s := _source()
	s.handle_message(_status("sim"))
	var summary := {"new_ftp_w": 473, "source": s.get_record_tag(), "sets_records": s.sets_records()}
	assert_near(ProgressStore.ramp_ftp_result(summary), 0.0, 0.01, "zmyślone FTP z symulatora odrzucone")


## Symulator mostka oddaje dokładnie cel ERG – z sufitem SIM_ERG_CAP rytuał ma koniec.
func test_sim_bridge_ramp_ends_below_the_cap() -> void:
	var s := _source()
	s.handle_message(_status("sim"))
	var ftp := 250.0
	var plan := CampaignCatalog.ramp_test_plan()
	var ramp := RampTest.new(plan, ftp)
	var metrics := TrainingMetrics.new(ftp)
	var t := 0.0
	while t < plan.total_duration_s() and not ramp.done:
		t += DT
		var erg := RampTest.erg_target(plan.target_watts_at(t, ftp), ftp, RampTest.real_resistance(s))
		metrics.tick(DT, erg)
		ramp.step(DT, t, erg, metrics)
	assert_true(ramp.done, "rytuał na symulatorze się kończy")
	assert_true(ramp.steps_done < CampaignCatalog.RAMP_STEPS, "nie przejeżdża wszystkich stopni (%d)" % ramp.steps_done)
	assert_true(ramp.result_ftp_w <= ftp * RampTest.SIM_ERG_CAP * RampTest.FTP_FACTOR + 1.0, "wynik pod sufitem (%d W)" % roundi(ramp.result_ftp_w))


func test_real_trainer_ramp_gets_the_plan_target() -> void:
	var s := _source()
	s.handle_message(_status("connected"))
	assert_true(RampTest.real_resistance(s), "prawdziwy trenażer – cel planu bez sufitu")
	assert_false(RampTest.real_resistance(GamepadPowerSource.new()), "pad – symulacja")


# --- C2 ------------------------------------------------------------------------------

func _store(test_name: String) -> ProgressStore:
	return ProgressStore.new("user://test_saves/%d/ramp_session_%s.json" % [OS.get_process_id(), test_name])


## Kampania PROG do sesji TEST: wszystkie wcześniejsze sesje zaliczone.
func _store_at_test(test_name: String) -> Array:
	var store := _store(test_name)
	var id := CampaignCatalog.PROG
	var test_index := -1
	for i in CampaignCatalog.session_count(id):
		if int(CampaignCatalog.session(id, i)["kind"]) == CampaignCatalog.Kind.TEST:
			test_index = i
			break
	assert_true(test_index >= 0, "kampania ma sesję TEST")
	for i in test_index:
		store.record_run({"scrap": 1, "completed": true, "campaign": {"id": id, "index": i, "kind": int(CampaignCatalog.session(id, i)["kind"])}})
	assert_eq(store.campaign_next_index(id), test_index)
	return [store, id, test_index]


func _ramp_run(id: String, index: int, new_ftp: int, completed: bool) -> Dictionary:
	var s := {"scrap": 4, "completed": completed, "source": "trainer", "sets_records": true,
		"campaign": {"id": id, "index": index, "kind": CampaignCatalog.Kind.TEST}}
	if new_ftp >= 0:
		s["new_ftp_w"] = new_ftp
		s["old_ftp_w"] = 200
	return s


func test_ramp_ended_early_in_cooldown_counts_the_session() -> void:
	var a := _store_at_test("early")
	var store: ProgressStore = a[0]
	store.record_run(_ramp_run(a[1], a[2], 262, false))
	assert_eq(store.campaign_next_index(a[1]), int(a[2]) + 1, "test się odbył – sesja zaliczona mimo „Zakończ” w schłodzeniu")


func test_ramp_from_checkpoint_counts_the_session() -> void:
	var a := _store_at_test("checkpoint")
	var store: ProgressStore = a[0]
	# Checkpoint przechodzi przez JSON: liczby wracają jako float.
	var s: Dictionary = JSON.parse_string(JSON.stringify(_ramp_run(a[1], a[2], 262, false)))
	store.record_run(s)
	assert_eq(store.campaign_next_index(a[1]), int(a[2]) + 1)
	assert_true(ProgressStore.campaign_session_counts(s))


func test_ramp_without_result_ended_early_does_not_count() -> void:
	var a := _store_at_test("no_result")
	var store: ProgressStore = a[0]
	store.record_run(_ramp_run(a[1], a[2], -1, false))
	assert_eq(store.campaign_next_index(a[1]), int(a[2]), "rytuał nieskończony – sesja niezaliczona")
	store.record_run(_ramp_run(a[1], a[2], 0, false))
	assert_eq(store.campaign_next_index(a[1]), int(a[2]), "rytuał przerwany za wcześnie – sesja niezaliczona")


func test_ride_session_ended_early_still_does_not_count() -> void:
	var s := {"completed": false, "new_ftp_w": 260, "campaign": {"id": CampaignCatalog.PROG, "index": 0, "kind": CampaignCatalog.Kind.RIDE}}
	assert_false(ProgressStore.campaign_session_counts(s), "zwykła sesja liczy się tylko przejechana do końca")
	s["completed"] = true
	assert_true(ProgressStore.campaign_session_counts(s))
