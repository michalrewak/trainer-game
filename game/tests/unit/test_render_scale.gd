extends TestCase
## Skala renderu 3D: poziomy w garażu, flaga --render-scale i ustawienie viewportu.


func test_normalize_accepts_fraction_and_percent() -> void:
	assert_near(RenderScale.normalize(0.5), 0.5, 0.001)
	assert_near(RenderScale.normalize(75.0), 0.75, 0.001, "procent")
	assert_near(RenderScale.normalize(100.0), 1.0, 0.001)
	assert_near(RenderScale.normalize(0.1), RenderScale.MIN_SCALE, 0.001, "przycięcie od dołu")
	assert_near(RenderScale.normalize(250.0), 1.0, 0.001, "przycięcie od góry")
	assert_near(RenderScale.normalize(0.0), 1.0, 0.001, "zero = pełna jakość")
	assert_near(RenderScale.normalize(-3.0), 1.0, 0.001)
	assert_near(RenderScale.normalize(NAN), 1.0, 0.001)


func test_levels_cycle_through_all_and_wrap() -> void:
	var seen: Array[float] = []
	var v := 1.0
	for i in RenderScale.LEVELS.size():
		seen.append(v)
		v = RenderScale.next_level(v)
	assert_near(v, 1.0, 0.001, "po ostatnim poziomie wraca 100%")
	assert_eq(seen.size(), RenderScale.LEVELS.size())
	assert_near(seen[seen.size() - 1], 0.5, 0.001, "najniższy poziom 50%")
	# Wartość spoza listy (np. z flagi 0.8) przechodzi do następnego niższego poziomu.
	assert_near(RenderScale.next_level(0.8), 0.6, 0.001)
	assert_eq(RenderScale.label(0.75), "75%")


func test_launch_flag() -> void:
	assert_near(LaunchOptions.parse(PackedStringArray(["--render-scale=0.5"])).render_scale, 0.5, 0.001)
	assert_near(LaunchOptions.parse(PackedStringArray(["--render-scale=60"])).render_scale, 0.6, 0.001)
	assert_near(LaunchOptions.parse(PackedStringArray(["--render-scale=abc"])).render_scale, 0.0, 0.001, "śmieci = z ustawień")
	assert_near(LaunchOptions.parse(PackedStringArray([])).render_scale, 0.0, 0.001)


func test_apply_scales_only_3d_of_viewport() -> void:
	var vp := SubViewport.new()
	RenderScale.apply(vp, 0.5)
	assert_near(vp.scaling_3d_scale, 0.5, 0.001)
	assert_eq(vp.scaling_3d_mode, Viewport.SCALING_3D_MODE_FSR, "poniżej 100% – FSR")
	RenderScale.apply(vp, 1.0)
	assert_near(vp.scaling_3d_scale, 1.0, 0.001)
	assert_eq(vp.scaling_3d_mode, Viewport.SCALING_3D_MODE_BILINEAR)
	vp.free()


func test_app_setting_and_flag_priority() -> void:
	var saved_settings := App.settings.duplicate(true)
	var saved_path: String = App.settings_path
	var had_options := App.options != null
	if not had_options:
		App.options = LaunchOptions.new()
	var saved_flag: float = App.options.render_scale
	App.settings_path = "user://test_saves/%d/render_settings.json" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(App.settings_path.get_base_dir())
	App.options.render_scale = 0.0
	App.settings.erase("render_scale")
	assert_near(App.render_scale(), 1.0, 0.001, "domyślnie pełna jakość")
	App.options.render_scale = 0.6
	assert_near(App.render_scale(), 0.6, 0.001, "flaga przed ustawieniem")
	App.set_render_scale(0.75)
	assert_near(App.render_scale(), 0.75, 0.001, "wybór w garażu wygrywa z flagą")
	var stored := SafeJsonFile.parse_file(App.settings_path)
	assert_near(float(stored.get("render_scale", 0.0)), 0.75, 0.001, "zapisane z pozostałymi ustawieniami")
	App.settings = saved_settings
	App.settings_path = saved_path
	App.options.render_scale = saved_flag
	App.apply_render_scale()
	if not had_options:
		App.options = null
