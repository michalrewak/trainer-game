extends TestCase
## Odporność zapisu: obcięty plik, śmieci, brak pliku, stary format, przerwany zapis,
## kwarantanna zepsutych plików i ochrona przed podwójnym zaliczeniem wyprawy.

## Osobny katalog na proces i test – równoległe uruchomienia nie kolidują.
var DIR := "user://test_saves/%d/safe" % OS.get_process_id()


func _fresh(test_name: String) -> String:
	var dir := DIR.path_join(test_name)
	DirAccess.make_dir_recursive_absolute(dir)
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	return dir.path_join("progress.json")


func _write_raw(file_path: String, text: String) -> void:
	var f := FileAccess.open(file_path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _quarantined_in(file_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(file_path.get_base_dir()):
		if f.contains("_uszkodzony_"):
			out.append(file_path.get_base_dir().path_join(f))
	return out


func _summary(scrap: int) -> Dictionary:
	var e := Expedition.new(120.0)
	e.add_scrap(scrap)
	e.tick(120.0, 200.0, 8.6, 1030.0)
	return e.to_summary(true)


func _good_store(file_path: String, scrap: int) -> ProgressStore:
	var s := ProgressStore.new(file_path)
	s.record_run(_summary(scrap), "2026-11-20T18:00:00")
	assert_true(s.save_data(), "zapis")
	return s


func test_truncated_file_without_backup_is_quarantined_not_wiped() -> void:
	var p := _fresh("truncated")
	_good_store(p, 40)
	var full := FileAccess.get_file_as_string(p)
	_write_raw(p, full.substr(0, full.length() / 2))
	var s := ProgressStore.new(p)
	assert_false(s.load_data(), "nie ma czego wczytać")
	assert_eq(s.load_status, SafeJsonFile.Status.CORRUPT)
	assert_eq(s.total_scrap(), 0, "start od zera")
	var moved := _quarantined_in(p)
	assert_eq(moved.size(), 1, "zepsuty plik odłożony obok")
	assert_eq(FileAccess.get_file_as_string(moved[0]), full.substr(0, full.length() / 2), "treść odłożona bez zmian")
	assert_false(FileAccess.file_exists(p), "plik główny zwolniony pod nowy zapis")
	assert_true(s.load_notice().contains(moved[0].get_file()), "komunikat podaje nazwę odłożonego pliku")
	# Nowy zapis nie rusza odłożonego pliku.
	s.record_run(_summary(3))
	assert_true(s.save_data())
	assert_eq(_quarantined_in(p).size(), 1)
	assert_true(FileAccess.file_exists(moved[0]))


func test_truncated_file_restores_from_backup() -> void:
	var p := _fresh("restore")
	var s := _good_store(p, 10)
	s.record_run(_summary(5))
	s.save_data()
	var full := FileAccess.get_file_as_string(p)
	_write_raw(p, full.substr(0, 30))
	var r := ProgressStore.new(p)
	assert_true(r.load_data())
	assert_eq(r.load_status, SafeJsonFile.Status.RECOVERED)
	assert_eq(r.loaded_from, p + ".bak")
	assert_eq(r.total_scrap(), 10, "wersja sprzed ostatniego zapisu")
	assert_eq(_quarantined_in(p).size(), 1, "uszkodzony plik główny odłożony")
	assert_true(r.load_notice().contains("kopii"), "gracz dostaje komunikat")
	# Kolejny zapis nie zgubi dobrej kopii.
	assert_true(r.save_data())
	var again := ProgressStore.new(p)
	assert_true(again.load_data())
	assert_eq(again.load_status, SafeJsonFile.Status.OK)
	assert_eq(again.total_scrap(), 10)


func test_garbage_everywhere_gives_defaults_and_keeps_files() -> void:
	var p := _fresh("garbage")
	_write_raw(p, "\u0000\u0001 to nie jest JSON ]]]")
	_write_raw(p + ".bak", "[1, 2, 3]")
	var s := ProgressStore.new(p)
	assert_false(s.load_data())
	assert_eq(s.load_status, SafeJsonFile.Status.CORRUPT)
	assert_eq(s.data, ProgressStore.default_data())
	assert_eq(_quarantined_in(p).size(), 2, "odłożony i plik główny, i zepsuta kopia")
	assert_ne_notice(s)


func assert_ne_notice(s: ProgressStore) -> void:
	assert_true(s.load_notice() != "", "komunikat dla gracza")


func test_json_that_is_not_a_save_is_rejected() -> void:
	var p := _fresh("foreign")
	_write_raw(p, JSON.stringify({"ftp": 250, "sound": true}))
	var s := ProgressStore.new(p)
	assert_false(s.load_data(), "ustawienia to nie zapis postępu")
	assert_eq(s.load_status, SafeJsonFile.Status.CORRUPT)


func test_missing_file_is_silent() -> void:
	var p := _fresh("missing")
	var s := ProgressStore.new(p)
	assert_false(s.load_data())
	assert_eq(s.load_status, SafeJsonFile.Status.MISSING)
	assert_eq(s.load_notice(), "")
	assert_eq(_quarantined_in(p).size(), 0)


func test_old_save_without_new_fields_gets_defaults() -> void:
	var p := _fresh("old")
	_write_raw(p, JSON.stringify({"total_scrap": 55, "runs": [{"scrap": 55, "energy_kj": 120.0, "date": "2026-10-01T10:00:00"}]}))
	var s := ProgressStore.new(p)
	assert_true(s.load_data())
	assert_eq(s.load_status, SafeJsonFile.Status.OK)
	assert_eq(s.load_notice(), "")
	assert_eq(s.total_scrap(), 55)
	assert_eq(s.fuel(), 0)
	assert_eq(s.crew(), 0)
	assert_eq(s.total_energy_kj(), 120, "praca odtworzona z historii")
	assert_eq(s.data["campaigns"], {})
	assert_eq(s.campaign_active(), "")
	for key: String in ProgressStore.default_data():
		assert_true(s.data.has(key), "pole %s uzupełnione" % key)


func test_interrupted_write_leaves_partial_tmp_and_main_wins() -> void:
	var p := _fresh("partial_tmp")
	_good_store(p, 21)
	_write_raw(p + ".tmp", "{\"total_scrap\": 99, \"runs\": [")
	var s := ProgressStore.new(p)
	assert_true(s.load_data())
	assert_eq(s.load_status, SafeJsonFile.Status.OK)
	assert_eq(s.total_scrap(), 21, "obcięty .tmp ignorowany")
	assert_true(s.save_data(), "kolejny zapis nadpisuje resztki")
	assert_false(FileAccess.file_exists(p + ".tmp"))


func test_interrupted_before_rename_recovers_complete_tmp() -> void:
	var p := _fresh("before_rename")
	var s := _good_store(p, 8)
	# Stan po przerwaniu: stary plik już w .bak, nowy kompletny w .tmp, plik główny nie istnieje.
	s.record_run(_summary(4))
	_write_raw(p + ".tmp", JSON.stringify(s.data))
	DirAccess.rename_absolute(p, p + ".bak")
	var r := ProgressStore.new(p)
	assert_true(r.load_data())
	assert_eq(r.total_scrap(), 12, "najnowsza kompletna wersja")
	assert_eq(r.loaded_from, p + ".tmp")
	assert_eq(r.load_status, SafeJsonFile.Status.OK, "nic nie przepadło – bez komunikatu")


func test_complete_tmp_newer_than_main_wins() -> void:
	var p := _fresh("newer_tmp")
	var s := _good_store(p, 8)
	s.record_run(_summary(4))
	OS.delay_msec(1100)  # czas modyfikacji ma rozdzielczość 1 s
	_write_raw(p + ".tmp", JSON.stringify(s.data))
	var r := ProgressStore.new(p)
	assert_true(r.load_data())
	assert_eq(r.total_scrap(), 12)


func test_write_never_pushes_corrupt_main_over_good_backup() -> void:
	var p := _fresh("keep_bak")
	_write_raw(p + ".bak", JSON.stringify({"total_scrap": 77}))
	_write_raw(p, "{ zepsute")
	assert_true(SafeJsonFile.write(p, {"total_scrap": 5}))
	assert_eq(int(SafeJsonFile.parse_file(p + ".bak")["total_scrap"]), 77, "dobra kopia nietknięta")
	assert_eq(int(SafeJsonFile.parse_file(p)["total_scrap"]), 5)
	assert_eq(_quarantined_in(p).size(), 1, "zepsuty plik odłożony, nie skasowany")


func test_backup_holds_previous_good_version() -> void:
	var p := _fresh("rotation")
	assert_true(SafeJsonFile.write(p, {"total_scrap": 1}))
	assert_true(SafeJsonFile.write(p, {"total_scrap": 2}))
	assert_true(SafeJsonFile.write(p, {"total_scrap": 3}))
	assert_eq(int(SafeJsonFile.parse_file(p)["total_scrap"]), 3)
	assert_eq(int(SafeJsonFile.parse_file(p + ".bak")["total_scrap"]), 2)
	assert_false(FileAccess.file_exists(p + ".tmp"))


func test_same_run_is_not_recorded_twice() -> void:
	var p := _fresh("dedupe")
	var s := ProgressStore.new(p)
	var run := _summary(30)
	run["run_id"] = "r-1"
	assert_true(s.record_run(run.duplicate(true)))
	assert_false(s.record_run(run.duplicate(true)), "drugi raz (np. checkpoint) pomijany")
	assert_eq(s.total_scrap(), 30)
	assert_eq(s.runs().size(), 1)
	var other := _summary(5)
	other["run_id"] = "r-2"
	assert_true(s.record_run(other))
	var no_id := _summary(1)
	assert_true(s.record_run(no_id.duplicate(true)))
	assert_true(s.record_run(no_id.duplicate(true)), "bez identyfikatora zawsze się liczy (stare zapisy)")
	assert_eq(s.total_scrap(), 37)


func test_checkpoint_recovery_counts_once() -> void:
	var p := _fresh("checkpoint")
	var cp := p.get_base_dir().path_join("progress_checkpoint.json")
	var s := ProgressStore.new(p)
	var run := _summary(17)
	run["run_id"] = "cp-1"
	assert_true(SafeJsonFile.write(cp, run, false, ""))
	assert_true(App.recover_checkpoint_into(s, cp), "wyprawa z checkpointu dopisana")
	assert_eq(s.total_scrap(), 17)
	assert_false(FileAccess.file_exists(cp), "checkpoint usunięty po zapisie")
	assert_true(bool(s.runs()[0]["recovered"]))
	# Ten sam checkpoint drugi raz (np. awaria tuż po zapisie końcowym) – bez dubla.
	assert_true(SafeJsonFile.write(cp, run, false, ""))
	assert_false(App.recover_checkpoint_into(s, cp))
	assert_eq(s.total_scrap(), 17)
	assert_false(FileAccess.file_exists(cp))


func test_broken_checkpoint_is_dropped_without_touching_progress() -> void:
	var p := _fresh("checkpoint_broken")
	var cp := p.get_base_dir().path_join("progress_checkpoint.json")
	var s := _good_store(p, 9)
	_write_raw(cp, "{\"scrap\": 4")
	assert_false(App.recover_checkpoint_into(s, cp))
	assert_eq(s.total_scrap(), 9)
	assert_false(FileAccess.file_exists(cp))
	assert_eq(_quarantined_in(p).size(), 0, "zepsuty checkpoint nie zaśmieca katalogu")


func test_settings_survive_corrupt_file_via_backup() -> void:
	var p := _fresh("settings").get_base_dir().path_join("settings.json")
	var notices_before := App.storage_notices.duplicate()
	assert_true(SafeJsonFile.write(p, {"ftp": 265.0}))
	assert_true(SafeJsonFile.write(p, {"ftp": 270.0}))
	_write_raw(p, "{\"ftp\": 27")
	App.storage_notices.clear()
	var loaded: Dictionary = App._load_settings(p)
	assert_eq(float(loaded.get("ftp", 0.0)), 265.0, "FTP z kopii, nie domyślne 200 W")
	assert_eq(App.storage_notices.size(), 1, "komunikat w garażu")
	App.storage_notices.clear()
	assert_eq(App._load_settings(p.get_base_dir().path_join("brak.json")), {}, "brak pliku = domyślne, bez komunikatu")
	assert_eq(App.storage_notices.size(), 0)
	App.storage_notices = notices_before


func test_settings_flag_redirects_settings_file() -> void:
	assert_eq(LaunchOptions.parse(PackedStringArray(["--settings=user://smoke_settings.json"])).settings_path, "user://smoke_settings.json")
	assert_eq(LaunchOptions.parse(PackedStringArray(["--settings="])).settings_path, "", "puste = prawdziwe ustawienia")
	assert_eq(LaunchOptions.new().settings_path, "")
