extends TestCase
## Ludzie w świecie: załoga na pojeździe, kierowca, pedalarze galery, mieszkańcy osady
## i popiersia gadających głów.


func _loadout(chassis: int, crew: int) -> Loadout:
	var lo := Loadout.new({UpgradeCatalog.CHASSIS: chassis})
	lo.crew = crew
	return lo


func _all_upgrades(chassis: int) -> Loadout:
	var levels := {}
	for id in UpgradeCatalog.ORDER:
		levels[id] = UpgradeCatalog.max_level(id)
	levels[UpgradeCatalog.CHASSIS] = chassis
	var lo := Loadout.new(levels)
	lo.crew = lo.crew_seats()
	return lo


func test_visible_crew_matches_active_crew_on_every_chassis() -> void:
	for chassis in 3:
		var seats := _loadout(chassis, 0).crew_seats()
		for crew in range(0, seats + 3):
			var lo := _loadout(chassis, crew)
			var view := BuggyView.new()
			view.apply_loadout(lo)
			assert_eq(view.seat_count(), seats, "podwozie %d: ławek tyle, ile miejsc dla załogi" % chassis)
			assert_eq(view.crew_count(), lo.active_crew(), "podwozie %d, załoga %d: widać %d pedalarzy" % [chassis, crew, lo.active_crew()])
			assert_true(view.driver() != null, "kierowca jest zawsze")
			view.free()


func test_reapplying_loadout_does_not_duplicate_crew() -> void:
	var view := BuggyView.new()
	view.apply_loadout(_loadout(2, 6))
	view.apply_loadout(_loadout(1, 3))
	assert_eq(view.crew_count(), 3)
	var pedallers := view.find_children("Crew*", "Pedaller", true, false)
	assert_eq(pedallers.size(), 3, "stara załoga zniknęła razem z modułami")
	view.free()


func test_crew_seats_stay_clear_of_turret_booster_and_driver() -> void:
	var turret := Vector3(0, 2.1, -0.42)
	for chassis in 3:
		var layout := BuggyView.crew_seat_layout(chassis)
		assert_eq(layout.size(), _loadout(chassis, 0).crew_seats(), "dwie ławki na oś")
		var booster_z := 1.3 if chassis < 2 else 2.7
		for seat: Dictionary in layout:
			var w: Vector3 = seat["wheel"]
			var hip := Vector3(w.x, 2.0 * float(seat["radius"]) + 0.12, w.z) + BuggyView.SEAT_HIP
			# Ławki są nad kołami, na zewnątrz kadłuba: środek zostaje dla kierowcy,
			# wieżyczki, kondensatorów i kanistrów dopalacza.
			assert_true(absf(w.x) >= 0.95, "ławka nad kołem, nie w kadłubie")
			assert_true(Vector2(hip.x - turret.x, hip.z - turret.z).length() > 0.9, "z dala od wieżyczki")
			assert_true(absf(hip.x) - 0.25 > 0.6, "z dala od kanistrów dopalacza (z = %.1f)" % booster_z)
		# Ławki tej samej strony nie nachodzą na siebie.
		for i in layout.size():
			for j in range(i + 1, layout.size()):
				var a: Vector3 = layout[i]["wheel"]
				var b: Vector3 = layout[j]["wheel"]
				if signf(a.x) == signf(b.x):
					assert_true(absf(a.z - b.z) > 1.4, "osobne ławki co najmniej 1,4 m od siebie")


func test_riders_feet_follow_the_pedals() -> void:
	var view := BuggyView.new()
	view.apply_loadout(_all_upgrades(2))
	var sim := RunSimulation.new(60.0, 1)
	var riders: Array[Pedaller] = [view.driver()]
	for p in view.find_children("Crew*", "Pedaller", true, false):
		riders.append(p as Pedaller)
	assert_eq(riders.size(), 7, "kierowca i sześciu pedalarzy")
	var before := riders[1].thighs[0].transform
	# 13 klatek, nie pełny obrót korby (90 obr./min = 0,67 s na obrót).
	for step in 13:
		view.sync(sim, 90.0, 250.0, 1.0 / 30.0)
		for p in riders:
			for i in 2:
				var side := -1.0 if i == 0 else 1.0
				var foot := p.shins[i].transform * Vector3(0, -HumanFactory.SHIN, 0)
				var pedal_y := p.crank_center.y
				# Stopa na okręgu pedału (z dokładnością do grubości buta).
				var r := Vector2(foot.y - pedal_y - HumanFactory.ANKLE_ABOVE_PEDAL.y, foot.z - p.crank_center.z - HumanFactory.ANKLE_ABOVE_PEDAL.z).length()
				assert_between(r, p.crank_radius - 0.06, p.crank_radius + 0.06, "stopa na pedale")
				assert_near(absf(foot.x - p.crank_center.x), p.pedal_spread, 0.12, "stopa po swojej stronie korby (%s)" % side)
	assert_false(riders[1].thighs[0].transform.is_equal_approx(before), "nogi załogi się ruszają")
	view.free()


func test_people_share_meshes_and_one_material() -> void:
	var a := HumanFactory.pedaller(HumanFactory.crew_look(0), Vector3(0, 1, 0), Vector3(0, 0.6, -0.6), 0.17, 0.17, Vector3(0, 1.2, -0.5), 0.2, 0.6)
	var b := HumanFactory.pedaller(HumanFactory.crew_look(0), Vector3(1, 1, 0), Vector3(1, 0.6, -0.6), 0.17, 0.17, Vector3(1, 1.2, -0.5), 0.2, 0.6)
	assert_true((a.upper as MeshInstance3D).mesh == (b.upper as MeshInstance3D).mesh, "ten sam wygląd = ta sama siatka tułowia")
	assert_true((a.thighs[0] as MeshInstance3D).mesh == (b.thighs[1] as MeshInstance3D).mesh, "uda współdzielone")
	var meshes := a.find_children("*", "MeshInstance3D", true, false)
	assert_true(meshes.size() <= 8, "pedalarz to najwyżej 8 siatek (jest %d)" % meshes.size())
	for m in meshes:
		assert_true((m as MeshInstance3D).material_override == HumanFactory.material(), "wspólny materiał")
	var person := HumanFactory.standing(HumanFactory.villager_look(3))
	assert_eq(person.find_children("*", "MeshInstance3D", true, false).size(), 3, "stojący: ciało i dwie ręce")
	HumanFactory.wave_person(person, 1.0, 1.0, true)
	assert_true(absf((person.get_node("ArmR") as Node3D).rotation.z) > 2.0, "ręka w górze")
	a.free()
	b.free()
	person.free()


func test_busts_have_animation_nodes() -> void:
	for who: String in [Chatter.BARON, Chatter.SLAVE, Chatter.MECH, Chatter.PRIEST, Chatter.RAIDER]:
		var bust := BustFactory.build(who)
		var head := bust.get_node_or_null("Head") as Node3D
		assert_true(head != null, "%s: węzeł Head" % who)
		assert_true(bust.find_child("Jaw", true, false) != null, "%s: szczęka" % who)
		var blink := bust.find_child("Blink", true, false)
		assert_true(blink != null and blink.has_meta("open"), "%s: powieki" % who)
		assert_true(bust.find_children("*", "MeshInstance3D", true, false).size() >= 3, "%s: tułów, twarz i żuchwa" % who)
		bust.free()
	var priest := BustFactory.build(Chatter.PRIEST)
	assert_true(priest.find_child("Spin", true, false) != null, "aureola Brata Obrota")
	priest.free()


func test_talking_head_moves_jaw_and_head_while_talking() -> void:
	var th := TalkingHead.new()
	th.say(Chatter.make(Chatter.BARON, "GAZU! Kto zwolni, ten idzie na smar!"), 2)
	var bust := th.find_child("Bust", true, false) as Node3D
	var jaw := bust.find_child("Jaw", true, false) as Node3D
	var head := bust.get_node("Head") as Node3D
	var max_open := 0.0
	var head_moved := false
	for i in 40:
		th.tick(0.05)
		max_open = maxf(max_open, jaw.rotation.x)
		head_moved = head_moved or absf(head.rotation.x) > 0.01
	assert_true(max_open > 0.15, "szczęka się otwiera")
	assert_true(head_moved, "głowa kiwa się przy mówieniu")
	th.free()


func test_galley_slaves_pedal_and_wave_when_detached() -> void:
	var sim := RunSimulation.new(600.0, 4)
	var r := sim.combat.add_convoy_part(RaiderModel.Part.GALLEY, 20, 1)
	var view := ConvoyPartView.new()
	view.build(r)
	var slaves := view.find_children("*", "Pedaller", true, false)
	assert_eq(slaves.size(), 6, "sześciu skutych pedalarzy")
	r.speed = 8.0
	view.sync(r, 0.0, 0.1)
	assert_false((slaves[0] as Pedaller).is_waving())
	r.detached = true
	view.sync(r, 0.0, 0.1)
	assert_true((slaves[0] as Pedaller).is_waving(), "po odcięciu wołają o ratunek")
	view.free()


func test_settlement_people_wave() -> void:
	var sim := RunSimulation.new(60.0, 15)
	var view := SettlementView.new()
	view.sync(sim, 0.1)
	var people := view.find_children("Person", "Node3D", true, false)
	assert_true(people.size() >= 12, "przy bramie stoją ludzie (%d)" % people.size())
	view.sync(sim, 0.5)
	var raised := 0
	for p in people:
		if absf((p.get_node("ArmR") as Node3D).rotation.z) > 1.5:
			raised += 1
	assert_true(raised * 2 >= people.size(), "większość macha albo trzyma pochodnię")
	view.free()
