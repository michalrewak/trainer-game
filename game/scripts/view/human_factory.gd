class_name HumanFactory
extends RefCounted
## Ludzie w świecie gry: załoga i kierowca na pojeździe, pedalarze w klatce galery,
## mieszkańcy osady. Proporcje człowieka, łachmany, gogle, chusty, kaptury.
## Wydajność: wszystkie postacie mają JEDEN materiał (kolor z atlasu palety przez UV,
## brud z tekstury rdzy), a sztywne części (tułów z głową, ręka, udo, łydka) to pojedyncze
## siatki współdzielone przez postacie o tym samym wyglądzie.

## Kolory atlasu (indeksy komórek). Kolejność = kolejność w ATLAS.
enum C {
	SKIN_PALE, SKIN_MID, SKIN_TAN, SKIN_DARK, STUBBLE,
	RAG_BROWN, RAG_GREY, RAG_KHAKI, RAG_DARK, RAG_SAND,
	LEATHER, LEATHER_DARK, IRON, RUST, TEAL, TEAL_LIGHT,
	RED, ORANGE, BONE, LENS, LENS_AMBER, HAIR, HAIR_GREY, BLACK,
	PAINT_WHITE, BANDAGE, WOOD, MUSTARD, RUBBER, BLOOD, DENIM, OLIVE,
}
const ATLAS: Array[Color] = [
	Color("b48462"), Color("966646"), Color("764a32"), Color("4e3222"), Color("3e2c22"),
	Color("6e5a44"), Color("5c5650"), Color("8a7656"), Color("3a332c"), Color("b49a72"),
	Color("4a3628"), Color("2a201a"), Color("6a645e"), Color("8a4a2a"), Color("1f8a82"), Color("40d0c0"),
	Color("8e3b30"), Color("e8962e"), Color("d8ccb0"), Color("1a2426"), Color("e09a30"), Color("1e1612"), Color("7a7268"), Color("141110"),
	Color("d8d0c0"), Color("c8bca0"), Color("6a4a2e"), Color("b8913a"), Color("1d1b1a"), Color("6a1a14"), Color("4a5e68"), Color("5a5a3a"),
]
const ATLAS_COLS := 8
const ATLAS_ROWS := 4
const CELL_PX := 4

## Wymiary ciała [m].
const THIGH := 0.44
const SHIN := 0.45
const UPPER_ARM := 0.29
const FOREARM := 0.27
const SHOULDER_Y := 0.5
const SHOULDER_X := 0.19
const HIP_HALF := 0.095
## Kostka jest nad pedałem i odrobinę za nim (stopa leży na pedale śródstopiem).
const ANKLE_ABOVE_PEDAL := Vector3(0, 0.06, 0.04)

## Wolni pedalarze z twojej załogi: turkusowa szarfa „swoich” widoczna od tyłu.
const CREW_LOOKS: Array[Dictionary] = [
	{"skin": C.SKIN_MID, "top": C.RAG_KHAKI, "pants": C.RAG_DARK, "boots": C.LEATHER_DARK, "head": "wrap", "wrap": C.RAG_SAND, "scarf": C.TEAL, "goggles": C.LENS, "sash": C.TEAL},
	{"skin": C.SKIN_TAN, "top": C.RAG_GREY, "pants": C.DENIM, "boots": C.RUBBER, "head": "helmet", "hat": C.RUST, "goggles": C.LENS_AMBER, "sash": C.TEAL, "pack": C.RAG_SAND},
	{"skin": C.SKIN_PALE, "top": C.RAG_BROWN, "pants": C.RAG_GREY, "boots": C.LEATHER, "head": "bald", "beard": C.STUBBLE, "bandage": C.BANDAGE, "cloak": C.TEAL, "shoulder": C.RUST},
	{"skin": C.SKIN_DARK, "top": C.OLIVE, "pants": C.RAG_BROWN, "boots": C.LEATHER_DARK, "head": "hood", "hood": C.RAG_DARK, "scarf": C.TEAL_LIGHT, "sash": C.TEAL},
	{"skin": C.SKIN_MID, "top": C.RAG_DARK, "pants": C.RAG_KHAKI, "boots": C.RUBBER, "head": "crest", "hair": C.HAIR, "goggles": C.LENS, "sash": C.TEAL, "shoulder": C.IRON},
	{"skin": C.SKIN_TAN, "top": C.RAG_SAND, "pants": C.OLIVE, "boots": C.LEATHER, "head": "hat", "hat": C.LEATHER, "scarf": C.TEAL, "mask": C.TEAL, "pack": C.RAG_DARK},
]
## Kierowca (gracz): rdzawy kask z pomarańczowym grzebieniem, bursztynowe gogle, pomarańczowa
## chusta i naramienniki, czerwony tobołek na plecach – wyróżnia się na tle załogi.
const DRIVER_LOOK := {"skin": C.SKIN_MID, "top": C.RAG_BROWN, "pants": C.RAG_DARK, "boots": C.LEATHER_DARK, "head": "helmet", "hat": C.RUST, "crest_color": C.ORANGE, "goggles": C.LENS_AMBER, "scarf": C.ORANGE, "mask": C.RED, "shoulder": C.ORANGE, "gloves": C.LEATHER_DARK, "pack": C.RED}
## Skuci pedalarze Tłustych: nagie, wychudłe tułowie, obroże, ogolone głowy.
const SLAVE_LOOKS: Array[Dictionary] = [
	{"skin": C.SKIN_MID, "top": -1, "pants": C.RAG_BROWN, "boots": C.SKIN_MID, "head": "bald", "beard": C.STUBBLE, "collar": C.IRON, "thin": 0.82, "rag": C.RAG_GREY},
	{"skin": C.SKIN_TAN, "top": -1, "pants": C.RAG_GREY, "boots": C.SKIN_TAN, "head": "hair", "hair": C.HAIR, "collar": C.IRON, "thin": 0.8},
	{"skin": C.SKIN_PALE, "top": -1, "pants": C.RAG_KHAKI, "boots": C.SKIN_PALE, "head": "bald", "bandage": C.BLOOD, "collar": C.RUST, "thin": 0.84, "rag": C.RAG_BROWN},
	{"skin": C.SKIN_DARK, "top": -1, "pants": C.RAG_DARK, "boots": C.SKIN_DARK, "head": "hair", "hair": C.HAIR_GREY, "beard": C.HAIR_GREY, "collar": C.IRON, "thin": 0.8},
]
## Mieszkańcy osady: łachmany w kolorach piasku, turkus osady, kaptury, kapelusze.
const VILLAGER_LOOKS: Array[Dictionary] = [
	{"skin": C.SKIN_MID, "top": C.RAG_KHAKI, "pants": C.RAG_DARK, "boots": C.LEATHER_DARK, "head": "wrap", "wrap": C.TEAL, "robe": C.RAG_BROWN},
	{"skin": C.SKIN_TAN, "top": C.TEAL, "pants": C.RAG_GREY, "boots": C.RUBBER, "head": "hair", "hair": C.HAIR, "beard": C.STUBBLE},
	{"skin": C.SKIN_PALE, "top": C.RAG_SAND, "pants": C.RAG_BROWN, "boots": C.LEATHER, "head": "hat", "hat": C.LEATHER_DARK, "cloak": C.RAG_DARK},
	{"skin": C.SKIN_DARK, "top": C.RAG_GREY, "pants": C.OLIVE, "boots": C.LEATHER_DARK, "head": "hood", "hood": C.RAG_SAND, "robe": C.RAG_SAND},
	{"skin": C.SKIN_MID, "top": C.RUST, "pants": C.RAG_DARK, "boots": C.RUBBER, "head": "helmet", "hat": C.IRON, "goggles": C.LENS, "shoulder": C.IRON, "scarf": C.TEAL},
	{"skin": C.SKIN_TAN, "top": C.MUSTARD, "pants": C.DENIM, "boots": C.LEATHER, "head": "bald", "bandage": C.BANDAGE, "scarf": C.RED},
	{"skin": C.SKIN_PALE, "top": C.DENIM, "pants": C.RAG_KHAKI, "boots": C.LEATHER_DARK, "head": "crest", "hair": C.TEAL, "cloak": C.TEAL},
	{"skin": C.SKIN_DARK, "top": C.RAG_BROWN, "pants": C.RAG_GREY, "boots": C.RUBBER, "head": "wrap", "wrap": C.RAG_SAND, "mask": C.RAG_SAND, "goggles": C.LENS_AMBER},
]

static var _material: ShaderMaterial
static var _meshes: Dictionary = {}


## Wspólny materiał wszystkich postaci (atlas kolorów × brud).
static func material() -> ShaderMaterial:
	if _material == null:
		var img := Image.create(ATLAS_COLS * CELL_PX, ATLAS_ROWS * CELL_PX, false, Image.FORMAT_RGB8)
		for i in ATLAS.size():
			img.fill_rect(Rect2i((i % ATLAS_COLS) * CELL_PX, floori(i / float(ATLAS_COLS)) * CELL_PX, CELL_PX, CELL_PX), ATLAS[i])
		_material = Palette.textured(ImageTexture.create_from_image(img), Color.WHITE, 0.9, false, 0.62)
	return _material


static func uv(c: int) -> Vector2:
	return Vector2((float(c % ATLAS_COLS) + 0.5) / ATLAS_COLS, (float(floori(c / float(ATLAS_COLS))) + 0.5) / ATLAS_ROWS)


static func crew_look(i: int) -> Dictionary:
	return CREW_LOOKS[posmod(i, CREW_LOOKS.size())]


static func slave_look(i: int) -> Dictionary:
	return SLAVE_LOOKS[posmod(i, SLAVE_LOOKS.size())]


static func villager_look(i: int) -> Dictionary:
	return VILLAGER_LOOKS[posmod(i, VILLAGER_LOOKS.size())]


# --- Postać na siodełku ----------------------------------------------------------

## Pedalarz: biodra w hip, korba w crank_center (oś X), ręce na kierownicy/drążku
## w hands (środek) ± hands_half. Wszystkie punkty w układzie rodzica.
static func pedaller(look: Dictionary, hip: Vector3, crank_center: Vector3, crank_radius: float, pedal_spread: float, hands: Vector3, hands_half: float, lean: float) -> Pedaller:
	var p := Pedaller.new()
	p.name = "Pedaller"
	p.hip_center = hip
	p.crank_center = crank_center
	p.crank_radius = crank_radius
	p.pedal_spread = pedal_spread
	var mat := material()
	var thin := float(look.get("thin", 1.0))
	# Tułów z głową: środek bioder, pochylony do przodu.
	var upper := MeshInstance3D.new()
	upper.name = "Upper"
	upper.mesh = upper_mesh(look, lean)
	upper.material_override = mat
	upper.position = hip
	upper.rotation.x = -lean
	p.add_child(upper)
	p.upper = upper
	# Ręce: od barku do kierownicy (kinematyka odwrotna liczona raz – kierownica stoi).
	var inv := upper.transform.affine_inverse()
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * SHOULDER_X * thin, SHOULDER_Y, 0.0)
		var hand_local := inv * (hands + Vector3(side * hands_half, 0, 0))
		var arm := MeshInstance3D.new()
		arm.name = "ArmL" if side < 0.0 else "ArmR"
		arm.mesh = arm_mesh(look, hand_local - shoulder, side)
		arm.material_override = mat
		arm.position = shoulder
		upper.add_child(arm)
		p.arms.append(arm)
	# Nogi: udo i łydka ustawiane co klatkę (Pedaller.pose).
	for i in 2:
		var thigh := MeshInstance3D.new()
		thigh.mesh = thigh_mesh(look)
		thigh.material_override = mat
		p.add_child(thigh)
		var shin := MeshInstance3D.new()
		shin.mesh = shin_mesh(look)
		shin.material_override = mat
		p.add_child(shin)
		p.thighs.append(thigh)
		p.shins.append(shin)
	p.pose(0.0)
	return p


# --- Postać stojąca ---------------------------------------------------------------

## Człowiek stojący na ziemi (stopy w y = 0). Ręce "ArmL"/"ArmR" obracają się w barku
## (wave_person). Ciało i nogi to jedna siatka.
static func standing(look: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Person"
	var mat := material()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = standing_mesh(look)
	body.material_override = mat
	root.add_child(body)
	var thin := float(look.get("thin", 1.0))
	var hip_y := THIGH + SHIN + 0.05
	for side: float in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		arm.name = "ArmL" if side < 0.0 else "ArmR"
		# Ręka opuszczona, lekko odsunięta od tułowia.
		arm.mesh = arm_mesh(look, Vector3(side * 0.1, -(UPPER_ARM + FOREARM) * 0.97, -0.06), side)
		arm.material_override = mat
		arm.position = Vector3(side * SHOULDER_X * thin, hip_y + SHOULDER_Y, 0.0)
		root.add_child(arm)
	# Obrys w burzy i nocą (parametr instancji, bez nowych świateł i materiałów).
	Palette.mark_actor(root)
	return root


## Machanie: amount 0 = ręka w dół, 1 = w górze nad głową z kiwaniem. both = obie ręce.
static func wave_person(person: Node3D, t: float, amount: float, both: bool = false) -> void:
	for side: float in [-1.0, 1.0]:
		var arm := person.get_node_or_null("ArmL" if side < 0.0 else "ArmR") as Node3D
		if arm == null:
			continue
		var on := amount if (side > 0.0 or both) else 0.0
		arm.rotation.z = side * on * (2.55 + 0.35 * sin(t * 9.0 + side))
		arm.rotation.x = -on * 0.25


# --- Siatki (z pamięcią podręczną) -----------------------------------------------

static func upper_mesh(look: Dictionary, lean: float) -> ArrayMesh:
	var key := "upper|%s|%.2f" % [JSON.stringify(look), lean]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		_add_upper(kit, look, lean, Transform3D.IDENTITY)
		_meshes[key] = kit.commit()
	return _meshes[key]


static func standing_mesh(look: Dictionary) -> ArrayMesh:
	var key := "stand|" + JSON.stringify(look)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var hip_y := THIGH + SHIN + 0.05
		for side: float in [-1.0, 1.0]:
			var hip := Vector3(side * HIP_HALF * float(look.get("thin", 1.0)), hip_y, 0.0)
			_add_thigh(kit, look, Transform3D(Basis.from_euler(Vector3(0, 0, side * 0.03)), hip))
			_add_shin(kit, look, Transform3D(Basis.IDENTITY, hip + Vector3(side * 0.015, -THIGH, 0)))
		if look.has("robe"):
			kit.color(uv(look["robe"]))
			kit.tapered_box(Vector2(0.21, 0.15), Vector2(0.16, 0.11), 0.62, MeshKit.xf(Vector3(0, hip_y - 0.22, 0)))
			_add_tatters(kit, look["robe"], hip_y - 0.53, 0.2, 0.14, 5)
		_add_upper(kit, look, 0.0, Transform3D(Basis.IDENTITY, Vector3(0, hip_y, 0)))
		_meshes[key] = kit.commit()
	return _meshes[key]


## Ręka od barku (początek układu) do dłoni w punkcie hand; łokieć na zewnątrz i w dół.
static func arm_mesh(look: Dictionary, hand: Vector3, side: float) -> ArrayMesh:
	var key := "arm|%s|%.2f,%.2f,%.2f|%d" % [JSON.stringify(look), hand.x, hand.y, hand.z, int(side)]
	if not _meshes.has(key):
		var kit := MeshKit.new()
		var pole := Vector3(side * 0.6, -0.5, 0.6).normalized()
		var elbow := two_bone(Vector3.ZERO, hand, UPPER_ARM, FOREARM, pole)
		var wrist := elbow + (hand - elbow).normalized() * FOREARM
		var thin := float(look.get("thin", 1.0))
		var sleeve: int = look.get("top", -1)
		var skin: int = look["skin"]
		kit.color(uv(sleeve if sleeve >= 0 else skin))
		kit.tube(Vector3.ZERO, elbow, 0.064 * thin, 0.05 * thin, 6)
		kit.color(uv(skin))
		kit.ellipsoid(Vector3(0.068, 0.068, 0.068) * thin, MeshKit.xf(Vector3.ZERO), 6, 4)
		kit.ellipsoid(Vector3(0.05, 0.05, 0.05) * thin, MeshKit.xf(elbow), 6, 4)
		var fore: int = look.get("gloves", skin)
		kit.color(uv(fore))
		kit.tube(elbow, wrist, 0.048 * thin, 0.038 * thin, 6)
		kit.color(uv(look.get("gloves", skin)))
		kit.ellipsoid(Vector3(0.042, 0.055, 0.036), Transform3D(MeshKit.basis_along(wrist - elbow), wrist + (wrist - elbow).normalized() * 0.04), 6, 4)
		if look.has("shoulder"):
			kit.color(uv(look["shoulder"]))
			kit.tapered_box(Vector2(0.075, 0.08), Vector2(0.05, 0.06), 0.05, MeshKit.xf(Vector3(side * 0.02, 0.05, 0), Vector3(0, 0, -side * 0.45)))
		_meshes[key] = kit.commit()
	return _meshes[key]


## Udo: biodro w początku układu, kolano w (0, -THIGH, 0).
static func thigh_mesh(look: Dictionary) -> ArrayMesh:
	var key := "thigh|%s" % JSON.stringify(look)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		_add_thigh(kit, look, Transform3D.IDENTITY)
		_meshes[key] = kit.commit()
	return _meshes[key]


## Łydka ze stopą: kolano w początku układu, kostka w (0, -SHIN, 0), stopa do przodu (-Z).
static func shin_mesh(look: Dictionary) -> ArrayMesh:
	var key := "shin|%s" % JSON.stringify(look)
	if not _meshes.has(key):
		var kit := MeshKit.new()
		_add_shin(kit, look, Transform3D.IDENTITY)
		_meshes[key] = kit.commit()
	return _meshes[key]


# --- Budowa ciała -------------------------------------------------------------------

static func _add_thigh(kit: MeshKit, look: Dictionary, xf: Transform3D) -> void:
	var thin := float(look.get("thin", 1.0))
	kit.color(uv(look["pants"]))
	kit.frustum(Vector2(0.066, 0.07) * thin, Vector2(0.082, 0.086) * thin, THIGH, xf * MeshKit.xf(Vector3(0, -THIGH * 0.5, 0)), 7)
	kit.ellipsoid(Vector3(0.062, 0.062, 0.062) * thin, xf * MeshKit.xf(Vector3(0, -THIGH, 0)), 6, 4)


static func _add_shin(kit: MeshKit, look: Dictionary, xf: Transform3D) -> void:
	var thin := float(look.get("thin", 1.0))
	kit.color(uv(look["pants"]))
	kit.frustum(Vector2(0.05, 0.054) * thin, Vector2(0.06, 0.064) * thin, SHIN * 0.45, xf * MeshKit.xf(Vector3(0, -SHIN * 0.225, 0)), 7)
	kit.color(uv(look["boots"]))
	kit.frustum(Vector2(0.046, 0.05) * thin, Vector2(0.054, 0.058) * thin, SHIN * 0.58, xf * MeshKit.xf(Vector3(0, -SHIN * 0.7, 0)), 7)
	# Stopa: but albo owinięta szmatą bosa stopa.
	kit.tapered_box(Vector2(0.048, 0.12), Vector2(0.042, 0.08), 0.075, xf * MeshKit.xf(Vector3(0, -SHIN - 0.01, -0.06)))


## Tułów, szyja, głowa i nakrycie głowy; początek układu w środku bioder, kręgosłup wzdłuż +Y.
static func _add_upper(kit: MeshKit, look: Dictionary, lean: float, base: Transform3D) -> void:
	var thin := float(look.get("thin", 1.0))
	var skin: int = look["skin"]
	var top: int = look.get("top", -1)
	var bare := top < 0
	var torso_c: int = skin if bare else top
	# Miednica i pas.
	kit.color(uv(look["pants"]))
	kit.tapered_box(Vector2(0.15 * thin, 0.1), Vector2(0.14 * thin, 0.095), 0.16, base * MeshKit.xf(Vector3(0, 0.0, 0)))
	kit.color(uv(C.LEATHER_DARK))
	kit.box(Vector3(0.3 * thin, 0.05, 0.205), base * MeshKit.xf(Vector3(0, 0.08, 0)))
	# Tułów: szersza klatka, węższa talia; u wychudzonych widać żebra (ciemne pręgi).
	kit.color(uv(torso_c))
	kit.tapered_box(Vector2(0.135 * thin, 0.092), Vector2(0.185 * thin, 0.108), 0.44, base * MeshKit.xf(Vector3(0, 0.31, 0.0)), Vector3(0, 0, -0.01))
	kit.ellipsoid(Vector3(0.19 * thin, 0.08, 0.1), base * MeshKit.xf(Vector3(0, 0.5, 0.0)), 8, 4)
	if bare:
		kit.color(uv(C.STUBBLE))
		for k in 3:
			kit.box(Vector3(0.22 * thin, 0.012, 0.012), base * MeshKit.xf(Vector3(0, 0.3 + k * 0.05, -0.1)))
		if look.has("rag"):
			# Szmata przewieszona przez bark.
			kit.color(uv(look["rag"]))
			kit.box(Vector3(0.09, 0.5, 0.23), base * MeshKit.xf(Vector3(-0.03, 0.33, 0.0), Vector3(0, 0, -0.55)))
	if look.has("sash"):
		kit.color(uv(look["sash"]))
		kit.box(Vector3(0.07, 0.56, 0.225), base * MeshKit.xf(Vector3(0.0, 0.31, 0.0), Vector3(0, 0, 0.62)))
	if look.has("cloak"):
		# Poncho z postrzępionym brzegiem – sylwetka łachmanów.
		var cl: int = look["cloak"]
		kit.color(uv(cl))
		kit.tapered_box(Vector2(0.23 * thin, 0.135), Vector2(0.2 * thin, 0.12), 0.3, base * MeshKit.xf(Vector3(0, 0.4, 0.005)))
		_add_tatters(kit, cl, 0.25, 0.2 * thin, 0.13, 6, base)
	if look.has("pack"):
		kit.color(uv(look["pack"]))
		kit.frustum(Vector2(0.075, 0.075), Vector2(0.075, 0.075), 0.36, base * MeshKit.xf(Vector3(0, 0.46, 0.17), Vector3(0, 0, PI * 0.5)), 7)
		kit.color(uv(C.LEATHER_DARK))
		for s: float in [-0.1, 0.1]:
			kit.torus(0.08, 0.008, base * MeshKit.xf(Vector3(s, 0.46, 0.17), Vector3(0, 0, PI * 0.5)), 8, 3)
	# Szyja, chusta, obroża.
	kit.color(uv(skin))
	kit.frustum(Vector2(0.05, 0.05) * thin, Vector2(0.045, 0.045) * thin, 0.12, base * MeshKit.xf(Vector3(0, 0.6, 0)), 6)
	if look.has("scarf"):
		kit.color(uv(look["scarf"]))
		kit.frustum(Vector2(0.095, 0.09), Vector2(0.075, 0.072), 0.08, base * MeshKit.xf(Vector3(0, 0.575, 0)), 7)
		kit.box(Vector3(0.07, 0.2, 0.02), base * MeshKit.xf(Vector3(0.04, 0.48, 0.12), Vector3(0.35, 0, 0.15)))
	if look.has("collar"):
		kit.color(uv(look["collar"]))
		kit.torus(0.068, 0.02, base * MeshKit.xf(Vector3(0, 0.6, 0)), 10, 4)
		kit.torus(0.022, 0.008, base * MeshKit.xf(Vector3(0, 0.585, -0.085), Vector3(PI * 0.5, 0, 0)), 6, 3)
	# Głowa: obrót wokół szyi tak, żeby patrzyła przed siebie mimo pochylenia tułowia.
	var head := base * Transform3D(Basis.from_euler(Vector3(lean * 0.8, 0, 0)), Vector3(0, 0.62, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, 0.125, -0.01))
	_add_head(kit, look, head)


static func _add_head(kit: MeshKit, look: Dictionary, h: Transform3D) -> void:
	var skin: int = look["skin"]
	var kind := str(look.get("head", "bald"))
	kit.color(uv(skin))
	kit.ellipsoid(Vector3(0.1, 0.122, 0.112), h, 9, 6)
	kit.ellipsoid(Vector3(0.075, 0.05, 0.07), h * MeshKit.xf(Vector3(0, -0.075, -0.03)), 7, 4)   # żuchwa
	kit.frustum(Vector2(0.018, 0.02), Vector2(0.012, 0.012), 0.05, h * MeshKit.xf(Vector3(0, -0.005, -0.112), Vector3(-1.2, 0, 0)), 5)   # nos
	for s: float in [-1.0, 1.0]:
		kit.ellipsoid(Vector3(0.018, 0.032, 0.024), h * MeshKit.xf(Vector3(s * 0.1, 0.0, 0.005)), 5, 3)   # uszy
	# Oczodoły w cieniu – twarz bez „bajkowych” oczu, czytelna z daleka jako ciemny pas.
	kit.color(uv(C.STUBBLE))
	kit.box(Vector3(0.13, 0.022, 0.02), h * MeshKit.xf(Vector3(0, 0.025, -0.1)))
	if look.has("beard"):
		kit.color(uv(look["beard"]))
		kit.ellipsoid(Vector3(0.08, 0.06, 0.062), h * MeshKit.xf(Vector3(0, -0.085, -0.045)), 7, 4)
	if look.has("mask"):
		kit.color(uv(look["mask"]))
		kit.frustum(Vector2(0.104, 0.112), Vector2(0.1, 0.112), 0.085, h * MeshKit.xf(Vector3(0, -0.06, -0.008)), 9)
	match kind:
		"helmet":
			kit.color(uv(look.get("hat", C.LEATHER_DARK)))
			kit.ellipsoid(Vector3(0.118, 0.112, 0.128), h * MeshKit.xf(Vector3(0, 0.018, 0.004)), 9, 6, true)
			kit.box(Vector3(0.24, 0.025, 0.25), h * MeshKit.xf(Vector3(0, 0.02, 0.0)))
			kit.color(uv(look.get("crest_color", look.get("hat", C.LEATHER_DARK))))
			kit.box(Vector3(0.03, 0.035, 0.23), h * MeshKit.xf(Vector3(0, 0.13, 0.005)))
		"hood":
			var hc: int = look.get("hood", C.RAG_DARK)
			kit.color(uv(hc))
			kit.ellipsoid(Vector3(0.132, 0.142, 0.135), h * MeshKit.xf(Vector3(0, 0.018, 0.036)), 9, 6)
			kit.frustum(Vector2(0.17, 0.15), Vector2(0.12, 0.12), 0.12, h * MeshKit.xf(Vector3(0, -0.15, 0.025)), 8)
		"wrap":
			var wc: int = look.get("wrap", C.RAG_SAND)
			kit.color(uv(wc))
			kit.ellipsoid(Vector3(0.114, 0.104, 0.122), h * MeshKit.xf(Vector3(0, 0.03, 0.006)), 9, 6, true)
			kit.torus(0.105, 0.022, h * MeshKit.xf(Vector3(0, 0.03, 0.0), Vector3(0.12, 0, 0)), 10, 4)
			kit.box(Vector3(0.07, 0.22, 0.025), h * MeshKit.xf(Vector3(0.04, -0.07, 0.12), Vector3(0.25, 0, 0.15)))
		"crest":
			kit.color(uv(look.get("hair", C.HAIR)))
			for k in 5:
				kit.tapered_box(Vector2(0.016, 0.022), Vector2(0.008, 0.016), 0.075 - absf(k - 2.0) * 0.008, h * MeshKit.xf(Vector3(0, 0.13, -0.08 + k * 0.042), Vector3(0.25 * (k - 2.0), 0, 0)))
		"hat":
			kit.color(uv(look.get("hat", C.LEATHER)))
			kit.frustum(Vector2(0.22, 0.22), Vector2(0.2, 0.2), 0.018, h * MeshKit.xf(Vector3(0, 0.07, 0.0), Vector3(0.08, 0, 0)), 10)
			kit.frustum(Vector2(0.105, 0.115), Vector2(0.09, 0.098), 0.1, h * MeshKit.xf(Vector3(0, 0.125, 0.0)), 8)
			kit.color(uv(C.LEATHER_DARK))
			kit.frustum(Vector2(0.107, 0.117), Vector2(0.105, 0.115), 0.022, h * MeshKit.xf(Vector3(0, 0.088, 0.0)), 8, false)
		"hair":
			kit.color(uv(look.get("hair", C.HAIR)))
			kit.ellipsoid(Vector3(0.106, 0.11, 0.12), h * MeshKit.xf(Vector3(0, 0.022, 0.01)), 9, 6, true)
			for k in 4:
				kit.box(Vector3(0.04, 0.05, 0.035), h * MeshKit.xf(Vector3(-0.06 + k * 0.04, 0.09 + 0.012 * (k % 2), 0.04 - 0.02 * k), Vector3(0.4 * (k % 2), 0.3 * k, 0.5 - 0.3 * k)))
	if look.has("bandage"):
		kit.color(uv(look["bandage"]))
		kit.torus(0.104, 0.014, h * MeshKit.xf(Vector3(0, 0.05, 0.0), Vector3(0.2, 0, 0.15)), 10, 3)
	if look.has("goggles"):
		# Gogle na pasku: przy kasku na oczach, przy chuście podniesione na czoło.
		var up := 0.075 if kind in ["wrap", "hat", "hood"] else 0.025
		kit.color(uv(C.LEATHER_DARK))
		kit.torus(0.112, 0.01, h * MeshKit.xf(Vector3(0, up, 0.006)), 10, 3)
		for s: float in [-1.0, 1.0]:
			kit.color(uv(C.IRON))
			kit.frustum(Vector2(0.036, 0.036), Vector2(0.034, 0.034), 0.035, h * MeshKit.xf(Vector3(s * 0.042, up, -0.1), Vector3(PI * 0.5, 0, 0)), 7)
			kit.color(uv(look["goggles"]))
			kit.frustum(Vector2(0.027, 0.027), Vector2(0.027, 0.027), 0.01, h * MeshKit.xf(Vector3(s * 0.042, up, -0.119), Vector3(PI * 0.5, 0, 0)), 7)


## Postrzępiony brzeg ubrania: pasy różnej długości zwisające z dolnej krawędzi.
static func _add_tatters(kit: MeshKit, c: int, y: float, half_x: float, half_z: float, count: int, base: Transform3D = Transform3D.IDENTITY) -> void:
	kit.color(uv(c))
	for k in count:
		var u := (float(k) + 0.5) / count
		var x := lerpf(-half_x, half_x, u)
		var length := 0.08 + 0.07 * float((k * 7) % 3) * 0.5
		for z: float in [-half_z, half_z]:
			kit.box(Vector3(half_x * 2.0 / count * 0.8, length, 0.015), base * MeshKit.xf(Vector3(x, y - length * 0.5, z), Vector3(0.06 * signf(z), 0, 0.12 * float((k % 3) - 1))))


## Środkowy staw kończyny (łokieć, kolano) z dwóch odcinków i kierunku zgięcia pole.
static func two_bone(root: Vector3, target: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var d := target - root
	var dist := clampf(d.length(), absf(l1 - l2) + 0.01, l1 + l2 - 0.001)
	var dir := d.normalized() if d.length_squared() > 1e-8 else Vector3.DOWN
	var a := (l1 * l1 + dist * dist - l2 * l2) / (2.0 * dist)
	var h := sqrt(maxf(l1 * l1 - a * a, 0.0))
	var p := pole - dir * pole.dot(dir)
	p = p.normalized() if p.length_squared() > 1e-8 else Vector3.FORWARD
	return root + dir * a + p * h


## Ustawia sztywną kończynę (siatka wzdłuż -Y od początku układu) od punktu a do b.
static func aim_limb(mi: Node3D, a: Vector3, b: Vector3) -> void:
	var dir := a - b
	if dir.length_squared() < 1e-8:
		return
	mi.transform = Transform3D(MeshKit.basis_along(dir), a)
