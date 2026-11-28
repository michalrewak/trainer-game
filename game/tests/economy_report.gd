extends SceneTree
## Raport ekonomii: przejeżdża wyprawy autopilotem na czystej symulacji (bez okna) i wypisuje
## dochód złomu i paliwa z podziałem na źródła oraz liczbę jazd potrzebnych na ulepszenia.
##   godot --headless --path game --import
##   godot --headless --path game --script res://tests/economy_report.gd
##   (albo jednym poleceniem: powershell -ExecutionPolicy Bypass -File tools\economy.ps1)
## Opcje (po --): --quick (mniej scenariuszy), --seeds=N (ziarna na scenariusz, domyślnie 2),
## --write-baseline (zapisuje wyniki jako stan „przed” do tests/economy/baseline.json).
## Kolumna „przed” to stan sprzed strojenia ekonomii (baseline.json z commita raportu).
## Autopilot to nie człowiek: kieruje skokami o pas (plus dociąganie gałką do złomu), sam
## strzela, nie celuje w sprzęgi – liczby są przybliżeniem, a nie wynikiem gracza.

const Rider := preload("res://tests/economy/economy_rider.gd")
const BASELINE_PATH := "res://tests/economy/baseline.json"
const SOURCES: Array[String] = [
	Economy.SRC_TRACK, Economy.SRC_STREAK, Economy.SRC_WRECKS, Economy.SRC_COMBAT, Economy.SRC_CRATES,
	Economy.SRC_CONTRACTS, Economy.SRC_CHALLENGES, Economy.SRC_RAIDS, Economy.SRC_CONVOYS,
	Economy.SRC_BOSS, Economy.SRC_FRACHT,
]
const SHORT := {
	Economy.SRC_TRACK: "trasa", Economy.SRC_STREAK: "passa", Economy.SRC_WRECKS: "wraki",
	Economy.SRC_COMBAT: "gang", Economy.SRC_CRATES: "skrz", Economy.SRC_CONTRACTS: "zlec",
	Economy.SRC_CHALLENGES: "wyzw", Economy.SRC_RAIDS: "napad", Economy.SRC_CONVOYS: "konw",
	Economy.SRC_BOSS: "boss", Economy.SRC_FRACHT: "fracht",
}
## Sesje kampanii w raporcie: [kampania, indeks, krótki wariant, opis].
const SESSIONS: Array = [
	["prog", 0, false, "Próg: słodki punkt 3×10"],
	["baza", 0, false, "Baza: wytrzymałość 40"],
	["prog", 5, false, "Próg: boss Walec"],
	["prog", 5, true, "Próg: boss Walec (krótki)"],
	["kuznia", 3, false, "Kuźnia: 4×4"],
	["prog", 11, false, "Rytuał Progu (test)"],
]

var _seeds := 2
var _baseline: Dictionary = {}
var _results: Dictionary = {}
var _quick := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	_quick = args.has("--quick")
	for a in args:
		if a.begins_with("--seeds="):
			_seeds = maxi(1, int(a.substr(8)))
	_baseline = _load_baseline()
	var started := Time.get_ticks_msec()
	print("RAPORT EKONOMII (autopilot, %d %s na scenariusz)%s" % [_seeds, "ziarno" if _seeds == 1 else "ziarna", "" if not _baseline.is_empty() else "  – brak baseline.json, kolumna „przed” pusta"])
	print("Kolumny: przed = złom przed strojeniem, złom = teraz (netto, po stratach), udziały = dochód brutto.")
	print("")
	_section_free_ride()
	_section_campaign()
	_section_progression()
	_section_goals()
	if args.has("--write-baseline"):
		_write_baseline()
	print("")
	print("Czas raportu: %.1f s" % ((Time.get_ticks_msec() - started) / 1000.0))
	quit(0)


# --- Scenariusze ---------------------------------------------------------------

func _section_free_ride() -> void:
	print("== Jazda swobodna, jeździec dokładny (75% FTP), pojazd startowy ==")
	_header()
	var ftps: Array = [150, 200, 300] if _quick else [150, 200, 250, 300]
	var lengths: Array = [15, 40] if _quick else [15, 20, 40, 60]
	for ftp in ftps:
		for m in lengths:
			_row("swob_%d_%d" % [ftp, m], "swobodna %d min" % m, func(r: Variant) -> void:
				r.ftp_w = float(ftp)
				r.minutes = float(m))
	print("")
	print("== Ten sam względny wysiłek: jazda swobodna 40 min na 85% FTP ==")
	_header()
	for ftp in [150, 300]:
		_row("swob85_%d_40" % ftp, "85% FTP 40 min", func(r: Variant) -> void:
			r.ftp_w = float(ftp)
			r.minutes = 40.0
			r.free_ride_pct = 0.85)
	print("")
	print("== Jazda swobodna, jeździec niedbały (35% czasu obok widełek, połowa złomu odpuszczona) ==")
	_header()
	for ftp in ([200] if _quick else [150, 200, 300]):
		_row("swob_niedb_%d_40" % ftp, "niedbała 40 min", func(r: Variant) -> void:
			r.ftp_w = float(ftp)
			r.minutes = 40.0
			r.miss_ratio = 0.35
			r.scrap_skip_ratio = 0.5)
	print("")
	print("== Pełna rozbudowa (wszystkie moduły, pełna załoga) ==")
	_header()
	_row("swob_full_200_60", "swobodna 60 min", func(r: Variant) -> void:
		r.ftp_w = 200.0
		r.minutes = 60.0
		r.loadout = _full_loadout())
	_row("kamp_prog_0_p_200_full", "Próg: słodki punkt 3×10", func(r: Variant) -> void:
		r.ftp_w = 200.0
		r.plan = CampaignCatalog.plan("prog", 0)
		r.loadout = _full_loadout())
	print("")


func _section_campaign() -> void:
	print("== Sesje kampanii (pełny i krótki wariant), dokładnie i niedbale ==")
	_header()
	var sessions: Array = [SESSIONS[0], SESSIONS[2]] if _quick else SESSIONS
	for s in sessions:
		var test := int(CampaignCatalog.session(str(s[0]), int(s[1]))["kind"]) == CampaignCatalog.Kind.TEST
		for ftp in [150, 200, 300]:
			if ftp == 200 and (test or not (s[0] == "prog" and int(s[1]) == 0)):
				continue
			# Niedbały na teście FTP po prostu kończy test wcześniej – nie ma czego porównywać.
			for sloppy in ([false] if test else [false, true]):
				var key := "kamp_%s_%d_%s_%d_%s" % [s[0], s[1], "k" if s[2] else "p", ftp, "n" if sloppy else "d"]
				_row(key, "%s%s" % [s[3], " NIEDB" if sloppy else ""], func(r: Variant) -> void:
					r.ftp_w = float(ftp)
					r.plan = CampaignCatalog.plan(str(s[0]), int(s[1]), bool(s[2]))
					var kind := int(CampaignCatalog.session(str(s[0]), int(s[1]))["kind"])
					r.campaign_kind = "boss" if kind == CampaignCatalog.Kind.BOSS else ("test" if kind == CampaignCatalog.Kind.TEST else "")
					if sloppy:
						r.miss_ratio = 0.35
						r.scrap_skip_ratio = 0.5)
	print("")


## Ile jazd na ulepszenia: kupowanie od najtańszego; dochód interpolowany między pojazdem
## startowym a pełną rozbudową według wydanego złomu; praca w kJ z tych samych jazd.
func _section_progression() -> void:
	print("== Rozwój pojazdu (FTP 200), kupowanie od najtańszego ==")
	var free := _progression("swobodna 40 min", "swob_200_40", "swob_full_200_60", 40.0, true)
	if not free.is_empty():
		_results["progression"] = free
		var before: Dictionary = _baseline.get("progression", {})
		if not before.is_empty():
			print("PRZED strojeniem: pierwsze ulepszenie po jeździe %d, pełna rozbudowa po %d jazdach = %.1f h (łącznie %d złomu)." % [int(before["first_ride"]), int(before["rides"]), float(before["hours"]), int(before["total_cost"])])
	var camp := _progression("sesje kampanii (słodki punkt 3×10)", "kamp_prog_0_p_200_d", "kamp_prog_0_p_200_full", 63.0, false)
	if not camp.is_empty():
		_results["progression_campaign"] = camp
	print("")


func _progression(title: String, start_key: String, full_key: String, ride_min: float, verbose: bool) -> Dictionary:
	var start: Dictionary = _results.get(start_key, {})
	var full: Dictionary = _results.get(full_key, {})
	if start.is_empty() or full.is_empty():
		return {}
	var start_rate := float(start["scrap"]) / float(start["minutes"])
	var full_rate := float(full["scrap"]) / float(full["minutes"])
	var start_fuel := float(start["fuel"]) / float(start["minutes"])
	var full_fuel := float(full["fuel"]) / float(full["minutes"])
	var kj_rate := float(start["kj"]) / float(start["minutes"])
	print("%s: dochód na starcie %.0f złomu/h i %.0f paliwa/h, przy pełnej rozbudowie %.0f złomu/h i %.0f paliwa/h, praca %.0f kJ/h" % [title, start_rate * 60.0, start_fuel * 60.0, full_rate * 60.0, full_fuel * 60.0, kj_rate * 60.0])
	var levels := {}
	for id in UpgradeCatalog.ORDER:
		levels[id] = 0
	var total_cost := 0.0
	var total_fuel := 0.0
	for id in UpgradeCatalog.ORDER:
		for lvl in UpgradeCatalog.max_level(id):
			total_cost += float(UpgradeCatalog.next_cost(id, lvl)["scrap"])
			total_fuel += float(UpgradeCatalog.next_cost(id, lvl)["fuel"])
	var spent := 0.0
	var scrap := 0.0
	var fuel := 0.0
	var minutes := 0.0
	var kj := 0.0
	var rides := 0
	var first_ride := -1
	var waits := {"scrap": 0, "fuel": 0, "kj": 0}
	var lines := ""
	for _guard in 200:
		var pick := ""
		var best := 1 << 30
		for id in UpgradeCatalog.ORDER:
			var lvl: int = levels[id]
			if lvl >= mini(UpgradeCatalog.level_cap(id, levels[UpgradeCatalog.CHASSIS]), UpgradeCatalog.max_level(id)):
				continue
			var cost := UpgradeCatalog.next_cost(id, lvl)
			if int(cost["scrap"]) < best:
				best = int(cost["scrap"])
				pick = id
		if pick == "":
			break
		var c := UpgradeCatalog.next_cost(pick, levels[pick])
		var need_kj := float(UpgradeCatalog.required_kj(pick, levels[pick], 200.0))
		while scrap < float(c["scrap"]) or fuel < float(c["fuel"]) or kj < need_kj:
			# Na co czekamy najdłużej (wąskie gardło tego zakupu).
			if kj < need_kj and (need_kj - kj) / kj_rate >= maxf((float(c["scrap"]) - scrap) / start_rate, 0.0):
				waits["kj"] += 1
			elif scrap < float(c["scrap"]):
				waits["scrap"] += 1
			else:
				waits["fuel"] += 1
			var f := clampf(spent / total_cost, 0.0, 1.0)
			scrap += lerpf(start_rate, full_rate, f) * ride_min
			fuel += lerpf(start_fuel, full_fuel, f) * ride_min
			kj += kj_rate * ride_min
			minutes += ride_min
			rides += 1
		scrap -= float(c["scrap"])
		fuel -= float(c["fuel"])
		spent += float(c["scrap"])
		levels[pick] += 1
		if first_ride < 0:
			first_ride = rides
		lines += "  %-12s poz.%d %6d zł %4d pal%s -> po jeździe %3d (%5.1f h)\n" % [UpgradeCatalog.display_name(pick), levels[pick], int(c["scrap"]), int(c["fuel"]), "  %5d kJ" % need_kj if need_kj > 0.0 else "         ", rides, minutes / 60.0]
	if verbose:
		print(lines)
	print("  Pierwsze ulepszenie po jeździe %d. Pełna rozbudowa po %d jazdach = %.1f h (łącznie %d złomu i %d paliwa). Jazdy czekające na: złom %d, paliwo %d, kJ %d." % [first_ride, rides, minutes / 60.0, roundi(total_cost), roundi(total_fuel), waits["scrap"], waits["fuel"], waits["kj"]])
	return {"first_ride": first_ride, "rides": rides, "hours": minutes / 60.0, "total_cost": total_cost}


## Cele strojenia sprawdzone liczbami z tego raportu.
func _section_goals() -> void:
	print("== Cele ==")
	var first_ok := true
	for ftp in [150, 200, 300]:
		var r: Dictionary = _results.get("swob_%d_15" % ftp, {})
		if not r.is_empty():
			first_ok = first_ok and float(r["scrap"]) >= _cheapest()
	_goal("pierwsze ulepszenie po pierwszej jeździe 15 min (FTP 150/200/300)", first_ok, "najtańszy moduł %d złomu" % _cheapest())
	var prog: Dictionary = _results.get("progression", {})
	if not prog.is_empty():
		_goal("pełna rozbudowa to dziesiątki godzin", float(prog["hours"]) >= 20.0, "%.1f h jazdy swobodnej" % float(prog["hours"]))
	var pairs: Array = [["swob85_150_40", "swob85_300_40", "jazda swobodna 85% FTP"], ["kamp_prog_0_p_150_d", "kamp_prog_0_p_300_d", "słodki punkt 3×10"], ["kamp_baza_0_p_150_d", "kamp_baza_0_p_300_d", "wytrzymałość 40"], ["kamp_prog_5_p_150_d", "kamp_prog_5_p_300_d", "boss Walec"]]
	for p in pairs:
		var a: Dictionary = _results.get(p[0], {})
		var b: Dictionary = _results.get(p[1], {})
		if a.is_empty() or b.is_empty():
			continue
		var ratio := float(b["scrap"]) / maxf(1.0, float(a["scrap"]))
		var before := ""
		if _baseline.has(p[0]) and _baseline.has(p[1]):
			before = ", przed: %.2f" % (float(_baseline[p[1]]["scrap"]) / maxf(1.0, float(_baseline[p[0]]["scrap"])))
		_goal("FTP 300 / FTP 150, ten sam wysiłek: %s" % p[2], ratio <= 1.25 and ratio >= 0.8, "%.2f%s" % [ratio, before])
	for s in SESSIONS:
		for ftp in [150, 300]:
			var key := "kamp_%s_%d_%s_%d_" % [s[0], s[1], "k" if s[2] else "p", ftp]
			var good: Dictionary = _results.get(key + "d", {})
			var bad: Dictionary = _results.get(key + "n", {})
			if good.is_empty() or bad.is_empty():
				continue
			var ratio := float(good["scrap"]) / maxf(1.0, float(bad["scrap"]))
			var before := ""
			if _baseline.has(key + "d") and _baseline.has(key + "n"):
				before = ", przed: %.2f" % (float(_baseline[key + "d"]["scrap"]) / maxf(1.0, float(_baseline[key + "n"]["scrap"])))
			_goal("dokładnie / niedbale: %s, FTP %d" % [s[3], ftp], ratio >= 1.3, "%.2f%s" % [ratio, before])
	var worst := ""
	var worst_share := 0.0
	for key in _results:
		var r: Dictionary = _results[key]
		if not r.has("scrap_by"):
			continue
		for src in r["scrap_by"]:
			var share := float(r["scrap_by"][src]) / maxf(1.0, float(r["gross"]))
			if share > worst_share:
				worst_share = share
				worst = "%s w %s" % [SHORT.get(src, src), key]
	_goal("żadne źródło nie przekracza 40% dochodu", worst_share <= 0.4, "największy udział: %d%% (%s)" % [roundi(worst_share * 100.0), worst])


func _goal(text: String, ok: bool, detail: String) -> void:
	print("  [%s] %s – %s" % ["OK" if ok else "!!", text, detail])


static func _cheapest() -> int:
	var best := 1 << 30
	for id in UpgradeCatalog.ORDER:
		best = mini(best, int(UpgradeCatalog.next_cost(id, 0)["scrap"]))
	return best


# --- Wykonanie i wydruk ----------------------------------------------------------

func _row(key: String, label: String, configure: Callable) -> void:
	var runs: Array = []
	for i in _seeds:
		var r: Variant = Rider.new()
		r.seed_value = 101 + i * 37
		configure.call(r)
		runs.append(r.ride())
	var avg := _average(runs)
	_results[key] = avg
	var before: Dictionary = _baseline.get(key, {})
	var parts := ""
	var top := ""
	var top_share := 0.0
	for src in SOURCES:
		var v := float((avg["scrap_by"] as Dictionary).get(src, 0.0))
		var share := v / maxf(1.0, float(avg["gross"]))
		parts += " %s %d%%" % [SHORT[src], roundi(share * 100.0)] if v > 0.5 else ""
		if share > top_share:
			top_share = share
			top = SHORT[src]
	var per_h := float(avg["scrap"]) / float(avg["minutes"]) * 60.0
	var before_text := "     –" if before.is_empty() else "%6d" % roundi(float(before["scrap"]))
	var compliance := "" if float(avg["compliance"]) < 0.0 else " zg %d%%" % roundi(float(avg["compliance"]) * 100.0)
	print("%-30s %4d %4.0f | %6s %6d %6.0f/h %5.1f pal | TSS %3.0f%s | maks: %s %d%% |%s | strata %d" % [
		label, roundi(float(avg["ftp_w"])), float(avg["minutes"]), before_text, roundi(float(avg["scrap"])), per_h,
		float(avg["fuel"]), float(avg["tss"]), compliance, top, roundi(top_share * 100.0), parts, roundi(float(avg["lost"]))])


func _header() -> void:
	print("%-30s %4s %4s | %6s %6s %8s %9s | %s" % ["scenariusz", "FTP", "min", "przed", "złom", "na godz.", "paliwo", "trening · źródła złomu (udział w dochodzie brutto)"])


func _average(runs: Array) -> Dictionary:
	var out := {"scrap_by": {}, "fuel_by": {}}
	var n := float(runs.size())
	for r: Dictionary in runs:
		for key in ["ftp_w", "minutes", "scrap", "fuel", "lost", "tss", "kj", "compliance", "distance_km", "contracts", "convoys", "raids"]:
			out[key] = float(out.get(key, 0.0)) + float(r[key]) / n
		for src in (r["scrap_by"] as Dictionary):
			out["scrap_by"][src] = float(out["scrap_by"].get(src, 0.0)) + float(r["scrap_by"][src]) / n
		for src in (r["fuel_by"] as Dictionary):
			out["fuel_by"][src] = float(out["fuel_by"].get(src, 0.0)) + float(r["fuel_by"][src]) / n
	var gross := 0.0
	for src in out["scrap_by"]:
		gross += float(out["scrap_by"][src])
	out["gross"] = gross
	return out


static func _full_loadout() -> Loadout:
	var maxed := {}
	for id in UpgradeCatalog.ORDER:
		maxed[id] = UpgradeCatalog.max_level(id)
	var full := Loadout.new(maxed)
	full.crew = full.crew_seats()
	return full


func _load_baseline() -> Dictionary:
	if not FileAccess.file_exists(BASELINE_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BASELINE_PATH))
	return parsed if parsed is Dictionary else {}


func _write_baseline() -> void:
	var f := FileAccess.open(BASELINE_PATH, FileAccess.WRITE)
	if f == null:
		printerr("Nie zapisano %s" % BASELINE_PATH)
		return
	f.store_string(JSON.stringify(_results, "\t"))
	print("Zapisano stan „przed”: %s" % BASELINE_PATH)
