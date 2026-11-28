extends TestCase
## Limit klatek: domyślne 60, poziomy w garażu, flaga --fps, brak limitu w headless,
## a symulacja i kierowanie przy 30 kl./s zachowują się tak samo jak przy wysokim FPS.


func test_default_and_normalize() -> void:
	assert_eq(FrameLimit.DEFAULT_FPS, 60)
	assert_eq(FrameLimit.normalize(0.0), 60, "brak/0 = domyślne, nigdy bez limitu")
	assert_eq(FrameLimit.normalize(-5.0), 60)
	assert_eq(FrameLimit.normalize(NAN), 60)
	assert_eq(FrameLimit.normalize(5.0), FrameLimit.MIN_FPS)
	assert_eq(FrameLimit.normalize(1000.0), FrameLimit.MAX_FPS)
	assert_eq(FrameLimit.normalize(89.6), 90)


func test_levels_have_no_unlimited_option() -> void:
	assert_eq(FrameLimit.LEVELS, [30, 60, 90, 120] as Array[int])
	var v := 30
	var seen: Array[int] = []
	for i in 4:
		seen.append(v)
		v = FrameLimit.next_level(v)
	assert_eq(seen, [30, 60, 90, 120] as Array[int])
	assert_eq(v, 30, "po 120 wraca 30")
	assert_eq(FrameLimit.next_level(75), 90, "wartość z flagi -> następny poziom")
	assert_eq(FrameLimit.next_level(200), 30)


func test_launch_flag() -> void:
	assert_eq(LaunchOptions.parse(PackedStringArray(["--fps=30"])).fps, 30)
	assert_eq(LaunchOptions.parse(PackedStringArray(["--fps=9999"])).fps, FrameLimit.MAX_FPS)
	assert_eq(LaunchOptions.parse(PackedStringArray(["--fps=0"])).fps, 0, "0 = z ustawień")
	assert_eq(LaunchOptions.parse(PackedStringArray(["--fps=xyz"])).fps, 0)
	assert_eq(LaunchOptions.new().fps, 0)


func test_effective_limit() -> void:
	assert_eq(FrameLimit.effective(60, 0, true), 0, "headless: nie ustawiamy limitu")
	assert_eq(FrameLimit.effective(120, 0, true), 0)
	assert_eq(FrameLimit.effective(60, 0, false), 60)
	assert_eq(FrameLimit.effective(120, 30, false), 30, "limit z --max-fps (render.sh) nie jest podnoszony")
	assert_eq(FrameLimit.effective(30, 60, false), 30)
	assert_eq(FrameLimit.effective(0, 0, false), 60, "z oknem zawsze jakiś limit")


func test_app_setting_saved_flag_priority_and_headless_untouched() -> void:
	var saved_settings := App.settings.duplicate(true)
	var saved_path: String = App.settings_path
	var had_options := App.options != null
	if not had_options:
		App.options = LaunchOptions.new()
	var saved_flag: int = App.options.fps
	var max_fps_before := Engine.max_fps
	App.settings_path = "user://test_saves/%d/fps_settings.json" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(App.settings_path.get_base_dir())
	App.options.fps = 0
	App.settings.erase("fps")
	assert_eq(App.fps_limit(), 60, "domyślnie 60")
	App.options.fps = 30
	assert_eq(App.fps_limit(), 30, "flaga przed ustawieniem")
	App.set_fps_limit(90)
	assert_eq(App.fps_limit(), 90, "wybór w garażu wygrywa z flagą")
	assert_eq(int(SafeJsonFile.parse_file(App.settings_path).get("fps", 0)), 90, "zapisane z ustawieniami")
	assert_eq(App._load_settings(App.settings_path).get("fps"), 90.0, "odczyt po restarcie")
	assert_true(App.is_headless(), "testy idą w headless")
	assert_eq(Engine.max_fps, max_fps_before, "headless: Engine.max_fps nietknięte")
	App.settings = saved_settings
	App.settings_path = saved_path
	App.options.fps = saved_flag
	if not had_options:
		App.options = null


## Jazda przy 30 kl./s: ten sam dystans i prędkość co przy 120 kl./s (krok symulacji 1/30 s).
func test_vehicle_at_30_fps_matches_high_fps() -> void:
	var slow := VehicleModel.new()
	var fast := VehicleModel.new()
	for i in 30 * 60:
		slow.step(1.0 / 30.0, 220.0)
	for i in 120 * 60:
		fast.step(1.0 / 120.0, 220.0)
	assert_near(slow.speed_mps, fast.speed_mps, fast.speed_mps * 0.01, "prędkość po minucie")
	assert_near(slow.distance_m, fast.distance_m, fast.distance_m * 0.01, "dystans po minucie")


## Kierowanie przy 30 kl./s: skok o pas i gałka dochodzą do celu bez przestrzelenia.
func test_steering_at_30_fps_is_stable() -> void:
	var lanes := LaneModel.new()
	lanes.request_change(1)
	var max_x := lanes.x_m
	for i in 30:
		lanes.step(1.0 / 30.0)
		max_x = maxf(max_x, lanes.x_m)
	assert_near(lanes.x_m, lanes.lane_center(2), 0.001, "pas osiągnięty w 1 s")
	assert_true(max_x <= lanes.lane_center(2) + 0.001, "bez przestrzelenia")
	lanes.steer(-1.0)
	for i in 15:
		lanes.step(1.0 / 30.0)
	lanes.steer(0.0)
	for i in 60:
		lanes.step(1.0 / 30.0)
	assert_true(lanes.x_m >= lanes.min_x() and lanes.x_m <= lanes.max_x(), "w granicach jezdni")
	assert_near(lanes.x_m, lanes.lane_center(lanes.target_lane), 0.01, "wspomaganie dociągnęło do pasa")


## Cała symulacja wyprawy z krokiem 1/30 s: czas i dystans liczą się poprawnie.
func test_run_simulation_at_30_fps() -> void:
	var sim := RunSimulation.new(60.0, 7)
	var steps := 0
	while not sim.expedition.finished and steps < 30 * 70:
		sim.step(1.0 / 30.0, 200.0)
		steps += 1
	assert_true(sim.expedition.finished, "wyprawa kończy się po zadanym czasie")
	assert_between(float(steps), 30.0 * 60.0 - 2.0, 30.0 * 60.0 + 2.0)
	assert_true(sim.vehicle.distance_m > 300.0, "pojazd przejechał trasę: %.0f m" % sim.vehicle.distance_m)
