extends SceneTree
## Podgląd wszystkich gadających głów naraz (kontrola wyglądu):
##   godot --path game --script tests/show_busts.gd -- wyjscie.png

var _heads: Array[TalkingHead] = []
var _t := 0.0
var _done := false


func _initialize() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.55, 0.36, 0.22)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var col := VBoxContainer.new()
	col.position = Vector2(40, 30)
	col.add_theme_constant_override("separation", 14)
	root.add_child(col)
	var chat := Chatter.new()
	var events := {Chatter.BARON: "pace_fast", Chatter.SLAVE: "cage_hit", Chatter.MECH: "convoy_hint", Chatter.PRIEST: "cadence_low", Chatter.RAIDER: "raider"}
	for who: String in events:
		var head := TalkingHead.new()
		col.add_child(head)
		var line := chat.line(str(events[who]))
		head.say(Chatter.make(who, str(line["text"])), 2)
		_heads.append(head)


func _process(delta: float) -> bool:
	_t += delta
	for h in _heads:
		h.tick(delta)
	if _t > 2.0 and not _done:
		_done = true
		var args := OS.get_cmdline_user_args()
		var path := args[0] if args.size() > 0 else "user://busts.png"
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png(path)
		print("Zapisano: ", path)
		# Arkusz powiększonych portretów (ocena szczegółów): obok siebie, ×3.
		var zoom := 3
		var px := int(TalkingHead.PORTRAIT_PX)
		var sheet := Image.create(px * zoom * _heads.size(), px * zoom, false, img.get_format())
		for i in _heads.size():
			var frame := _heads[i].get_child(0).get_child(0) as Control
			# Współrzędne kontrolek → piksele okna (okno bywa skalowane).
			var r := Rect2i(root.get_final_transform() * frame.get_global_rect())
			var part := img.get_region(r)
			part.resize(px * zoom, px * zoom, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(part, Rect2i(0, 0, px * zoom, px * zoom), Vector2i(i * px * zoom, 0))
		var zpath := path.get_basename() + "_zoom.png"
		sheet.save_png(zpath)
		print("Zapisano: ", zpath)
		quit()
	return false
