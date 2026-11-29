extends TestCase
## Starcia w treningu (PlanEncounters): konwoje i napady jako otoczka odcinków planu.
## Najważniejsze: wymagania starć nigdy nie wychodzą poza widełki planu, a plan jest
## realizowany w 100% niezależnie od wyniku starcia i akcji na padzie.

const DT := 0.1
const FTP := 200.0

const KANION := "wu10 4x(4@105 r3) cd10"
const MIXED := "wu3 4@105 r3 3x(30s@120 15s@50) r2 cd2"


class Ride:
	var sim: RunSimulation
	var runner: WorkoutRunner
	var pe: PlanEncounters
	var targets: Array[float] = []
	var violations: Array[String] = []
	var convoy_results: Array[Dictionary] = []
	var raid_loot: Array[int] = []
	var pace: Array[bool] = []
	var max_t_active := -1.0


## Moc dokładnie w celu planu (jazda swobodna bez celu: spokojne 120 W).
static func exact(_sim: RunSimulation, target_w: float) -> float:
	return target_w if target_w > 0.0 else 120.0


## Przejazd całego planu tak, jak robi to RunController: cel i widełki z planu, pole
## bezpieczne na ciężkich krokach i przez całe starcie, WorkoutRunner liczy zgodność.
func _ride(spec: String, power: Callable, each: Callable = Callable(), setup: Callable = Callable(), seed_value: int = 7) -> Ride:
	var plan := CampaignCatalog.parse_spec(spec)
	var r := Ride.new()
	var sim := RunSimulation.new(plan.total_duration_s(), seed_value)
	r.sim = sim
	sim.expedition.metrics.ftp_w = FTP
	sim.combat.set_first_encounter(1e9)
	sim.combat.auto_fire = false
	r.runner = WorkoutRunner.new(plan, FTP)
	r.pe = sim.setup_plan_encounters(plan, FTP, r.runner.tol)
	sim.convoys.finished.connect(func(_i: Dictionary, res: Dictionary) -> void: r.convoy_results.append(res))
	sim.convoys.pace_changed.connect(func(fast: bool) -> void: r.pace.append(fast))
	sim.raids.finished.connect(func(_s: Dictionary, scrap: int, _f: int, _rep: bool) -> void: r.raid_loot.append(scrap))
	if setup.is_valid():
		setup.call(sim)
	var guard := 0
	while not sim.expedition.finished and guard < 100000:
		guard += 1
		var next_t := sim.expedition.elapsed_s + DT
		var target := r.runner.target_w(next_t)
		sim.combat.target_power_w = target if target > 0.0 else 130.0
		sim.combat.target_low_tol = r.runner.tol
		sim.combat.target_high_tol = r.runner.tol
		if each.is_valid():
			each.call(sim)
		var p: float = power.call(sim, target)
		sim.step(DT, p)
		var t := sim.expedition.elapsed_s
		r.runner.step(t, DT, p)
		r.targets.append(r.runner.target_w(t))
		var safe := r.runner.is_hard_now(t) or r.pe.wants_safe_zone()
		sim.set_safe_zone(safe)
		_check_band(r, t, p)
	return r


## Wymagania starcia = cel i widełki planu w każdej klatce.
func _check_band(r: Ride, t: float, p: float) -> void:
	if r.violations.size() > 5:
		return
	var plan_w := r.runner.target_w(t)
	var c := r.sim.convoys
	if c.planned:
		r.max_t_active = maxf(r.max_t_active, t)
		if c.target_w() != plan_w or c.hold_power_w() != plan_w:
			r.violations.append("t=%.1f konwój chce %.0f W, plan %.0f W" % [t, c.target_w(), plan_w])
		if c.band_low() != r.runner.tol or c.band_high() != r.runner.tol:
			r.violations.append("t=%.1f widełki konwoju %.3f/%.3f" % [t, c.band_low(), c.band_high()])
		var plan_ok := TargetBand.is_in_band(p, plan_w, r.runner.tol, r.runner.tol)
		if plan_ok != (c.plan_band == TargetBand.Status.IN_BAND):
			r.violations.append("t=%.1f konwój ocenia %.0f W inaczej niż plan" % [t, p])
	var raids := r.sim.raids
	if raids.is_raiding() and raids.planned:
		r.max_t_active = maxf(r.max_t_active, t)
		if raids.target_w() != plan_w or raids.band_tol != r.runner.tol:
			r.violations.append("t=%.1f napad chce %.0f W ±%.2f, plan %.0f W" % [t, raids.target_w(), raids.band_tol, plan_w])


# --- Rozkład starć ------------------------------------------------------------------

func test_classic_intervals_alternate_convoy_and_raid() -> void:
	var plan := CampaignCatalog.parse_spec(KANION)
	var s := PlanEncounters.build(plan)
	var blocks := plan.hard_blocks()
	assert_eq(s.size(), 4, "cztery interwały = cztery starcia")
	var kinds: Array[int] = []
	for i in s.size():
		kinds.append(int(s[i]["kind"]))
		assert_near(float(s[i]["start_s"]), float(blocks[i]["start_s"]), 0.01, "starcie %d zaczyna się z interwałem" % i)
		assert_near(float(s[i]["end_s"]), float(blocks[i]["end_s"]), 0.01, "i kończy razem z nim")
		assert_near(float(s[i]["loot_s"]), PlanEncounters.LOOT_MAX_S, 0.01, "regeneracja 3 min mieści zbieranie łupu")
	assert_eq(kinds, [PlanEncounters.Kind.CONVOY, PlanEncounters.Kind.RAID, PlanEncounters.Kind.CONVOY, PlanEncounters.Kind.RAID])


func test_micro_intervals_are_one_convoy_split_on_step_boundaries() -> void:
	var plan := CampaignCatalog.parse_spec("wu12 2x(10x(30s@120 15s@50) r4) cd8")
	var s := PlanEncounters.build(plan)
	assert_eq(s.size(), 4, "dwie serie po 7 min, każda w dwóch rundach")
	var starts: Array[float] = []
	for i in plan.steps.size():
		starts.append(plan.step_start_s(i))
	for e in s:
		assert_eq(int(e["kind"]), PlanEncounters.Kind.CONVOY, "seria 30/15 to zawsze konwój (tempo za planem)")
		assert_true(bool(e["varying"]))
		assert_true(starts.has(float(e["start_s"])), "runda zaczyna się na granicy kroku")
		var i := plan.step_index_at(float(e["start_s"]))
		assert_true(plan.is_hard_step(i), "i to od natarcia, nie od oddechu")
		assert_between(float(e["end_s"]) - float(e["start_s"]), PlanEncounters.MIN_SPAN_S, PlanEncounters.MAX_ROUND_S, "długość rundy")
	assert_near(float(s[0]["end_s"]), float(s[1]["start_s"]), 0.01, "rundy jednej serii stykają się")


func test_long_threshold_blocks_become_rounds() -> void:
	var plan := CampaignCatalog.parse_spec("wu10 2x(20@98 r8) cd6")
	var s := PlanEncounters.build(plan)
	assert_eq(s.size(), 8, "2×20 min to osiem rund po 5 min")
	for i in s.size():
		assert_near(float(s[i]["end_s"]) - float(s[i]["start_s"]), 300.0, 0.5)
		assert_eq(int(s[i]["kind"]), PlanEncounters.Kind.CONVOY if i % 2 == 0 else PlanEncounters.Kind.RAID, "na zmianę konwój i osada")
	assert_near(float(s[3]["loot_s"]), PlanEncounters.LOOT_MAX_S, 0.01, "po ostatniej rundzie bloku jest regeneracja na łup")
	assert_near(float(s[0]["loot_s"]), 0.0, 0.01, "między rundami nie ma czasu na łup")


func test_easy_and_short_segments_have_no_encounters() -> void:
	for spec: String in ["wu5 40@68 cd5", CampaignCatalog.OPENERS, "wu8 20@65 6x(1@85 r2) 5@65 cd5", "wu5 60s@110 cd5"]:
		assert_eq(PlanEncounters.build(CampaignCatalog.parse_spec(spec)).size(), 0, "bez starć: %s" % spec)


func test_long_tempo_is_riding_in_the_column() -> void:
	var s := PlanEncounters.build(CampaignCatalog.parse_spec("wu8 3x(8@80 r4) cd6"))
	assert_eq(s.size(), 6, "trzy odcinki tempa po dwie rundy")
	for e in s:
		assert_eq(int(e["kind"]), PlanEncounters.Kind.CONVOY)
		assert_true(bool(e["column"]), "tempo to jazda w kolumnie, nie burza")


func test_flags_limit_encounter_kinds() -> void:
	var plan := CampaignCatalog.parse_spec(KANION)
	for e in PlanEncounters.build(plan, false, true):
		assert_eq(int(e["kind"]), PlanEncounters.Kind.RAID, "bez konwojów same napady")
	for e in PlanEncounters.build(plan, true, false):
		assert_eq(int(e["kind"]), PlanEncounters.Kind.CONVOY, "bez napadów same konwoje")
	assert_eq(PlanEncounters.build(plan, false, false).size(), 0)


func test_boss_and_ramp_sessions_have_no_extra_encounters() -> void:
	assert_true(PlanEncounters.allowed_for_campaign(CampaignCatalog.Kind.RIDE))
	assert_false(PlanEncounters.allowed_for_campaign(CampaignCatalog.Kind.BOSS), "boss ma własną walkę")
	assert_false(PlanEncounters.allowed_for_campaign(CampaignCatalog.Kind.TEST), "Rytuał Progu bez starć")


## Sesja z bossem: zwykłe potyczki z gangiem też milkną (walczy się tylko z machiną).
func test_boss_session_has_no_gang_skirmishes() -> void:
	for allowed in [true, false]:
		var sim := RunSimulation.new(600.0, 11)
		sim.generator.wrecks_enabled = false
		sim.combat.skirmishes = allowed
		sim.combat.set_first_encounter(5.0)
		var gang := [0]
		sim.combat.raider_spawned.connect(func(r: RaiderModel) -> void:
			if not r.is_convoy_part():
				gang[0] += 1)
		var t := 0.0
		while t < 240.0:
			sim.step(0.1, 200.0)
			t += 0.1
		if allowed:
			assert_true(gang[0] > 0, "zwykła sesja ma potyczki")
		else:
			assert_eq(gang[0], 0, "sesja z bossem bez wozów gangu")


func test_every_campaign_session_maps_encounters_inside_action_segments() -> void:
	var with_encounters := 0
	for id in CampaignCatalog.ORDER:
		for i in CampaignCatalog.session_count(id):
			for short: bool in [false, true]:
				var session := CampaignCatalog.session(id, i, short)
				if int(session["kind"]) != CampaignCatalog.Kind.RIDE:
					continue
				var plan := CampaignCatalog.plan(id, i, short)
				var s := PlanEncounters.build(plan)
				if not s.is_empty():
					with_encounters += 1
				var prev_end := 0.0
				for e in s:
					var a := float(e["start_s"])
					var b := float(e["end_s"])
					var label := "%s #%d%s %.0f–%.0f s" % [id, i, " krótka" if short else "", a, b]
					assert_true(a >= prev_end - 0.01 and b <= plan.total_duration_s() + 0.01, "kolejno i w planie: " + label)
					assert_true(b - a >= PlanEncounters.MIN_SPAN_S - 0.01, "dość długo: " + label)
					var first := plan.step_index_at(a + 0.01)
					var last := plan.step_index_at(b - 0.01)
					assert_true(plan.is_hard_step(first) or PlanEncounters._is_tempo(plan.steps[first]), "zaczyna się od akcji: " + label)
					assert_true(plan.is_hard_step(last) or PlanEncounters._is_tempo(plan.steps[last]) or plan.steps[last].duration_s <= PlanEncounters.MERGE_GAP_S, "kończy na akcji albo krótkim oddechu serii: " + label)
					prev_end = b
	assert_true(with_encounters >= 15, "większość sesji kampanii ma starcia (%d)" % with_encounters)


# --- Wymagania = widełki planu ------------------------------------------------------

func test_encounter_requirements_never_leave_the_plan_band() -> void:
	# Zawodnik jeździ falą po całych widełkach (i trochę poza nimi) – starcie ma oceniać
	# każdą sekundę dokładnie tak samo jak plan.
	var wave := func(s: RunSimulation, target_w: float) -> float:
		if target_w <= 0.0:
			return 120.0
		return target_w * (1.0 + 0.08 * sin(s.expedition.elapsed_s * 0.7))
	var r := _ride(MIXED, wave)
	assert_eq(r.violations, [] as Array[String], "żadnych wymagań spoza planu")
	assert_true(r.max_t_active > 0.0, "starcia naprawdę się odbyły")
	assert_eq(r.pe.results.size(), r.pe.schedule.size(), "każde zaplanowane starcie zostało rozliczone")


func test_band_edges_are_enough_and_outside_is_not() -> void:
	var spec := "wu2 4@105 cd2"
	for factor: float in [0.955, 1.0, 1.045]:
		var r := _ride(spec, func(_s: RunSimulation, w: float) -> float: return w * factor if w > 0.0 else 120.0)
		assert_eq(r.convoy_results.size(), 1)
		assert_eq(int(r.convoy_results[0]["outcome"]), ConvoyDirector.Outcome.CAPTURED, "moc %.1f%% celu w widełkach przejmuje galerę" % (factor * 100.0))
	var low := _ride(spec, func(_s: RunSimulation, w: float) -> float: return w * 0.88 if w > 0.0 else 120.0)
	assert_eq(int(low.convoy_results[0]["outcome"]), ConvoyDirector.Outcome.OUTRUN, "za słabo: konwój ucieka")
	var high := _ride(spec, func(_s: RunSimulation, w: float) -> float: return w * 1.12 if w > 0.0 else 120.0)
	assert_eq(int(high.convoy_results[0]["outcome"]), ConvoyDirector.Outcome.OUTRUN, "za mocno też źle: przelatujesz sprzęg")


func test_drifting_out_of_band_moves_the_player_away_from_the_hitch() -> void:
	var stations: Array[float] = []
	for factor: float in [0.85, 1.15]:
		var r := _ride("wu1 3@100", func(s: RunSimulation, w: float) -> float:
			# Najpierw minuta w celu (dojazd do sprzęgu), potem poza widełkami.
			return w * (factor if s.expedition.elapsed_s > 120.0 else 1.0) if w > 0.0 else 120.0,
			func(s: RunSimulation) -> void:
				if s.convoys.planned and s.expedition.elapsed_s > 150.0 and stations.size() < (1 if factor < 1.0 else 2):
					stations.append(s.convoys.plan_station_m))
		assert_true(r.pe.results.size() == 1)
	assert_true(stations[0] < -30.0, "za słabo: zostajesz za konwojem (%.0f m)" % stations[0])
	assert_true(stations[1] > 20.0, "za mocno: wyprzedzasz sprzęg (%.0f m)" % stations[1])


func test_convoy_pace_follows_the_plan_rhythm() -> void:
	var r := _ride("wu2 4x(30s@120 30s@50) cd2", exact)
	assert_eq(r.pe.schedule.size(), 1, "seria 4×(30/30) to jedno starcie")
	# W rundzie cel zmienia się 6 razy: hamuje, goni, hamuje, goni, hamuje, goni.
	assert_eq(r.pace, [false, true, false, true, false, true], "Baron pogania i hamuje dokładnie z planem")


# --- Plan w 100% niezależnie od wyniku -------------------------------------------------

func test_plan_is_ridden_in_full_whatever_happens_in_encounters() -> void:
	var passive := _ride(MIXED, exact)
	# Zawodnik szaleje na padzie: wjeżdża w kolumnę, strzela bez przerwy, celuje w ciągnik,
	# odpala dopalacz i ma pełną załogę – moc z nóg ta sama.
	var frame := [0]
	var wild := func(s: RunSimulation) -> void:
		frame[0] += 1
		s.combat.fire_held = true
		var c := s.convoys
		if c.planned and c.tractor != null:
			var rel := Vector2(c.tractor.x - s.lanes.x_m, c.tractor.d - s.vehicle.distance_m)
			s.combat.aim = Vector2(rel.x, -rel.y).normalized()
			if frame[0] % 200 == 0:
				s.request_lane_change(signi(c.lane_index() - s.lanes.target_lane))
		if frame[0] % 300 == 0:
			s.trigger_boost()
	var active := _ride(MIXED, exact, wild, func(s: RunSimulation) -> void:
		s.power_train.crew = 4
		s.power_train.max_charges = 3
		s.power_train.charges = 3)
	var weak := _ride(MIXED, func(s: RunSimulation, w: float) -> float:
		return (w * 0.7 if s.plan_encounters.is_active() else w) if w > 0.0 else 120.0)
	var plan := CampaignCatalog.parse_spec(MIXED)
	for r: Ride in [passive, active, weak]:
		assert_true(r.sim.expedition.finished, "wyprawa dojechała do osady")
		assert_near(r.sim.expedition.elapsed_s, plan.total_duration_s(), DT * 1.5, "trwała dokładnie tyle co plan")
		assert_eq(r.targets, passive.targets, "cel planu w każdej sekundzie ten sam")
		assert_false(r.pe.is_active(), "po planie nie wisi żadne starcie")
		assert_true(r.max_t_active <= plan.total_duration_s(), "starcia mieszczą się w planie")
	assert_true(passive.runner.compliance() > 0.995, "plan w 100%% (%.3f)" % passive.runner.compliance())
	assert_near(active.runner.compliance(), passive.runner.compliance(), 1e-6, "akcje na padzie nie zmieniają zgodności")
	assert_near(active.sim.expedition.metrics.normalized_power(), passive.sim.expedition.metrics.normalized_power(), 1e-6, "dopalacz i załoga nie zmieniają NP")
	assert_near(active.sim.expedition.metrics.tss(), passive.sim.expedition.metrics.tss(), 1e-6, "ani TSS")
	assert_true(active.sim.last_wheel_power_w != active.sim.last_power_w, "załoga zmienia tylko moc na kołach")
	assert_eq(int(weak.convoy_results[0]["outcome"]), ConvoyDirector.Outcome.OUTRUN, "słaby przegrywa starcie…")
	assert_true(weak.sim.expedition.finished, "…ale jedzie dalej, plan się nie zmienia")


func test_holding_the_band_wins_without_touching_the_pad() -> void:
	var r := _ride(KANION, exact)
	assert_eq(r.pe.results.size(), 4)
	assert_eq(r.convoy_results.size(), 2, "dwa konwoje")
	for res in r.convoy_results:
		assert_eq(int(res["outcome"]), ConvoyDirector.Outcome.CAPTURED, "galera przejęta bez kierowania i strzelania")
		assert_true(int(res["freed"]) > 0, "uwolnieni pedalarze")
	assert_eq(r.raid_loot.size(), 2, "dwie osady złupione i dowiezione")
	for loot in r.raid_loot:
		assert_true(loot > 0, "łup z osady")
	assert_true(r.sim.expedition.pedalers_freed >= 4)
	assert_eq(r.sim.expedition.convoys_captured, 2)
	assert_eq(r.sim.expedition.raids_done, 2)


func test_convoy_rides_beside_the_player_so_no_steering_is_needed() -> void:
	var lanes: Array[int] = []
	var r := _ride("wu1 2@100", exact, func(s: RunSimulation) -> void:
		if s.convoys.planned and lanes.is_empty():
			lanes.append(s.convoys.lane_index())
			lanes.append(s.lanes.target_lane))
	assert_eq(lanes.size(), 2)
	assert_eq(absi(lanes[0] - lanes[1]), 1, "kolumna jedzie sąsiednim pasem")
	assert_eq(int(r.convoy_results[0]["outcome"]), ConvoyDirector.Outcome.CAPTURED)


func test_aiming_at_the_tractor_gives_more_loot() -> void:
	var aim := func(s: RunSimulation) -> void:
		var c := s.convoys
		if c.planned and c.tractor != null and c.tractor.is_alive():
			var rel := Vector2(c.tractor.x - s.lanes.x_m, c.tractor.d - s.vehicle.distance_m)
			s.combat.aim = Vector2(rel.x, -rel.y).normalized()
			s.combat.fire_held = true
		else:
			s.combat.aim = Vector2.ZERO
			s.combat.fire_held = false
	var base := _ride("wu1 4@100 cd1", exact)
	var shot := _ride("wu1 4@100 cd1", exact, aim)
	assert_false(bool(base.convoy_results[0]["jackpot"]), "bez celowania ciągnik zostaje cały")
	assert_true(bool(shot.convoy_results[0]["jackpot"]), "rozbity ciągnik")
	assert_true(int(shot.convoy_results[0]["scrap"]) > int(base.convoy_results[0]["scrap"]), "akcja daje lepszy łup")
	assert_eq(int(shot.convoy_results[0]["outcome"]), ConvoyDirector.Outcome.CAPTURED, "i galera dalej przejęta")


func test_captured_galley_spills_loot_to_collect_in_recovery() -> void:
	var r := _ride("wu1 3@100 r2", exact)
	var res := r.convoy_results[0]
	assert_true(int(res["loot_on_road"]) > 0, "łup rozsypany na drodze")


func test_raid_shells_are_stopped_by_capacitors_when_holding_power() -> void:
	var hits := [0, 0]
	# Jedyny interwał w tym planie byłby konwojem – napad wymuszamy flagą.
	var r := _ride("wu1 3@100 cd1", exact, Callable(), func(s: RunSimulation) -> void:
		s.plan_encounters.setup(s, CampaignCatalog.parse_spec("wu1 3@100 cd1"), FTP, TargetBand.WORKOUT_TOL, false, true)
		s.raids.shell_landed.connect(func(_sh: Dictionary, hit: bool, blocked: bool, _l: int) -> void:
			if hit:
				hits[0 if blocked else 1] += 1))
	assert_eq(r.raid_loot.size(), 1, "napad się odbył")
	assert_true(r.raid_loot[0] > 0, "i dał łup bez klikania")
	assert_true(hits[0] + hits[1] > 0, "wieże strzelały")
	assert_true(hits[0] >= 4 * hits[1], "kondensatory zatrzymały prawie wszystkie pociski (%d/%d)" % [hits[0], hits[0] + hits[1]])


func test_training_lines_exist_for_every_encounter_event() -> void:
	var chat := Chatter.new()
	for ev: String in ["plan_upcoming_convoy", "plan_upcoming_raid", "plan_convoy_start", "plan_column_start", "plan_pace_fast", "plan_pace_slow", "plan_behind", "plan_ahead", "plan_window", "plan_tractor_hint", "plan_captured", "plan_partial", "plan_lost", "plan_raid_start", "plan_raid_done", "plan_loot"]:
		var line := chat.line(ev)
		assert_false(line.is_empty(), "kwestia dla %s" % ev)
