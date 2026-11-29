extends TestCase
## Ekran „Test pada”: opisy akcji z mapy wejść i ostrzeżenia o kłopotach z padem.


func _settled(c: PadCheck, ls := Vector2.ZERO, rs := Vector2.ZERO, lt := 0.0, rt := 0.0) -> void:
	for i in 20:
		c.observe(0.1, ls, rs, lt, rt)


func test_no_pad_warns_not_detected() -> void:
	var w := PadCheck.new().warnings(false, false)
	assert_eq(w.size(), 1)
	assert_true(w[0].begins_with("Nie wykryto pada"), w[0])


func test_healthy_pad_has_no_warnings() -> void:
	var c := PadCheck.new()
	_settled(c)
	c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.5, 0.5)
	c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0)
	c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0)
	assert_eq(c.warnings(true, true), [] as Array[String])


func test_digital_trigger_warns_ds4_mode() -> void:
	var c := PadCheck.new()
	_settled(c)
	for i in 3:
		c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.0, 1.0)
		c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0)
	var w := c.warnings(true, true)
	assert_eq(w.size(), 1, str(w))
	assert_true(w[0].contains("cyfrowy") and w[0].contains("Home+B"), w[0])
	# Jedna próbka pośrednia = trigger analogowy, ostrzeżenie znika.
	c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.0, 0.4)
	assert_eq(c.warnings(true, true).size(), 0)
	c.reset()
	assert_eq(c.rt_mid_samples, 0)


func test_unknown_pad_warns() -> void:
	var c := PadCheck.new()
	_settled(c)
	var w := c.warnings(true, false)
	assert_eq(w.size(), 1)
	assert_true(w[0].contains("nierozpoznany"), w[0])


func test_trigger_short_of_full_warns_with_watts() -> void:
	var c := PadCheck.new()
	_settled(c)
	c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.0, 0.8)
	var w := c.warnings(true, true)
	assert_eq(w.size(), 1)
	assert_true(w[0].begins_with("Prawy trigger (RT) dochodzi tylko do 80%"), w[0])
	assert_true(w[0].contains("najwyżej 2"), "podaje maksymalne waty: " + w[0])
	# Trigger muśnięty (poniżej 30%) to jeszcze nie próba – bez ostrzeżenia.
	var light := PadCheck.new()
	_settled(light)
	light.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.2, 0.2)
	assert_eq(light.warnings(true, true).size(), 0)


func test_resting_trigger_and_stick_drift_warn_after_settle() -> void:
	var c := PadCheck.new()
	c.observe(0.5, Vector2(0.3, 0.0), Vector2.ZERO, 0.0, 0.1)
	assert_eq(c.warnings(true, true).size(), 0, "przed ustaleniem spoczynku nie oceniamy")
	_settled(c, Vector2(0.3, 0.0), Vector2.ZERO, 0.0, 0.1)
	var w := c.warnings(true, true)
	assert_eq(w.size(), 2, str(w))
	assert_true(w[0].contains("spoczywa na 10%"), w[0])
	assert_true(w[1].begins_with("Lewa gałka spoczywa poza środkiem (30%)"), w[1])
	# Gdy trigger raz wróci do zera, ostrzeżenie znika.
	c.observe(0.1, Vector2.ZERO, Vector2.ZERO, 0.0, 0.0)
	assert_eq(c.warnings(true, true).size(), 0)


func test_reset_forgets_history() -> void:
	var c := PadCheck.new()
	_settled(c, Vector2.ZERO, Vector2.ZERO, 0.0, 0.5)
	c.reset()
	assert_eq(c.observed_s, 0.0)
	assert_eq(c.warnings(true, true).size(), 0)


func test_descriptions_follow_input_map() -> void:
	assert_eq(PadCheck.describe(PadCheck.axis_actions(JOY_AXIS_TRIGGER_RIGHT)), "moc 0–350 W")
	assert_eq(PadCheck.describe(PadCheck.axis_actions(JOY_AXIS_TRIGGER_LEFT)), "ogień wieżyczki")
	assert_eq(PadCheck.describe(PadCheck.axis_actions(JOY_AXIS_LEFT_X)), "kierowanie płynne")
	assert_eq(PadCheck.describe(PadCheck.axis_actions(JOY_AXIS_RIGHT_Y)), "celowanie wieżyczki")
	assert_true(PadCheck.button_actions(JOY_BUTTON_RIGHT_SHOULDER).has(&"boost"))
	assert_true(PadCheck.button_actions(JOY_BUTTON_X).has(&"boost"))
	assert_eq(PadCheck.describe(PadCheck.button_actions(JOY_BUTTON_LEFT_SHOULDER)), "tempomat (trzyma moc)")
	assert_eq(PadCheck.describe(PadCheck.button_actions(JOY_BUTTON_START)), "pauza")
	assert_true(PadCheck.describe_button(JOY_BUTTON_BACK).contains("test pada"))
	var dpad := PadCheck.describe(PadCheck.button_actions(JOY_BUTTON_DPAD_LEFT))
	assert_true(dpad.contains("skok o pas w lewo"), dpad)
	assert_eq(PadCheck.describe([] as Array[StringName]), "—")


func test_every_listed_button_is_unique() -> void:
	var seen := {}
	for entry: Array in PadCheck.BUTTONS:
		assert_false(seen.has(entry[0]), "przycisk %d dwa razy" % int(entry[0]))
		seen[entry[0]] = true
	assert_eq(seen.size(), 14)


func test_pad_test_screen_builds_without_pad() -> void:
	var screen := PadTest.new()
	screen._build()
	screen._update(0.1)
	assert_true(screen.current_warnings()[0].begins_with("Nie wykryto pada"))
	assert_eq(screen._pad_name.text, "NIE WYKRYTO PADA")
	assert_true(screen._trigger_value[1].text.ends_with("0 W"), screen._trigger_value[1].text)
	screen.free()
