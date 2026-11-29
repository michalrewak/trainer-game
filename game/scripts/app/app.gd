extends Node
## Autoload "App": opcje uruchomienia, postęp gracza, przełączanie ekranów oraz okno
## (pełny ekran, przenoszenie na drugi monitor/telewizor, skala renderowania 3D).

const START_SCENE := "res://scenes/ui/garage.tscn"
const RUN_SCENE := "res://scenes/run/run.tscn"
const SUMMARY_SCENE := "res://scenes/ui/summary_screen.tscn"
const SETTINGS_PATH := "user://settings.json"

var options: LaunchOptions
var progress: ProgressStore
var settings: Dictionary = {}
var selected_minutes := LaunchOptions.DEFAULT_MINUTES
var selected_terrain := "canyon"
var last_summary: Dictionary = {}
var last_total_before := 0
## Aktywna wyprawa (RunController) – żeby zapisać postęp przy zamknięciu okna.
var active_run: Node = null
## Identyfikator bieżącej wyprawy: checkpoint i zapis końcowy tej samej jazdy liczą się raz.
var run_id := ""
## Plik ustawień (testy podstawiają własny).
var settings_path := SETTINGS_PATH
## Komunikaty o kłopotach z plikami (uszkodzony zapis, ustawienia) – pokazuje je garaż.
var storage_notices: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	engine_fps_cap = Engine.max_fps
	options = LaunchOptions.parse(OS.get_cmdline_user_args())
	progress = ProgressStore.new(options.save_path)
	progress.load_data()
	if progress.load_notice() != "":
		storage_notices.append(progress.load_notice())
	if options.settings_path != "":
		settings_path = options.settings_path
	settings = _load_settings(settings_path)
	# Po wczytaniu ustawień: odzyskany Rytuał Progu ustawia w nich nowe FTP.
	_recover_checkpoint()
	if options.bridge_port > 0 and int(settings.get("bridge_port", 0)) != options.bridge_port:
		# --bridge-port jest zapamiętywany od razu, nie dopiero przy następnym zapisie ustawień.
		settings["bridge_port"] = options.bridge_port
		_save_settings()
	UpgradeCatalog.rider_ftp_w = ftp_w()
	selected_minutes = options.minutes if options.minutes_from_cli else float(settings.get("minutes", LaunchOptions.DEFAULT_MINUTES))
	selected_terrain = str(settings.get("terrain", "canyon"))
	if not TerrainCatalog.is_unlocked(selected_terrain, progress.loadout(), ftp_w()):
		selected_terrain = TerrainCatalog.CANYON
	if options.terrain != "" and TerrainCatalog.DEFS.has(options.terrain):
		selected_terrain = options.terrain
	if options.plan_path != "":
		selected_plan_path = options.plan_path
	if options.campaign != "":
		selected_plan_path = CAMPAIGN_PLAN
	Engine.time_scale = options.time_scale
	get_tree().set_auto_accept_quit(false)
	_setup_display()
	apply_render_scale()
	apply_fps_limit()
	if options.autostart:
		start_run.call_deferred(selected_minutes)


func is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


# --- Przepływ ekranów -------------------------------------------------------

func start_run(minutes: float) -> void:
	selected_minutes = maxf(0.05, minutes)
	if not options.minutes_from_cli:
		settings["minutes"] = selected_minutes
	settings["terrain"] = selected_terrain
	_save_settings()
	run_id = new_run_id()
	storage_notices.clear()
	get_tree().paused = false
	get_tree().change_scene_to_file(RUN_SCENE)


func power_source_kind() -> String:
	if options.autopilot:
		return PowerSourceFactory.KIND_AUTOPILOT
	if options.trainer or str(settings.get("power_source", "")) == PowerSourceFactory.KIND_TRAINER:
		return PowerSourceFactory.KIND_TRAINER
	return PowerSourceFactory.KIND_GAMEPAD


## Adres mostka do trenażera. Port można zmienić (--bridge-port=N, zapamiętywany),
## gdy 8765 zajmuje inny program.
func bridge_url() -> String:
	var port := options.bridge_port if options.bridge_port > 0 else int(settings.get("bridge_port", 8765))
	return "ws://127.0.0.1:%d" % port


static func new_run_id() -> String:
	return "%d-%06d" % [int(Time.get_unix_time_from_system()), randi() % 1000000]


# --- Skala renderu 3D ------------------------------------------------------------

## Skala obrazu 3D (1.0 = pełna rozdzielczość): z flagi --render-scale albo z garażu.
func render_scale() -> float:
	if options != null and options.render_scale > 0.0:
		return options.render_scale
	return RenderScale.normalize(float(settings.get("render_scale", 1.0)))


func set_render_scale(value: float) -> void:
	settings["render_scale"] = RenderScale.normalize(value)
	if options != null:
		options.render_scale = 0.0  # wybór w garażu wygrywa z flagą
	_save_settings()
	apply_render_scale()


func apply_render_scale() -> void:
	if is_inside_tree():
		RenderScale.apply(get_tree().root, render_scale())


# --- Skala HUD ----------------------------------------------------------------------

## Skala HUD (1.0 = 100%): z flagi --hud-scale albo z garażu. Działa od następnej wyprawy.
func hud_scale() -> float:
	if options != null and options.hud_scale > 0.0:
		return options.hud_scale
	return HudLayout.normalize_scale(float(settings.get("hud_scale", 1.0)))


func set_hud_scale(value: float) -> void:
	settings["hud_scale"] = HudLayout.normalize_scale(value)
	if options != null:
		options.hud_scale = 0.0  # wybór w garażu wygrywa z flagą
	_save_settings()


# --- Limit klatek ------------------------------------------------------------------

## Limit z opcji silnika przy starcie (--max-fps, np. z .tools/render.sh); 0 = brak.
var engine_fps_cap := 0


## Limit klatek wybrany przez gracza (domyślnie 60): z flagi --fps albo z garażu.
func fps_limit() -> int:
	if options != null and options.fps > 0:
		return options.fps
	return FrameLimit.normalize(float(settings.get("fps", FrameLimit.DEFAULT_FPS)))


func set_fps_limit(value: int) -> void:
	settings["fps"] = FrameLimit.normalize(value)
	if options != null:
		options.fps = 0  # wybór w garażu wygrywa z flagą
	_save_settings()
	apply_fps_limit()


## Ustawia Engine.max_fps – tylko przy renderowaniu z oknem (headless bez limitu).
func apply_fps_limit() -> void:
	var fps := FrameLimit.effective(fps_limit(), engine_fps_cap, is_headless())
	if fps > 0:
		Engine.max_fps = fps



## Pora wyprawy: "cycle" (zmienna: dzień -> zmierzch -> noc), "day", "night".
func time_mode() -> String:
	if options.time_mode != "":
		return options.time_mode
	return str(settings.get("time_mode", "cycle"))


func set_time_mode(mode: String) -> void:
	settings["time_mode"] = mode
	_save_settings()


## Źródło mocy na wyprawę (rodzaj z ustawień/flag, adres mostka) – kontroler zna tylko PowerSource.
func create_power_source() -> PowerSource:
	return PowerSourceFactory.create(power_source_kind(), bridge_url())


func set_power_source_kind(kind: String) -> void:
	settings["power_source"] = kind
	_save_settings()


func run_duration_s() -> float:
	var plan := selected_plan()
	if plan != null:
		return plan.total_duration_s()
	return selected_minutes * 60.0


## Tryb treningowy (etap 4): ścieżka planu albo "" = jazda swobodna.
var selected_plan_path := ""
var _plan_cache: Dictionary = {}

const PLANS_DIR := "res://plans"
const USER_PLANS_DIR := "user://plans"


func available_plans() -> Array[String]:
	var out: Array[String] = WorkoutLoader.list_plan_files(PLANS_DIR)
	out.append_array(WorkoutLoader.list_plan_files(USER_PLANS_DIR))
	return out


## Specjalna wartość selected_plan_path: następna sesja wybranej kampanii.
const CAMPAIGN_PLAN := "campaign"


## Kampania do jazdy: z opcji startu, z zapisu albo pierwsza z katalogu.
func campaign_id() -> String:
	var forced := options.campaign.get_slice(":", 0)
	if CampaignCatalog.has(forced):
		return forced
	var saved := progress.campaign_active()
	return saved if saved != "" else CampaignCatalog.ORDER[0]


## Długość sesji kampanii: krótki wariant (26–40 min) zamiast pełnego (35–72 min).
func campaign_short() -> bool:
	return options.campaign_short or bool(settings.get("campaign_short", false))


func set_campaign_short(enabled: bool) -> void:
	settings["campaign_short"] = enabled
	_save_settings()


## Sesja kampanii, którą teraz jedzie gracz: pola CampaignCatalog.session plus "id",
## "name" (kampanii), "sessions" (liczba) i "finished". {} poza trybem kampanii.
func campaign_session() -> Dictionary:
	if selected_plan_path != CAMPAIGN_PLAN:
		return {}
	var id := campaign_id()
	var count := CampaignCatalog.session_count(id)
	var index := mini(progress.campaign_next_index(id), count - 1)
	if options.campaign.get_slice_count(":") >= 2 and CampaignCatalog.has(options.campaign.get_slice(":", 0)):
		index = clampi(int(options.campaign.get_slice(":", 1)), 0, count - 1)
	var s := CampaignCatalog.session(id, index, campaign_short())
	s["id"] = id
	s["name"] = CampaignCatalog.display_name(id)
	s["sessions"] = count
	s["finished"] = progress.campaign_finished(id)
	return s


func selected_plan() -> WorkoutPlan:
	if selected_plan_path == "":
		return null
	if selected_plan_path == CAMPAIGN_PLAN:
		# Bez pamięci podręcznej: test FTP obcina swój plan w trakcie jazdy.
		var session := campaign_session()
		return CampaignCatalog.plan(str(session["id"]), int(session["index"]), bool(session["short"]))
	# Klucz z FTP: plan w watach bez pola "ftp" przelicza się na ułamki bieżącym FTP,
	# więc po zmianie FTP trzeba go wczytać od nowa (inaczej 200 W z pliku to np. 250 W).
	var key := "%s@%d" % [selected_plan_path, roundi(ftp_w())]
	if not _plan_cache.has(key):
		var res: Dictionary = WorkoutLoader.load_file(selected_plan_path, ftp_w())
		_plan_cache[key] = res.get("plan")
	return _plan_cache[key]


func run_seed() -> int:
	return options.seed_value if options.seed_value >= 0 else randi()


## Moduły na tę wyprawę (z magazynu albo – przy --all-upgrades – wszystkie na maks.).
func run_loadout() -> Loadout:
	if options.all_upgrades:
		var maxed := {}
		for id in UpgradeCatalog.ORDER:
			maxed[id] = UpgradeCatalog.max_level(id)
		var full := Loadout.new(maxed)
		full.crew = full.crew_seats()
		return full
	return progress.loadout()


## FTP gracza (W) – z ustawień; domyślnie 200 W, dopóki gracz nie poda własnego.
func ftp_w() -> float:
	return clampf(float(settings.get("ftp", 200.0)), 80.0, 500.0)


func set_ftp_w(value: float) -> void:
	settings["ftp"] = clampf(roundf(value / 5.0) * 5.0, 80.0, 500.0)
	UpgradeCatalog.rider_ftp_w = ftp_w()
	_save_settings()


## Moc docelowa „zasilania” w jeździe swobodnej: spokojne tempo (65% FTP).
func free_ride_target_w() -> float:
	return roundf(ftp_w() * 0.65 / 5.0) * 5.0


## Automatyczny ogień wieżyczki (wygoda na ciężkich odcinkach) – z ustawień.
func auto_fire_enabled() -> bool:
	return bool(settings.get("auto_fire", false))


func set_auto_fire(enabled: bool) -> void:
	settings["auto_fire"] = enabled
	_save_settings()


## Wspomaganie kierowania: po puszczeniu gałki pojazd sam dociąga do najbliższego pasa.
func steer_assist_enabled() -> bool:
	return bool(settings.get("steer_assist", true))


func set_steer_assist(enabled: bool) -> void:
	settings["steer_assist"] = enabled
	_save_settings()


## Efekty dźwiękowe – z ustawień (domyślnie włączone).
func sound_enabled() -> bool:
	return bool(settings.get("sound", true)) and not options.mute


func set_sound(enabled: bool) -> void:
	settings["sound"] = enabled
	_save_settings()


## Cel tygodnia w TSS – z ustawień; pasek postępu w garażu.
func weekly_tss_goal() -> int:
	return clampi(int(settings.get("weekly_tss", 150)), 50, 1000)


func set_weekly_tss_goal(value: int) -> void:
	settings["weekly_tss"] = clampi(value, 50, 1000)
	_save_settings()


## Skąd pochodzi moc – do osobnych tabel rekordów ("pad", "trainer", "auto").
## W trakcie wyprawy źródłem prawdy jest PowerSource.get_record_tag(); to – dla garażu.
func power_source_tag() -> String:
	return PowerSourceFactory.record_tag(power_source_kind())


## Zapisuje wynik wyprawy (ukończonej albo przerwanej) i pokazuje podsumowanie.
func finish_run(summary: Dictionary) -> void:
	active_run = null
	last_total_before = progress.total_scrap()
	var saved := _store_run(summary)
	var ftp_applied := _apply_ramp_ftp(summary)
	last_summary = summary.duplicate()
	last_summary["saved"] = saved
	last_summary["ftp_applied"] = ftp_applied
	print("Wyprawa zapisana=%s: %s" % [saved, JSON.stringify(summary)])
	if options.quit_on_finish:
		get_tree().quit(0 if saved else 2)
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(SUMMARY_SCENE)


func go_to_start() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(START_SCENE)


## Wyprawa przerwana zamknięciem okna: zapis bez ekranu podsumowania.
func save_interrupted_run(summary: Dictionary) -> bool:
	active_run = null
	var saved := _store_run(summary)
	# Zamknięcie okna w trakcie schłodzenia nie kasuje wyniku testu FTP.
	_apply_ramp_ftp(summary)
	return saved


## Rytuał Progu: nowe FTP z testu (tylko z trenażera – patrz ProgressStore.ramp_ftp_result).
func _apply_ramp_ftp(summary: Dictionary) -> bool:
	var w := ProgressStore.ramp_ftp_result(summary)
	if w <= 0.0:
		return false
	set_ftp_w(w)
	return true


## Start sesji kampanii (garaż, „NASTĘPNA SESJA”): ukończona kampania zaczyna się od nowa,
## zamiast powtarzać ostatnią sesję (Rytuał Progu). Wybór kampanii zostaje zapamiętany.
func prepare_campaign_start() -> void:
	var session := campaign_session()
	if session.is_empty():
		return
	if bool(session["finished"]):
		progress.restart_campaign(str(session["id"]))
	progress.set_campaign_active(str(session["id"]))
	progress.save_data()


## Dopisuje wyprawę i zapisuje plik. Checkpoint znika dopiero po udanym zapisie – gdy zapis
## się nie uda, następny start odzyska wyprawę z checkpointu (run_id chroni przed dublem).
func _store_run(summary: Dictionary) -> bool:
	if not summary.has("run_id") and run_id != "":
		summary["run_id"] = run_id
	progress.record_run(summary)
	var saved := progress.save_data()
	if saved:
		clear_checkpoint()
	return saved


func quit_game() -> void:
	if active_run != null and is_instance_valid(active_run) and active_run.has_method("save_partial_run"):
		active_run.save_partial_run()
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


# --- Okno i wyświetlacz -----------------------------------------------------

## _input (nie _unhandled_input): Alt+Enter w menu nie może „kliknąć” przycisku z fokusem.
func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"next_screen"):
		move_to_next_screen()
		get_viewport().set_input_as_handled()


func toggle_fullscreen() -> void:
	if is_headless():
		return
	var mode := DisplayServer.window_get_mode()
	if mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


## Przenosi okno na kolejny ekran (np. z laptopa na telewizor) i zapamiętuje wybór.
func move_to_next_screen() -> void:
	if is_headless():
		return
	var count := DisplayServer.get_screen_count()
	if count < 2:
		return
	var next := (DisplayServer.window_get_current_screen() + 1) % count
	_move_to_screen(next)
	settings["screen"] = next
	_save_settings()


func _move_to_screen(screen: int) -> void:
	var mode := DisplayServer.window_get_mode()
	var was_fullscreen := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if was_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_current_screen(screen)
	if was_fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)


func _setup_display() -> void:
	if is_headless():
		return
	if options.window_size != Vector2i.ZERO:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(options.window_size)
		DisplayServer.window_set_position(Vector2i(40, 40))
		return
	# Jeśli okno startuje poza ekranem głównym (np. --screen 1), to wybór użytkownika –
	# nie nadpisujemy go zapamiętanym ekranem. (--screen nie trafia do get_cmdline_args.)
	var cli_screen := DisplayServer.window_get_current_screen() != DisplayServer.get_primary_screen()
	var saved_screen := int(settings.get("screen", -1))
	if not cli_screen and saved_screen >= 0 and saved_screen < DisplayServer.get_screen_count():
		_move_to_screen.call_deferred(saved_screen)


# --- Checkpoint wyprawy (ochrona przed awarią) -----------------------------

func _checkpoint_path() -> String:
	return options.save_path.get_basename() + "_checkpoint.json"


## Atomowo (przez .tmp): awaria w trakcie zapisu checkpointu nie zostawia obciętego pliku.
func write_checkpoint(summary: Dictionary) -> void:
	if not summary.has("run_id") and run_id != "":
		summary["run_id"] = run_id
	SafeJsonFile.write(_checkpoint_path(), summary, false, "")


func clear_checkpoint() -> void:
	SafeJsonFile.remove(_checkpoint_path())


## Wyprawa przerwana awarią: dopisujemy jej złom do magazynu przy następnym starcie.
## Wyprawa, która zdążyła się zapisać (ten sam run_id w historii), nie liczy się drugi raz.
func _recover_checkpoint() -> void:
	var recovered := {}
	if recover_checkpoint_into(progress, _checkpoint_path(), recovered):
		_apply_ramp_ftp(recovered)


## Zwraca true, gdy wyprawa z checkpointu została dopisana i zapisana; jej podsumowanie
## trafia wtedy do out (np. wynik Rytuału Progu).
static func recover_checkpoint_into(store: ProgressStore, checkpoint_path: String, out: Dictionary = {}) -> bool:
	var res := SafeJsonFile.read(checkpoint_path)
	var s: Dictionary = res["data"]
	if s.is_empty():
		SafeJsonFile.remove(checkpoint_path)
		for broken: String in res["quarantined"]:
			DirAccess.remove_absolute(broken)  # zepsuty checkpoint nie jest wart przechowywania
		return false
	s["completed"] = false
	s["recovered"] = true
	if not store.record_run(s):
		SafeJsonFile.remove(checkpoint_path)
		return false
	if not store.save_data():
		return false  # checkpoint zostaje – spróbujemy przy następnym starcie
	SafeJsonFile.remove(checkpoint_path)
	out.merge(s, true)
	print("Odzyskano przerwaną wyprawę: +%d złomu" % int(s.get("scrap", 0)))
	return true


# --- Ustawienia lokalne (nie postęp) ---------------------------------------

## Ustawienia z kopią .bak jak postęp: uszkodzony plik nie kasuje np. FTP z testu.
func _load_settings(file_path: String) -> Dictionary:
	var res := SafeJsonFile.read(file_path)
	match int(res["status"]):
		SafeJsonFile.Status.RECOVERED:
			storage_notices.append("Plik ustawień był uszkodzony – odtworzono go z kopii zapasowej.")
		SafeJsonFile.Status.CORRUPT:
			storage_notices.append("Plik ustawień był uszkodzony – przywrócono domyślne (sprawdź FTP).")
	return res["data"]


func _save_settings() -> bool:
	var ok := SafeJsonFile.write(settings_path, settings)
	if not ok:
		push_warning("App: nie udało się zapisać ustawień do %s" % settings_path)
	return ok
