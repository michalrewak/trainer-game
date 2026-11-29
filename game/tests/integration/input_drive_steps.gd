extends Node
## Kroki testu sterowania (wczytywane przez tests/input_drive.gd, gdy autoload App już jest).

var tree: SceneTree
var failures: Array[String] = []
var passed := 0


func run() -> void:
	tree = get_tree()
	await _frames(3)
	# Prawdziwy zapis gracza nie może być ruszony – test wymaga własnych plików.
	if App.options.save_path == "user://progress.json" or App.settings_path == App.SETTINGS_PATH:
		printerr("input_drive: podaj --save=... i --settings=... (testowe pliki), przerywam")
		tree.quit(1)
		return
	if App.options.autopilot:
		printerr("input_drive: test działa bez autopilota")
		tree.quit(1)
		return
	App.settings["power_source"] = PowerSourceFactory.KIND_GAMEPAD
	App.settings["steer_assist"] = true
	await _test_garage()
	await _test_run()
	print("")
	for f in failures:
		print("  BŁĄD  ", f)
	print("Sterowanie: %d ok, %d błędów" % [passed, failures.size()])
	tree.paused = false
	tree.quit(1 if not failures.is_empty() else 0)


func _check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("  ok    ", what)
	else:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await tree.process_frame


func _seconds(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < end:
		await tree.process_frame


func _button(button: int, pressed: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 0
	ev.button_index = button
	ev.pressed = pressed
	ev.pressure = 1.0 if pressed else 0.0
	Input.parse_input_event(ev)


func _tap(button: int) -> void:
	_button(button, true)
	await _frames(3)
	_button(button, false)
	await _frames(3)


func _axis(axis: int, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = 0
	ev.axis = axis
	ev.axis_value = value
	Input.parse_input_event(ev)


func _key(code: Key) -> void:
	for pressed in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await _frames(3)


func _focus() -> Control:
	return tree.root.gui_get_focus_owner()


func _test_garage() -> void:
	print("== Garaż ==")
	tree.change_scene_to_file(App.START_SCENE)
	await _frames(8)
	var garage := tree.current_scene
	_check(garage != null and garage.has_method("open_pad_test"), "garaż się wczytał")
	var start := _focus()
	_check(start is Button and str((start as Button).text).begins_with("WYRUSZ"), "fokus startuje na WYRUSZ")
	await _tap(JOY_BUTTON_DPAD_UP)
	var up := _focus()
	_check(up != null and up != start, "krzyżak ↑ przenosi fokus (%s)" % (up.get_class() if up else "brak"))
	await _tap(JOY_BUTTON_DPAD_DOWN)
	_check(_focus() == start, "krzyżak ↓ wraca na WYRUSZ")
	# Select otwiera test pada; w nim krzyżak nie rusza garażu, B zamyka.
	await _tap(JOY_BUTTON_BACK)
	_check(garage.pad_test_open(), "Select otwiera test pada")
	_check(garage.open_pad_test().size.is_equal_approx(garage.size), "test pada zakrywa cały ekran (%s)" % str(garage.open_pad_test().size))
	var pad_test: PadTest = garage.open_pad_test()
	_check(pad_test.current_warnings().size() > 0 and pad_test.current_warnings()[0].begins_with("Nie wykryto pada"), "test pada bez pada ostrzega „nie wykryto”")
	await _seconds(0.3)
	await _tap(JOY_BUTTON_DPAD_UP)
	_check(_focus() == start or _focus() == pad_test, "krzyżak w teście pada nie chodzi po garażu")
	await _tap(JOY_BUTTON_B)
	await _frames(3)
	_check(not garage.pad_test_open(), "B zamyka test pada")
	_check(_focus() == start, "po zamknięciu fokus wraca na WYRUSZ")
	await _key(KEY_F2)
	_check(garage.pad_test_open(), "F2 otwiera test pada")
	await _seconds(0.3)
	await _key(KEY_ESCAPE)
	await _frames(3)
	_check(not garage.pad_test_open(), "Esc zamyka test pada")
	# A na WYRUSZ startuje wyprawę.
	start.grab_focus()
	await _frames(2)
	await _tap(JOY_BUTTON_A)
	await _frames(10)
	_check(tree.current_scene != null and tree.current_scene.scene_file_path == App.RUN_SCENE, "A na WYRUSZ uruchamia wyprawę")


func _test_run() -> void:
	print("== Wyprawa ==")
	var run := tree.current_scene
	if run == null or run.scene_file_path != App.RUN_SCENE:
		failures.append("brak sceny wyprawy – reszta testów pominięta")
		return
	var power: PowerSource = run.power
	_check(power is GamepadPowerSource, "moc z pada (GamepadPowerSource)")
	if not power is GamepadPowerSource:
		return
	(power as GamepadPowerSource).simulated_pad = true
	var sim: RunSimulation = run.sim
	sim.combat.set_first_encounter(9999.0)
	var w0 := power.get_power_watts()
	# Prawy trigger do oporu podnosi moc.
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _seconds(2.5)
	var w1 := power.get_power_watts()
	_check(w1 > w0 + 150.0 and w1 > 250.0, "prawy trigger podnosi moc (%d → %d W)" % [roundi(w0), roundi(w1)])
	# Tempomat (LB) trzyma moc po puszczeniu triggera.
	await _tap(JOY_BUTTON_LEFT_SHOULDER)
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _seconds(1.5)
	var w2 := power.get_power_watts()
	_check((power as GamepadPowerSource).model.cruise_locked and w2 > 250.0, "tempomat trzyma moc po puszczeniu (%d W)" % roundi(w2))
	# Krzyżak ↑ dodaje 10 W do tempomatu.
	var c0 := (power as GamepadPowerSource).model.cruise_watts
	await _tap(JOY_BUTTON_DPAD_UP)
	_check(is_equal_approx((power as GamepadPowerSource).model.cruise_watts, c0 + 10.0), "krzyżak ↑ = +10 W tempomatu")
	_check(sim.vehicle.speed_mps > 3.0, "pojazd jedzie (%.1f m/s)" % sim.vehicle.speed_mps)
	# Lewa gałka przesuwa pojazd płynnie (bez skoku o cały pas w jednej klatce).
	var x0 := sim.lanes.x_m
	_axis(JOY_AXIS_LEFT_X, 0.8)
	await _frames(4)
	var x_first := sim.lanes.x_m
	await _seconds(0.25)
	var x1 := sim.lanes.x_m
	_axis(JOY_AXIS_LEFT_X, 0.0)
	_check(x1 > x0 + 0.5, "lewa gałka w prawo przesuwa pojazd (%.2f → %.2f m)" % [x0, x1])
	_check(x_first - x0 > 0.0 and x_first - x0 < sim.lanes.lane_width_m * 0.5, "ruch gałką jest płynny (pierwsze klatki %.2f m z %.2f m pasa)" % [x_first - x0, sim.lanes.lane_width_m])
	await _seconds(1.2)
	# Krzyżak ← przeskakuje o pas.
	var lane0 := sim.lanes.target_lane
	await _tap(JOY_BUTTON_DPAD_LEFT)
	_check(sim.lanes.target_lane == lane0 - 1, "krzyżak ← zmienia pas (%d → %d)" % [lane0, sim.lanes.target_lane])
	await _seconds(0.8)
	_check(absf(sim.lanes.x_m - sim.lanes.lane_center(sim.lanes.target_lane)) < 0.6, "pojazd dojeżdża na nowy pas")
	# Prawa gałka celuje.
	_axis(JOY_AXIS_RIGHT_X, 1.0)
	await _frames(4)
	_check(sim.combat.aim.x > 0.7, "prawa gałka celuje (aim.x %.2f)" % sim.combat.aim.x)
	_axis(JOY_AXIS_RIGHT_X, 0.0)
	await _frames(4)
	_check(sim.combat.aim.length() < 0.1, "puszczona prawa gałka – celownik w spoczynku")
	# Lewy trigger strzela (wieżyczka jest od startu).
	var shots := [0]
	sim.combat.shot_fired.connect(func(_p: Dictionary) -> void: shots[0] += 1)
	_axis(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _seconds(1.0)
	_check(sim.combat.fire_held, "lewy trigger = ogień")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	await _frames(4)
	_check(sim.combat.enabled, "walka włączona w jeździe swobodnej (wieżyczka gotowa)")
	_check(shots[0] > 0, "wieżyczka strzela (pociski: %d)" % shots[0])
	_check(not sim.combat.fire_held, "puszczony trigger – koniec ognia")
	# RB odpala dopalacz (X jest drugim przypisaniem).
	var used := sim.expedition.boosts_used
	await _tap(JOY_BUTTON_RIGHT_SHOULDER)
	_check(sim.expedition.boosts_used == used + 1 and sim.power_train.is_boosting(), "RB odpala dopalacz")
	sim.power_train.charges += 1
	await _seconds(0.1)
	_check(PadCheck.button_actions(JOY_BUTTON_X).has(&"boost"), "X też jest dopalaczem w mapie wejść")
	# Start pauzuje i wznawia.
	await _tap(JOY_BUTTON_START)
	_check(tree.paused and run.pause_menu.visible, "Start pauzuje")
	var t_paused := sim.expedition.elapsed_s if "elapsed_s" in sim.expedition else 0.0
	await _seconds(0.4)
	if "elapsed_s" in sim.expedition:
		_check(is_equal_approx(sim.expedition.elapsed_s, t_paused), "w pauzie czas wyprawy stoi")
	await _tap(JOY_BUTTON_START)
	await _frames(3)
	_check(not tree.paused and not run.pause_menu.visible, "Start wznawia jazdę")
	# Esc (klawiatura) też pauzuje, B wraca.
	await _key(KEY_ESCAPE)
	_check(tree.paused, "Esc pauzuje")
	await _seconds(0.4)
	await _tap(JOY_BUTTON_B)
	await _frames(3)
	_check(not tree.paused, "B w pauzie wraca do jazdy")
	# Klawiatura: W dodaje 10 W, D zmienia pas.
	var c1 := (power as GamepadPowerSource).model.cruise_watts
	await _key(KEY_W)
	_check(is_equal_approx((power as GamepadPowerSource).model.cruise_watts, c1 + 10.0), "W = +10 W")
	var lane1 := sim.lanes.target_lane
	await _key(KEY_D)
	_check(sim.lanes.target_lane == mini(lane1 + 1, sim.lanes.lane_count - 1), "D zmienia pas w prawo")
