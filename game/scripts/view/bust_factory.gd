class_name BustFactory
extends RefCounted
## Popiersia postaci do okienka „gadającej głowy”: brudne, zaokrąglone bryły (elipsoidy,
## stożki), mocne światło z boku. Każda postać ma inną sylwetkę i rekwizyty, żeby dało się
## ją poznać w małym okienku z 3 m: Baron – wielka tłusta głowa z cygarem i koroną z zębatek,
## Chudy – wąska ogolona czaszka i żelazna obroża z łańcuchem, Zębatka – czerwona chusta
## z węzłem i gogle spawalnicze na czole, Brat Obrót – szpiczasty kaptur i aureola z zębatki,
## Iskra – czerwony irokez, maska z filtrami i kolce na naramiennikach.
##
## Węzły do animacji (TalkingHead): "Head" (cała głowa – kiwa się przy mówieniu), w niej
## "Jaw" (żuchwa, otwiera się obrotem wokół osi X), "Blink" (powieki, skala Y; meta "open"
## to skala przy otwartych oczach) i opcjonalnie "Spin" (obracająca się aureola).
## Głowa ma ok. 1 m wysokości, środek w (0, 0, 0), twarz patrzy w +Z (do kamery).

const RUST_TEX := "res://assets/textures/rusty_metal_02_diff_1k.jpg"
## Kąt otwarcia szczęki przy pełnym „a” [rad].
const JAW_OPEN := 0.32

static var _rust_tex: Texture2D
static var _rust_checked := false
static var _grime_tex: NoiseTexture2D
static var _wrinkle_tex: NoiseTexture2D
static var _pore_tex: NoiseTexture2D


static func build(who: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Bust"
	var head := Node3D.new()
	head.name = "Head"
	root.add_child(head)
	match who:
		Chatter.BARON:
			_baron(root, head)
		Chatter.SLAVE:
			_slave(root, head)
		Chatter.PRIEST:
			_priest(root, head)
		Chatter.RAIDER:
			_raider(root, head)
		_:
			_mech(root, head)
	# Barki wyżej, żeby w kadrze było widać ramiona, a szyja nie była „żyrafia”.
	var torso := root.get_node_or_null("Torso") as Node3D
	if torso != null:
		torso.position.y = {Chatter.BARON: 0.05, Chatter.SLAVE: 0.12, Chatter.PRIEST: 0.08, Chatter.RAIDER: 0.24}.get(who, 0.24)
	return root


# --- Baron Smalec: wielka tłusta głowa, podgardle, cygaro, złote zęby, korona z zębatek ---

static func _baron(root: Node3D, head: Node3D) -> void:
	var skin := _skin(Color("d8977e"), 0.34)
	var flush := _skin(Color("c98872"), 0.4)
	var gold := _m(Color("e8b030"), 0.3, 0.95, Color("ffb020"), 0.25)
	var fur := _cloth(Color("2e2018"), 1.0)
	var fur2 := _cloth(Color("4a3426"), 1.0)
	var dark := _m(Color("140e0c"), 0.7)
	var white := _m(Color("e8dccb"), 0.3)
	var leather := _cloth(Color("3a1c16"), 0.7)
	# Tułów: futro, pod nim napięta skóra brzucha i złote łańcuchy.
	var torso := MeshKit.new()
	_e(torso, leather, Vector3(1.15, 0.6, 0.65), Vector3(0, -1.35, 0.0))
	for i in 9:
		var a := lerpf(-1.2, 1.2, i / 8.0)
		_e(torso, fur if i % 2 == 0 else fur2, Vector3(0.36, 0.3, 0.36), Vector3(sin(a) * 1.05, -0.92 - absf(a) * 0.12, cos(a) * 0.3 - 0.1), Vector3(0.3, a, 0.4))
	for k in 2:
		for i in 9:
			var a := lerpf(-0.9, 0.9, i / 8.0)
			_t(torso, gold, 0.045, 0.014, Vector3(sin(a) * (0.55 + k * 0.12), -1.1 - cos(a * 1.2) * 0.12 - k * 0.14, 0.52 + cos(a) * 0.05), Vector3(PI * 0.5, 0, a + (0.8 if i % 2 == 0 else -0.8)))
	_t(torso, gold, 0.12, 0.03, Vector3(0.0, -1.38, 0.6), Vector3(PI * 0.5, 0, 0))
	_mesh(root, torso, "Torso")
	# Głowa: szeroka, łysa i spocona; podgardle w kilku fałdach.
	var kit := MeshKit.new()
	_e(kit, skin, Vector3(0.6, 0.55, 0.54), Vector3(0, 0.04, 0))
	_e(kit, skin, Vector3(0.62, 0.3, 0.52), Vector3(0, -0.52, 0.02))
	_e(kit, _skin(Color("b87a66"), 0.45), Vector3(0.5, 0.025, 0.3), Vector3(0, -0.62, 0.3), Vector3(0.5, 0, 0))
	for s: float in [-1.0, 1.0]:
		_e(kit, skin, Vector3(0.34, 0.36, 0.32), Vector3(s * 0.3, -0.24, 0.16))   # policzki i podgardle
		_e(kit, flush, Vector3(0.15, 0.09, 0.05), Vector3(s * 0.33, -0.1, 0.43))   # rumieniec
		_e(kit, skin, Vector3(0.07, 0.14, 0.1), Vector3(s * 0.6, 0.02, 0.0))        # uszy
		# Małe świńskie oczy pod ciężkimi powiekami i krzaczaste brwi zmarszczone w złości.
		_e(kit, dark, Vector3(0.1, 0.06, 0.04), Vector3(s * 0.2, 0.14, 0.47))
		_e(kit, white, Vector3(0.06, 0.045, 0.04), Vector3(s * 0.2, 0.14, 0.49))
		_e(kit, dark, Vector3(0.026, 0.03, 0.02), Vector3(s * 0.2, 0.14, 0.525))
		_f(kit, _cloth(Color("3a2a22"), 1.0), Vector2(0.03, 0.04), Vector2(0.02, 0.03), 0.22, Vector3(s * 0.22, 0.24, 0.47), Vector3(0, 0, s * 1.2 + s * 0.25))
	# Nos: grzbiet od brwi, szerokie skrzydełka i mięsisty, ale nie kulisty czubek.
	_f(kit, skin, Vector2(0.045, 0.035), Vector2(0.03, 0.025), 0.17, Vector3(0, 0.05, 0.535), Vector3(-0.32, 0, 0))
	_e(kit, flush, Vector3(0.075, 0.06, 0.065), Vector3(0, -0.045, 0.565))
	for s: float in [-1.0, 1.0]:
		_e(kit, flush, Vector3(0.042, 0.038, 0.045), Vector3(s * 0.062, -0.065, 0.535), Vector3(0, 0, s * 0.4))
		_e(kit, dark, Vector3(0.022, 0.013, 0.02), Vector3(s * 0.04, -0.098, 0.575))
	# Zmarszczki: bruzdy na czole, worki pod oczami, fałdy od nosa do ust.
	var crease := _skin(Color("9a5e4c"), 0.7)
	for k in 3:
		_e(kit, crease, Vector3(0.2 - k * 0.03, 0.011, 0.03), Vector3(0, 0.29 + k * 0.055, 0.47 - k * 0.03), Vector3(-0.5, 0, 0.04 * (k - 1)))
	for s: float in [-1.0, 1.0]:
		_e(kit, crease, Vector3(0.08, 0.012, 0.03), Vector3(s * 0.2, 0.075, 0.5), Vector3(-0.2, 0, s * -0.15))
		_e(kit, crease, Vector3(0.012, 0.09, 0.03), Vector3(s * 0.15, -0.14, 0.5), Vector3(0, 0, s * 0.45))
	# Stara blizna przez lewy policzek i szczecina na podgardlu.
	var scar := _skin(Color("e0a894"), 0.4)
	_e(kit, scar, Vector3(0.012, 0.13, 0.03), Vector3(-0.36, -0.08, 0.42), Vector3(0.2, -0.5, 0.6))
	var stubble := _cloth(Color("5a3e32"), 1.0)
	for s: float in [-1.0, 1.0]:
		_e(kit, stubble, Vector3(0.22, 0.16, 0.08), Vector3(s * 0.33, -0.4, 0.35), Vector3(0.5, s * 0.6, 0))
	# Monokl na łańcuszku.
	_t(kit, gold, 0.1, 0.016, Vector3(0.2, 0.14, 0.53), Vector3(PI * 0.5, 0, 0))
	_tube(kit, gold, Vector3(0.29, 0.1, 0.52), Vector3(0.5, -0.45, 0.4), 0.008, 0.008)
	# Usta: ciemna jama i górne złote zęby.
	_e(kit, dark, Vector3(0.24, 0.06, 0.06), Vector3(0, -0.27, 0.45))
	_e(kit, flush, Vector3(0.25, 0.04, 0.06), Vector3(0, -0.22, 0.49))
	for i in 5:
		_b(kit, gold, Vector3(0.07, 0.06, 0.03), Vector3(-0.15 + i * 0.075, -0.255, 0.49))
	# Korona z zębatek – śmiesznie mała na wielkiej głowie.
	var crown := Transform3D(Basis.from_euler(Vector3(-0.15, 0, 0.12)), Vector3(0.05, 0.56, -0.02))
	kit.use(gold).torus(0.26, 0.05, crown, 16, 6)
	for i in 10:
		var a := TAU * i / 10.0
		kit.use(gold).box(Vector3(0.08, 0.16, 0.08), crown * MeshKit.xf(Vector3(cos(a) * 0.26, 0.08, sin(a) * 0.26), Vector3(0, -a, 0)))
	_mesh(head, kit, "Face")
	# Żuchwa z podbródkami, złote zęby i cygaro z żarzącym się końcem.
	var jaw := _jaw_node(head, Vector3(0, -0.2, 0.05))
	var jk := MeshKit.new()
	_e(jk, skin, Vector3(0.36, 0.17, 0.3), Vector3(0, -0.14, 0.22))
	_e(jk, flush, Vector3(0.24, 0.045, 0.06), Vector3(0, -0.1, 0.43))
	for i in 4:
		_b(jk, gold, Vector3(0.07, 0.05, 0.03), Vector3(-0.11 + i * 0.075, -0.06, 0.41))
	_tube(jk, _cloth(Color("4a2c18"), 0.8), Vector3(0.14, -0.08, 0.42), Vector3(0.5, -0.2, 0.68), 0.04, 0.035)
	_tube(jk, _m(Color("3a1a08"), 0.8, 0.0, Color("ff6a1a"), 4.0), Vector3(0.5, -0.2, 0.68), Vector3(0.53, -0.21, 0.7), 0.036, 0.034)
	_mesh(jaw, jk, "JawMesh")
	_lids(head, skin, [Vector3(-0.2, 0.14, 0.47), Vector3(0.2, 0.14, 0.47)], Vector3(0.08, 0.07, 0.06), 0.55)


# --- Chudy: wąska ogolona czaszka, zapadnięte oczy, blizny, żelazna obroża z łańcuchem ---

static func _slave(root: Node3D, head: Node3D) -> void:
	var skin := _skin(Color("b0835e"), 0.7)
	var shade := _skin(Color("6e4c36"), 0.85)
	var scar := _skin(Color("8a3a2a"), 0.6)
	var iron := _metal(Color("8a8078"))
	var dark := _m(Color("120c0a"), 0.8)
	var white := _m(Color("e2d8c4"), 0.35)
	var rag := _cloth(Color("5a4c3a"), 1.0)
	var torso := MeshKit.new()
	# Kościste barki i obojczyki, szmata przez jedno ramię.
	for s: float in [-1.0, 1.0]:
		_e(torso, skin, Vector3(0.36, 0.2, 0.3), Vector3(s * 0.48, -1.12, -0.05), Vector3(0, 0, s * -0.25))
		_tube(torso, skin, Vector3(s * 0.08, -0.98, 0.18), Vector3(s * 0.55, -1.02, 0.12), 0.04, 0.035)
	_e(torso, skin, Vector3(0.42, 0.4, 0.26), Vector3(0, -1.35, -0.04))
	_b(torso, rag, Vector3(0.3, 0.9, 0.62), Vector3(-0.35, -1.25, -0.03), Vector3(0, 0, -0.55))
	# Ciężka obroża z nitami i łańcuch.
	_t(torso, iron, 0.26, 0.07, Vector3(0, -0.78, -0.02), Vector3(0.12, 0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		_e(torso, iron, Vector3(0.03, 0.03, 0.03), Vector3(cos(a) * 0.26, -0.78 + sin(a) * 0.03 + 0.06, sin(a) * 0.26 - 0.02))
	_t(torso, iron, 0.06, 0.018, Vector3(0, -0.88, 0.3), Vector3(PI * 0.5, 0, 0))
	for i in 5:
		_t(torso, iron, 0.055, 0.016, Vector3(0.05 + i * 0.07, -0.96 - i * 0.085, 0.31), Vector3(PI * 0.5 if i % 2 == 0 else 0.0, 0, 0.6))
	_mesh(root, torso, "Torso")
	var kit := MeshKit.new()
	# Długa chuda szyja z grdyką.
	_f(kit, skin, Vector2(0.15, 0.14), Vector2(0.14, 0.13), 0.5, Vector3(0, -0.6, -0.03))
	_e(kit, skin, Vector3(0.05, 0.06, 0.05), Vector3(0, -0.62, 0.12))
	# Wąska czaszka, zarost na łysej głowie, odstające uszy.
	_e(kit, skin, Vector3(0.36, 0.52, 0.42), Vector3(0, 0.04, 0))
	kit.use(shade).ellipsoid(Vector3(0.38, 0.54, 0.44), MeshKit.xf(Vector3(0, 0.04, -0.012)), 16, 10, true)
	for s: float in [-1.0, 1.0]:
		_e(kit, skin, Vector3(0.07, 0.17, 0.11), Vector3(s * 0.38, 0.02, -0.02), Vector3(0, s * 0.3, 0))
		# Wystające kości policzkowe nad zapadniętymi policzkami.
		_e(kit, skin, Vector3(0.1, 0.06, 0.08), Vector3(s * 0.21, -0.03, 0.29))
		_e(kit, shade, Vector3(0.06, 0.1, 0.03), Vector3(s * 0.25, -0.18, 0.3))
		# Głębokie oczodoły i wielkie przerażone oczy.
		_e(kit, dark, Vector3(0.12, 0.09, 0.05), Vector3(s * 0.15, 0.08, 0.34))
		_e(kit, white, Vector3(0.075, 0.07, 0.05), Vector3(s * 0.15, 0.08, 0.36))
		_e(kit, dark, Vector3(0.024, 0.026, 0.02), Vector3(s * 0.15, 0.08, 0.405))
		_f(kit, shade, Vector2(0.03, 0.03), Vector2(0.02, 0.025), 0.2, Vector3(s * 0.15, 0.19, 0.36), Vector3(0, 0, s * (PI * 0.5 - 0.35)))
	_f(kit, skin, Vector2(0.05, 0.06), Vector2(0.03, 0.03), 0.22, Vector3(0, -0.02, 0.42), Vector3(-1.25, 0, 0))
	_e(kit, skin, Vector3(0.06, 0.04, 0.05), Vector3(0, -0.12, 0.47))
	# Blizny na czaszce i strużka krwi.
	_b(kit, scar, Vector3(0.035, 0.03, 0.42), Vector3(0.14, 0.48, 0.1), Vector3(0.6, 0.45, 0))
	_b(kit, scar, Vector3(0.3, 0.03, 0.03), Vector3(-0.12, 0.36, 0.33), Vector3(0, 0, 0.3))
	_b(kit, _skin(Color("6a1a12"), 0.4), Vector3(0.02, 0.24, 0.02), Vector3(-0.24, 0.22, 0.32), Vector3(0, 0, 0.1))
	_e(kit, dark, Vector3(0.14, 0.035, 0.04), Vector3(0, -0.25, 0.36))
	_mesh(head, kit, "Face")
	var jaw := _jaw_node(head, Vector3(0, -0.18, 0.02))
	var jk := MeshKit.new()
	_e(jk, skin, Vector3(0.24, 0.13, 0.27), Vector3(0, -0.12, 0.13))
	jk.use(shade).ellipsoid(Vector3(0.245, 0.12, 0.27), MeshKit.xf(Vector3(0, -0.14, 0.135)), 12, 6)
	_e(jk, _skin(Color("8a5a48"), 0.6), Vector3(0.12, 0.03, 0.04), Vector3(0, -0.075, 0.37))
	_mesh(jaw, jk, "JawMesh")
	_lids(head, skin, [Vector3(-0.15, 0.08, 0.36), Vector3(0.15, 0.08, 0.36)], Vector3(0.085, 0.08, 0.06), 0.15)


# --- Zębatka: czerwona chusta z węzłem, gogle spawalnicze na czole, słuchawka, smar ---

static func _mech(root: Node3D, head: Node3D) -> void:
	var skin := _skin(Color("c08a64"), 0.6)
	var lips := _skin(Color("9a5a48"), 0.55)
	var red := _cloth(Color("9a2e22"), 0.9)
	var hair := _cloth(Color("24160e"), 0.9)
	var dark := _m(Color("16120f"), 0.7)
	var white := _m(Color("e6dccb"), 0.35)
	var iris := _m(Color("3a6a50"), 0.3)
	var lens := _m(Color("0e4a44"), 0.15, 0.4, Color("38e0d0"), 2.2)
	var iron := _metal(Color("9a9088"))
	var overall := _cloth(Color("3c5450"), 0.95)
	var grease := _m(Color("17120e"), 0.35, 0.2)
	var torso := MeshKit.new()
	_e(torso, overall, Vector3(0.95, 0.45, 0.5), Vector3(0, -1.28, -0.05))
	_e(torso, _cloth(Color("6a5a48"), 1.0), Vector3(0.5, 0.3, 0.32), Vector3(0, -1.08, 0.02))
	for s: float in [-1.0, 1.0]:
		_b(torso, overall, Vector3(0.14, 0.55, 0.06), Vector3(s * 0.3, -1.15, 0.3), Vector3(0.2, 0, s * 0.15))
		_e(torso, iron, Vector3(0.035, 0.035, 0.02), Vector3(s * 0.3, -1.0, 0.34))
	# Klucz na ramieniu.
	_tube(torso, iron, Vector3(-0.95, -1.2, 0.25), Vector3(-0.3, -0.75, 0.1), 0.04, 0.04)
	_t(torso, iron, 0.1, 0.035, Vector3(-0.3, -0.72, 0.1), Vector3(0, 0, 0.9))
	_mesh(root, torso, "Torso")
	var kit := MeshKit.new()
	_f(kit, skin, Vector2(0.17, 0.16), Vector2(0.16, 0.15), 0.4, Vector3(0, -0.62, -0.04))
	_e(kit, skin, Vector3(0.4, 0.49, 0.44), Vector3(0, 0.02, 0))
	for s: float in [-1.0, 1.0]:
		_e(kit, skin, Vector3(0.11, 0.07, 0.07), Vector3(s * 0.22, -0.06, 0.3))
		_e(kit, dark, Vector3(0.1, 0.055, 0.04), Vector3(s * 0.155, 0.06, 0.375))
		_e(kit, white, Vector3(0.068, 0.05, 0.045), Vector3(s * 0.155, 0.06, 0.39))
		_e(kit, iris, Vector3(0.03, 0.032, 0.02), Vector3(s * 0.15, 0.06, 0.43))
		_e(kit, dark, Vector3(0.014, 0.016, 0.01), Vector3(s * 0.15, 0.06, 0.447))
		# Brwi: jedna uniesiona – „no i co teraz?”.
		_f(kit, hair, Vector2(0.025, 0.03), Vector2(0.018, 0.022), 0.18, Vector3(s * 0.16, 0.16 + (0.03 if s > 0.0 else 0.0), 0.39), Vector3(0, 0, s * (PI * 0.5 - 0.2)))
		# Kosmyki spod chusty.
		_b(kit, hair, Vector3(0.08, 0.28, 0.1), Vector3(s * 0.37, 0.0, 0.08), Vector3(0, 0, s * 0.15))
	_f(kit, skin, Vector2(0.045, 0.055), Vector2(0.025, 0.028), 0.18, Vector3(0, 0.0, 0.43), Vector3(-1.2, 0, 0))
	_e(kit, skin, Vector3(0.055, 0.04, 0.045), Vector3(0, -0.09, 0.465))
	# Smar na policzku i nosie.
	_e(kit, grease, Vector3(0.12, 0.04, 0.02), Vector3(-0.24, -0.1, 0.36), Vector3(0, -0.5, 0.4))
	_e(kit, grease, Vector3(0.04, 0.02, 0.02), Vector3(0.03, -0.03, 0.47))
	_e(kit, dark, Vector3(0.14, 0.03, 0.04), Vector3(0.0, -0.22, 0.38))
	_e(kit, lips, Vector3(0.13, 0.025, 0.04), Vector3(0.0, -0.195, 0.405))
	# Chusta: czepiec, opaska i węzeł z dwoma rozwianymi końcami (sylwetka z boku).
	kit.use(red).ellipsoid(Vector3(0.43, 0.42, 0.47), MeshKit.xf(Vector3(0, 0.1, -0.01)), 16, 10, true)
	_t(kit, red, 0.42, 0.06, Vector3(0, 0.14, 0.0), Vector3(0.15, 0, 0))
	_e(kit, red, Vector3(0.11, 0.09, 0.09), Vector3(0.3, 0.18, -0.36))
	_b(kit, red, Vector3(0.1, 0.35, 0.05), Vector3(0.52, 0.12, -0.42), Vector3(0.2, 0.3, -1.0))
	_b(kit, red, Vector3(0.09, 0.3, 0.05), Vector3(0.45, -0.05, -0.45), Vector3(-0.3, 0.2, -0.6))
	# Gogle spawalnicze podniesione na czoło: dwie tuleje ze świecącymi szkłami.
	_t(kit, dark, 0.44, 0.025, Vector3(0, 0.3, 0.0), Vector3(0.12, 0, 0))
	for s: float in [-1.0, 1.0]:
		_f(kit, iron, Vector2(0.13, 0.13), Vector2(0.115, 0.115), 0.14, Vector3(s * 0.16, 0.33, 0.4), Vector3(PI * 0.5 - 0.35, 0, 0), 12)
		_f(kit, lens, Vector2(0.095, 0.095), Vector2(0.095, 0.095), 0.03, Vector3(s * 0.16, 0.355, 0.468), Vector3(PI * 0.5 - 0.35, 0, 0), 12)
	_b(kit, iron, Vector3(0.1, 0.04, 0.05), Vector3(0, 0.33, 0.42))
	# Słuchawka z mikrofonem.
	_f(kit, dark, Vector2(0.13, 0.13), Vector2(0.11, 0.11), 0.09, Vector3(0.43, 0.0, 0.0), Vector3(0, 0, PI * 0.5), 10)
	_tube(kit, iron, Vector3(0.45, -0.06, 0.05), Vector3(0.22, -0.3, 0.44), 0.012, 0.012)
	_e(kit, _m(Color("1a3a38"), 0.3, 0.0, Color("38e0d0"), 1.4), Vector3(0.035, 0.035, 0.035), Vector3(0.2, -0.31, 0.45))
	_mesh(head, kit, "Face")
	var jaw := _jaw_node(head, Vector3(0, -0.16, 0.02))
	var jk := MeshKit.new()
	_e(jk, skin, Vector3(0.27, 0.15, 0.29), Vector3(0, -0.13, 0.14))
	_e(jk, lips, Vector3(0.12, 0.028, 0.04), Vector3(0, -0.07, 0.4))
	_b(jk, _skin(Color("d8b49a"), 0.5), Vector3(0.05, 0.012, 0.012), Vector3(0.1, -0.2, 0.42), Vector3(0, 0, 0.5))
	_mesh(jaw, jk, "JawMesh")
	_lids(head, skin, [Vector3(-0.155, 0.06, 0.375), Vector3(0.155, 0.06, 0.375)], Vector3(0.078, 0.06, 0.06), 0.06)


# --- Brat Obrót: szpiczasty kaptur, pobielona twarz z czarnymi oczodołami, licznik, aureola ---

static func _priest(root: Node3D, head: Node3D) -> void:
	var pale := _skin(Color("e2dccf"), 0.55)
	var paint := _m(Color("0e0b0d"), 0.6)
	var robe := _cloth(Color("2e2638"), 1.0)
	var robe_in := _cloth(Color("1a1520"), 1.0)
	var white := _m(Color("f0e8d8"), 0.3)
	var glow := _m(Color("3a2a10"), 0.4, 0.4, Color("ffb238"), 2.4)
	var iron := _metal(Color("a09888"))
	var torso := MeshKit.new()
	_e(torso, robe, Vector3(1.0, 0.55, 0.55), Vector3(0, -1.3, -0.1))
	_f(torso, robe, Vector2(0.7, 0.45), Vector2(0.42, 0.34), 0.5, Vector3(0, -0.88, -0.1))
	# Łańcuch rowerowy na szyi i zębatka-medalion.
	for i in 13:
		var a := lerpf(-1.1, 1.1, i / 12.0)
		_t(torso, iron, 0.04, 0.012, Vector3(sin(a) * 0.42, -0.82 - cos(a * 1.1) * -0.0 - (1.0 - cos(a)) * -0.12 - 0.12, 0.3 + cos(a) * 0.08), Vector3(PI * 0.5, 0, a + (0.0 if i % 2 == 0 else PI * 0.5)))
	_t(torso, iron, 0.1, 0.03, Vector3(0, -1.08, 0.42), Vector3(PI * 0.5, 0, 0))
	for i in 8:
		var a := TAU * i / 8.0
		_b(torso, iron, Vector3(0.04, 0.05, 0.03), Vector3(cos(a) * 0.13, -1.08 + sin(a) * 0.13, 0.42), Vector3(0, 0, a))
	_mesh(root, torso, "Torso")
	# Aureola: zębatka kręcąca się za głową (część głowy – kiwa się razem z nią).
	var spin := Node3D.new()
	spin.name = "Spin"
	spin.position = Vector3(0, 0.25, -0.55)
	var sk := MeshKit.new()
	sk.use(iron).torus(0.78, 0.07, MeshKit.xf(Vector3.ZERO, Vector3(PI * 0.5, 0, 0)), 28, 6)
	sk.use(iron).torus(0.42, 0.04, MeshKit.xf(Vector3.ZERO, Vector3(PI * 0.5, 0, 0)), 20, 5)
	for i in 14:
		var a := TAU * i / 14.0
		_b(sk, iron, Vector3(0.16, 0.2, 0.08), Vector3(cos(a) * 0.88, sin(a) * 0.88, 0), Vector3(0, 0, a - PI * 0.5))
	for i in 5:
		var a := TAU * i / 5.0
		_tube(sk, iron, Vector3(cos(a) * 0.42, sin(a) * 0.42, 0), Vector3(cos(a) * 0.76, sin(a) * 0.76, 0), 0.03, 0.03)
	_mesh(spin, sk, "Halo")
	head.add_child(spin)
	var kit := MeshKit.new()
	# Kaptur: skorupa za głową z czubkiem, wnętrze w cieniu, poły do ramion.
	_e(kit, robe, Vector3(0.58, 0.64, 0.52), Vector3(0, 0.1, -0.2))
	_e(kit, robe_in, Vector3(0.5, 0.56, 0.3), Vector3(0, 0.06, 0.08))
	_f(kit, robe, Vector2(0.24, 0.24), Vector2(0.0, 0.0), 0.5, Vector3(0, 0.82, -0.42), Vector3(-0.7, 0, 0), 10)
	for s: float in [-1.0, 1.0]:
		_f(kit, robe, Vector2(0.24, 0.32), Vector2(0.14, 0.28), 0.7, Vector3(s * 0.46, -0.45, -0.1), Vector3(0, 0, s * 0.12))
	# Twarz: biała farba, czarne oczodoły i smugi jak łzy – trupia czaszka.
	_e(kit, pale, Vector3(0.36, 0.48, 0.42), Vector3(0, 0.0, 0.06))
	for s: float in [-1.0, 1.0]:
		_e(kit, pale, Vector3(0.1, 0.07, 0.08), Vector3(s * 0.2, -0.08, 0.36))
		_e(kit, paint, Vector3(0.13, 0.1, 0.06), Vector3(s * 0.14, 0.06, 0.4))
		_e(kit, white, Vector3(0.06, 0.05, 0.04), Vector3(s * 0.14, 0.06, 0.43))
		_e(kit, paint, Vector3(0.024, 0.026, 0.02), Vector3(s * 0.14, 0.06, 0.465))
		_b(kit, paint, Vector3(0.022, 0.26, 0.02), Vector3(s * 0.15, -0.14, 0.41), Vector3(-0.15, 0, 0))
	_f(kit, pale, Vector2(0.04, 0.05), Vector2(0.022, 0.025), 0.18, Vector3(0, 0.0, 0.48), Vector3(-1.2, 0, 0))
	_e(kit, paint, Vector3(0.05, 0.03, 0.03), Vector3(0, -0.09, 0.5))
	_e(kit, paint, Vector3(0.14, 0.022, 0.04), Vector3(0, -0.21, 0.43))
	# Licznik kadencji na czole jak relikwia: świecące cyfry „90”.
	_b(kit, _metal(Color("5a5048")), Vector3(0.3, 0.13, 0.06), Vector3(0, 0.3, 0.42), Vector3(-0.25, 0, 0))
	_b(kit, glow, Vector3(0.24, 0.08, 0.02), Vector3(0, 0.3, 0.455), Vector3(-0.25, 0, 0))
	_mesh(head, kit, "Face")
	var jaw := _jaw_node(head, Vector3(0, -0.16, 0.08))
	var jk := MeshKit.new()
	_e(jk, pale, Vector3(0.22, 0.13, 0.25), Vector3(0, -0.13, 0.14))
	_b(jk, paint, Vector3(0.012, 0.08, 0.012), Vector3(-0.05, -0.1, 0.38))
	_b(jk, paint, Vector3(0.012, 0.08, 0.012), Vector3(0.05, -0.1, 0.38))
	_b(jk, paint, Vector3(0.012, 0.08, 0.012), Vector3(0.0, -0.1, 0.385))
	_mesh(jaw, jk, "JawMesh")
	_lids(head, paint, [Vector3(-0.14, 0.06, 0.41), Vector3(0.14, 0.06, 0.41)], Vector3(0.07, 0.06, 0.05), 0.15)


# --- Iskra: czerwony irokez, czerwone gogle, maska z filtrami, kolczaste naramienniki ---

static func _raider(root: Node3D, head: Node3D) -> void:
	var skin := _skin(Color("a2724e"), 0.65)
	var stubble := _skin(Color("4a3426"), 0.9)
	var crest := _m(Color("8a1a10"), 0.6, 0.0, Color("ff3a1a"), 0.7)
	var lens := _m(Color("3a0806"), 0.15, 0.3, Color("ff2a1a"), 2.6)
	var rubber := _m(Color("1c1816"), 0.75)
	var iron := _metal(Color("8a8078"))
	var rust := _metal(Color("8a4a2a"))
	var jacket := _cloth(Color("2a221e"), 0.75)
	var torso := MeshKit.new()
	_e(torso, jacket, Vector3(0.95, 0.5, 0.52), Vector3(0, -1.3, -0.05))
	for s: float in [-1.0, 1.0]:
		var pad := Transform3D(Basis.from_euler(Vector3(0, 0, s * -0.35)), Vector3(s * 0.72, -0.98, -0.02))
		torso.use(rust).tapered_box(Vector2(0.3, 0.32), Vector2(0.22, 0.26), 0.12, pad)
		for k in 3:
			torso.use(iron).frustum(Vector2(0.06, 0.06), Vector2(0.0, 0.0), 0.32, pad * MeshKit.xf(Vector3(-0.15 + k * 0.15, 0.2, -0.05 + 0.08 * (k % 2)), Vector3(0, 0, s * 0.3)), 6)
	_tube(torso, iron, Vector3(-0.5, -1.0, 0.3), Vector3(0.5, -1.5, 0.35), 0.04, 0.04)
	_mesh(root, torso, "Torso")
	var kit := MeshKit.new()
	_f(kit, skin, Vector2(0.18, 0.17), Vector2(0.17, 0.16), 0.4, Vector3(0, -0.62, -0.04))
	_e(kit, skin, Vector3(0.4, 0.5, 0.44), Vector3(0, 0.02, 0))
	# Ogolone boki i wysoki czerwony irokez z kolców.
	kit.use(stubble).ellipsoid(Vector3(0.418, 0.52, 0.458), MeshKit.xf(Vector3(0, 0.02, -0.01)), 16, 10, true)
	for i in 7:
		var u := float(i) / 6.0
		var h := 0.42 - absf(u - 0.35) * 0.3
		_f(kit, crest, Vector2(0.09, 0.1), Vector2(0.0, 0.0), h, Vector3(0, 0.5 + h * 0.4 - u * 0.12, 0.3 - u * 0.72), Vector3(-0.5 + u * 1.3, 0, 0.22 * (1.0 if i % 2 == 0 else -1.0)), 6)
	for s: float in [-1.0, 1.0]:
		_e(kit, skin, Vector3(0.07, 0.15, 0.1), Vector3(s * 0.41, 0.0, 0.0))
		_t(kit, iron, 0.035, 0.008, Vector3(s * 0.44, -0.12, 0.03), Vector3(0, 0, PI * 0.5))
		# Gogle z czerwonymi szkłami.
		_f(kit, iron, Vector2(0.11, 0.09), Vector2(0.1, 0.08), 0.1, Vector3(s * 0.16, 0.1, 0.4), Vector3(PI * 0.5, 0, 0), 10)
		_f(kit, lens, Vector2(0.085, 0.07), Vector2(0.085, 0.07), 0.02, Vector3(s * 0.16, 0.1, 0.45), Vector3(PI * 0.5, 0, 0), 10)
		# Barwy wojenne: czerwona pręga przez policzek.
		_b(kit, _skin(Color("7a1a10"), 0.6), Vector3(0.18, 0.035, 0.02), Vector3(s * 0.26, -0.02, 0.35), Vector3(0, s * 0.6, s * -0.3))
	_t(kit, rubber, 0.42, 0.03, Vector3(0, 0.1, 0.0), Vector3(0.05, 0, 0))
	_mesh(head, kit, "Face")
	# Maska z filtrami na żuchwie – rusza się, gdy Iskra mówi.
	var jaw := _jaw_node(head, Vector3(0, -0.08, 0.05))
	var jk := MeshKit.new()
	_e(jk, skin, Vector3(0.28, 0.15, 0.28), Vector3(0, -0.16, 0.1))
	_f(jk, rubber, Vector2(0.24, 0.2), Vector2(0.15, 0.12), 0.22, Vector3(0, -0.12, 0.38), Vector3(PI * 0.5, 0, 0), 10)
	_f(jk, iron, Vector2(0.09, 0.08), Vector2(0.09, 0.08), 0.06, Vector3(0, -0.13, 0.5), Vector3(PI * 0.5, 0, 0), 10)
	for k in 3:
		_b(jk, rubber, Vector3(0.12, 0.012, 0.02), Vector3(0, -0.105 - k * 0.025, 0.535))
	for s: float in [-1.0, 1.0]:
		_f(jk, rust, Vector2(0.1, 0.1), Vector2(0.1, 0.1), 0.18, Vector3(s * 0.25, -0.2, 0.36), Vector3(PI * 0.5, 0, s * 0.0) + Vector3(0, s * 0.7, 0), 10)
		_f(jk, rubber, Vector2(0.08, 0.08), Vector2(0.08, 0.08), 0.19, Vector3(s * 0.25, -0.2, 0.36), Vector3(PI * 0.5, 0, 0) + Vector3(0, s * 0.7, 0), 10)
	_mesh(jaw, jk, "JawMesh")
	_lids(head, skin, [Vector3(-0.16, 0.1, 0.39), Vector3(0.16, 0.1, 0.39)], Vector3(0.0, 0.0, 0.0), 0.0)


# --- Pomocnicze ------------------------------------------------------------------

## Żuchwa: węzeł "Jaw" w punkcie obrotu (za ustami); siatkę dokłada wywołujący.
static func _jaw_node(head: Node3D, pivot: Vector3) -> Node3D:
	var jaw := Node3D.new()
	jaw.name = "Jaw"
	jaw.position = pivot
	head.add_child(jaw)
	return jaw


## Powieki do mrugania: węzeł "Blink" nad oczami, powieki zwisają w dół (skala Y).
## size = 0 – postać ma oczy zakryte goglami i nie mruga (węzeł jest, ale pusty).
static func _lids(head: Node3D, mat: Material, eyes: Array, size: Vector3, open: float) -> void:
	var blink := Node3D.new()
	blink.name = "Blink"
	var top := 0.0
	for e: Vector3 in eyes:
		top = maxf(top, e.y + size.y * 0.9)
	var z := 0.0
	for e: Vector3 in eyes:
		z = maxf(z, e.z)
	blink.position = Vector3(0, top, z)
	blink.set_meta("open", open)
	if size.length() > 0.0:
		var kit := MeshKit.new()
		for e: Vector3 in eyes:
			_e(kit, mat, size, Vector3(e.x, e.y - top + size.y * 0.15, e.z - z + 0.012))
		_mesh(blink, kit, "Lids")
	blink.scale.y = maxf(open, 0.01)
	head.add_child(blink)


static func _mesh(parent: Node3D, kit: MeshKit, mesh_name: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	mi.mesh = kit.commit()
	parent.add_child(mi)
	return mi


static func _e(kit: MeshKit, mat: Material, radii: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var big := maxf(radii.x, maxf(radii.y, radii.z))
	var seg := 16 if big > 0.3 else (12 if big > 0.1 else 8)
	kit.use(mat).ellipsoid(radii, MeshKit.xf(pos, rot), seg, int(seg * 0.6))


static func _f(kit: MeshKit, mat: Material, rb: Vector2, rt: Vector2, h: float, pos: Vector3, rot: Vector3 = Vector3.ZERO, sides: int = 12) -> void:
	kit.use(mat).frustum(rb, rt, h, MeshKit.xf(pos, rot), sides)


static func _b(kit: MeshKit, mat: Material, size: Vector3, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	kit.use(mat).box(size, MeshKit.xf(pos, rot))


static func _t(kit: MeshKit, mat: Material, major: float, minor: float, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	kit.use(mat).torus(major, minor, MeshKit.xf(pos, rot), 14 if major > 0.1 else 8, 6)


static func _tube(kit: MeshKit, mat: Material, a: Vector3, b: Vector3, r0: float, r1: float) -> void:
	kit.use(mat).tube(a, b, r0, r1, 8)


## Skóra: kolor × plamy brudu (szum), lekko błyszcząca od potu.
static func _skin(color: Color, roughness: float = 0.6) -> StandardMaterial3D:
	var m := _m(color, roughness)
	m.albedo_texture = _grime()
	m.uv1_triplanar = true
	m.uv1_scale = Vector3(1.4, 1.4, 1.4)
	# Zmarszczki, pory i drobne blizny z mapy normalnych – skóra nie wygląda jak glina.
	m.normal_enabled = true
	m.normal_texture = _wrinkles()
	m.normal_scale = 0.7
	m.roughness_texture = _pores()
	return m


## Szmaty i skóra wyprawiona: mocniejszy brud.
static func _cloth(color: Color, roughness: float = 0.95) -> StandardMaterial3D:
	var m := _skin(color, roughness)
	m.uv1_scale = Vector3(2.2, 2.2, 2.2)
	m.normal_scale = 1.1
	return m


static func _m(color: Color, roughness: float = 0.8, metallic: float = 0.0, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = roughness
	m.metallic = metallic
	if emission_energy > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emission_energy
	return m


## Zardzewiały metal z teksturą (jeśli jest w projekcie).
static func _metal(color: Color) -> StandardMaterial3D:
	var m := _m(color, 0.55, 0.75)
	if not _rust_checked:
		_rust_checked = true
		if ResourceLoader.exists(RUST_TEX):
			_rust_tex = load(RUST_TEX)
	if _rust_tex != null:
		m.albedo_texture = _rust_tex
		m.uv1_triplanar = true
		m.uv1_scale = Vector3(0.8, 0.8, 0.8)
	return m


## Plamy brudu: szum o jasności 0,5–1 mnożony przez kolor (generowany raz, proceduralnie).
static func _grime() -> Texture2D:
	if _grime_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 0.03
		noise.fractal_octaves = 4
		noise.seed = 7
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.5, 0.42, 0.36))
		ramp.set_color(1, Color(1.0, 0.98, 0.95))
		_grime_tex = NoiseTexture2D.new()
		_grime_tex.width = 256
		_grime_tex.height = 256
		_grime_tex.seamless = true
		_grime_tex.noise = noise
		_grime_tex.color_ramp = ramp
	return _grime_tex


## Mapa normalnych skóry: komórkowy szum o ostrych grzbietach (zmarszczki, fałdy, stare
## blizny) z drobnym szumem porów. Generowana raz, proceduralnie, wspólna dla wszystkich.
static func _wrinkles() -> Texture2D:
	if _wrinkle_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_CELLULAR
		noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		noise.frequency = 0.022
		noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		noise.fractal_octaves = 3
		noise.fractal_gain = 0.45
		noise.seed = 11
		_wrinkle_tex = NoiseTexture2D.new()
		_wrinkle_tex.width = 256
		_wrinkle_tex.height = 256
		_wrinkle_tex.seamless = true
		_wrinkle_tex.as_normal_map = true
		_wrinkle_tex.bump_strength = 4.0
		_wrinkle_tex.noise = noise
	return _wrinkle_tex


## Szorstkość skóry: pory i plamy potu (błyszczące i matowe miejsca na zmianę).
static func _pores() -> Texture2D:
	if _pore_tex == null:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
		noise.frequency = 0.12
		noise.fractal_octaves = 2
		noise.seed = 23
		var ramp := Gradient.new()
		ramp.set_color(0, Color(0.55, 0.55, 0.55))
		ramp.set_color(1, Color(1.0, 1.0, 1.0))
		_pore_tex = NoiseTexture2D.new()
		_pore_tex.width = 128
		_pore_tex.height = 128
		_pore_tex.seamless = true
		_pore_tex.noise = noise
		_pore_tex.color_ramp = ramp
	return _pore_tex


## Wspólna tekstura normalnych skóry (do testów: wszystkie popiersia ją dzielą).
static func skin_normal_texture() -> Texture2D:
	return _wrinkles()
