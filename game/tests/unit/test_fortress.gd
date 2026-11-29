extends TestCase
## Finał kampanii: twierdza Barona – wykrywanie sesji finałowej i stany zniszczeń
## zależne od wytrzymałości bossa. Twierdza to tylko widok: plan sesji się nie zmienia.

const DT := 0.1


func test_finale_is_the_last_boss_before_the_ftp_test() -> void:
	for id: String in CampaignCatalog.ORDER:
		var f := CampaignCatalog.finale_index(id)
		assert_true(f >= 0, "%s ma finał" % id)
		assert_eq(int(CampaignCatalog.session(id, f)["kind"]), CampaignCatalog.Kind.BOSS, "%s: finał to sesja z bossem" % id)
		var bosses := 0
		for i in CampaignCatalog.session_count(id):
			var s := CampaignCatalog.session(id, i)
			if int(s["kind"]) == CampaignCatalog.Kind.BOSS:
				bosses += 1
			if i > f:
				assert_true(int(s["kind"]) != CampaignCatalog.Kind.BOSS, "%s: po finale nie ma już bossa" % id)
			assert_eq(bool(s["finale"]), i == f, "%s/%d: znacznik finału" % [id, i])
			assert_eq(CampaignCatalog.is_finale(id, i), i == f)
		assert_eq(bosses, 2, "%s: dwóch bossów, finał to drugi" % id)
		assert_true(bool(CampaignCatalog.session(id, f, true)["finale"]), "%s: krótki wariant też jest finałem" % id)
	assert_eq(CampaignCatalog.finale_index(CampaignCatalog.PROG), 9)
	assert_true(str(CampaignCatalog.session(CampaignCatalog.PROG, 9)["title"]).begins_with("Twierdza Barona"))
	assert_false(CampaignCatalog.is_finale(CampaignCatalog.PROG, 5), "pierwszy boss to nie finał")
	assert_false(CampaignCatalog.is_finale("nie_ma", 9))
	assert_eq(CampaignCatalog.finale_index("nie_ma"), -1)


func test_finale_plan_is_the_same_workout() -> void:
	# Otoczka finału niczego nie dokłada: plan to dokładnie opis z katalogu.
	var p := CampaignCatalog.plan(CampaignCatalog.PROG, 9)
	var ref := CampaignCatalog.parse_spec("wu10 2x(20@98 r8) cd6")
	assert_near(p.total_duration_s(), ref.total_duration_s(), 0.01)
	assert_eq(p.hard_blocks().size(), 2)


func test_damage_states_follow_boss_hp() -> void:
	assert_eq(FortressView.fires_lit(1.0, false), 0, "nietknięta nie płonie")
	assert_eq(FortressView.collapsed(1.0, false), 0)
	assert_eq(FortressView.stage(1.0, false), FortressView.Stage.INTACT)
	assert_eq(FortressView.fires_lit(0.75, false), 2, "ćwierć obrażeń = dwa ogniska z dziesięciu")
	assert_eq(FortressView.stage(0.8, false), FortressView.Stage.DAMAGED)
	assert_eq(FortressView.collapsed(0.9, false), 0, "pierwsze zawalenie dopiero po 15% obrażeń")
	assert_eq(FortressView.stage(0.5, false), FortressView.Stage.BURNING, "połowa obrażeń = pół twierdzy w ogniu")
	assert_eq(FortressView.fires_lit(0.0, false), FortressView.FIRE_SLOTS)
	assert_eq(FortressView.collapsed(0.0, false), FortressView.COLLAPSE_SLOTS)
	assert_eq(FortressView.stage(0.0, true), FortressView.Stage.FALLEN)
	assert_eq(FortressView.fires_lit(0.6, true), FortressView.FIRE_SLOTS, "rozbity boss = cała twierdza w ogniu")
	# Monotonicznie: więcej obrażeń nigdy nie gasi pożaru ani nie stawia wieży z powrotem.
	var last_f := 0
	var last_c := 0
	for k in 101:
		var hp := 1.0 - k / 100.0
		var f := FortressView.fires_lit(hp, false)
		var c := FortressView.collapsed(hp, false)
		assert_true(f >= last_f and c >= last_c, "monotonicznie przy hp %.2f" % hp)
		assert_true(c <= FortressView.COLLAPSE_SLOTS and f <= FortressView.FIRE_SLOTS)
		last_f = f
		last_c = c


func test_fortress_approaches_and_settles_by_outcome() -> void:
	assert_near(FortressView.horizon_m(0.0), FortressView.HORIZON_START_M, 0.01)
	assert_true(FortressView.horizon_m(0.5) < FortressView.horizon_m(0.1), "przybliża się z postępem sesji")
	assert_near(FortressView.horizon_m(2.0), FortressView.HORIZON_END_M, 0.01)
	assert_near(FortressView.target_rel_m(0.4, -1.0, true), FortressView.horizon_m(0.4), 0.01, "bez osady stoi na horyzoncie")
	assert_near(FortressView.target_rel_m(0.98, 400.0, true), 400.0 - FortressView.BEFORE_GATE_M, 0.01, "zdobyta: wjazd do osady przez twierdzę")
	assert_true(FortressView.target_rel_m(0.98, 400.0, false) >= 400.0 + FortressView.BEHIND_GATE_M, "niezdobyta zostaje za osadą")
	# Przed pojawieniem się osady zdobyta twierdza zbliża się z prędkością pojazdu, bez skoków.
	var far := FortressView.target_rel_m(0.9, -1.0, true, 2000.0)
	assert_near(far, FortressView.horizon_m(0.9), 0.01, "osada jeszcze daleko: twierdza na horyzoncie")
	assert_near(FortressView.target_rel_m(0.95, -1.0, true, 300.0), 300.0 - FortressView.BEFORE_GATE_M, 0.01)
	assert_near(FortressView.target_rel_m(0.95, -1.0, false, 300.0), FortressView.horizon_m(0.95), 0.01, "niezdobyta się nie zbliża")
	assert_near(FortressView.scale_for(FortressView.HORIZON_START_M), FortressView.HORIZON_SCALE, 0.001, "na horyzoncie powiększona")
	assert_near(FortressView.scale_for(60.0), 1.0, 0.001, "z bliska w skali 1")


func test_view_shows_fires_falls_and_cheering_from_boss_hp() -> void:
	var sim := RunSimulation.new(600.0, 5)
	sim.generator.wrecks_enabled = false
	sim.items.clear()
	sim.combat.set_first_encounter(1e9)
	var boss := BossFight.new()
	boss.setup(sim, "Walec Smalca", 120.0, 2)
	var view := FortressView.new()
	var heard := [0]
	view.burning_started.connect(func() -> void: heard[0] += 1)
	view._ready()
	view.sync(sim, boss, DT)
	assert_eq(view.lit_fires(), 0)
	assert_false(view.gate_down())
	assert_near(view.distance_ahead_m(), FortressView.HORIZON_START_M, 1.0, "na starcie stoi na horyzoncie")
	# Natarcie: moc w widełkach kruszy machinę, a twierdza płonie coraz mocniej.
	var t := 0.0
	while t < 60.0:
		sim.step(DT, 200.0)
		boss.step(DT, true, true)
		view.sync(sim, boss, DT)
		t += DT
	assert_eq(view.lit_fires(), FortressView.fires_lit(boss.hp, false), "pożary według obrażeń")
	assert_true(view.lit_fires() >= 5)
	assert_eq(view.fallen_parts(), FortressView.collapsed(boss.hp, false))
	assert_eq(heard[0], 1, "„pół twierdzy w ogniu” mówi się raz")
	assert_true(view.distance_ahead_m() < FortressView.HORIZON_START_M, "przybliżyła się")
	while not boss.defeated and t < 200.0:
		sim.step(DT, 200.0)
		boss.step(DT, true, true)
		view.sync(sim, boss, DT)
		t += DT
	assert_true(boss.defeated)
	assert_true(view.gate_down(), "brama padła")
	assert_eq(view.lit_fires(), FortressView.FIRE_SLOTS)
	assert_eq(view.fallen_parts(), FortressView.COLLAPSE_SLOTS)
	var cheering := view.cheering_count()
	assert_true(cheering >= 10, "uwolnieni pedalarze wiwatują (%d)" % cheering)
	assert_eq(heard[0], 1)
	view.free()
