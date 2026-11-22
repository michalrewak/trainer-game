class_name RenderScale
extends RefCounted
## Skala renderu 3D dla słabszych kart graficznych. Skalowany jest wyłącznie obraz 3D
## (Viewport.scaling_3d_scale) i rozciągany przez FSR 1 – interfejs i HUD rysują się
## w pełnej rozdzielczości ekranu, więc zostają ostre.

## Poziomy w garażu, od najlepszej jakości.
const LEVELS: Array[float] = [1.0, 0.85, 0.75, 0.6, 0.5]
const MIN_SCALE := 0.25
const MAX_SCALE := 1.0


## Wartość z ustawień albo flagi: ułamek (0.5) albo procent (50); poza zakresem przycinana.
## Wartości niepoprawne (<= 0) dają pełną jakość.
static func normalize(value: float) -> float:
	if not is_finite(value) or value <= 0.0:
		return MAX_SCALE
	if value > 1.0 + 0.001:
		value /= 100.0
	return clampf(snappedf(value, 0.01), MIN_SCALE, MAX_SCALE)


## Następny poziom w garażu (z wartości spoza listy – najbliższy niższy).
static func next_level(current: float) -> float:
	var c := normalize(current)
	for i in LEVELS.size():
		if c >= LEVELS[i] - 0.001:
			return LEVELS[(i + 1) % LEVELS.size()]
	return LEVELS[0]


## Napis do garażu, np. "100%".
static func label(value: float) -> String:
	return "%d%%" % roundi(normalize(value) * 100.0)


## Ustawia skalę na viewporcie. Poniżej 100% skalowanie FSR (ostrzejsze niż dwuliniowe).
static func apply(viewport: Viewport, value: float) -> void:
	if viewport == null:
		return
	var s := normalize(value)
	viewport.scaling_3d_scale = s
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if s >= MAX_SCALE else Viewport.SCALING_3D_MODE_FSR
