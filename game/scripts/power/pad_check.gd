class_name PadCheck
extends RefCounted
## Logika ekranu „Test pada” (bez węzłów, testowalna): co robi każdy przycisk i oś w grze
## (czytane z mapy wejść, więc zawsze zgodne z project.godot) oraz ostrzeżenia
## o kłopotach z padem – brak pada, trigger niedochodzący do końca albo cyfrowy (same
## skoki 0/100%), dryf w spoczynku.

## Opis akcji gry widziany przez gracza.
const ACTION_TEXT := {
	&"power_trigger": "moc 0–350 W",
	&"cruise_toggle": "tempomat (trzyma moc)",
	&"power_up": "moc +10 W",
	&"power_down": "moc −10 W",
	&"lane_left": "skok o pas w lewo",
	&"lane_right": "skok o pas w prawo",
	&"steer_left": "kierowanie płynne",
	&"steer_right": "kierowanie płynne",
	&"aim_left": "celowanie wieżyczki",
	&"aim_right": "celowanie wieżyczki",
	&"aim_up": "celowanie wieżyczki",
	&"aim_down": "celowanie wieżyczki",
	&"fire": "ogień wieżyczki",
	&"boost": "dopalacz",
	&"pause": "pauza",
	&"ui_accept": "zatwierdź w menu",
	&"ui_cancel": "wstecz w menu",
	&"debug_overlay": "dane techniczne w jeździe",
}

## Przyciski w kolejności na ekranie: [indeks Godota (SDL), nazwa na padzie].
const BUTTONS := [
	[JOY_BUTTON_A, "A"], [JOY_BUTTON_B, "B"], [JOY_BUTTON_X, "X"], [JOY_BUTTON_Y, "Y"],
	[JOY_BUTTON_LEFT_SHOULDER, "LB"], [JOY_BUTTON_RIGHT_SHOULDER, "RB"],
	[JOY_BUTTON_BACK, "SELECT"], [JOY_BUTTON_START, "START"],
	[JOY_BUTTON_LEFT_STICK, "L3"], [JOY_BUTTON_RIGHT_STICK, "R3"],
	[JOY_BUTTON_DPAD_UP, "KRZYŻAK ↑"], [JOY_BUTTON_DPAD_DOWN, "KRZYŻAK ↓"],
	[JOY_BUTTON_DPAD_LEFT, "KRZYŻAK ←"], [JOY_BUTTON_DPAD_RIGHT, "KRZYŻAK →"],
]

## Trigger wciśnięty „do dna” musi dać pełne 350 W (pasmo jak w GamepadPowerSource).
const TRIGGER_FULL := GamepadPowerSource.TRIGGER_HIGH
## Spoczynek triggera powyżej tego progu dodaje moc bez naciskania.
const TRIGGER_REST_MAX := GamepadPowerSource.TRIGGER_LOW
## Dryf gałki w spoczynku (martwa strefa kierowania to 0.18).
const STICK_REST_MAX := 0.15
## Ile sekund obserwacji, zanim ocenimy spoczynek (gracz mógł trzymać trigger na starcie).
const REST_SETTLE_S := 1.5
## Od tej wartości uznajemy, że gracz próbował wcisnąć trigger.
const TRIGGER_TRIED := 0.3
## Wartości triggera uznawane za „pośrednie” (analogowe), jak w GamepadPowerSource._detect_digital.
const TRIGGER_MID_LOW := 0.05
const TRIGGER_MID_HIGH := 0.95
## Pełna moc z triggera w watach (czytana raz z modelu, z którego korzysta jazda).
static var trigger_max_watts: float = ManualPowerModel.new().trigger_max_watts

var observed_s := 0.0
var trigger_max := [0.0, 0.0]
var trigger_rest := [1.0, 1.0]
var stick_rest := [1.0, 1.0]
## Ile próbek RT wypadło między 0 a 100% (zero przy pełnym wciśnięciu = trigger cyfrowy).
var rt_mid_samples := 0


func reset() -> void:
	observed_s = 0.0
	trigger_max = [0.0, 0.0]
	trigger_rest = [1.0, 1.0]
	stick_rest = [1.0, 1.0]
	rt_mid_samples = 0


## Jedna próbka stanu pada: gałki (lewa, prawa) i triggery (lewy, prawy, 0..1).
func observe(delta: float, left_stick: Vector2, right_stick: Vector2, lt: float, rt: float) -> void:
	observed_s += delta
	var triggers := [lt, rt]
	for i in 2:
		trigger_max[i] = maxf(trigger_max[i], triggers[i])
		trigger_rest[i] = minf(trigger_rest[i], triggers[i])
	if rt > TRIGGER_MID_LOW and rt < TRIGGER_MID_HIGH:
		rt_mid_samples += 1
	stick_rest[0] = minf(stick_rest[0], left_stick.length())
	stick_rest[1] = minf(stick_rest[1], right_stick.length())


## Ostrzeżenia dla gracza (pusta lista = pad gotowy do jazdy).
func warnings(connected: bool, known: bool) -> Array[String]:
	var out: Array[String] = []
	if not connected:
		out.append("Nie wykryto pada. Włącz GameSir i sparuj go przez Bluetooth w Windows – ekran odświeży się sam.")
		return out
	if not known:
		out.append("Pad nierozpoznany (brak w bazie SDL): osie mogą być pomieszane. Moc ustawisz krzyżakiem ↑↓ albo W/S.")
	var names := ["Lewy trigger (LT)", "Prawy trigger (RT)"]
	for i in 2:
		if trigger_max[i] >= TRIGGER_TRIED and trigger_max[i] < TRIGGER_FULL:
			var extra := "  W grze najwyżej %d W." % roundi(GamepadPowerSource.band(trigger_max[i]) * trigger_max_watts) if i == 1 else ""
			out.append("%s dochodzi tylko do %d%% – wciśnij do oporu.%s" % [names[i], roundi(trigger_max[i] * 100.0), extra])
		if observed_s >= REST_SETTLE_S and trigger_rest[i] > TRIGGER_REST_MAX:
			out.append("%s spoczywa na %d%%, nie wraca do zera%s." % [names[i], roundi(trigger_rest[i] * 100.0), " – doda mocy bez naciskania" if i == 1 else ""])
	if trigger_max[1] >= TRIGGER_FULL and rt_mid_samples == 0:
		out.append("Prawy trigger (RT) jest cyfrowy – same skoki 0/100%. Przełącz pad na tryb DS4 (Home+B), żeby moc szła płynnie.")
	var sticks := ["Lewa gałka", "Prawa gałka"]
	for i in 2:
		if observed_s >= REST_SETTLE_S and stick_rest[i] > STICK_REST_MAX:
			out.append("%s spoczywa poza środkiem (%d%%)%s." % [sticks[i], roundi(stick_rest[i] * 100.0), " – pojazd może sam znosić na bok" if i == 0 else " – wieżyczka może sama celować"])
	return out


## Akcje gry przypięte do przycisku pada (z mapy wejść).
static func button_actions(button: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for action in InputMap.get_actions():
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button and not out.has(action):
				out.append(action)
	return out


## Akcje gry przypięte do osi pada (dowolny kierunek).
static func axis_actions(axis: int) -> Array[StringName]:
	var out: Array[StringName] = []
	for action in InputMap.get_actions():
		for ev in InputMap.action_get_events(action):
			if ev is InputEventJoypadMotion and (ev as InputEventJoypadMotion).axis == axis and not out.has(action):
				out.append(action)
	return out


## Tekst „co to robi w grze” dla listy akcji; akcje bez opisu (wbudowane ui_*) pomijamy.
static func describe(actions: Array[StringName]) -> String:
	var parts: Array[String] = []
	for a in actions:
		var t := str(ACTION_TEXT.get(a, ""))
		if t != "" and not parts.has(t):
			parts.append(t)
	return ", ".join(parts) if not parts.is_empty() else "—"


## Opis przycisku z dodatkiem dla ekranów menu (Select otwiera ten test w garażu).
static func describe_button(button: int) -> String:
	var text := describe(button_actions(button))
	if button == JOY_BUTTON_BACK:
		text = ("%s · w garażu test pada" % text) if text != "—" else "w garażu: test pada"
	return text
