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


func test_finale_texts_match_the_fortress_on_screen() -> void:
	# W finale gracz widzi twierdzę Barona (bez burzy i bez machiny): opis, imię na pasku
	# i kwestie postaci nie mogą obiecywać innego przeciwnika ani burzy iskrowej.
	var machines: Array[String] = ["Taran", "Walec", "Młot", "Karawana", "burza", "Burza", "kondensator"]
	for id: String in CampaignCatalog.ORDER:
		var f := CampaignCatalog.finale_index(id)
		assert_eq(CampaignCatalog.session_boss_name(id, f), CampaignCatalog.FORTRESS_NAME, "%s: na pasku twierdza" % id)
		for short: bool in [false, true]:
			var story := str(CampaignCatalog.session(id, f, short)["story"])
			assert_true(story.contains("twierdz"), "%s: opis finału mówi o twierdzy: %s" % [id, story])
			for word in machines:
				assert_false(story.contains(word), "%s: opis finału wspomina „%s”: %s" % [id, word, story])
		var first := -1
		for i in f:
			if int(CampaignCatalog.session(id, i)["kind"]) == CampaignCatalog.Kind.BOSS:
				first = i
		assert_true(CampaignCatalog.session_boss_name(id, first) != CampaignCatalog.FORTRESS_NAME, "%s: pierwszy boss to machina" % id)
	var chatter := Chatter.new()
	for event: String in ["fortress_start", "fortress_round", "fortress_rest", "fortress_burning", "fortress_fallen", "fortress_enter", "fortress_standing"]:
		var lines: Array = Chatter.LINES[event]
		assert_true(lines.size() > 0, "kwestie %s" % event)
		for l: Array in lines:
			for word in machines:
				assert_false(str(l[1]).contains(word), "%s: kwestia wspomina „%s”" % [event, word])
		assert_false(chatter.line(event).is_empty(), "%s: jest co powiedzieć" % event)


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
	assert_near(FortressView.target_rel_m(0.98, 150.0, true), 150.0 - FortressView.BEFORE_GATE_M, 0.01, "zdobyta: wjazd do osady przez twierdzę")
	assert_near(FortressView.target_rel_m(0.98, 400.0, true), FortressView.horizon_m(0.98), 0.01, "osada daleko: zdobyta czeka na horyzoncie")
	assert_true(FortressView.target_rel_m(0.98, 400.0, false) >= 400.0 + FortressView.BEHIND_GATE_M, "niezdobyta zostaje za osadą")
	# Przed pojawieniem się osady zdobyta twierdza zbliża się z prędkością pojazdu, bez skoków.
	var far := FortressView.target_rel_m(0.9, -1.0, true, 2000.0)
	assert_near(far, FortressView.horizon_m(0.9), 0.01, "osada jeszcze daleko: twierdza na horyzoncie")
	assert_near(FortressView.target_rel_m(0.95, -1.0, true, 150.0), 150.0 - FortressView.BEFORE_GATE_M, 0.01)
	assert_near(FortressView.target_rel_m(0.95, -1.0, false, 150.0), FortressView.horizon_m(0.95), 0.01, "niezdobyta się nie zbliża")
	# Szturm: w natarciu twierdza podjeżdża bliżej (mury i pożary pod paskiem HUD bossa).
	assert_near(FortressView.target_rel_m(0.3, -1.0, false, -1.0, true), FortressView.ASSAULT_M, 0.01, "w natarciu bliżej")
	assert_true(FortressView.ASSAULT_M < FortressView.horizon_m(1.0))
	assert_near(FortressView.target_rel_m(0.3, -1.0, true, -1.0, true), FortressView.horizon_m(0.3), 0.01, "po zwycięstwie bez szturmu")


func test_fortress_moves_with_the_world_once_pinned() -> void:
	# Przypięta do świata (przed osadą): zmiana prędkości nie przesuwa jej po drodze.
	var gate_d := 200.0
	var d := 0.0
	var r := FortressView.horizon_m(0.99)
	var rel := gate_d - FortressView.BEFORE_GATE_M - d
	var speeds := [11.0, 11.0, 4.0, 4.0, 15.0, 0.5, 9.0]
	for v: float in speeds:
		for k in 20:
			var moved := v * DT
			d += moved
			var target := FortressView.target_rel_m(0.99, gate_d - d, true)
			rel = FortressView.step_rel(rel, moved, target, r, DT)
			if target < r - 0.01:
				assert_near(rel + d, gate_d - FortressView.BEFORE_GATE_M, 0.001, "stoi w świecie przy %.1f m/s" % v)
	# Skok celu (osada pojawia się bliżej) wygasa płynnie, bez teleportu.
	var jump := FortressView.step_rel(50.0, 1.0, 20.0, r, DT)
	assert_true(jump < 49.0 and jump > 20.0, "skok wygasa stopniowo (%.2f)" % jump)
	assert_true(49.0 - jump <= FortressView.MAX_SHIFT_MPS * DT + 0.001, "nie szybciej niż limit")
	# Na horyzoncie szturm podchodzi ze stałą prędkością.
	var a := FortressView.step_rel(150.0, 1.0, FortressView.ASSAULT_M, FortressView.ASSAULT_M, DT)
	assert_near(a, 150.0 - FortressView.APPROACH_MPS * DT, 0.001, "podejście bez skoku")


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


func test_distance_fits_the_hills_so_walls_stay_under_the_hud() -> void:
	var course := CourseProfile.new(7, 1.0)
	# Wysokość osi trasy to całka nachylenia (to samo liczy shader wyginający świat).
	for d: float in [900.0, 2300.0, 4100.0]:
		assert_near(course.height_at(d + 1.0) - course.height_at(d), course.grade_at(d + 0.5), 0.0005, "całka nachylenia przy %.0f m" % d)
	# Płasko (początek trasy): zostaje na horyzoncie.
	assert_near(FortressView.fit_distance(course, 0.0, 150.0), 150.0, 0.01)
	assert_near(FortressView.fit_distance(null, 0.0, 150.0), 150.0, 0.01)
	var moved := 0
	var d := 800.0
	while d < 9000.0:
		var r := FortressView.horizon_m(0.5, true)
		var fit := FortressView.fit_distance(course, d, r)
		assert_true(fit >= FortressView.FIT_MIN_M - 0.01 and fit <= r + 0.01, "w granicach przy %.0f m" % d)
		var e_fit := atan2(course.visual_offset(d, fit).y + FortressView.WALL_TOP_M - FortressView.CAM_HEIGHT_M, fit + FortressView.CAM_BACK_M)
		var e_r := atan2(course.visual_offset(d, r).y + FortressView.WALL_TOP_M - FortressView.CAM_HEIGHT_M, r + FortressView.CAM_BACK_M)
		assert_true(e_fit <= e_r + 0.0001 or rad_to_deg(e_fit) <= FortressView.FIT_ELEV_DEG, "korona nie wyżej niż bez dopasowania (%.0f m)" % d)
		if fit < r - 0.01:
			moved += 1
		d += 150.0
	assert_true(moved > 0, "na pofalowanej trasie odległość się dopasowuje")


## Finał: łagodna równina przed murami – korona nie wjeżdża za pasek HUD nawet na
## najdłuższych podjazdach (przy pełnych wzniesieniach zdarzało się ponad 6°).
func test_finale_hills_keep_the_crown_low_everywhere() -> void:
	for seed_value in [3, 7, 21]:
		var full := CourseProfile.new(seed_value, 1.0)
		var calm := CourseProfile.new(seed_value, FortressView.HILL_AMPLITUDE)
		var worst_full := -INF
		var worst_calm := -INF
		var d := 800.0
		while d < 20000.0:
			for assault in [false, true]:
				var r := FortressView.horizon_m(0.5, assault)
				worst_full = maxf(worst_full, FortressView.crown_elev_deg(full, d, FortressView.fit_distance(full, d, r)))
				worst_calm = maxf(worst_calm, FortressView.crown_elev_deg(calm, d, FortressView.fit_distance(calm, d, r)))
			d += 50.0
		assert_true(worst_calm <= 3.6,  "łagodnie: korona najwyżej %.1f° (seed %d)" % [worst_calm, seed_value])
		assert_true(worst_calm < worst_full - 1.5, "łagodniej niż przy pełnych wzniesieniach (%.1f° / %.1f°)" % [worst_calm, worst_full])


## Szturm na płaskim: korona murów nie wyżej niż granica paska HUD bossa.
func test_assault_distance_keeps_the_crown_under_the_hud_on_flat() -> void:
	var flat := CourseProfile.new(1, 0.0)
	var r := FortressView.horizon_m(0.5, true)
	assert_true(FortressView.crown_elev_deg(flat, 2000.0, r) <= FortressView.FIT_ELEV_DEG + 0.01, "szturm: %.2f°" % FortressView.crown_elev_deg(flat, 2000.0, r))
