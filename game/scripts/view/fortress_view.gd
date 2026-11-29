class_name FortressView
extends Node3D
## Twierdza Barona Smalca – scena finałowa ostatniego bossa kampanii. Stoi na horyzoncie
## w poprzek drogi (mury ze złomu, wieże z kołami galer pedałowych, kominy kuźni, czerwone
## flagi Tłustych) i przybliża się z postępem sesji. Każde natarcie to szturm: obrażenia
## bossa (BossFight.hp) widać jako kolejne pożary i walące się wieże i kominy. Rozbity
## boss = brama pada na drogę jak zwodzony most, galery stają, a uwolnieni pedalarze
## wiwatują na placu i murach; wjazd do osady prowadzi przez zdobytą twierdzę. Niedobity
## boss = twierdza stoi nadpalona i zostaje za osadą.
## Tylko widok: plan, ERG i metryki nie zależą od niego. Proste bryły, materiały z palety
## (wspólne), bez świateł – ogień to materiał świecący.

## Połowa twierdzy w ogniu (do komentarza postaci).
signal burning_started

enum Stage { INTACT, DAMAGED, BURNING, FALLEN }

## Tyle ognisk pożaru; zapalają się po kolei z obrażeniami bossa.
const FIRE_SLOTS := 10
## Tyle elementów może runąć (szczyty wież, kominy); walą się od COLLAPSE_FROM obrażeń.
const COLLAPSE_SLOTS := 6
const COLLAPSE_FROM := 0.15
## Odległość twierdzy przed pojazdem: na początku sesji i pod koniec (zanim widać osadę).
## Na horyzoncie jest powiększona, żeby było ją widać zza mgły.
const HORIZON_START_M := 280.0
const HORIZON_END_M := 215.0
const HORIZON_SCALE := 1.4
## Tyle sekund przed końcem zdobyta twierdza zaczyna się zbliżać naprawdę (wjazd przez nią).
const FINAL_S := 240.0
const MIN_SPEED := 3.0
## Zdobyta: brama twierdzy stoi tyle metrów przed bramą osady (wjazd prowadzi przez nią).
const BEFORE_GATE_M := 90.0
## Niezdobyta: stoi co najmniej tyle metrów za bramą osady.
const BEHIND_GATE_M := 230.0
const GATE_HALF := 7.6
const COLLAPSE_TIME_S := 1.8
const GATE_FALL_S := 1.4

const RED := Color("b8322a")
const FREED := Color("1f8a82")

var _rel := HORIZON_START_M
var _offset := 0.0
var _placed := false
var _time := 0.0
var _fires: Array[Node3D] = []
var _fire_age: Array[float] = []
var _lit := 0
## Elementy do zawalenia: [węzeł, kierunek przechyłu, wysokość]; postęp 0..1.
var _collapsibles: Array[Array] = []
var _collapse_t: Array[float] = []
var _down := 0
var _wheels: Array[Node3D] = []
var _flags: Array[MeshInstance3D] = []
var _flag_pivots: Array[Node3D] = []
var _smoke: Array[Node3D] = []
var _gate: Node3D
var _gate_t := 0.0
var _freed: Array[Node3D] = []
var _defeated := false
var _burning_told := false
var _box: BoxMesh


# --- Czysta logika (testowana) -------------------------------------------------------

## Ile ognisk płonie przy danej wytrzymałości bossa (1..0). Rozbity = wszystkie.
static func fires_lit(hp: float, defeated: bool) -> int:
	if defeated:
		return FIRE_SLOTS
	return clampi(floori((1.0 - clampf(hp, 0.0, 1.0)) * FIRE_SLOTS + 0.001), 0, FIRE_SLOTS)


## Ile elementów runęło: pierwsze dopiero po COLLAPSE_FROM obrażeń. Rozbity = wszystkie.
static func collapsed(hp: float, defeated: bool) -> int:
	if defeated:
		return COLLAPSE_SLOTS
	var damage := 1.0 - clampf(hp, 0.0, 1.0)
	var k := clampf((damage - COLLAPSE_FROM) / (1.0 - COLLAPSE_FROM), 0.0, 1.0)
	return clampi(floori(k * COLLAPSE_SLOTS + 0.001), 0, COLLAPSE_SLOTS)


static func stage(hp: float, defeated: bool) -> Stage:
	if defeated:
		return Stage.FALLEN
	var damage := 1.0 - clampf(hp, 0.0, 1.0)
	if damage >= 0.5:
		return Stage.BURNING
	if damage >= 1.0 / FIRE_SLOTS:
		return Stage.DAMAGED
	return Stage.INTACT


## Odległość twierdzy na horyzoncie: przybliża się z postępem sesji (0..1).
static func horizon_m(progress: float) -> float:
	return lerpf(HORIZON_START_M, HORIZON_END_M, clampf(progress, 0.0, 1.0))


## Docelowa odległość przed pojazdem. gate_rel: odległość bramy osady (ujemna = nie widać);
## est_gate_rel: przewidywana odległość osady z prędkości i pozostałego czasu (ujemna = brak).
## Zdobyta twierdza staje przed osadą (wjazd przez nią) i zbliża się z prędkością pojazdu,
## gdy przewidywana osada podejdzie bliżej niż horyzont; niezdobyta zostaje za osadą.
static func target_rel_m(progress: float, gate_rel: float, defeated: bool, est_gate_rel: float = -1.0) -> float:
	var r := horizon_m(progress)
	if defeated:
		if gate_rel >= 0.0:
			return gate_rel - BEFORE_GATE_M
		if est_gate_rel >= 0.0:
			return minf(r, est_gate_rel - BEFORE_GATE_M)
		return r
	if gate_rel < 0.0:
		return r
	return maxf(r, gate_rel + BEHIND_GATE_M)


## Powiększenie na horyzoncie, zanikające przy podjeździe (z bliska skala 1).
static func scale_for(rel: float) -> float:
	return lerpf(1.0, HORIZON_SCALE, clampf((rel - 120.0) / (HORIZON_END_M - 120.0), 0.0, 1.0))


# --- Widok -------------------------------------------------------------------------

func _ready() -> void:
	_box = BoxMesh.new()
	_build()


func sync(sim: RunSimulation, boss: BossFight, delta: float) -> void:
	_time += delta
	var e := sim.expedition
	var progress := e.elapsed_s / maxf(e.duration_s, 1.0)
	var gate_rel := sim.arrival.gate_d - sim.vehicle.distance_m if sim.arrival.is_visible() else -1.0
	var est := -1.0
	if e.time_left_s() < FINAL_S:
		est = maxf(sim.vehicle.speed_mps, MIN_SPEED) * e.time_left_s()
	var target := target_rel_m(progress, gate_rel, boss.defeated, est)
	# Zmiana celu (pojawia się osada) przechodzi płynnie: różnica wygasa, ruch świata zostaje.
	if not _placed:
		_placed = true
		_offset = 0.0
	else:
		_offset = (_rel - target) if absf(_rel - target) > 0.01 else 0.0
		_offset *= exp(-delta / 3.0)
	_rel = target + _offset
	position.z = -_rel
	scale = Vector3.ONE * scale_for(_rel)
	visible = _rel > -80.0
	apply_damage(boss.hp, boss.defeated)
	_animate(delta)


## Ustawia stan zniszczeń (pożary, zawalenia, brama) na podstawie wytrzymałości bossa.
func apply_damage(hp: float, defeated: bool) -> void:
	var want_fires := fires_lit(hp, defeated)
	while _lit < want_fires and _lit < _fires.size():
		_fires[_lit].visible = true
		_fire_age[_lit] = 0.0
		_lit += 1
	_down = maxi(_down, collapsed(hp, defeated))
	if not _burning_told and stage(hp, defeated) == Stage.BURNING:
		_burning_told = true
		burning_started.emit()
	if defeated and not _defeated:
		_defeated = true
		for p in _freed:
			p.visible = true
		var flag_mat := Palette.mat(FREED, 0.9)
		for f in _flags:
			f.material_override = flag_mat


func lit_fires() -> int:
	return _lit


func fallen_parts() -> int:
	return _down


func gate_down() -> bool:
	return _defeated


func cheering_count() -> int:
	return _freed.filter(func(p: Node3D) -> bool: return p.visible).size()


func distance_ahead_m() -> float:
	return _rel


func _animate(delta: float) -> void:
	for i in _lit:
		_fire_age[i] += delta
		# Trafienie: ogień wybucha i opada do zwykłego migotania.
		var burst := 1.0 + 1.6 * exp(-_fire_age[i] * 3.0)
		var k := 1.0 + 0.22 * sin(_time * 15.0 + i * 2.1)
		_fires[i].scale = Vector3(k, 1.0 + 0.35 * sin(_time * 11.0 + i), k) * burst
	for i in _collapsibles.size():
		var due := i < _down
		_collapse_t[i] = move_toward(_collapse_t[i], 1.0 if due else 0.0, delta / COLLAPSE_TIME_S)
		var c: Array = _collapsibles[i]
		var node: Node3D = c[0]
		var t := ease(_collapse_t[i], 2.2)
		node.rotation.z = float(c[1]) * 1.05 * t
		node.position.y = float(c[3]) - float(c[2]) * 0.45 * t
	if _gate != null:
		_gate_t = move_toward(_gate_t, 1.0 if _defeated else 0.0, delta / GATE_FALL_S)
		# Brama pada na drogę w stronę gracza i robi za most (z odbiciem na końcu).
		var g := ease(_gate_t, 2.6)
		_gate.rotation.x = PI * 0.5 * g - (0.06 * sin(_gate_t * PI) if _gate_t > 0.8 else 0.0)
	if not _defeated:
		for i in _wheels.size():
			_wheels[i].rotation.x -= delta * (1.6 + 0.2 * i)
	for i in _flag_pivots.size():
		_flag_pivots[i].rotation.y = sin(_time * 2.4 + i * 1.3) * 0.35
	for i in _smoke.size():
		var s := _smoke[i]
		var ph := fposmod(_time * 0.22 + i * 0.37, 1.0)
		s.position.y = float(s.get_meta("y0")) + ph * 9.0
		s.scale = Vector3.ONE * (1.0 + ph * 2.4) * float(s.get_meta("size"))
	for i in _freed.size():
		if _freed[i].visible:
			var p := _freed[i]
			p.position.y = float(p.get_meta("y0")) + absf(sin(_time * 5.5 + i * 1.9)) * 0.22
			HumanFactory.wave_person(p, _time + i * 0.6, 1.0, i % 3 != 0)


func _unit(material: Material, pos: Vector3, size: Vector3, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	return LowPoly.mesh_instance(_box, material, pos, size, rot)


## Brama w z = 0, gracz nadjeżdża od +Z, plac twierdzy za bramą (-Z).
func _build() -> void:
	var wall := Palette.mat(Color("4e4038"), 0.9, 0.2)
	var rust := Palette.mat(Palette.RUST, 0.9, 0.3)
	var rust_l := Palette.mat(Palette.RUST_LIGHT, 0.9, 0.3)
	var dark := Palette.mat(Color("221d1b"), 0.8, 0.3)
	var steel := Palette.mat(Color("8a8278"), 0.5, 0.7)
	var red := Palette.mat(RED, 0.9)
	var soot := Palette.mat(Color("181412"), 0.95)
	var smoke := Palette.mat(Color("3a3430"), 0.95)
	var forge := Palette.glow(Color("ff7a2a"), 2.6)
	var fire_a := Palette.glow(Color("ff6a1a"), 4.2)
	var fire_b := Palette.glow(Color("ffd060"), 5.0)

	# Mury ze złomu: nieregularne płyty, blanki i kolce, od bramy w głąb pustyni.
	for s: float in [-1.0, 1.0]:
		for k in 9:
			var x := s * (GATE_HALF + 4.6 + k * 4.4)
			var h := 9.0 + (k % 3) * 1.3
			add_child(LowPoly.box(Vector3(4.6, h, 3.2), wall if k % 2 == 0 else rust, Vector3(x, h * 0.5, -0.2 * (k % 2)), Vector3(0, 0, 0.03 * (k % 3 - 1))))
			add_child(LowPoly.box(Vector3(4.9, 0.5, 0.4), rust_l, Vector3(x, h * 0.62, 1.7)))
			for b in 2:
				add_child(LowPoly.box(Vector3(1.1, 1.2, 1.0), rust, Vector3(x - 1.2 + b * 2.4, h + 0.6, 1.0)))
			add_child(LowPoly.box(Vector3(0.18, 2.2, 0.18), steel, Vector3(x + 0.4, h * 0.35, 2.0), Vector3(0.9, 0, 0)))
	# Wieże: dwie przy bramie i dwie skrajne. Szczyt (z kołem galery i flagą) może runąć.
	var towers := [[-GATE_HALF - 2.6, 17.0, 5.2], [GATE_HALF + 2.6, 17.0, 5.2], [-30.0, 14.0, 4.4], [30.0, 14.0, 4.4]]
	var tops: Array[Node3D] = []
	for i in towers.size():
		var x: float = towers[i][0]
		var h: float = towers[i][1]
		var w: float = towers[i][2]
		var s := signf(x)
		add_child(LowPoly.box(Vector3(w, h, w), wall if i % 2 == 0 else rust, Vector3(x, h * 0.5, 0.4)))
		add_child(LowPoly.box(Vector3(w + 0.3, 0.6, w + 0.3), dark, Vector3(x, h * 0.55, 0.4)))
		var top := Node3D.new()
		top.position = Vector3(x, h, 0.4)
		add_child(top)
		top.add_child(LowPoly.box(Vector3(w + 1.4, 0.5, w + 1.4), rust, Vector3(0, 0.25, 0)))
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			top.add_child(LowPoly.box(Vector3(0.7, 1.4, 0.7), rust_l, Vector3(c.x * (w * 0.5 + 0.3), 1.2, c.y * (w * 0.5 + 0.3))))
		# Koło galery pedałowej na froncie wieży: kręci się, dopóki Baron trzyma ludzi.
		var wheel := Node3D.new()
		wheel.position = Vector3(0, -2.6, w * 0.5 + 0.7)
		top.add_child(wheel)
		wheel.add_child(LowPoly.cylinder(2.1, 0.5, dark, Vector3.ZERO, Vector3(0, 0, PI * 0.5), 12))
		wheel.add_child(LowPoly.cylinder(1.6, 0.56, rust_l, Vector3.ZERO, Vector3(0, 0, PI * 0.5), 12))
		for sp in 3:
			wheel.add_child(LowPoly.box(Vector3(0.62, 4.0, 0.3), steel, Vector3.ZERO, Vector3(sp * PI / 3.0, 0, 0)))
		_wheels.append(wheel)
		# Flaga Tłustych na maszcie.
		top.add_child(LowPoly.tube(Vector3(0, 0.5, 0), Vector3(0, 6.5, 0), 0.09, dark))
		var pivot := Node3D.new()
		top.add_child(pivot)
		var cloth := _unit(red, Vector3(0, 5.6, -s * 1.5), Vector3(0.08, 1.7, 3.0))
		pivot.add_child(cloth)
		_flag_pivots.append(pivot)
		_flags.append(cloth)
		tops.append(top)
	# Kominy kuźni za murem: dym leci zawsze, żar u wylotu.
	var chimneys: Array[Node3D] = []
	for cx: float in [-19.0, 17.0]:
		var base := Node3D.new()
		base.position = Vector3(cx, 0, -12.0)
		add_child(base)
		base.add_child(LowPoly.cylinder(1.5, 24.0, soot, Vector3(0, 12.0, 0), Vector3.ZERO, 8))
		base.add_child(LowPoly.cylinder(1.8, 0.8, rust, Vector3(0, 23.6, 0), Vector3.ZERO, 8))
		base.add_child(LowPoly.cylinder(1.2, 0.3, forge, Vector3(0, 24.1, 0), Vector3.ZERO, 8))
		for p in 4:
			var puff := _unit(smoke, Vector3(0, 25.0, 0), Vector3.ONE * 2.2, Vector3(0.3 * p, 0.7 * p, 0))
			puff.set_meta("y0", 25.0)
			puff.set_meta("size", 1.0)
			base.add_child(puff)
			_smoke.append(puff)
		chimneys.append(base)
	# Kolejność walenia się: skrajne wieże, kominy, wieże przy bramie.
	var order: Array[Node3D] = [tops[2], chimneys[0], tops[3], chimneys[1], tops[0], tops[1]]
	for i in order.size():
		var n := order[i]
		var lean := -1.0 if n.position.x < 0.0 else 1.0
		var height := 24.0 if n in chimneys else 3.0
		_collapsibles.append([n, lean, height, n.position.y])
		_collapse_t.append(0.0)
	# Brama: płyty ze złomu na zawiasach u dołu. Padnie w stronę gracza jak most.
	_gate = Node3D.new()
	_gate.position = Vector3(0, 0, 1.6)
	add_child(_gate)
	_gate.add_child(LowPoly.box(Vector3(GATE_HALF * 2.0, 10.0, 0.8), rust, Vector3(0, 5.0, 0)))
	for k in 3:
		_gate.add_child(LowPoly.box(Vector3(GATE_HALF * 2.0 + 0.2, 0.5, 0.95), dark, Vector3(0, 1.6 + k * 3.2, 0)))
	for k in 6:
		_gate.add_child(LowPoly.box(Vector3(0.25, 1.6, 0.25), steel, Vector3(-GATE_HALF + 1.2 + k * 2.6, 10.6, 0)))
	# Godło Barona nad bramą: czerwona tablica z napisem (stoi na wieżach, nie nad drogą).
	var sign_board := Label3D.new()
	sign_board.text = "SMALEC"
	sign_board.font_size = 320
	sign_board.outline_size = 48
	sign_board.modulate = Color("ff6a55")
	sign_board.pixel_size = 0.012
	sign_board.position = Vector3(0, 13.4, 2.4)
	add_child(sign_board)
	# Ogniska pożaru: kolejność od dołu murów ku wieżom (widać je z daleka).
	var spots: Array[Vector3] = [
		Vector3(-13.0, 9.6, 1.6), Vector3(14.5, 10.4, 1.6), Vector3(-30.0, 14.6, 2.6), Vector3(24.0, 9.8, 1.6),
		Vector3(-21.5, 11.0, 1.6), Vector3(30.0, 14.6, 2.6), Vector3(-10.2, 17.6, 3.0), Vector3(10.2, 17.6, 3.0),
		Vector3(-36.0, 10.0, 1.6), Vector3(36.0, 10.0, 1.6),
	]
	for i in FIRE_SLOTS:
		var f := Node3D.new()
		f.position = spots[i]
		f.add_child(_unit(fire_a, Vector3(0, 1.4, 0), Vector3(2.6, 3.4, 2.6), Vector3(0, 0.6, 0)))
		f.add_child(_unit(fire_b, Vector3(0.3, 1.0, 0.5), Vector3(1.5, 2.2, 1.5), Vector3(0, 1.1, 0)))
		f.add_child(_unit(soot, Vector3(0, -0.3, 0.1), Vector3(3.4, 0.6, 2.6)))
		for p in 2:
			var puff := _unit(smoke, Vector3(0.4 * p, 3.8, 0), Vector3.ONE * 1.4, Vector3(0.5 * p, 0.9, 0))
			puff.set_meta("y0", 3.4)
			puff.set_meta("size", 1.0)
			f.add_child(puff)
			_smoke.append(puff)
		f.visible = false
		add_child(f)
		_fires.append(f)
		_fire_age.append(0.0)
	# Uwolnieni pedalarze: szpaler przy drodze przed bramą i na placu oraz na murach.
	# Pokazują się, gdy brama padnie.
	for i in 18:
		var s := -1.0 if i % 2 == 0 else 1.0
		var person := HumanFactory.standing(HumanFactory.slave_look(i))
		var on_wall := i >= 12
		var pos := Vector3(s * (6.4 + (i % 3) * 0.4), 0.0, 34.0 - (i / 2) * 7.0)
		if on_wall:
			pos = Vector3(s * (GATE_HALF + 5.0 + (i - 12) * 2.4), 10.4, 1.2)
		person.position = pos
		person.set_meta("y0", pos.y)
		# Twarzą do drogi i do nadjeżdżającego.
		person.rotation.y = PI if on_wall else s * (PI * 0.5 + 0.4)
		person.visible = false
		add_child(person)
		_freed.append(person)
