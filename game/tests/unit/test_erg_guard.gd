extends TestCase
## Straż ERG: rampa zmian celu, ochrona przed spiralą przy niskiej kadencji, powrót oporu,
## źródła bez kadencji i bez sterowania oporem oraz współpraca z testem narastającym.

const FakeTransport := preload("res://tests/unit/test_websocket_power_source.gd").FakeTransport


func _trainer_guard() -> ErgGuard:
	var g := ErgGuard.new()
	g.smoothing = true
	return g


## Jedzie `seconds` sekund z daną kadencją i mocą (krok 0,1 s).
func _ride(g: ErgGuard, seconds: float, cadence: float, power: float) -> void:
	var steps := roundi(seconds / 0.1)
	for i in steps:
		g.update(0.1, cadence, power)


## Gotowy trenażer w ERG na celu `w`, kolarz kręci równo.
func _steady(w: float) -> ErgGuard:
	var g := _trainer_guard()
	g.update(0.1, 90.0, w)
	g.set_target(w)
	_ride(g, ErgGuard.RAMP_S + 0.5, 90.0, w)
	return g


func test_pad_and_autopilot_are_left_alone() -> void:
	for source: PowerSource in [GamepadPowerSource.new(), ScriptedPowerSource.new()]:
		var g := ErgGuard.new()
		g.configure(source)
		assert_false(g.smoothing, "%s: bez straży" % source.get_label())
		g.set_target(250.0)
		_ride(g, 5.0, 0.0, 0.0)
		assert_near(g.output(), 250.0, 1e-6, "%s: cel bez rampy i ulgi" % source.get_label())
		assert_false(g.is_relieving())
		assert_near(g.relief_s, 0.0, 1e-6)


func test_trainer_source_gets_guard() -> void:
	var g := ErgGuard.new()
	g.configure(WebSocketPowerSource.new("ws://127.0.0.1:9", FakeTransport.new()))
	assert_true(g.smoothing)


func test_ramp_up_and_down_between_steps() -> void:
	var g := _steady(200.0)
	assert_near(g.output(), 200.0, 1e-6)
	g.set_target(300.0)
	assert_near(g.target(), 300.0, 1e-6, "cel planu zmienia się od razu")
	assert_near(g.output(), 200.0, 1.0, "opór startuje z poprzedniego celu")
	_ride(g, ErgGuard.RAMP_S / 2.0, 90.0, 220.0)
	assert_near(g.output(), 250.0, 3.0, "w połowie rampy – w połowie drogi")
	_ride(g, ErgGuard.RAMP_S / 2.0 + 0.1, 90.0, 280.0)
	assert_near(g.output(), 300.0, 1e-6, "po rampie – pełny cel")
	g.set_target(150.0)
	_ride(g, 1.0, 90.0, 280.0)
	assert_between(g.output(), 160.0, 290.0, "w dół też płynnie")
	_ride(g, ErgGuard.RAMP_S, 90.0, 150.0)
	assert_near(g.output(), 150.0, 1e-6)


func test_erg_off_is_immediate() -> void:
	var g := _steady(220.0)
	g.set_target(0.0)
	assert_near(g.output(), 0.0, 1e-6, "wyłączenie ERG bez rampy")
	assert_eq(g.take_command(), 0)


func test_first_target_after_erg_off_starts_from_rider_power() -> void:
	var g := _trainer_guard()
	g.update(0.1, 85.0, 150.0)
	g.set_target(260.0)
	assert_near(g.output(), 150.0, 1.0, "z jazdy bez ERG – od mocy z nóg")
	var g2 := _trainer_guard()
	g2.update(0.1, 0.0, 0.0)
	g2.set_target(200.0)
	assert_near(g2.output(), 100.0, 1.0, "z postoju – od połowy celu, nie od zera")


func test_spiral_relief_after_low_cadence() -> void:
	var g := _steady(250.0)
	var events: Array = []
	g.relief_started.connect(func(stopped: bool) -> void: events.append(stopped))
	_ride(g, ErgGuard.LOW_HOLD_S - 0.3, 45.0, 230.0)
	assert_false(g.is_relieving(), "krótki spadek kadencji – bez reakcji")
	assert_near(g.output(), 250.0, 1e-6)
	_ride(g, 0.5, 45.0, 230.0)
	assert_true(g.is_relieving(), "spirala: opór zdjęty")
	assert_near(g.output(), 250.0 * ErgGuard.RELIEF_FRACTION, 0.5)
	assert_near(g.target(), 250.0, 1e-6, "cel planu bez zmian")
	assert_eq(events, [false])
	assert_eq(g.episodes, 1)
	assert_true(g.relief_s > 0.0)


func test_sagging_power_at_mediocre_cadence_also_triggers() -> void:
	var g := _steady(250.0)
	_ride(g, 3.0, 55.0, 240.0)
	assert_false(g.is_relieving(), "55 obr/min, ale moc trzymana – w porządku")
	_ride(g, ErgGuard.LOW_HOLD_S + 0.2, 55.0, 150.0)
	assert_true(g.is_relieving(), "moc siada przy słabej kadencji – ulga")


func test_relief_never_below_minimum_nor_above_target() -> void:
	var g := _steady(80.0)
	_ride(g, 2.5, 40.0, 60.0)
	assert_near(g.output(), ErgGuard.RELIEF_MIN_W, 0.5, "niski cel: ulga do minimum")
	var g2 := _steady(45.0)
	_ride(g2, 2.5, 40.0, 30.0)
	assert_true(g2.output() <= 45.0 + 1e-6, "ulga nigdy nie podnosi celu")


func test_stop_drops_target_low() -> void:
	var g := _steady(280.0)
	var events: Array = []
	g.relief_started.connect(func(stopped: bool) -> void: events.append(stopped))
	_ride(g, ErgGuard.STOP_HOLD_S + 0.2, 0.0, 0.0)
	assert_eq(g.phase, ErgGuard.Phase.STOPPED)
	assert_near(g.output(), ErgGuard.STOP_W, 1e-6, "postój – lekki opór na ruszenie")
	assert_eq(events, [true])


func test_spiral_then_stop_lowers_further() -> void:
	var g := _steady(280.0)
	_ride(g, 2.5, 40.0, 200.0)
	assert_eq(g.phase, ErgGuard.Phase.RELIEF)
	_ride(g, 1.5, 0.0, 0.0)
	assert_eq(g.phase, ErgGuard.Phase.STOPPED)
	assert_near(g.output(), ErgGuard.STOP_W, 1e-6)
	assert_eq(g.episodes, 1, "to jeden epizod")


func test_recovery_is_smooth_and_returns_to_target() -> void:
	var g := _steady(250.0)
	var ended := [0]
	g.relief_ended.connect(func() -> void: ended[0] += 1)
	_ride(g, 2.5, 40.0, 140.0)
	var relieved := g.output()
	_ride(g, 1.0, 60.0, relieved)
	assert_eq(g.phase, ErgGuard.Phase.RELIEF, "60 obr/min to jeszcze nie powrót")
	_ride(g, 0.2, 80.0, relieved)
	assert_true(g.is_recovering(), "kadencja wróciła – opór zaczyna wracać")
	var last := g.output()
	var t := 0.2
	while t < ErgGuard.RECOVER_S - 0.7:
		_ride(g, 0.5, 85.0, g.output())
		t += 0.5
		assert_true(g.output() >= last - 1e-6, "opór tylko rośnie w czasie powrotu")
		assert_true(g.output() - last < 40.0, "bez skoków")
		last = g.output()
	assert_true(g.output() < 250.0, "jeszcze przed końcem powrotu")
	_ride(g, 1.0, 85.0, g.output())
	assert_eq(g.phase, ErgGuard.Phase.NORMAL)
	assert_near(g.output(), 250.0, 1e-6, "po ~6 s pełny cel planu")
	assert_eq(ended[0], 1)


func test_relapse_during_recovery() -> void:
	var g := _steady(250.0)
	var events: Array[bool] = []
	g.relief_started.connect(func(stopped: bool) -> void: events.append(stopped))
	_ride(g, 2.5, 40.0, 140.0)
	_ride(g, 2.0, 80.0, 180.0)
	assert_true(g.is_recovering())
	_ride(g, ErgGuard.LOW_HOLD_S + 0.2, 45.0, 150.0)
	assert_eq(g.phase, ErgGuard.Phase.RELIEF, "kadencja znów siadła – znowu ulga")
	assert_eq(g.episodes, 2, "nawrót w czasie powrotu to nowy epizod")
	assert_eq(events.size(), 2, "i nowy sygnał (Zębatka, test FTP)")
	# Postój po nawrocie: ten sam epizod, tylko mocniejsze zdjęcie oporu.
	_ride(g, 1.5, 0.0, 0.0)
	assert_eq(g.phase, ErgGuard.Phase.STOPPED)
	assert_eq(g.episodes, 2)
	assert_eq(events, [false, false, true] as Array[bool])


func test_relapse_into_stop_during_recovery_is_new_episode() -> void:
	var g := _steady(250.0)
	_ride(g, 2.5, 40.0, 140.0)
	_ride(g, 1.0, 80.0, 180.0)
	assert_true(g.is_recovering())
	_ride(g, 1.5, 0.0, 0.0)
	assert_eq(g.phase, ErgGuard.Phase.STOPPED)
	assert_eq(g.episodes, 2)


func test_steady_moderate_cadence_ends_relief() -> void:
	# Kolarz po uldze kręci spokojnie 58 obr/min: to już nie spirala, opór musi wrócić do planu.
	var g := _steady(250.0)
	_ride(g, 2.5, 40.0, 140.0)
	assert_eq(g.phase, ErgGuard.Phase.RELIEF)
	_ride(g, ErgGuard.RECOVER_SLOW_S - 0.5, 58.0, g.output())
	assert_eq(g.phase, ErgGuard.Phase.RELIEF, "jeszcze chwilę czekamy")
	_ride(g, 1.0, 58.0, g.output())
	assert_true(g.is_recovering(), "stałe 58 obr/min – opór zaczyna wracać")
	_ride(g, ErgGuard.RECOVER_S + 0.5, 58.0, 250.0)
	assert_eq(g.phase, ErgGuard.Phase.NORMAL)
	assert_near(g.output(), 250.0, 1e-6)


func test_steady_moderate_cadence_ends_stop() -> void:
	var g := _steady(250.0)
	_ride(g, 1.5, 0.0, 0.0)
	assert_eq(g.phase, ErgGuard.Phase.STOPPED)
	_ride(g, ErgGuard.RECOVER_SLOW_S + 0.2, 56.0, 40.0)
	assert_true(g.is_recovering(), "po postoju (np. picie) wystarczy spokojnie kręcić")


func test_target_jump_gives_sag_grace() -> void:
	# Skok celu 150 -> 350 W przy 57 obr/min: moc trenażera chwilę zostaje za rampą – to nie spirala.
	var g := _steady(150.0)
	g.set_target(350.0)
	var t := 0.0
	while t < ErgGuard.SAG_GRACE_S - 0.2:
		_ride(g, 0.1, 57.0, minf(150.0 + t * 30.0, 350.0))
		t += 0.1
	assert_false(g.is_relieving(), "bez fałszywej ulgi na starcie interwału")
	# Po okresie łaski słaba moc przy słabej kadencji znów jest sygnałem spirali.
	_ride(g, ErgGuard.LOW_HOLD_S + 0.5, 57.0, 180.0)
	assert_true(g.is_relieving())


func test_source_without_cadence_keeps_protection_off() -> void:
	var g := _trainer_guard()
	g.update(0.1, 0.0, 200.0)
	g.set_target(200.0)
	_ride(g, 10.0, 0.0, 120.0)
	assert_false(g.is_armed(), "trenażer bez kadencji – ochrona wyłączona")
	assert_false(g.is_relieving())
	assert_near(g.output(), 200.0, 1e-6, "rampa działa dalej, ulgi brak")


func test_relief_resets_when_erg_switches_off() -> void:
	var g := _steady(250.0)
	_ride(g, 2.5, 40.0, 140.0)
	assert_true(g.is_relieving())
	g.set_target(0.0)
	assert_false(g.is_relieving())
	_ride(g, 5.0, 0.0, 0.0)
	assert_false(g.is_relieving(), "bez ERG nie ma czego zdejmować")
	g.set_target(200.0)
	assert_true(g.output() > 0.0)


func test_commands_are_rate_limited() -> void:
	var g := _trainer_guard()
	g.update(0.1, 90.0, 200.0)
	g.set_target(200.0)
	assert_eq(g.take_command(), 200, "pierwszy cel od razu")
	g.set_target(300.0)
	var sent: Array[int] = []
	for i in 60:
		g.update(0.05, 90.0, 250.0)
		var c := g.take_command()
		if c >= 0:
			sent.append(c)
	assert_true(sent.size() >= 4 and sent.size() <= 7, "co 0,5 s, nie co klatkę: %s" % str(sent))
	assert_eq(sent[sent.size() - 1], 300, "na końcu dokładny cel planu")
	assert_eq(g.take_command(), -1, "bez zmian – bez komend")
	g.set_target(0.0)
	assert_eq(g.take_command(), 0, "wyłączenie od razu, mimo limitu")


func test_guard_drives_trainer_through_bridge_protocol() -> void:
	var fake := FakeTransport.new()
	var s := WebSocketPowerSource.new("ws://127.0.0.1:9", fake)
	s.use_real_clock = false
	s.update(0.0)
	fake.state = WebSocketPeer.STATE_OPEN
	s.update(0.0)
	var g := ErgGuard.new()
	g.configure(s)
	g.update(0.1, 90.0, 220.0)
	g.set_target(220.0)
	s.set_erg_target(float(g.take_command()))
	_ride(g, 3.0, 90.0, 220.0)
	_ride(g, 2.5, 30.0, 150.0)
	var c := g.take_command()
	assert_true(c > 0 and c < 220, "zdjęty opór trafia do mostka: %d" % c)
	s.set_erg_target(float(c))
	var last: Dictionary = JSON.parse_string(fake.sent[fake.sent.size() - 1])
	assert_eq(str(last["cmd"]), "erg")
	assert_eq(int(last["watts"]), roundi(220.0 * ErgGuard.RELIEF_FRACTION))


# --- Test narastający (Rytuał Progu) ------------------------------------------------

## Kolarz w ERG: trzyma wysyłany cel, dopóki mieści się w jego możliwościach; powyżej –
## kadencja siada (spirala). Zwraca [koniec testu w s albo -1, czas przekroczenia możliwości].
## `dips` – lista par [początek s, czas trwania s] chwilowych zachwiań kadencji.
func _ramp_with_guard(capacity_w: float, dips: Array = []) -> Array:
	var ftp := 250.0
	var plan := CampaignCatalog.ramp_test_plan()
	var ramp := RampTest.new(plan, ftp)
	var metrics := TrainingMetrics.new(ftp)
	var g := _trainer_guard()
	var on_relief := func(_stopped: bool) -> void: ramp.note_erg_relief(g.episodes)
	g.relief_started.connect(on_relief)
	var ended_at := -1.0
	var cadence := 90.0
	var sent := 0.0
	var dt := 0.1
	var t := 0.0
	var over_at := -1.0
	g.update(dt, cadence, 0.0)
	while t < 3000.0:
		var target := plan.target_watts_at(t, ftp)
		g.set_target(target)
		var c := g.take_command()
		if c >= 0:
			sent = float(c)
		var dipping := false
		for d: Array in dips:
			if t >= float(d[0]) and t < float(d[0]) + float(d[1]):
				dipping = true
		if sent > capacity_w or dipping:
			if over_at < 0.0 and sent > capacity_w:
				over_at = t
			cadence = maxf(cadence - 12.0 * dt, 35.0)
		else:
			cadence = minf(cadence + 25.0 * dt, 90.0)
		# Przy słabej kadencji kolarz nie dowozi nawet tego, co zadaje trenażer.
		var power := minf(sent, capacity_w) * (0.75 if cadence < 60.0 else 1.0)
		metrics.tick(dt, power)
		g.update(dt, cadence, power)
		if ramp.step(dt, t, power, metrics, g.excuses_shortfall(power)):
			ended_at = t
			break
		t += dt
	# Rozpinamy połączenie, bo lambda trzyma g (cykl RefCounted).
	g.relief_started.disconnect(on_relief)
	return [ended_at, over_at, ramp]


func test_ramp_test_still_ends_when_rider_cracks() -> void:
	var r := _ramp_with_guard(320.0)
	var ended: float = r[0]
	var over: float = r[1]
	assert_true(ended > 0.0, "test kończy się sam mimo straży ERG")
	assert_between(ended - over, 3.0, 40.0, "koniec niedługo po przekroczeniu możliwości (%.1f s)" % (ended - over))
	var ramp: RampTest = r[2]
	assert_true(ramp.result_ftp_w > 0.0, "wynik ważny")
	assert_true(ramp.erg_reliefs >= 1, "straż zadziałała: %d" % ramp.erg_reliefs)


func test_brief_cadence_dip_does_not_end_ramp_test() -> void:
	# Chwilowe zachwianie na stopniu, który kolarz trzyma: straż zdejmuje opór i go oddaje,
	# a test biegnie dalej (kończy się dopiero przy prawdziwym limicie).
	var plan := CampaignCatalog.ramp_test_plan()
	var dip_at := plan.steps[0].duration_s + 90.0
	var r := _ramp_with_guard(360.0, [[dip_at, 4.0]])
	var ended: float = r[0]
	var over: float = r[1]
	var ramp: RampTest = r[2]
	assert_true(ramp.erg_reliefs >= 1, "zachwianie dało ulgę")
	assert_true(ended > over and over > dip_at + 30.0, "zachwianie nie kończy testu (koniec %.0f s, limit %.0f s, zachwianie %.0f s)" % [ended, over, dip_at])


func test_two_brief_dips_far_from_limit_do_not_end_ramp_test() -> void:
	# Kolarz dużo mocniejszy od planu: dwa zachwiania (picie, wstanie z siodła) na stopniach 2 i 5.
	var plan := CampaignCatalog.ramp_test_plan()
	var step_start := func(n: int) -> float:
		var s := 0.0
		for k in n:
			s += plan.steps[k].duration_s
		return s
	var dip2: float = step_start.call(2) + 20.0
	var dip5: float = step_start.call(5) + 20.0
	var r := _ramp_with_guard(400.0, [[dip2, 4.0], [dip5, 4.0]])
	var ended: float = r[0]
	var over: float = r[1]
	var ramp: RampTest = r[2]
	assert_true(ramp.erg_reliefs >= 2, "oba zachwiania dały ulgę: %d" % ramp.erg_reliefs)
	assert_true(ended > over and over > dip5 + 60.0, "test kończy dopiero prawdziwy limit (koniec %.0f s, limit %.0f s)" % [ended, over])
	assert_true(ramp.result_ftp_w > 0.0, "wynik ważny")


func test_ramp_test_strikes_reset_after_clean_minute() -> void:
	var plan := CampaignCatalog.ramp_test_plan()
	var ramp := RampTest.new(plan, 250.0)
	var metrics := TrainingMetrics.new(250.0)
	var t := plan.steps[0].duration_s + 1.0
	assert_false(ramp.step(0.1, t, plan.target_watts_at(t, 250.0), metrics))
	ramp.note_erg_relief(1)
	for i in roundi(RampTest.CLEAN_RESET_S / 0.1) + 5:
		t += 0.1
		assert_false(ramp.step(0.1, t, plan.target_watts_at(t, 250.0), metrics))
	ramp.note_erg_relief(2)
	assert_eq(ramp.erg_strikes, 1, "minuta czystej jazdy w celu kasuje poprzednie zachwianie")
	assert_false(ramp.step(0.1, t + 0.1, plan.target_watts_at(t + 0.1, 250.0), metrics), "test biegnie dalej")
	ramp.note_erg_relief(3)
	assert_true(ramp.step(0.1, t + 0.2, plan.target_watts_at(t + 0.2, 250.0), metrics), "dwie spirale tuż po sobie = koniec")


func test_ramp_test_counts_reliefs_only_on_steps() -> void:
	var plan := CampaignCatalog.ramp_test_plan()
	var ramp := RampTest.new(plan, 250.0)
	var metrics := TrainingMetrics.new(250.0)
	ramp.note_erg_relief(1)
	ramp.note_erg_relief(2)
	assert_eq(ramp.erg_reliefs, 0, "ulga w rozgrzewce się nie liczy")
	var t := plan.steps[0].duration_s + 5.0
	var target := plan.target_watts_at(t, 250.0)
	assert_false(ramp.step(0.1, t, target, metrics))
	ramp.note_erg_relief(3)
	ramp.note_erg_relief(3)
	assert_eq(ramp.erg_reliefs, 1, "ulga -> postój to jeden epizod")
	assert_false(ramp.step(0.1, t + 0.1, target, metrics), "pierwsza ulga gratis")
	# Licznik porażki stoi, gdy straż usprawiedliwia niższą moc.
	for i in 200:
		assert_false(ramp.step(0.1, t + 0.2 + i * 0.1, target * 0.5, metrics, true), "usprawiedliwiony spadek")
	ramp.note_erg_relief(4)
	assert_true(ramp.step(0.1, t + 30.0, target, metrics), "druga spirala na stopniach = koniec testu")
