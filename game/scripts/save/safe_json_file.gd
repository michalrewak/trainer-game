class_name SafeJsonFile
extends RefCounted
## Bezpieczny zapis i odczyt słownika JSON na dysku (postęp, ustawienia, checkpoint wyprawy).
##
## Zapis: treść trafia do <plik>.tmp, jest odczytywana z powrotem i sprawdzana, dopiero potem
## poprzednia DOBRA wersja przechodzi do <plik>.bak, a .tmp zastępuje plik główny. Przerwanie
## w dowolnym momencie zostawia na dysku co najmniej jedną kompletną wersję.
##
## Odczyt: plik główny; gdy jest uszkodzony albo go brak – najnowsza poprawna z .tmp/.bak.
## Uszkodzone pliki nie są nadpisywane ani kasowane: trafiają pod nazwę
## <nazwa>_uszkodzony_<data>.json obok (kwarantanna), żeby dało się je odzyskać ręcznie.

enum Status {
	## Plik główny wczytany bez problemu.
	OK,
	## Nie było żadnego pliku – pierwszy start.
	MISSING,
	## Plik główny uszkodzony albo brakujący – dane odtworzone z kopii (.bak / .tmp).
	RECOVERED,
	## Wszystkie wersje uszkodzone – start od wartości domyślnych, zepsute pliki odłożone.
	CORRUPT,
}


## Wynik odczytu: data (Dictionary, pusty przy MISSING/CORRUPT), status, from (ścieżka,
## z której wczytano), quarantined (ścieżki odłożonych uszkodzonych plików).
static func read(path: String, validator: Callable = Callable()) -> Dictionary:
	var result := {"data": {}, "status": Status.MISSING, "from": "", "quarantined": PackedStringArray()}
	var main_exists := FileAccess.file_exists(path)
	var main := parse_file(path, validator)
	if not main.is_empty():
		result["data"] = main
		result["status"] = Status.OK
		result["from"] = path
		# Zapis przerwany tuż po zapisaniu kompletnego .tmp: nowsza pełna wersja wygrywa.
		var tmp := path + ".tmp"
		var pending := parse_file(tmp, validator)
		if not pending.is_empty() and FileAccess.get_modified_time(tmp) > FileAccess.get_modified_time(path):
			result["data"] = pending
			result["from"] = tmp
		return result
	# Plik główny niezdatny: najnowsza poprawna kopia (.tmp z przerwanego zapisu albo .bak).
	var best := {}
	var best_from := ""
	var best_time := -1
	for candidate: String in [path + ".tmp", path + ".bak"]:
		var parsed := parse_file(candidate, validator)
		if parsed.is_empty():
			continue
		var mtime := FileAccess.get_modified_time(candidate)
		if mtime > best_time:
			best = parsed
			best_from = candidate
			best_time = mtime
	var quarantined := PackedStringArray()
	if main_exists:
		var moved := quarantine(path)
		if moved != "":
			quarantined.append(moved)
	if not best.is_empty():
		result["data"] = best
		# Brak pliku głównego i kompletny .tmp = zapis przerwany tuż przed podmianą: nic nie
		# przepadło, więc to zwykły odczyt. Każdy inny przypadek gracz powinien zobaczyć.
		var interrupted := not main_exists and best_from == path + ".tmp"
		result["status"] = Status.OK if interrupted else Status.RECOVERED
		result["from"] = best_from
		result["quarantined"] = quarantined
		return result
	# Nic poprawnego. Odkładamy też uszkodzoną kopię, żeby kolejny zapis jej nie nadpisał.
	var bak := path + ".bak"
	if FileAccess.file_exists(bak):
		var moved_bak := quarantine(bak)
		if moved_bak != "":
			quarantined.append(moved_bak)
	if FileAccess.file_exists(path + ".tmp"):
		DirAccess.remove_absolute(path + ".tmp")
	result["quarantined"] = quarantined
	result["status"] = Status.CORRUPT if main_exists or not quarantined.is_empty() else Status.MISSING
	return result


## Zapisuje słownik atomowo. keep_backup = true zostawia poprzednią dobrą wersję w .bak.
static func write(path: String, data: Dictionary, keep_backup: bool = true, indent: String = "  ") -> bool:
	var text := JSON.stringify(data, indent)
	var tmp := path + ".tmp"
	var bak := path + ".bak"
	var dir_path := path.get_base_dir()
	if dir_path != "" and not DirAccess.dir_exists_absolute(dir_path):
		DirAccess.make_dir_recursive_absolute(dir_path)
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		push_error("SafeJsonFile: nie mogę zapisać %s (%s)" % [tmp, error_string(FileAccess.get_open_error())])
		return false
	var stored := file.store_string(text)
	file.flush()
	var write_error := file.get_error()
	file.close()
	# Kontrola: plik tymczasowy musi dać się odczytać w całości (pełny dysk, przerwany zapis).
	if not stored or write_error != OK or FileAccess.get_file_as_string(tmp) != text:
		push_error("SafeJsonFile: zapis %s niekompletny – poprzednia wersja zostaje" % tmp)
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		if not keep_backup:
			DirAccess.remove_absolute(path)
		elif not parse_file(path).is_empty():
			if FileAccess.file_exists(bak):
				DirAccess.remove_absolute(bak)
			var err_bak := DirAccess.rename_absolute(path, bak)
			if err_bak != OK:
				push_warning("SafeJsonFile: nie udało się utworzyć kopii %s (%s)" % [bak, error_string(err_bak)])
				DirAccess.remove_absolute(path)
		elif quarantine(path) == "":
			# Plik główny nieczytelny (uszkodzony albo zablokowany) i nie da się go odłożyć:
			# nie kasujemy go. Nowa wersja zostaje w .tmp – odczyt ją znajdzie.
			push_error("SafeJsonFile: %s nieczytelny – nowa wersja czeka w %s" % [path, tmp])
			return false
	var err := DirAccess.rename_absolute(tmp, path)
	if err != OK:
		# .tmp zostaje na dysku – odczyt go znajdzie.
		push_error("SafeJsonFile: zmiana nazwy %s -> %s nie powiodła się (%s)" % [tmp, path, error_string(err)])
		return false
	return true


## Usuwa plik razem z jego .tmp i .bak (np. checkpoint po zapisaniu wyprawy).
static func remove(path: String) -> void:
	for p: String in [path, path + ".tmp", path + ".bak"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


## Słownik z pliku albo {} (brak pliku, pusty, obcięty, nie-JSON, nie obiekt, odrzucony przez validator).
static func parse_file(file_path: String, validator: Callable = Callable()) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		return {}
	var text := FileAccess.get_file_as_string(file_path)
	if text.strip_edges() == "":
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	var parsed: Dictionary = json.data
	if validator.is_valid() and not bool(validator.call(parsed)):
		return {}
	return parsed


## Przenosi uszkodzony plik pod nazwę <nazwa>_uszkodzony_<data>[_n].json. Zwraca nową ścieżkę ("" = błąd).
static func quarantine(file_path: String) -> String:
	var stamp := Time.get_datetime_string_from_system(false, false).replace(":", "-").replace("T", "_")
	# progress.json -> progress_uszkodzony_…json, progress.json.bak -> progress_json_bak_uszkodzony_…json
	var file_name := file_path.get_file()
	file_name = file_name.get_basename() if file_name.get_extension() == "json" else file_name.replace(".", "_")
	var base := file_path.get_base_dir().path_join(file_name)
	var target := "%s_uszkodzony_%s.json" % [base, stamp]
	var n := 2
	while FileAccess.file_exists(target):
		target = "%s_uszkodzony_%s_%d.json" % [base, stamp, n]
		n += 1
	var err := DirAccess.rename_absolute(file_path, target)
	if err != OK:
		# Nie da się przenieść (np. plik zablokowany) – przynajmniej kopia.
		err = DirAccess.copy_absolute(file_path, target)
		if err != OK:
			push_error("SafeJsonFile: nie mogę odłożyć uszkodzonego %s (%s)" % [file_path, error_string(err)])
			return ""
	push_warning("SafeJsonFile: uszkodzony plik odłożony jako %s" % target)
	return target
