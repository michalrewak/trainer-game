class_name PadTest
extends Control
## Ekran „Test pada” (z garażu: Select na padzie albo F2). Na żywo: nazwa i GUID pada,
## obie gałki, oba triggery (0–100%), przyciski i krzyżak – przy każdym akcja gry.
## Ostrzega, gdy pada nie ma, trigger nie dochodzi do końca albo coś spoczywa poza zerem.
## Zamyka się B albo Esc; dopóki jest otwarty, połyka wejście (garaż pod spodem stoi) –
## poza przełączaniem pełnego ekranu i monitora, które obsługuje autoload App.

signal closed

const BAR_W := 620.0
const BAR_H := 46.0
const STICK_PX := 230.0

var check := PadCheck.new()
## Pad, który pokazujemy (pierwszy podłączony); -1 = brak.
var device := -1

var _pad_name: Label
var _pad_guid: Label
var _warn_box: VBoxContainer
var _warn_plate: PanelContainer
var _ok_label: Label
var _trigger_fill: Array[ColorRect] = []
var _trigger_value: Array[Label] = []
var _sticks: Array[StickView] = []
var _stick_value: Array[Label] = []
var _button_lamps: Dictionary = {}
var _last_warnings: Array[String] = []
var _opened_at := 0


## Kwadrat z krzyżem i kropką położenia gałki.
class StickView extends Control:
	var value := Vector2.ZERO

	func _draw() -> void:
		var s := size
		draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(Vector2.ZERO, s), Palette.UI_DIM, false, 2.0)
		var c := s * 0.5
		draw_line(Vector2(c.x, 0), Vector2(c.x, s.y), Color(1, 1, 1, 0.18), 2.0)
		draw_line(Vector2(0, c.y), Vector2(s.x, c.y), Color(1, 1, 1, 0.18), 2.0)
		# Martwa strefa kierowania (0.18) jako kółko w środku.
		draw_arc(c, s.x * 0.5 * 0.18, 0.0, TAU, 32, Color(1, 1, 1, 0.3), 2.0)
		var p := c + Vector2(clampf(value.x, -1, 1), clampf(value.y, -1, 1)) * (s * 0.5 - Vector2(14, 14))
		draw_circle(p, 16.0, Palette.UI_ACCENT)
		draw_circle(p, 16.0, Color.BLACK, false, 3.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiStyle.menu_theme()
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	focus_mode = Control.FOCUS_ALL
	_build()
	_opened_at = Time.get_ticks_msec()
	Input.joy_connection_changed.connect(_on_joy_changed)
	_pick_device()
	_update(0.0)


func _process(delta: float) -> void:
	_update(delta)


## Akcje okna przepuszczane do App (F11, Alt+Enter itd.).
const PASS_THROUGH: Array[StringName] = [&"toggle_fullscreen", &"next_screen"]


## Wejście zostaje tutaj; B / Esc zamyka (z krótką blokadą na wciśnięcie otwierające).
func _input(event: InputEvent) -> void:
	for action in PASS_THROUGH:
		if InputMap.has_action(action) and event.is_action(action):
			return
	get_viewport().set_input_as_handled()
	if Time.get_ticks_msec() - _opened_at < 200:
		return
	if event.is_action_pressed(&"ui_cancel") or (event is InputEventKey and event.is_pressed() and (event as InputEventKey).physical_keycode == KEY_F2):
		close()


func close() -> void:
	if is_queued_for_deletion():
		return
	closed.emit()
	queue_free()


## Ostatnie ostrzeżenia (testy i zrzuty).
func current_warnings() -> Array[String]:
	return _last_warnings


func _on_joy_changed(_device: int, _connected: bool) -> void:
	_pick_device()
	check.reset()


func _pick_device() -> void:
	var pads := Input.get_connected_joypads()
	device = pads[0] if not pads.is_empty() else -1


func _update(delta: float) -> void:
	var connected := device >= 0
	var known := connected and Input.is_joy_known(device)
	var ls := Vector2.ZERO
	var rs := Vector2.ZERO
	var lt := 0.0
	var rt := 0.0
	if connected:
		_pad_name.text = Input.get_joy_name(device) if Input.get_joy_name(device) != "" else "pad bez nazwy"
		_pad_guid.text = "GUID %s  ·  %s" % [Input.get_joy_guid(device), "rozpoznany (SDL)" if known else "NIEROZPOZNANY"]
		ls = Vector2(Input.get_joy_axis(device, JOY_AXIS_LEFT_X), Input.get_joy_axis(device, JOY_AXIS_LEFT_Y))
		rs = Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
		lt = clampf(Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0)
		rt = clampf(Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0)
		check.observe(delta, ls, rs, lt, rt)
	else:
		_pad_name.text = "NIE WYKRYTO PADA"
		_pad_guid.text = "Klawiatura działa zawsze: W/S moc, A/D pas, C tempomat, F ogień, B dopalacz"
	var triggers := [lt, rt]
	for i in 2:
		_trigger_fill[i].size.x = BAR_W * float(triggers[i])
		var full := float(triggers[i]) >= PadCheck.TRIGGER_FULL
		_trigger_fill[i].color = Palette.UI_GOOD if full else Palette.UI_ACCENT
		var watts := ""
		if i == 1:
			# Nierozpoznany pad: GamepadPowerSource nie bierze mocy z triggera (osie niepewne).
			watts = "  ·  %d W" % roundi(GamepadPowerSource.band(rt) * PadCheck.trigger_max_watts) if known or not connected else "  ·  0 W (moc krzyżakiem)"
		_trigger_value[i].text = "%d%%  (max %d%%)%s" % [roundi(float(triggers[i]) * 100.0), roundi(float(check.trigger_max[i]) * 100.0), watts]
	var sticks := [ls, rs]
	for i in 2:
		_sticks[i].value = sticks[i]
		_sticks[i].queue_redraw()
		_stick_value[i].text = "X %+.2f   Y %+.2f" % [sticks[i].x, sticks[i].y]
	for button: int in _button_lamps:
		var on := connected and Input.is_joy_button_pressed(device, button)
		var lamp := _button_lamps[button] as PanelContainer
		var st := lamp.get_theme_stylebox("panel") as StyleBoxFlat
		st.bg_color = Palette.UI_ACCENT if on else Color(0, 0, 0, 0.5)
		(lamp.get_meta("name") as Label).add_theme_color_override("font_color", Color.BLACK if on else Palette.UI_TEXT)
	var warnings := check.warnings(connected, known)
	if warnings != _last_warnings:
		_last_warnings = warnings
		for c in _warn_box.get_children():
			c.queue_free()
		for w in warnings:
			var l := UiStyle.label("⚠  " + w, 28, Palette.UI_TEXT)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(1700, 0)
			_warn_box.add_child(l)
		_warn_plate.visible = not warnings.is_empty()
		_ok_label.visible = warnings.is_empty()


func _build() -> void:
	add_child(UiStyle.backdrop())
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for m in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(m, 60)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 26)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 30)
	head.add_child(UiStyle.label("TEST PADA", 60, Palette.UI_ACCENT))
	var name_col := VBoxContainer.new()
	name_col.add_theme_constant_override("separation", -2)
	name_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pad_name = UiStyle.label("", 40, Palette.UI_TEXT, HORIZONTAL_ALIGNMENT_RIGHT)
	_pad_name.clip_text = true
	name_col.add_child(_pad_name)
	_pad_guid = UiStyle.label("", 22, Palette.UI_DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	_pad_guid.clip_text = true
	name_col.add_child(_pad_guid)
	head.add_child(name_col)
	col.add_child(head)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 40)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	# Lewa kolumna: triggery i gałki.
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	body.add_child(left)
	left.add_child(UiStyle.section("TRIGGERY"))
	var trig := [["LT", JOY_AXIS_TRIGGER_LEFT], ["RT", JOY_AXIS_TRIGGER_RIGHT]]
	for entry: Array in trig:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.add_child(UiStyle.label(str(entry[0]), 36, Palette.UI_ACCENT))
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(BAR_W, BAR_H)
		var bg := ColorRect.new()
		bg.color = Color(0, 0, 0, 0.6)
		bg.size = Vector2(BAR_W, BAR_H)
		bar.add_child(bg)
		var fill := ColorRect.new()
		fill.size = Vector2(0, BAR_H)
		bar.add_child(fill)
		_trigger_fill.append(fill)
		row.add_child(bar)
		left.add_child(row)
		var info := UiStyle.label("", 26, Palette.UI_TEXT)
		_trigger_value.append(info)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 20)
		line.add_child(info)
		line.add_child(UiStyle.label("→ " + PadCheck.describe(PadCheck.axis_actions(int(entry[1]))), 26, Palette.UI_SCRAP))
		left.add_child(line)
	left.add_child(UiStyle.section("GAŁKI"))
	var stick_row := HBoxContainer.new()
	stick_row.add_theme_constant_override("separation", 40)
	left.add_child(stick_row)
	var stick_defs := [["LEWA", JOY_AXIS_LEFT_X], ["PRAWA", JOY_AXIS_RIGHT_X]]
	for entry: Array in stick_defs:
		var sc := VBoxContainer.new()
		sc.add_theme_constant_override("separation", 4)
		sc.add_child(UiStyle.caption(str(entry[0]), 24, Palette.UI_ACCENT))
		var sv := StickView.new()
		sv.custom_minimum_size = Vector2(STICK_PX, STICK_PX)
		sc.add_child(sv)
		_sticks.append(sv)
		var val := UiStyle.label("", 24, Palette.UI_TEXT)
		sc.add_child(val)
		_stick_value.append(val)
		var desc := UiStyle.label("→ " + PadCheck.describe(PadCheck.axis_actions(int(entry[1]))), 26, Palette.UI_SCRAP)
		sc.add_child(desc)
		stick_row.add_child(sc)

	# Prawa kolumna: przyciski z akcjami gry.
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(UiStyle.section("PRZYCISKI"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 6)
	right.add_child(grid)
	for entry: Array in PadCheck.BUTTONS:
		var button := int(entry[0])
		var lamp := PanelContainer.new()
		var st := UiStyle.plate_style(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 8)
		st.content_margin_top = 2
		st.content_margin_bottom = 2
		st.content_margin_left = 10
		st.content_margin_right = 10
		lamp.add_theme_stylebox_override("panel", st)
		lamp.custom_minimum_size = Vector2(200, 0)
		# Strzałki krzyżaka mają wyższą linię – opis wyśrodkowany w pionie względem lampki.
		var name_label := UiStyle.label(str(entry[1]), 28, Palette.UI_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
		lamp.add_child(name_label)
		lamp.set_meta("name", name_label)
		grid.add_child(lamp)
		_button_lamps[button] = lamp
		var desc := UiStyle.label(PadCheck.describe_button(button), 27, Palette.UI_SCRAP)
		desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		grid.add_child(desc)

	# Dół: ostrzeżenia albo „gotowe”, podpowiedź wyjścia.
	_warn_plate = UiStyle.plate(Color(0.30, 0.04, 0.02, 0.94), Palette.UI_BAD)
	_warn_box = VBoxContainer.new()
	_warn_box.add_theme_constant_override("separation", 2)
	_warn_plate.add_child(_warn_box)
	col.add_child(_warn_plate)
	_ok_label = UiStyle.label("Pad gotowy: wciśnij RT do oporu i puść, porusz gałkami – ostrzeżenia pojawią się tutaj.", 28, Palette.UI_GOOD)
	_ok_label.visible = false
	col.add_child(_ok_label)
	col.add_child(UiStyle.caption("B / Esc – powrót do garażu   ·   Przed pierwszą jazdą: RT do oporu (100%), puść (0%), gałki w środku", 22))
