class_name FrameLimit
extends RefCounted
## Limit klatek (Engine.max_fps). Bez limitu karta graficzna renderuje setki klatek na
## sekundę – na RX 7800 XT z kilkoma oknami naraz kończyło się to zawieszeniem sterownika.
## Dlatego gra zawsze ma limit (bez opcji „bez limitu”), a V-Sync jest włączony w project.godot.
## W trybie headless limitu nie ustawiamy: testy i przebiegi z --time-scale nie mogą zwolnić.

## Poziomy w garażu.
const LEVELS: Array[int] = [30, 60, 90, 120]
const DEFAULT_FPS := 60
## Zakres akceptowany z flagi --fps i z pliku ustawień.
const MIN_FPS := 15
const MAX_FPS := 240


## Wartość z ustawień albo flagi przycięta do zakresu; niepoprawna (<= 0) daje domyślne 60.
static func normalize(value: float) -> int:
	if not is_finite(value) or value <= 0.0:
		return DEFAULT_FPS
	return clampi(roundi(value), MIN_FPS, MAX_FPS)


## Następny poziom w garażu (z wartości spoza listy – najbliższy wyższy).
static func next_level(current: int) -> int:
	var c := normalize(current)
	for level in LEVELS:
		if level > c:
			return level
	return LEVELS[0]


static func label(value: int) -> String:
	return "%d kl./s" % normalize(value)


## Limit do ustawienia w Engine.max_fps. engine_cap = limit z opcji silnika (--max-fps, np. ze
## skryptu .tools/render.sh); gra nigdy go nie podnosi. Headless: 0 = nie ustawiać.
static func effective(setting: int, engine_cap: int, headless: bool) -> int:
	if headless:
		return 0
	var fps := normalize(setting)
	if engine_cap > 0:
		fps = mini(fps, engine_cap)
	return fps
