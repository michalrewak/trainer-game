extends TestCase
## HUD: kolejka komunikatów, miejsce komunikatu omijające gadającą głowę, skala HUD
## (ustawienie, flaga, obszar na 16:9 i 21:9) i odchudzona lewa kolumna w treningu.

const SCREEN := Rect2(24, 24, 1872, 1032)
## Okno gadającej głowy w prawym górnym rogu (jak w grze przy 100%).
const HEAD := Rect2(1180, 330, 700, 210)


func test_queue_shows_one_and_keeps_order_by_priority() -> void:
	var q := HudMessageQueue.new()
	q.push("A", Color.WHITE, 2.0, HudMessageQueue.Priority.NORMAL)
	q.push("B", Color.WHITE, 2.0, HudMessageQueue.Priority.NORMAL)
	q.push("C", Color.WHITE, 2.0, HudMessageQueue.Priority.IMPORTANT)
	assert_eq(q.text(), "A", "pierwszy widoczny od razu")
	assert_eq(q.waiting.size(), 2)
	assert_eq(str(q.waiting[0]["text"]), "C", "ważny czeka przed zwykłym")
	q.tick(0.2)
	assert_eq(q.text(), "A", "przerwanie dopiero po krótkim pokazie")
	q.tick(0.3)
	assert_eq(q.text(), "C", "ważny przerywa zwykły")
	var order: Array[String] = ["C"]
	for i in 80:
		q.tick(0.1)
		if q.is_showing() and q.text() != order[order.size() - 1]:
			order.append(q.text())
	assert_eq(order, ["C", "A", "B"] as Array[String], "przerwany wraca przed czekającym, zwykły nie przepadł")
	assert_false(q.is_showing(), "po czasie kolejka pusta")


func test_urgent_short_message_preempts_and_is_not_lost() -> void:
	# Jak w HUD: duże komunikaty, „ATAK Z LEWEJ!” z jawnym wysokim priorytetem.
	var q := HudMessageQueue.new()
	q.max_waiting = 2
	q.min_show_s = [1.2, 2.0, 2.5]
	q.push("PLĄDRUJ!", Color.WHITE, 2.5, HudMessageQueue.Priority.NORMAL)
	q.tick(0.1)
	q.push("ATAK Z LEWEJ!", Color.WHITE, 1.2, HudMessageQueue.Priority.IMPORTANT)
	q.tick(0.3)
	assert_eq(q.text(), "ATAK Z LEWEJ!", "pilny wchodzi od razu")
	for i in 13:
		q.tick(0.1)
	assert_eq(q.text(), "PLĄDRUJ!", "przerwany wraca po pilnym")
	# Krótki ważny za długim ważnym czeka, ale się nie przedawnia.
	var q2 := HudMessageQueue.new()
	q2.min_show_s = [1.2, 2.0, 2.5]
	q2.push("NATARCIE 1 z 3", Color.WHITE, 4.0, HudMessageQueue.Priority.IMPORTANT)
	q2.push("ATAK Z PRAWEJ!", Color.WHITE, 1.2, HudMessageQueue.Priority.IMPORTANT)
	for i in 26:
		q2.tick(0.1)
	assert_eq(q2.text(), "ATAK Z PRAWEJ!", "po minimalnym pokazie poprzedniego")


func test_soft_rects_snap_outward_to_grid() -> void:
	var a := HudLayout.snap_out(Rect2(40, 70, 601, 180))
	var b := HudLayout.snap_out(Rect2(40, 70, 611, 183))
	assert_eq(a, Rect2(32, 64, 640, 192), "rozszerzony na zewnątrz do 32 px")
	assert_eq(a, b, "drobna zmiana szerokości panelu – ten sam prostokąt")
	assert_eq(HudLayout.snap_out(Rect2()), Rect2(), "pusty bez zmian")


func test_queue_merges_repeats_with_counter() -> void:
	var q := HudMessageQueue.new()
	q.push("ZDERZENIE!", Color.RED, 1.6)
	q.push("ZDERZENIE!", Color.RED, 1.6)
	q.push("ZDERZENIE!", Color.RED, 1.6)
	assert_eq(q.text(), "ZDERZENIE!  ×3", "powtórzenia łączą się z widocznym")
	assert_true(q.waiting.is_empty())
	q.push("UNIK!", Color.GREEN, 1.0)
	q.push("UNIK!", Color.GREEN, 1.0)
	assert_eq(q.waiting.size(), 1, "czekający też się łączy")
	assert_eq(int(q.waiting[0]["count"]), 2)


func test_minor_are_short_and_go_stale_important_never_dropped() -> void:
	var q := HudMessageQueue.new()
	q.max_waiting = 2
	q.push("ZWYKŁY", Color.WHITE, 10.0, HudMessageQueue.Priority.NORMAL)
	q.push("drobny", Color.WHITE, 1.0, HudMessageQueue.Priority.MINOR)
	q.push("W1", Color.WHITE, 3.0, HudMessageQueue.Priority.IMPORTANT)
	q.push("W2", Color.WHITE, 3.0, HudMessageQueue.Priority.IMPORTANT)
	q.push("W3", Color.WHITE, 3.0, HudMessageQueue.Priority.IMPORTANT)
	var texts: Array[String] = []
	for w in q.waiting:
		texts.append(str(w["text"]))
	assert_eq(texts, ["W1", "W2", "W3"] as Array[String], "ważne zostają mimo limitu, drobny odpadł")
	var q2 := HudMessageQueue.new()
	q2.push("DŁUGI", Color.WHITE, 10.0, HudMessageQueue.Priority.IMPORTANT)
	q2.push("O WŁOS!", Color.WHITE, 0.9, HudMessageQueue.Priority.MINOR)
	for i in 25:
		q2.tick(0.1)
	assert_eq(q2.text(), "DŁUGI")
	assert_true(q2.waiting.is_empty(), "drobny, który czekał za długo, przepada")


func test_waiting_shortens_current() -> void:
	var q := HudMessageQueue.new()
	q.push("PIERWSZY", Color.WHITE, 5.0)
	q.push("DRUGI", Color.WHITE, 5.0)
	q.tick(0.9)
	assert_eq(q.text(), "PIERWSZY")
	q.tick(0.2)
	assert_eq(q.text(), "DRUGI", "po minimalnym pokazie ustępuje czekającemu")


func test_auto_priority_from_duration() -> void:
	assert_eq(Hud.auto_priority(0.9, 1.2, 2.0), HudMessageQueue.Priority.MINOR)
	assert_eq(Hud.auto_priority(1.6, 1.2, 2.0), HudMessageQueue.Priority.NORMAL)
	assert_eq(Hud.auto_priority(2.5, 1.2, 2.0), HudMessageQueue.Priority.IMPORTANT)


func test_place_keeps_preferred_when_free() -> void:
	var r := HudLayout.place(Vector2(400, 100), Vector2(960, 500), SCREEN, [HEAD] as Array[Rect2])
	assert_near(r.get_center().x, 960.0, 0.5)
	assert_near(r.get_center().y, 500.0, 0.5)


func test_place_never_covers_head() -> void:
	# Długi napis na środku wjeżdżał na portret – teraz przesuwa się w lewo.
	var size := Vector2(1100, 100)
	var r := HudLayout.place(size, Vector2(960, 500), SCREEN, [HEAD] as Array[Rect2])
	assert_false(r.intersects(HEAD), "napis nie nachodzi na głowę: %s" % r)
	assert_true(SCREEN.encloses(r), "napis na ekranie")
	assert_near(r.get_center().y, 500.0, 0.5, "przesunięty w poziomie, nie w pionie")
	# Panel z lewej (miękka przeszkoda) też jest omijany, jeśli się da.
	var left := Rect2(40, 420, 300, 200)
	var r2 := HudLayout.place(size, Vector2(960, 500), SCREEN, [HEAD] as Array[Rect2], [left] as Array[Rect2])
	assert_false(r2.intersects(HEAD))
	assert_false(r2.intersects(left), "omija też panel z lewej: %s" % r2)
	# Gdy miejsca brak, ustępuje panel, ale nigdy głowa.
	var wall := Rect2(24, 24, 1150, 1032)
	var r3 := HudLayout.place(size, Vector2(960, 500), SCREEN, [HEAD] as Array[Rect2], [wall] as Array[Rect2])
	assert_false(r3.intersects(HEAD), "głowa twarda nawet bez wolnego miejsca: %s" % r3)
	# Ciasno: wybiera miejsce, które najmniej zasłania panele.
	var big := Rect2(24, 24, 1150, 600)
	var r4 := HudLayout.place(Vector2(600, 120), Vector2(600, 400), SCREEN, [HEAD] as Array[Rect2], [big, Rect2(24, 700, 1872, 356)] as Array[Rect2])
	assert_false(r4.intersects(HEAD))
	assert_true(r4.intersection(big).get_area() + r4.intersection(Rect2(24, 700, 1872, 356)).get_area() < 600.0 * 120.0 * 0.5, "zasłania mniej niż pół napisu: %s" % r4)


func test_find_free_reports_no_room() -> void:
	var wall := Rect2(0, 0, 1920, 1080)
	assert_eq(HudLayout.find_free(Vector2(500, 100), Vector2(960, 500), SCREEN, [wall] as Array[Rect2]), Rect2(), "brak miejsca = pusty prostokąt")
	var r := HudLayout.find_free(Vector2(500, 100), Vector2(960, 500), SCREEN, [HEAD] as Array[Rect2])
	assert_true(r.size != Vector2.ZERO)


func test_place_avoids_message_and_head_together() -> void:
	var msg := Rect2(400, 300, 1000, 160)
	var r := HudLayout.place(Vector2(900, 100), Vector2(960, 400), SCREEN, [HEAD, msg] as Array[Rect2])
	assert_false(r.intersects(HEAD))
	assert_false(r.intersects(msg))
	assert_true(SCREEN.encloses(r))


func test_scale_levels_label_and_normalize() -> void:
	assert_near(HudLayout.normalize_scale(115.0), 1.15, 0.001, "procent")
	assert_near(HudLayout.normalize_scale(1.3), 1.3, 0.001)
	assert_near(HudLayout.normalize_scale(0.0), 1.0, 0.001)
	assert_near(HudLayout.normalize_scale(5.0), HudLayout.MAX_SCALE, 0.001)
	assert_near(HudLayout.normalize_scale(NAN), 1.0, 0.001)
	var v := 1.0
	var seen: Array[float] = []
	for i in HudLayout.SCALE_LEVELS.size():
		seen.append(v)
		v = HudLayout.next_scale(v)
	assert_near(v, 1.0, 0.001, "pełne kółko")
	assert_eq(seen, [1.0, 1.15, 1.3, 0.9] as Array[float])
	assert_eq(HudLayout.scale_label(1.15), "115%")


func test_frame_16_9_and_21_9() -> void:
	var f := HudLayout.frame(Vector2(1920, 1080), 1.3)
	assert_near(float(f["scale"]), 1.3, 0.001)
	assert_eq((f["rect"] as Rect2), Rect2(0, 0, 1920, 1080))
	assert_true((f["virtual"] as Vector2).y >= HudLayout.MIN_VIRTUAL_HEIGHT, "przy 130% HUD ma dość miejsca w pionie")
	# 21:9 (3440×1440 po rozciągnięciu płótna: 2580×1080) – HUD w środkowym pasie 16:9.
	var w := HudLayout.frame(Vector2(2580, 1080), 1.0)
	var r: Rect2 = w["rect"]
	assert_near(r.size.x, 1920.0, 0.5)
	assert_near(r.position.x, 330.0, 0.5, "pas wyśrodkowany")
	# Niskie okno: skala przycięta, panele się mieszczą.
	var low := HudLayout.frame(Vector2(1280, 720), 1.3)
	assert_true((low["virtual"] as Vector2).y >= HudLayout.MIN_VIRTUAL_HEIGHT - 0.5)


func test_launch_flag_and_app_setting() -> void:
	assert_near(LaunchOptions.parse(PackedStringArray(["--hud-scale=130"])).hud_scale, 1.3, 0.001)
	assert_near(LaunchOptions.parse(PackedStringArray(["--hud-scale=1.15"])).hud_scale, 1.15, 0.001)
	assert_near(LaunchOptions.parse(PackedStringArray(["--hud-scale=x"])).hud_scale, 0.0, 0.001)
	assert_true(LaunchOptions.parse(PackedStringArray(["--hud-demo"])).hud_demo)
	assert_false(LaunchOptions.parse(PackedStringArray([])).hud_demo)
	var saved_settings := App.settings.duplicate(true)
	var saved_path: String = App.settings_path
	var had_options := App.options != null
	if not had_options:
		App.options = LaunchOptions.new()
	var saved_flag: float = App.options.hud_scale
	App.settings_path = "user://test_saves/%d/hud_settings.json" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(App.settings_path.get_base_dir())
	App.options.hud_scale = 0.0
	App.settings.erase("hud_scale")
	assert_near(App.hud_scale(), 1.0, 0.001, "domyślnie 100%")
	App.options.hud_scale = 1.3
	assert_near(App.hud_scale(), 1.3, 0.001, "flaga przed ustawieniem")
	App.set_hud_scale(1.15)
	assert_near(App.hud_scale(), 1.15, 0.001, "wybór w garażu wygrywa z flagą")
	var stored := SafeJsonFile.parse_file(App.settings_path)
	assert_near(float(stored.get("hud_scale", 0.0)), 1.15, 0.001, "zapisane z ustawieniami")
	App.settings = saved_settings
	App.settings_path = saved_path
	App.options.hud_scale = saved_flag
	if not had_options:
		App.options = null


func test_hud_scale_applies_to_root() -> void:
	var hud := Hud.new()
	hud._ready()
	hud.hud_scale = 1.3
	# 3440×1440 po rozciągnięciu płótna (canvas_items, expand) to 2580×1080.
	hud.apply_frame_for(Vector2(2580, 1080))
	assert_near(hud.current_scale(), 1.3, 0.001)
	assert_near(hud._root.position.x, 330.0, 0.5, "21:9 – pas 16:9 na środku")
	assert_near(hud._root.size.x * 1.3, 1920.0, 1.0)
	assert_near(hud._root.scale.x, 1.3, 0.001)
	hud.free()


func test_popups_queue_in_hud_and_left_column_slims_in_training() -> void:
	var hud := Hud.new()
	hud._ready()
	hud.show_popup("ZDERZENIE!", Palette.UI_BAD)
	hud.flash_hit(0)
	hud.show_popup("KOMPLET ZLECEŃ! +1 PALIWA", Palette.UI_GOOD, 2.5)
	hud._tick_messages(0.1)
	assert_eq(hud._popup.text, "ZDERZENIE!  ×2", "powtórzony napis z licznikiem")
	hud._tick_messages(0.4)
	assert_eq(hud._popup.text, "KOMPLET ZLECEŃ! +1 PALIWA", "ważny po chwili")
	hud.show_message("ZLECENIE WYKONANE", 3.5)
	hud.show_message("MINUTA DO OSADY", 3.0)
	hud._tick_messages(0.1)
	assert_eq(hud._message.text, "ZLECENIE WYKONANE", "drugi komunikat czeka, nie zastępuje")
	var blocks: Array[Dictionary] = []
	hud.set_workout(blocks, "Szybki test")
	assert_false(hud.is_compact(), "sam trening – pełny panel")
	hud.update_convoy({"title": "SMALEC", "status": "PRZY SPRZĘGU", "rel": 0.0})
	assert_true(hud.is_compact(), "trening ze starciem – odchudzona lewa kolumna")
	assert_false(hud._next_label.visible, "„Dalej” schowane")
	assert_false(hud._workout_title.visible, "nazwa planu schowana")
	hud.update_convoy({})
	assert_false(hud.is_compact(), "po starciu wraca pełny panel")
	assert_true(hud._next_label.visible)
	hud.free()
