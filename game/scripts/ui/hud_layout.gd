class_name HudLayout
extends RefCounted
## Układ HUD bez węzłów (testowalny): skala i obszar HUD na ekranie oraz miejsce na
## komunikat, które omija panele – przede wszystkim okno gadającej głowy.

## Poziomy „Skali HUD” w garażu (kolejność przełączania).
const SCALE_LEVELS: Array[float] = [1.0, 1.15, 1.3, 0.9]
const MIN_SCALE := 0.8
const MAX_SCALE := 1.4
## Najszerszy obszar HUD (16:9). Na ekranie 21:9 HUD zostaje w środkowym pasie 16:9,
## żeby rogi nie uciekały daleko na boki i całość dało się ogarnąć wzrokiem.
const MAX_ASPECT := 16.0 / 9.0
## Najmniejsza wysokość obszaru HUD w pikselach wirtualnych – przy tej wysokości
## wszystkie panele (lewa kolumna, deska rozdzielcza) jeszcze się mieszczą.
const MIN_VIRTUAL_HEIGHT := 800.0
## Jak bardzo przesunięcie w pionie jest „droższe” od przesunięcia w poziomie
## (komunikat zjeżdżający w dół zasłania pojazd i drogę).
const VERTICAL_COST := 4.0


## Wartość z ustawień albo flagi: ułamek (1.15) albo procent (115); poza zakresem przycinana.
static func normalize_scale(value: float) -> float:
	if not is_finite(value) or value <= 0.0:
		return 1.0
	if value > 10.0:
		value /= 100.0
	return clampf(snappedf(value, 0.01), MIN_SCALE, MAX_SCALE)


## Następny poziom w garażu (z wartości spoza listy – pierwszy większy, potem od początku).
static func next_scale(current: float) -> float:
	var c := normalize_scale(current)
	for i in SCALE_LEVELS.size():
		if absf(c - SCALE_LEVELS[i]) < 0.005:
			return SCALE_LEVELS[(i + 1) % SCALE_LEVELS.size()]
	for v in [1.0, 1.15, 1.3]:
		if c < v - 0.005:
			return v
	return SCALE_LEVELS[SCALE_LEVELS.size() - 1]


static func scale_label(value: float) -> String:
	return "%d%%" % roundi(normalize_scale(value) * 100.0)


## Obszar HUD na ekranie (w pikselach płótna) i faktyczna skala.
## Zwraca {rect: Rect2 – gdzie leży HUD, scale: float, virtual: Vector2 – rozmiar
## obszaru w pikselach HUD przed skalą}.
static func frame(screen: Vector2, wanted_scale: float) -> Dictionary:
	var w := minf(screen.x, screen.y * MAX_ASPECT)
	var rect := Rect2(Vector2((screen.x - w) * 0.5, 0.0), Vector2(w, screen.y))
	var s := normalize_scale(wanted_scale)
	# Na niskim oknie skala nie może wypchnąć paneli poza ekran.
	if screen.y > 0.0:
		s = minf(s, maxf(MIN_SCALE * 0.5, screen.y / MIN_VIRTUAL_HEIGHT))
	return {"rect": rect, "scale": s, "virtual": rect.size / s}


## Miejsce na komunikat o rozmiarze size, jak najbliżej środka preferred, w granicach
## bounds. Najpierw omija wszystkie przeszkody (hard i soft); gdy się nie da – tylko
## twarde (gadająca głowa, inny komunikat). Bez wyjścia – pozycja preferowana.
static func place(size: Vector2, preferred: Vector2, bounds: Rect2, hard: Array[Rect2], soft: Array[Rect2] = [], gap: float = 16.0) -> Rect2:
	var pref := clamp_into(Rect2(preferred - size * 0.5, size), bounds)
	var all: Array[Rect2] = hard.duplicate()
	all.append_array(soft)
	var found := _search(pref, bounds, all, gap)
	if found.size != Vector2.ZERO:
		return found
	found = least_overlap(size, preferred, bounds, hard, soft)
	if found.size != Vector2.ZERO:
		return found
	return pref


## Ciasny ekran (np. HUD 130% w treningu ze starciem): siatka pozycji omijających twarde
## przeszkody; wygrywa ta, która najmniej zasłania panele, potem najbliższa preferowanej.
## Rect2() = nawet twardych nie da się ominąć.
static func least_overlap(size: Vector2, preferred: Vector2, bounds: Rect2, hard: Array[Rect2], soft: Array[Rect2], step: float = 24.0) -> Rect2:
	var best := Rect2()
	var best_cost := INF
	var x := bounds.position.x
	while x <= bounds.end.x - size.x + 0.01:
		var y := bounds.position.y
		while y <= bounds.end.y - size.y + 0.01:
			var c := Rect2(Vector2(x, y), size)
			if is_free(c, hard):
				var covered := 0.0
				for o in soft:
					covered += c.intersection(o).get_area()
				var d := c.get_center() - preferred
				var cost := covered * 4.0 + absf(d.x) + absf(d.y) * VERTICAL_COST
				if cost < best_cost:
					best_cost = cost
					best = c
			y += step
		x += step
	return best


## Wolne miejsce omijające wszystkie przeszkody albo Rect2() (pusty), gdy go brak.
static func find_free(size: Vector2, preferred: Vector2, bounds: Rect2, obstacles: Array[Rect2], gap: float = 16.0) -> Rect2:
	return _search(clamp_into(Rect2(preferred - size * 0.5, size), bounds), bounds, obstacles, gap)


## Prostokąt rozszerzony na zewnątrz do siatki grid px. Panel, który co klatkę zmienia
## szerokość o kilka pikseli (metry, procent sworznia), daje wtedy ten sam prostokąt –
## komunikat obok niego nie drga.
static func snap_out(r: Rect2, grid: float = 32.0) -> Rect2:
	if grid <= 0.0 or r.size.x <= 0.0 or r.size.y <= 0.0:
		return r
	var p := Vector2(floorf(r.position.x / grid), floorf(r.position.y / grid)) * grid
	var e := Vector2(ceilf(r.end.x / grid), ceilf(r.end.y / grid)) * grid
	return Rect2(p, e - p)


static func is_free(r: Rect2, obstacles: Array[Rect2]) -> bool:
	for o in obstacles:
		if o.size.x > 0.0 and o.size.y > 0.0 and r.intersects(o):
			return false
	return true


## Przesuwa prostokąt do środka granic (gdy jest większy – przyklejony do lewej/góry).
static func clamp_into(r: Rect2, bounds: Rect2) -> Rect2:
	var p := r.position
	p.x = clampf(p.x, bounds.position.x, maxf(bounds.position.x, bounds.end.x - r.size.x))
	p.y = clampf(p.y, bounds.position.y, maxf(bounds.position.y, bounds.end.y - r.size.y))
	return Rect2(p, r.size)


## Przeszukanie: pozycja preferowana, potem obok każdej przeszkody (z lewej, z prawej,
## pod, nad) i drugi poziom – obok przeszkody od pozycji już przesuniętej.
## Wygrywa najbliższa wolna (pion liczony drożej). Rect2() = brak miejsca.
static func _search(pref: Rect2, bounds: Rect2, obstacles: Array[Rect2], gap: float) -> Rect2:
	if is_free(pref, obstacles):
		return pref
	var best := Rect2()
	var best_cost := INF
	var first := _around(pref, bounds, obstacles, gap)
	var level: Array[Rect2] = first.duplicate()
	for c in first:
		if not is_free(c, obstacles):
			level.append_array(_around(c, bounds, obstacles, gap))
	for c in level:
		if not is_free(c, obstacles):
			continue
		var d := c.get_center() - pref.get_center()
		var cost := absf(d.x) + absf(d.y) * VERTICAL_COST
		if cost < best_cost:
			best_cost = cost
			best = c
	return best


static func _around(r: Rect2, bounds: Rect2, obstacles: Array[Rect2], gap: float) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for o in obstacles:
		if o.size.x <= 0.0 or o.size.y <= 0.0 or not r.grow(gap * 0.5).intersects(o):
			continue
		var g := o.grow(gap)
		for c in [
			Rect2(Vector2(g.position.x - r.size.x, r.position.y), r.size),
			Rect2(Vector2(g.end.x, r.position.y), r.size),
			Rect2(Vector2(r.position.x, g.end.y), r.size),
			Rect2(Vector2(r.position.x, g.position.y - r.size.y), r.size),
		]:
			var k := clamp_into(c, bounds)
			if bounds.encloses(k):
				out.append(k)
	return out
