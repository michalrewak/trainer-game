extends TestCase
## Ekonomia: dochód z względnego wysiłku (procent FTP, widełki, TSS), nie z bezwzględnych watów.
## Krótkie przejazdy jeźdźcem z raportu ekonomii (tests/economy/economy_rider.gd).

const Rider := preload("res://tests/economy/economy_rider.gd")


func _ride(ftp: float, minutes: float, configure: Callable = Callable()) -> Dictionary:
	var r: Variant = Rider.new()
	r.ftp_w = ftp
	r.minutes = minutes
	r.seed_value = 7
	if configure.is_valid():
		configure.call(r)
	return r.ride()


# --- Rewir według rangi -------------------------------------------------------------

func test_distance_scale_follows_speed_at_the_same_share_of_ftp() -> void:
	assert_near(Economy.distance_scale(Economy.REFERENCE_FTP_W), 1.0, 1e-6, "FTP odniesienia: trasa bez zmian")
	assert_true(Economy.distance_scale(150.0) < 1.0, "słabszy: gęściej")
	assert_true(Economy.distance_scale(300.0) > 1.0, "silniejszy: rzadziej")
	var flat := Economy.distance_scale(300.0) / Economy.distance_scale(150.0)
	var climb := Economy.distance_scale(300.0, 0.06) / Economy.distance_scale(150.0, 0.06)
	assert_true(climb > flat * 1.3, "pod górę różnica prędkości jest większa (%.2f > %.2f)" % [climb, flat])


func test_same_relative_effort_gives_similar_track_income() -> void:
	var setup := func(r: Variant) -> void:
		r.only_track = true
		r.free_ride_pct = 0.8
	var weak := _ride(150.0, 12.0, setup)
	var strong := _ride(300.0, 12.0, setup)
	var ratio := float(strong["scrap"]) / maxf(1.0, float(weak["scrap"]))
	assert_true(ratio > 0.8 and ratio < 1.25, "FTP 300 / FTP 150 przy 80%% FTP: %.2f (%d / %d)" % [ratio, int(strong["scrap"]), int(weak["scrap"])])
	assert_true(float(strong["distance_km"]) > float(weak["distance_km"]) * 1.15, "silniejszy nadal jedzie dalej – waty to status")


func test_weak_rider_does_not_stall_on_a_climb() -> void:
	var v := VehicleModel.new()
	v.grade = 0.06
	for i in 1200:
		v.step(1.0 / 60.0, 90.0)
	assert_true(v.speed_mps > 1.0, "90 W na 6%% jedzie, choć powoli (%.2f m/s)" % v.speed_mps)


# --- Fracht ---------------------------------------------------------------------------

func test_fracht_pays_for_band_tss_times_punctuality() -> void:
	var e := Expedition.new(3600.0)
	e.metrics.ftp_w = 200.0
	e.track_band(3600.0, 200.0, true)
	assert_near(e.band_tss, 100.0, 0.01, "godzina na FTP w widełkach = 100 TSS")
	assert_eq(e.pay_fracht(), roundi(100.0 * Economy.FRACHT_PER_TSS))
	assert_eq(e.pay_fracht(), 0, "fracht płaci się raz")
	var half := Expedition.new(3600.0)
	half.metrics.ftp_w = 200.0
	half.track_band(1800.0, 200.0, true)
	half.track_band(1800.0, 200.0, false)
	assert_eq(half.pay_fracht(), roundi(50.0 * Economy.FRACHT_PER_TSS * 0.5), "połowa w widełkach: połowa punktów × punktualność 50%")
	var over := Expedition.new(3600.0)
	over.metrics.ftp_w = 200.0
	over.track_band(3600.0, 130.0, true)
	assert_true(Economy.fracht(over.band_tss, 1.0) < Economy.fracht(e.band_tss, 1.0), "lżejszy cel płaci mniej (stawka jak TSS)")


func test_fracht_is_paid_on_arrival_not_when_run_is_cut_short() -> void:
	var sim := RunSimulation.new(30.0, 3)
	sim.expedition.metrics.ftp_w = 200.0
	sim.generator.wrecks_enabled = false
	sim.combat.enabled = false
	sim.combat.target_power_w = 150.0
	for i in 20 * 25:
		sim.step(1.0 / 20.0, 150.0)
	assert_eq(sim.expedition.fracht, 0, "przed końcem kursu nic")
	for i in 20 * 10:
		sim.step(1.0 / 20.0, 150.0)
	assert_true(sim.expedition.finished)
	assert_true(sim.expedition.fracht > 0, "wjazd do osady: fracht wypłacony")
	assert_eq(int(sim.expedition.income_scrap.get(Economy.SRC_FRACHT, 0)), sim.expedition.fracht)
	assert_eq(int(sim.expedition.to_summary(true)["fracht"]), sim.expedition.fracht)


func test_accurate_training_pays_clearly_more_than_sloppy() -> void:
	var plan_setup := func(sloppy: bool) -> Callable:
		return func(r: Variant) -> void:
			r.plan = CampaignCatalog.plan("prog", 5, true)
			r.campaign_kind = "boss"
			if sloppy:
				r.miss_ratio = 0.35
				r.scrap_skip_ratio = 0.5
	var good := _ride(200.0, 0.0, plan_setup.call(false))
	var bad := _ride(200.0, 0.0, plan_setup.call(true))
	var ratio := float(good["scrap"]) / maxf(1.0, float(bad["scrap"]))
	assert_true(ratio >= 1.3, "boss krótki: dokładnie / niedbale = %.2f (%d / %d)" % [ratio, int(good["scrap"]), int(bad["scrap"])])
	assert_true(float(good["compliance"]) > float(bad["compliance"]) + 0.2)


# --- Ceny ---------------------------------------------------------------------------

func test_prices_rise_with_level_and_every_module_is_reachable() -> void:
	for id in UpgradeCatalog.ORDER:
		var prev := 0
		for lvl in UpgradeCatalog.max_level(id):
			var c := UpgradeCatalog.next_cost(id, lvl)
			assert_true(int(c["scrap"]) > prev, "%s poz. %d droższy od poprzedniego" % [id, lvl + 1])
			assert_true(int(c["fuel"]) >= 0)
			prev = int(c["scrap"])
		assert_eq(UpgradeCatalog.level_cap(id, UpgradeCatalog.max_level(UpgradeCatalog.CHASSIS)), UpgradeCatalog.max_level(id), "%s osiągalny do maksimum na największym podwoziu" % id)
		assert_true(UpgradeCatalog.level_cap(id, 0) >= 1, "%s: pierwszy poziom już na buggy" % id)


func test_work_requirement_is_relative_to_ftp() -> void:
	var at200 := UpgradeCatalog.required_kj(UpgradeCatalog.CHASSIS, 0, 200.0)
	var at300 := UpgradeCatalog.required_kj(UpgradeCatalog.CHASSIS, 0, 300.0)
	assert_true(at200 > 0)
	assert_near(float(at300) / float(at200), 1.5, 0.01, "silniejszy wykręca więcej kJ, ale tyle samo godzin")
	assert_near(float(at200), UpgradeCatalog.required_ftp_hours(UpgradeCatalog.CHASSIS, 0) * 200.0 * 3.6, 10.0)
	assert_true(UpgradeCatalog.required_kj(UpgradeCatalog.CHASSIS, 1, 200.0) > at200)
	assert_eq(UpgradeCatalog.required_kj(UpgradeCatalog.GENERATOR, 0, 200.0), 0, "moduły bez wymagania pracy")


func test_first_upgrade_after_first_short_ride() -> void:
	var cheapest := 1 << 30
	for id in UpgradeCatalog.ORDER:
		cheapest = mini(cheapest, int(UpgradeCatalog.next_cost(id, 0)["scrap"]))
	var weak := _ride(150.0, 15.0)
	assert_true(int(weak["scrap"]) >= cheapest, "15 min na FTP 150: %d złomu, najtańszy moduł %d" % [int(weak["scrap"]), cheapest])


func test_full_build_takes_tens_of_hours() -> void:
	var total := 0
	for id in UpgradeCatalog.ORDER:
		for lvl in UpgradeCatalog.max_level(id):
			total += int(UpgradeCatalog.next_cost(id, lvl)["scrap"])
	var full_setup := func(r: Variant) -> void:
		var maxed := {}
		for id in UpgradeCatalog.ORDER:
			maxed[id] = UpgradeCatalog.max_level(id)
		r.loadout = Loadout.new(maxed)
		r.loadout.crew = r.loadout.crew_seats()
	# Dolne oszacowanie: nawet zarabiając cały czas jak pełna rozbudowa.
	var full := _ride(200.0, 15.0, full_setup)
	var hours := float(total) / (float(full["scrap"]) * 4.0)
	assert_true(hours >= 15.0, "pełna rozbudowa ≥ 15 h nawet przy dochodzie maszyny (%.1f h, %d złomu)" % [hours, total])
	var chassis_h := UpgradeCatalog.required_ftp_hours(UpgradeCatalog.CHASSIS, 1) / 0.75
	assert_true(chassis_h >= 12.0, "trzecia oś wymaga kilkunastu godzin pracy (%.1f h na 75%% FTP)" % chassis_h)


# --- Zlecenia i straty -----------------------------------------------------------------

func test_speed_contract_and_rewards_scale_with_ftp_and_time() -> void:
	assert_near(Economy.speed_goal_kmh(200.0), 45.0, 1.0, "FTP 200: jak dawniej ok. 45 km/h")
	assert_true(Economy.speed_goal_kmh(150.0) < Economy.speed_goal_kmh(300.0))
	assert_true(Economy.contract_reward(40.0) > Economy.contract_reward(15.0))
	assert_eq(Economy.contract_reward(2.0), Economy.CONTRACT_MIN)
	assert_eq(Economy.contract_reward(600.0), Economy.CONTRACT_MAX)
	var found := false
	for s in 30:
		var board := ContractBoard.new()
		board.setup(30.0, 300.0, s, {})
		for c in board.contracts:
			if int(c["kind"]) == ContractBoard.Kind.SPEED:
				found = true
				assert_near(float(c["goal"]), Economy.speed_goal_kmh(300.0), 0.01)
	assert_true(found, "zlecenie prędkości trafia się w losowaniu")


func test_single_loss_is_capped() -> void:
	var e := Expedition.new(600.0)
	e.add_scrap(10000)
	assert_eq(e.lose_scrap_on_hit(), Economy.LOSS_CAP_HIT, "zderzenie: najwyżej tyle")
	assert_eq(e.lose_scrap_to_raid(), Economy.LOSS_CAP_RAID)
	assert_eq(e.lose_scrap_to_shell(), Economy.LOSS_CAP_SHELL)
	var small := Expedition.new(600.0)
	small.add_scrap(100)
	assert_eq(small.lose_scrap_on_hit(), 15, "mały ładunek: nadal 15%")


func test_income_is_booked_by_source() -> void:
	var e := Expedition.new(600.0)
	e.add_scrap(10, 1.5, Economy.SRC_TRACK)
	e.add_scrap(20)
	e.add_fuel(2, Economy.SRC_CRATES)
	assert_eq(int(e.income_scrap[Economy.SRC_TRACK]), 10)
	assert_eq(int(e.income_scrap[Economy.SRC_STREAK]), 5, "nadwyżka z passy osobno")
	assert_eq(int(e.income_scrap[Economy.SRC_OTHER]), 20)
	assert_eq(int(e.income_fuel[Economy.SRC_CRATES]), 2)
	assert_eq(e.scrap, 35)
