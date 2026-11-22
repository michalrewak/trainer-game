extends TestCase
## Pauza wyprawy a źródło mocy: łącze żyje w pauzie, a pauza z utraty trenażera kończy się sama.

const FakeTransport := preload("res://tests/unit/test_websocket_power_source.gd").FakeTransport


func _status(state: String) -> String:
	return JSON.stringify({"type": "status", "state": state, "device": "SUITO", "erg": null, "grade": null})


func _data(power: float) -> String:
	return JSON.stringify({"type": "data", "power": power, "cadence": 88.0, "speed": 30.0, "timestamp": 1.0})


func _live_trainer(fake: FakeTransport) -> WebSocketPowerSource:
	var s := WebSocketPowerSource.new("ws://127.0.0.1:9", fake)
	s.use_real_clock = false
	s.update(0.0)
	fake.state = WebSocketPeer.STATE_OPEN
	s.update(0.0)
	fake.inbox.append(_status("connected"))
	fake.inbox.append(_data(200.0))
	s.update(0.1)
	return s


func test_trainer_loss_pause_resumes_when_trainer_returns() -> void:
	var fake := FakeTransport.new()
	var s := _live_trainer(fake)
	assert_eq(s.get_status(), PowerSource.Status.ACTIVE)
	fake.inbox.append(_status("disconnected"))
	s.update(0.1)
	assert_eq(s.get_status(), PowerSource.Status.LOST)
	# Kontroler pauzuje wyprawę i zaznacza powód.
	var watch := PowerPauseWatch.new()
	watch.paused_by_power = true
	assert_eq(watch.tick(s), PowerPauseWatch.Action.UPDATE_REASON, "dalej brak trenażera – odśwież powód")
	assert_true(s.get_status_text().contains("rozłączony"), s.get_status_text())
	# W pauzie update() nie jest wołane – dane odbiera sam tick.
	fake.inbox.append(_status("connected"))
	fake.inbox.append(_data(210.0))
	assert_eq(watch.tick(s), PowerPauseWatch.Action.RESUME, "trenażer wrócił – jazda wznawia się sama")
	assert_false(watch.paused_by_power)


func test_player_pause_keeps_link_alive_but_waits_for_player() -> void:
	var fake := FakeTransport.new()
	var s := _live_trainer(fake)
	var watch := PowerPauseWatch.new()
	var before := s.get_data_count()
	for i in 3:
		fake.inbox.append(_data(150.0))
		assert_eq(watch.tick(s), PowerPauseWatch.Action.NONE, "pauza gracza nie kończy się sama")
	assert_eq(s.get_data_count(), before + 3, "ramki odbierane także w pauzie (mostek nie zerwie łącza)")


func test_sources_without_link_never_auto_resume_by_accident() -> void:
	var watch := PowerPauseWatch.new()
	assert_eq(watch.tick(GamepadPowerSource.new()), PowerPauseWatch.Action.NONE)
	assert_eq(watch.tick(null), PowerPauseWatch.Action.NONE)
	watch.paused_by_power = true
	assert_eq(watch.tick(ScriptedPowerSource.new()), PowerPauseWatch.Action.RESUME, "źródło zawsze aktywne – wznowienie")
