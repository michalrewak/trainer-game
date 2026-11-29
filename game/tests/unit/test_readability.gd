extends TestCase
## Czytelność w burzy i w nocy (obrys aktorów, lampy pojazdu), żywy tłum w osadzie
## i szorstka skóra popiersi.


func _full_loadout(crew_all: bool) -> Loadout:
	var levels := {}
	for id in UpgradeCatalog.ORDER:
		levels[id] = UpgradeCatalog.max_level(id)
	var lo := Loadout.new(levels)
	lo.crew = lo.crew_seats() if crew_all else 0
	return lo


func _lights(root: Node) -> int:
	return root.find_children("*", "Light3D", true, false).size()


func _world_meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.material_override is ShaderMaterial and (mi.material_override as ShaderMaterial).shader == HumanFactory.material().shader:
			out.append(mi)
	return out


func test_vehicle_and_crew_are_marked_as_actors() -> void:
	var view := BuggyView.new()
	view.apply_loadout(_full_loadout(true))
	var meshes := _world_meshes(view)
	assert_true(meshes.size() > 20, "pojazd z załogą ma siatki świata (%d)" % meshes.size())
	var marked := 0
	for mi in meshes:
		if Palette.is_actor(mi):
			marked += 1
	assert_eq(marked, meshes.size(), "każda siatka pojazdu i załogi dostaje obrys")
	view.free()


func test_background_is_not_an_actor() -> void:
	var rock := LowPoly.box(Vector3.ONE, Palette.rock(Palette.ROCK_A), Vector3.ZERO)
	assert_false(Palette.is_actor(rock), "skały i droga zostają ciemne")
	rock.free()


func test_crew_adds_no_lights() -> void:
	var empty := BuggyView.new()
	empty.apply_loadout(_full_loadout(false))
	var full := BuggyView.new()
	full.apply_loadout(_full_loadout(true))
	assert_true(full.crew_count() > 0)
	assert_eq(_lights(full), _lights(empty), "liczba świateł nie rośnie z liczbą ludzi")
	empty.free()
	full.free()


func test_settlement_lights_do_not_scale_with_people() -> void:
	var sim := RunSimulation.new(60.0, 15)
	var view := SettlementView.new()
	view.sync(sim, 0.1)
	var people := view.find_children("Person", "Node3D", true, false).size()
	assert_true(_lights(view) <= 12, "osada: najwyżej kilka świateł (%d) na %d ludzi" % [_lights(view), people])
	view.free()


func test_rim_follows_weather() -> void:
	assert_near(WeatherFx.actor_rim_for(0.0, 0.0, 0.0), 0.0, 0.001, "w dzień bez obrysu")
	var night := WeatherFx.actor_rim_for(1.0, 0.0, 0.0)
	var storm := WeatherFx.actor_rim_for(0.0, 1.0, 0.0)
	assert_true(night > 0.3 and storm > 0.3, "noc i burza: obrys widoczny")
	assert_true(WeatherFx.actor_rim_for(0.0, 1.0, 0.8) > storm, "błyskawica rozświetla krawędzie")
	var moon := WeatherFx.actor_rim_color(1.0, 0.0, 0.0)
	var dust := WeatherFx.actor_rim_color(0.0, 1.0, 0.0)
	assert_true(moon.b > moon.r, "nocą chłodny księżyc")
	assert_true(dust.r > dust.b, "w burzy bursztynowa łuna")


func test_rim_reaches_shared_materials_and_resets() -> void:
	Palette.set_actor_rim(0.8, Color(1, 0.6, 0.3))
	assert_near(float(HumanFactory.material().get_shader_parameter("actor_rim")), 0.8, 0.001, "materiał ludzi")
	var fresh := Palette.mat(Color("123456"))
	assert_near(float(fresh.get_shader_parameter("actor_rim")), 0.8, 0.001, "nowy materiał dostaje bieżący obrys")
	Palette.set_actor_rim(0.0, Color.WHITE)
	assert_near(float(HumanFactory.material().get_shader_parameter("actor_rim")), 0.0, 0.001, "po wyprawie zero")


func test_buggy_lamps_brighten_at_night() -> void:
	var view := BuggyView.new()
	view.apply_loadout(_full_loadout(false))
	view.set_lamps(0.0)
	var day := view.lamp_energy()
	view.set_lamps(1.0)
	assert_true(view.lamp_energy() > day * 3.0, "lampy pozycyjne świecą nocą")
	view.free()


func test_crowd_has_varied_living_poses() -> void:
	var modes := {}
	for i in 16:
		modes[SettlementView.crowd_mode(i)] = true
	assert_true(modes.size() >= 4, "różne zachowania w tłumie (%d)" % modes.size())
	for mode in [SettlementView.Crowd.TORCH, SettlementView.Crowd.WAVE, SettlementView.Crowd.CHEER, SettlementView.Crowd.FIST, SettlementView.Crowd.LOOK]:
		var moved := false
		var a := SettlementView.crowd_pose(mode, 0.0, 1.0, 0.0, 1.0)
		for k in 10:
			var b := SettlementView.crowd_pose(mode, 0.13 * (k + 1), 1.0, 0.0, 1.0)
			for key in ["bob", "yaw", "lean", "wave"]:
				moved = moved or absf(float(b[key]) - float(a[key])) > 0.02
		assert_true(moved, "zachowanie %d się rusza" % mode)
	# Różne rytmy: ta sama poza w innym tempie daje inny ruch.
	var slow := SettlementView.crowd_pose(SettlementView.Crowd.CHEER, 1.0, 0.75, 0.0, 1.0)
	var fast := SettlementView.crowd_pose(SettlementView.Crowd.CHEER, 1.0, 1.2, 0.0, 1.0)
	assert_true(absf(float(slow["bob"]) - float(fast["bob"])) > 0.005, "każdy ma swój rytm")
	# Z bliska wiwatują mocniej niż z daleka.
	var far := 0.0
	var near := 0.0
	for k in 40:
		far = maxf(far, float(SettlementView.crowd_pose(SettlementView.Crowd.CHEER, k * 0.05, 1.0, 0.0, 0.0)["bob"]))
		near = maxf(near, float(SettlementView.crowd_pose(SettlementView.Crowd.CHEER, k * 0.05, 1.0, 0.0, 1.0)["bob"]))
	assert_true(near > far * 2.0, "podskakują, gdy pojazd jest blisko")


func test_villagers_are_big_and_close_to_road() -> void:
	var sim := RunSimulation.new(60.0, 15)
	var view := SettlementView.new()
	view.sync(sim, 0.1)
	var people := view.find_children("Person", "Node3D", true, false)
	var big := 0
	for p in people:
		var holder := p.get_parent() as Node3D
		assert_true(absf(holder.position.x) <= 7.2, "przy samej drodze")
		assert_true(absf(holder.position.x) >= 6.3, "na poboczu, nie na jezdni")
		if holder.scale.x >= 1.2:
			big += 1
		assert_true(Palette.is_actor(p.get_node("Body") as MeshInstance3D), "mieszkańcy też mają obrys")
	assert_true(big * 2 > people.size(), "dorośli w skali widocznej z kamery")
	# Ruch: po chwili ktoś stoi inaczej niż na początku.
	var before: Array[Transform3D] = []
	for p in people:
		before.append((p as Node3D).transform)
	view.sync(sim, 0.4)
	var changed := 0
	for i in people.size():
		if not (people[i] as Node3D).transform.is_equal_approx(before[i]):
			changed += 1
	assert_eq(changed, people.size(), "wszyscy się ruszają")
	view.free()


func test_bust_skin_has_wrinkle_normals() -> void:
	for who: String in [Chatter.BARON, Chatter.SLAVE, Chatter.MECH, Chatter.PRIEST, Chatter.RAIDER]:
		var bust := BustFactory.build(who)
		var rough := 0
		for n in bust.find_children("*", "MeshInstance3D", true, false):
			var mesh := (n as MeshInstance3D).mesh
			for s in mesh.get_surface_count():
				var m := mesh.surface_get_material(s) as StandardMaterial3D
				if m != null and m.normal_enabled and m.normal_texture == BustFactory.skin_normal_texture():
					rough += 1
		assert_true(rough >= 2, "%s: skóra i ubranie z mapą zmarszczek (%d)" % [who, rough])
		bust.free()
