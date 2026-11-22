extends RefCounted
## Jeździec do pomiarów ekonomii: przejeżdża całą wyprawę na czystej symulacji (bez scen),
## składając ją tak jak RunController – walka, wyzwania, napady, konwoje, zlecenia, plan
## treningowy z polami bezpiecznymi, boss i test FTP. Moc liczy się względem FTP, więc
## dwóch jeźdźców o różnym FTP jedzie ten sam względny wysiłek.
##
## Jeździec dokładny trzyma cel (±2%), a w jeździe swobodnej jedzie free_ride_pct FTP.
## Jeździec niedbały (sloppy) co pewien czas wypada z widełek (za słabo albo za mocno)
## i odpuszcza część złomu. To nadal autopilot, nie człowiek: kieruje skokami o pas
## (opcjonalnie z dociąganiem gałką do złomu), nie celuje i nie popełnia ludzkich błędów.
##
## UWAGA: kolejność kroków odwzorowuje RunController._ride – przy zmianach w kontrolerze
## trzeba ją tu poprawić, inaczej raport rozjedzie się z grą.

const DT := 1.0 / 20.0

var ftp_w := 200.0
var minutes := 40.0
var seed_value := 1
var plan: WorkoutPlan = null
## "": jazda zwykła, "boss" albo "test" (sesje kampanii).
var campaign_kind := ""
var boss_name := "Machina"
var loadout := Loadout.new()
## Jazda swobodna: moc jako ułamek FTP (cel to 65% FTP, widełki 58–91%).
var free_ride_pct := 0.75
## Czy jeździec zjeżdża na osady (napady).
var take_raids := false
## Dociąganie gałką do złomu leżącego poza środkiem pasa (jak człowiek na gałce).
var fine_steering := true
## Niedbałość: odsetek odcinków 20 s poza widełkami i odsetek odpuszczonego złomu.
var miss_ratio := 0.0
var scrap_skip_ratio := 0.0
## Sama trasa: bez walki, wyzwań, napadów i konwojów (testy porównujące jeźdźców).
var only_track := false

var sim: RunSimulation
var workout: WorkoutRunner
var boss := BossFight.new()
var ramp: RampTest
var autopilot := Autopilot.new()
var _rng := RandomNumberGenerator.new()
var _segment_left := 0.0
var _segment_factor := 1.0
var _convoy_scrap := 0
var _convoy_fuel := 0
var _raid_fuel := 0


func ride() -> Dictionary:
	_rng.seed = seed_value * 7919 + 13
	var duration := minutes * 60.0
	if plan != null:
		duration = plan.total_duration_s()
	sim = RunSimulation.new(duration, seed_value)
	sim.expedition.metrics.ftp_w = ftp_w
	loadout.apply_to(sim)
	sim.lanes.assist_enabled = true
	TerrainCatalog.apply_to(TerrainCatalog.CANYON, sim)
	sim.course_enabled = true
	autopilot.scrap_skip_ratio = scrap_skip_ratio
	_setup()
	var free_target := roundf(ftp_w * 0.65 / 5.0) * 5.0
	var guard := 0
	while not sim.expedition.finished and guard < 2_000_000:
		guard += 1
		_tick(free_target)
	if boss.active and not boss.defeated:
		sim.expedition.add_scrap(boss.partial_scrap(), 1.0, Economy.SRC_BOSS)
	return _result()


func _setup() -> void:
	var c := sim.combat
	c.target_power_w = roundf(ftp_w * 0.65 / 5.0) * 5.0
	c.auto_fire = true
	c.enabled = not only_track
	sim.challenges.enabled = plan == null and not only_track
	sim.challenges.ftp_w = ftp_w
	if plan != null:
		workout = WorkoutRunner.new(plan, ftp_w)
		workout.step_changed.connect(func(index: int, _step: WorkoutStep) -> void:
			sim.set_safe_zone(workout.plan.is_hard_step(index)))
		if campaign_kind == "boss":
			var blocks := plan.hard_blocks()
			var hard_s := 0.0
			for b in blocks:
				hard_s += float(b["end_s"]) - float(b["start_s"])
			boss.setup(sim, boss_name, hard_s, blocks.size())
		elif campaign_kind == "test":
			ramp = RampTest.new(plan, ftp_w)
	sim.raids.enabled = plan == null and not only_track
	sim.raids.ftp_w = ftp_w
	autopilot.take_raids = take_raids
	sim.convoys.enabled = plan == null and c.enabled
	sim.convoys.ftp_w = ftp_w
	sim.convoys.finished.connect(func(_info: Dictionary, result: Dictionary) -> void:
		_convoy_scrap += int(result["scrap"])
		_convoy_fuel += int(result["fuel"]))
	sim.raids.finished.connect(func(_s: Dictionary, _scrap: int, fuel: int, repelled: bool) -> void:
		if not repelled:
			_raid_fuel += fuel)
	sim.contracts.setup(sim.expedition.duration_s / 60.0, ftp_w, seed_value, {
		"combat": c.enabled, "convoys": sim.convoys.enabled, "raids": sim.raids.enabled, "workout": plan != null,
	})


func _tick(free_target: float) -> void:
	var dir := autopilot.decide(sim, DT)
	sim.steer(_fine_steer() if fine_steering and dir == 0 else 0.0)
	if dir != 0:
		sim.request_lane_change(dir)
	if autopilot.wants_boost(sim):
		sim.trigger_boost()
	var t := sim.expedition.elapsed_s
	var target := _target_w(t, free_target)
	var p := _rider_power(t, target, free_target)
	sim.combat.target_power_w = target
	if workout != null:
		sim.combat.target_low_tol = TargetBand.WORKOUT_TOL
		sim.combat.target_high_tol = TargetBand.WORKOUT_TOL
	elif sim.convoys.is_active():
		sim.combat.target_low_tol = sim.convoys.band_low()
		sim.combat.target_high_tol = sim.convoys.band_high()
	elif sim.challenges.is_active() or sim.raids.is_raiding():
		sim.combat.target_low_tol = TargetBand.CHALLENGE_TOL
		sim.combat.target_high_tol = TargetBand.CHALLENGE_TOL
	else:
		sim.combat.target_low_tol = TargetBand.FREE_RIDE_LOW
		sim.combat.target_high_tol = TargetBand.FREE_RIDE_HIGH
	sim.step(DT, p)
	if workout != null:
		workout.step(t, DT, p)
		if boss.active:
			boss.step(DT, workout.is_hard_now(t), TargetBand.is_in_band(p, workout.target_w(t), workout.tol, workout.tol))
		if ramp != null and ramp.step(DT, t, p, sim.expedition.metrics):
			sim.expedition.duration_s = maxf(t + 1.0, workout.plan.total_duration_s())


func _target_w(t: float, free_target: float) -> float:
	if workout != null:
		var w := workout.target_w(t)
		return w if w > 0.0 else free_target
	if sim.convoys.is_active():
		return sim.convoys.target_w()
	if sim.raids.is_raiding():
		return sim.raids.target_w()
	if sim.challenges.is_active():
		return sim.challenges.target_w()
	return free_target


## Moc z nóg: cel z drobną falą, a u niedbałego – co jakiś czas odcinek obok widełek.
func _rider_power(t: float, target: float, free_target: float) -> float:
	_segment_left -= DT
	if _segment_left <= 0.0:
		_segment_left = 20.0
		_segment_factor = 1.0
		if _rng.randf() < miss_ratio:
			_segment_factor = _rng.randf_range(0.78, 0.86) if _rng.randf() < 0.6 else _rng.randf_range(1.12, 1.2)
	var wave := 1.0 + 0.02 * sin(t * TAU / 40.0)
	var want := target
	if sim.convoys.is_active():
		want = autopilot.convoy_power_w(sim, ftp_w)
	elif workout == null and target == free_target:
		want = ftp_w * free_ride_pct
	if ramp != null and not ramp.done:
		# Jak w grze: autopilot „pęka” na teście przy 135% FTP.
		want = minf(want, ftp_w * 1.35)
	return maxf(0.0, want * wave * _segment_factor)


## Gałka: gdy droga wolna, podjeżdża do najbliższego złomu leżącego obok środka pasa.
func _fine_steer() -> float:
	var d := sim.vehicle.distance_m
	var horizon := maxf(18.0, sim.vehicle.speed_mps * 2.2)
	var here := sim.lanes.current_lane()
	if sim.convoys.is_active() or sim.raids.state != RaidDirector.State.IDLE or sim.vehicle.speed_mps < 1.5:
		return 0.0
	# Tylko na czystym odcinku: żadnego wraku przed maską na tym ani sąsiednich pasach.
	for lane in range(maxi(0, here - 1), mini(sim.lanes.lane_count, here + 2)):
		if autopilot._wreck_ahead(sim, lane, d, horizon):
			return 0.0
	for item in sim.items_between(d + 1.0, d + 22.0):
		if not (item.is_scrap() or item.is_fuel() or item.is_crate()) or absi(item.lane - here) > 1:
			continue
		if autopilot.skips(item) or autopilot._wreck_ahead(sim, item.lane, d, horizon):
			continue
		if not _path_clear(sim.lanes.x_m, sim.item_x(item), d - 4.0, item.distance_m + 4.0):
			continue
		var dx := sim.item_x(item) - sim.lanes.x_m
		if absf(dx) < 0.15:
			return 0.0
		return clampf(dx / 1.2, -1.0, 1.0)
	return 0.0


## Czy przejazd w poprzek od x0 do x1 na odcinku [from_d, to_d] omija wszystkie wraki
## (z zapasem: pół szerokości pojazdu + pół wraku + 0,4 m).
func _path_clear(x0: float, x1: float, from_d: float, to_d: float) -> bool:
	var lo := minf(x0, x1)
	var hi := maxf(x0, x1)
	var margin := sim.vehicle_half_width_m + sim.wreck_half_width_m + 0.4
	for w in sim.items_between(from_d, to_d):
		if not w.is_wreck():
			continue
		var wx := sim.item_x(w)
		var gap := 0.0 if wx >= lo and wx <= hi else minf(absf(wx - lo), absf(wx - hi))
		if gap < margin:
			return false
	return true


func _result() -> Dictionary:
	var e := sim.expedition
	var scrap: Dictionary = e.income_scrap.duplicate()
	# Łup z konwojów i napadów idzie bez źródła (dyrektorzy nie są częścią tego zadania).
	var other := int(scrap.get(Economy.SRC_OTHER, 0))
	scrap.erase(Economy.SRC_OTHER)
	if _convoy_scrap > 0:
		scrap[Economy.SRC_CONVOYS] = _convoy_scrap
		other -= _convoy_scrap
	if other > 0:
		scrap[Economy.SRC_RAIDS] = int(scrap.get(Economy.SRC_RAIDS, 0)) + other
	var fuel: Dictionary = e.income_fuel.duplicate()
	var other_fuel := int(fuel.get(Economy.SRC_OTHER, 0))
	fuel.erase(Economy.SRC_OTHER)
	if _convoy_fuel > 0:
		fuel[Economy.SRC_CONVOYS] = _convoy_fuel
	if _raid_fuel > 0:
		fuel[Economy.SRC_RAIDS] = _raid_fuel
	var rest := other_fuel - _convoy_fuel - _raid_fuel
	if rest > 0:
		fuel[Economy.SRC_OTHER] = rest
	return {
		"ftp_w": ftp_w, "minutes": e.elapsed_s / 60.0, "scrap": e.scrap, "fuel": e.fuel,
		"scrap_by": scrap, "fuel_by": fuel, "lost": e.scrap_lost,
		"tss": e.metrics.tss(), "kj": e.energy_j / 1000.0, "if": e.metrics.intensity_factor(),
		"compliance": workout.compliance() if workout != null else -1.0,
		"distance_km": e.distance_m / 1000.0, "boss_defeated": boss.defeated,
		"convoys": e.convoys_captured, "raids": e.raids_done, "contracts": e.contracts_done,
		"crew": e.pedalers_freed,
	}
