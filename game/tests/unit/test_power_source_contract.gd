extends TestCase
## Kontrakt PowerSource: wszystko, czym różnią się źródła mocy, jest za interfejsem –
## kontroler wyprawy nie zna konkretnych klas.

const FakeTransport := preload("res://tests/unit/test_websocket_power_source.gd").FakeTransport


## Nowe źródło napisane od zera: wystarczą dwie metody, reszta ma rozsądne domyślne.
class MinimalSource:
	extends PowerSource

	func get_power_watts() -> float:
		return 150.0

	func get_cadence() -> float:
		return 85.0


func test_minimal_source_has_safe_defaults() -> void:
	var s := MinimalSource.new()
	assert_eq(s.get_status(), PowerSource.Status.ACTIVE)
	assert_eq(s.get_status_text(), "")
	assert_eq(s.get_record_tag(), "inne", "własna tabela rekordów, nie miesza się z padem")
	assert_true(s.sets_records())
	assert_false(s.uses_gamepad_trigger())
	assert_false(s.supports_resistance_control())
	s.poll_connection()
	s.release()


func test_builtin_sources_describe_themselves() -> void:
	var pad := GamepadPowerSource.new()
	assert_eq(pad.get_record_tag(), "pad")
	assert_true(pad.uses_gamepad_trigger(), "RT pada = pedał")
	assert_true(pad.sets_records())
	var auto := ScriptedPowerSource.new()
	assert_eq(auto.get_record_tag(), "auto")
	assert_false(auto.sets_records(), "autopilot nie bije rekordów i nie zmienia FTP")
	assert_false(auto.uses_gamepad_trigger())
	var trainer := WebSocketPowerSource.new("ws://127.0.0.1:9", FakeTransport.new())
	assert_eq(trainer.get_record_tag(), "trainer")
	assert_true(trainer.sets_records())
	assert_false(trainer.uses_gamepad_trigger(), "z trenażerem RT strzela")
	assert_true(trainer.supports_resistance_control())


func test_factory_tags_match_created_sources() -> void:
	for kind: String in [PowerSourceFactory.KIND_GAMEPAD, PowerSourceFactory.KIND_AUTOPILOT, PowerSourceFactory.KIND_TRAINER]:
		var source := PowerSourceFactory.create(kind, "ws://127.0.0.1:9")
		assert_eq(PowerSourceFactory.record_tag(kind), source.get_record_tag(), "rodzaj %s" % kind)
		source.release()


func test_trainer_status_text_explains_missing_bridge() -> void:
	var fake := FakeTransport.new()
	fake.open_result = ERR_CANT_CONNECT
	var s := WebSocketPowerSource.new("ws://127.0.0.1:9", fake)
	s.use_real_clock = false
	s.update(0.1)
	assert_eq(s.get_status(), PowerSource.Status.CONNECTING)
	var text := s.get_status_text()
	assert_true(text.contains("ws://127.0.0.1:9"), "adres mostka w komunikacie")
	assert_true(text.contains("--bridge-port"), "podpowiedź o zajętym porcie")


func test_trainer_release_drops_resistance_and_closes() -> void:
	var fake := FakeTransport.new()
	var s := WebSocketPowerSource.new("ws://127.0.0.1:9", fake)
	s.use_real_clock = false
	s.update(0.0)
	fake.state = WebSocketPeer.STATE_OPEN
	s.update(0.0)
	s.set_erg_target(220.0)
	s.set_grade(4.0)
	fake.sent.clear()
	s.release()
	var cmds: Array = []
	for t in fake.sent:
		cmds.append(JSON.parse_string(t))
	assert_true(cmds.has({"cmd": "erg", "watts": 0.0}), "ERG wyłączony przed rozłączeniem: %s" % [fake.sent])
	assert_true(cmds.has({"cmd": "slope", "grade": 0.0}), "nachylenie zdjęte")
	assert_eq(fake.state, WebSocketPeer.STATE_CLOSED, "połączenie zamknięte")
	assert_false(s.is_bridge_connected())


func test_pad_release_returns_cruise_to_pre_erg_state() -> void:
	var pad := GamepadPowerSource.new()
	pad.set_erg_target(240.0)
	assert_true(pad.get_erg_target() > 0.0)
	pad.release()
	assert_eq(pad.get_erg_target(), 0.0)
	assert_false(pad.model.cruise_locked)


func test_records_flag_from_summary() -> void:
	assert_true(ProgressStore.counts_for_records({"source": "trainer", "sets_records": true}))
	assert_false(ProgressStore.counts_for_records({"source": "inne", "sets_records": false}))
	assert_false(ProgressStore.counts_for_records({"source": "auto"}), "stare podsumowanie autopilota")
	assert_true(ProgressStore.counts_for_records({"source": "pad"}), "stare podsumowanie z pada")


## Straż przed powrotem przecieku: kontroler nie może wymieniać konkretnych źródeł.
func test_run_controller_knows_only_the_interface() -> void:
	var code := FileAccess.get_file_as_string("res://scripts/run/run_controller.gd")
	assert_true(code.length() > 1000, "kod kontrolera wczytany")
	for name: String in ["GamepadPowerSource", "WebSocketPowerSource", "ScriptedPowerSource", "power_source_tag", "bridge_url()", "KIND_TRAINER", "KIND_GAMEPAD"]:
		assert_false(code.contains(name), "run_controller.gd wymienia %s" % name)
