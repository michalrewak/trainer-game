class_name PlanEncounters
extends RefCounted
## Starcia w treningu (docs/swiat.md, filar 6): plan jest rozkładem jazdy, a konwoje i napady
## są tylko otoczką jego odcinków. Nic tu nie dokłada wysiłku ponad plan:
##
## - ciężki interwał (albo seria krótkich interwałów z krótkim oddechem, np. 30/15, nad-i-pod
##   progiem) to POŚCIG ZA KONWOJEM: kolumna jedzie rytmem planu – gdy cel rośnie, Baron
##   pogania, gdy spada, każe hamować. Kto trzyma widełki planu, ten jedzie przy sprzęgu;
##   za słabo – konwój odjeżdża, za mocno – przelatujesz sprzęg;
## - co drugi równy, ciężki interwał to NAPAD NA OSADĘ leżącą na trasie: podjazd pod ostrzałem
##   (pociski zatrzymują kondensatory ładowane trzymaniem mocy), brama, plądrowanie;
## - długi równy odcinek w tempie (od 75% FTP, od 5 min) to JAZDA W KOLUMNIE: ten sam konwój,
##   tylko spokojniej;
## - regeneracja po starciu to odjazd konwoju i zbieranie łupu albo dowiezienie przyczepy.
##
## Starcie zaczyna się i kończy razem z odcinkiem planu (długie odcinki dzielone są na rundy
## po kilka minut, cięte na granicach kroków). Wynik zależy od czasu w widełkach planu;
## kierowanie i strzelanie są opcjonalne i dają tylko lepszy łup. Plan, ERG i metryki
## treningowe nie wiedzą o starciach – ta klasa niczego nie zmienia w celu mocy.
## Sesje z bossem i test FTP nie mają dodatkowych starć (allowed_for_campaign).

signal upcoming(encounter: Dictionary, in_s: float)
signal started(encounter: Dictionary)
signal ended(encounter: Dictionary, result: Dictionary)

enum Kind { CONVOY, RAID }

## Ciężkie bloki przedzielone najwyżej takim oddechem są jedną serią (np. 30/15, 1/1).
const MERGE_GAP_S := 60.0
## Krótsze serie zostają zwykłą burzą piaskową – na starcie za mało czasu.
const MIN_SPAN_S := 90.0
## Dłuższe serie dzielone są na rundy (każda to osobny konwój albo osada).
const MAX_ROUND_S := 360.0
## Cięcie rundy przesuwa się najwyżej o tyle do najbliższej granicy kroków planu.
const SNAP_S := 75.0
## Napad wymaga równego celu i dość czasu na podjazd, bramę i plądrowanie.
const RAID_MIN_S := 120.0
## Równe odcinki w tempie: jazda w kolumnie.
const TEMPO_FRACTION := 0.75
const TEMPO_MIN_S := 300.0
## Krok o innym celu niż reszta rundy (o więcej niż tyle) = runda „zmienna” (zawsze konwój).
const VARY_TOL := 0.03
## Zapowiedź przed starciem i czas na łup po nim.
const ANNOUNCE_S := 15.0
const LOOT_MAX_S := 40.0
## Starcie nie rusza, jeśli do końca odcinka zostało mniej (np. po pauzie w środku).
const MIN_START_LEFT_S := 30.0

var plan: WorkoutPlan
var ftp_w := 200.0
var tol := TargetBand.WORKOUT_TOL
var schedule: Array[Dictionary] = []
var active: Dictionary = {}
var results: Array[Dictionary] = []

var _sim_ref: WeakRef
var _next_index := 0
var _announced := false


## Czy sesja kampanii dopuszcza starcia: boss i test FTP mają własną rozgrywkę.
static func allowed_for_campaign(kind: int) -> bool:
	return kind == CampaignCatalog.Kind.RIDE


func setup(sim: RunSimulation, p_plan: WorkoutPlan, p_ftp_w: float, p_tol: float, allow_convoy: bool = true, allow_raid: bool = true) -> void:
	_sim_ref = weakref(sim)
	plan = p_plan
	ftp_w = p_ftp_w
	tol = p_tol
	schedule = build(plan, allow_convoy, allow_raid)
	active = {}
	results.clear()
	_next_index = 0
	_announced = false


func is_active() -> bool:
	return not active.is_empty()


func active_kind() -> int:
	return int(active.get("kind", -1))


func has_kind(kind: int) -> bool:
	for e in schedule:
		if int(e["kind"]) == kind:
			return true
	return false


## Pole bezpieczne przez całe starcie na ciężkim odcinku (także w krótkich oddechach serii):
## bez wraków i zwykłych gangów – można tylko pedałować.
func wants_safe_zone() -> bool:
	return is_active() and not bool(active.get("column", false))


func time_left_s() -> float:
	var sim := _sim()
	if not is_active() or sim == null:
		return 0.0
	return maxf(0.0, float(active["end_s"]) - sim.expedition.elapsed_s)


## Cel planu w chwili t – liczony tak samo jak w WorkoutRunner (to ta sama liczba).
func target_w(t: float) -> float:
	return roundf(plan.target_watts_at(t, ftp_w))


## Następne starcie, które jeszcze się nie zaczęło (albo {}).
func next_encounter() -> Dictionary:
	return schedule[_next_index] if _next_index < schedule.size() else {}


func step(_delta: float) -> void:
	var sim := _sim()
	if sim == null or plan == null:
		return
	var t := sim.expedition.elapsed_s
	if is_active():
		if t >= float(active["end_s"]) - 1e-6 or sim.expedition.finished:
			_finish(sim)
		else:
			_feed(sim, t)
	if is_active() or sim.expedition.finished:
		return
	# Starcia, których czas minął (np. pauza w złym miejscu), przepadają bez kary.
	while _next_index < schedule.size() and float(schedule[_next_index]["end_s"]) - t < MIN_START_LEFT_S:
		_next_index += 1
		_announced = false
	if _next_index >= schedule.size():
		return
	var enc := schedule[_next_index]
	var start := float(enc["start_s"])
	if not _announced and t >= start - ANNOUNCE_S and t < start:
		_announced = true
		upcoming.emit(enc, start - t)
	if t >= start:
		_next_index += 1
		_announced = false
		_start(sim, enc, t)


func _start(sim: RunSimulation, enc: Dictionary, t: float) -> void:
	# Łup z poprzedniego napadu dowieziony, zanim ruszy kolejna runda.
	if sim.raids.state != RaidDirector.State.IDLE:
		sim.raids.end_planned(0.0)
	var span := float(enc["end_s"]) - t
	var ok := false
	if int(enc["kind"]) == Kind.RAID:
		ok = sim.raids.start_planned(raid_tier(span), span, target_w(t), tol)
	else:
		ok = sim.convoys.start_planned(span, target_w(t), tol, bool(enc["column"]))
	if not ok:
		return
	active = enc.duplicate()
	_feed(sim, t)
	started.emit(active)


## Bieżący cel planu dla dyrektora starcia (i zapowiedź zmiany tempa na następnym kroku).
func _feed(sim: RunSimulation, t: float) -> void:
	var w := target_w(t)
	if active_kind() == Kind.RAID:
		sim.raids.plan_target_w = w
		return
	var i := plan.step_index_at(t)
	var left := plan.time_left_in_step_s(t)
	var next_w := 0.0
	if i >= 0 and i + 1 < plan.steps.size() and t + left < float(active["end_s"]) - 0.5:
		next_w = roundf(plan.steps[i + 1].target_fraction_at(0.0) * ftp_w)
	sim.convoys.plan_update(w, next_w, left)


func _finish(sim: RunSimulation) -> void:
	var enc := active
	active = {}
	var result: Dictionary = {}
	if int(enc["kind"]) == Kind.RAID:
		var escape := 0.0 if sim.expedition.finished else float(enc.get("loot_s", 0.0))
		result = {"hold": sim.raids.hold_ratio(), "gate_shot": sim.raids.gate_shot}
		sim.raids.end_planned(escape)
	else:
		result = sim.convoys.finish_planned()
	result["kind"] = enc["kind"]
	results.append(result)
	ended.emit(enc, result)


## Poziom osady od długości odcinka: dłuższy interwał, bogatsza i lepiej broniona osada.
static func raid_tier(span_s: float) -> int:
	if span_s < 150.0:
		return 0
	if span_s < 240.0:
		return 1
	return 2


# --- Rozkład starć z planu --------------------------------------------------------

## Lista starć: {"kind", "start_s", "end_s", "column", "varying", "index", "loot_s"}.
static func build(p_plan: WorkoutPlan, allow_convoy: bool = true, allow_raid: bool = true) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if p_plan == null or p_plan.is_empty() or not (allow_convoy or allow_raid):
		return out
	var hard_rounds := 0
	for s in _action_sets(p_plan):
		for r in _split(p_plan, s):
			var span := float(r["end_s"]) - float(r["start_s"])
			var varying := _varies(p_plan, float(r["start_s"]), float(r["end_s"]))
			var column := bool(s["column"])
			var kind := Kind.CONVOY
			if not column:
				var raid_ok := allow_raid and not varying and span >= RAID_MIN_S
				if raid_ok and (hard_rounds % 2 == 1 or not allow_convoy):
					kind = Kind.RAID
				elif not allow_convoy:
					continue
				hard_rounds += 1
			elif not allow_convoy:
				continue
			out.append({"kind": kind, "start_s": float(r["start_s"]), "end_s": float(r["end_s"]), "column": column, "varying": varying, "index": out.size()})
	# Czas na łup po starciu: do następnego starcia albo ciężkiego kroku, najwyżej LOOT_MAX_S.
	for i in out.size():
		var end := float(out[i]["end_s"])
		var limit := p_plan.total_duration_s()
		if i + 1 < out.size():
			limit = minf(limit, float(out[i + 1]["start_s"]))
		for k in p_plan.steps.size():
			if p_plan.step_start_s(k) >= end - 0.01 and p_plan.is_hard_step(k):
				limit = minf(limit, p_plan.step_start_s(k))
				break
		out[i]["loot_s"] = clampf(limit - end - 2.0, 0.0, LOOT_MAX_S)
	return out


## Krok, który robi „akcję”: ciężki albo długi równy w tempie (bez rozgrzewki i schłodzenia).
static func _is_tempo(s: WorkoutStep) -> bool:
	if s.kind in [WorkoutStep.Kind.WARMUP, WorkoutStep.Kind.COOLDOWN, WorkoutStep.Kind.FREERIDE, WorkoutStep.Kind.RECOVERY]:
		return false
	return s.average_fraction() >= TEMPO_FRACTION - 1e-9 and s.duration_s >= TEMPO_MIN_S


## Serie akcji: ciągi kroków ciężkich i w tempie, połączone przez krótkie oddechy.
## Każda: {"start_s", "end_s", "column"} – column = bez ani jednego ciężkiego kroku.
static func _action_sets(p_plan: WorkoutPlan) -> Array[Dictionary]:
	var sets: Array[Dictionary] = []
	var start := 0.0
	for i in p_plan.steps.size():
		var s := p_plan.steps[i]
		var end := start + s.duration_s
		var hard := p_plan.is_hard_step(i)
		if hard or _is_tempo(s):
			var merge := not sets.is_empty() and start - float(sets[-1]["end_s"]) <= (MERGE_GAP_S + 1e-6 if hard and not bool(sets[-1]["column"]) else 1e-6)
			if merge:
				sets[-1]["end_s"] = end
				if hard:
					sets[-1]["column"] = false
			else:
				sets.append({"start_s": start, "end_s": end, "column": not hard})
		start = end
	var kept: Array[Dictionary] = []
	for s in sets:
		if float(s["end_s"]) - float(s["start_s"]) >= MIN_SPAN_S - 1e-6:
			kept.append(s)
	return kept


## Dzieli długą serię na równe rundy, cięte na granicach kroków (najchętniej tuż przed
## ciężkim krokiem, żeby runda zaczynała się od natarcia).
static func _split(p_plan: WorkoutPlan, s: Dictionary) -> Array[Dictionary]:
	var a := float(s["start_s"])
	var b := float(s["end_s"])
	var n := ceili((b - a) / MAX_ROUND_S - 1e-6)
	var out: Array[Dictionary] = []
	if n <= 1:
		out.append({"start_s": a, "end_s": b})
		return out
	var bounds: Array[float] = []
	var hard_bounds: Array[float] = []
	for i in p_plan.steps.size():
		var at := p_plan.step_start_s(i)
		if at > a + 1e-6 and at < b - 1e-6:
			bounds.append(at)
			if p_plan.is_hard_step(i) and not p_plan.is_hard_step(i - 1):
				hard_bounds.append(at)
	var cuts: Array[float] = [a]
	for k in range(1, n):
		var ideal := a + (b - a) * k / n
		var cut := _nearest(hard_bounds, ideal)
		if absf(cut - ideal) > SNAP_S:
			cut = _nearest(bounds, ideal)
		if absf(cut - ideal) > SNAP_S or cut - cuts[-1] < MIN_SPAN_S or b - cut < MIN_SPAN_S:
			cut = ideal
		cuts.append(cut)
	cuts.append(b)
	for k in range(cuts.size() - 1):
		out.append({"start_s": cuts[k], "end_s": cuts[k + 1]})
	return out


static func _nearest(values: Array[float], x: float) -> float:
	var best := INF
	for v in values:
		if absf(v - x) < absf(best - x):
			best = v
	return best


## Czy cel planu zmienia się w rundzie (seria krótkich interwałów, nad-i-pod, rampa).
static func _varies(p_plan: WorkoutPlan, a: float, b: float) -> bool:
	var ref := -1.0
	for i in p_plan.steps.size():
		var s0 := p_plan.step_start_s(i)
		var s1 := s0 + p_plan.steps[i].duration_s
		if s1 <= a + 1e-6 or s0 >= b - 1e-6:
			continue
		var st := p_plan.steps[i]
		if st.is_ramp() and absf(st.power_end - st.power_start) > VARY_TOL:
			return true
		if ref < 0.0:
			ref = st.power_start
		elif absf(st.power_start - ref) > VARY_TOL:
			return true
	return false


func _sim() -> RunSimulation:
	return _sim_ref.get_ref() as RunSimulation if _sim_ref != null else null
