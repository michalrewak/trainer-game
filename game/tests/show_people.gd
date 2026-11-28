extends SceneTree
## Podgląd ludzi w świecie (kontrola wyglądu): buggy z załogą na każdym podwoziu, galera
## ze skutymi pedalarzami i mieszkańcy osady – z bliska i z kamery jak w grze.
##   godot --path game --script tests/show_people.gd -- KATALOG_WYJŚCIOWY [day|night]

var _cam: Camera3D
var _buggies: Array[BuggyView] = []
var _galley: ConvoyPartView
var _galley_model: RaiderModel
var _people: Array[Node3D] = []
var _sim: RunSimulation
var _t := 0.0
var _shots: Array = []
var _shot := 0
var _out := "user://people"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		_out = args[0]
	var night := args.size() > 1 and args[1] == "night"
	DirAccess.make_dir_recursive_absolute(_out)
	var world := Node3D.new()
	root.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.1, 0.16) if night else Color(0.85, 0.66, 0.45)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.35, 0.45, 0.7) if night else Color(0.55, 0.6, 0.7)
	env.ambient_light_energy = 0.35 if night else 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 0.6, 0)
	sun.light_energy = 0.35 if night else 1.6
	sun.light_color = Color(0.6, 0.7, 1.0) if night else Color(1.0, 0.88, 0.7)
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := LowPoly.box(Vector3(80, 0.2, 80), Palette.sand(), Vector3(0, -0.1, 0))
	world.add_child(ground)
	_cam = Camera3D.new()
	_cam.fov = 50.0
	world.add_child(_cam)

	_sim = RunSimulation.new(600.0, 1)
	# Trzy podwozia z pełną załogą i wszystkimi modułami, czwarte bez załogi.
	for c in 4:
		var levels := {}
		for id in UpgradeCatalog.ORDER:
			levels[id] = UpgradeCatalog.max_level(id)
		levels[UpgradeCatalog.CHASSIS] = mini(c, 2)
		var lo := Loadout.new(levels)
		lo.crew = 0 if c == 3 else lo.crew_seats()
		var holder := Node3D.new()
		holder.position = Vector3(-9.0 + c * 6.0, 0, 0)
		world.add_child(holder)
		var b := BuggyView.new()
		holder.add_child(b)
		b.apply_loadout(lo)
		_buggies.append(b)
	_galley_model = RaiderModel.new(1, 1, 1)
	_galley_model.part = RaiderModel.Part.GALLEY
	_galley = ConvoyPartView.new()
	_galley.build(_galley_model)
	world.add_child(_galley)
	for i in 8:
		var p := HumanFactory.standing(HumanFactory.villager_look(i))
		p.position = Vector3(-6.0 + i * 1.5, 0, 34.0)
		p.rotation.y = PI * 0.5 if i % 2 == 0 else -PI * 0.5
		world.add_child(p)
		_people.append(p)
	# [nazwa, pozycja kamery, punkt patrzenia]
	_shots = [
		["buggy_tyl", Vector3(-5.0, 7.5, 11.0), Vector3(-3.0, 1.2, 0.0)],
		["buggy_bok", Vector3(4.0, 3.0, 6.5), Vector3(-1.0, 1.4, 0.0)],
		["buggy_zblizenie", Vector3(-3.0, 3.6, 3.2), Vector3(-3.0, 1.6, 0.0)],
		["podwozie3", Vector3(6.5, 4.0, 5.5), Vector3(3.0, 1.4, 0.2)],
		["gra_kamera", Vector3(3.0, 7.0, 9.5), Vector3(3.0, 1.0, -4.0)],
		["galera", Vector3(4.5, 5.5, 25.5), Vector3(0.0, 1.5, 20.5)],
		["galera_odcieta", Vector3(-4.5, 5.0, 25.0), Vector3(0.0, 1.5, 20.5)],
		["osada", Vector3(-1.0, 2.6, 39.5), Vector3(-1.0, 1.1, 34.0)],
	]
	_galley.position = Vector3(0, 0, 21.0)


func _process(delta: float) -> bool:
	_t += delta
	for b in _buggies:
		b.sync(_sim, 88.0, 260.0, delta)
	_galley_model.speed = 6.0
	_galley_model.detached = _shot >= 6
	_galley.sync(_galley_model, -21.0, delta)
	_galley.position = Vector3(0, 0, 21.0)
	for i in _people.size():
		HumanFactory.wave_person(_people[i], _t + i, 1.0 if i % 3 != 2 else 0.0, i % 4 == 1)
	if _shot >= _shots.size():
		quit()
		return false
	var s: Array = _shots[_shot]
	# Klatka narysowana z tą kamerą jest gotowa w następnym kroku – wtedy zapis.
	if _t > 0.8 + _shot * 0.4 and _cam.position.is_equal_approx(s[1]):
		var path := "%s/%s.png" % [_out, s[0]]
		root.get_texture().get_image().save_png(path)
		print("Zapisano: ", path)
		_shot += 1
		return false
	_cam.position = s[1]
	_cam.look_at(s[2])
	return false
