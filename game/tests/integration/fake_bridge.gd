extends SceneTree
## Atrapa mostka trenażera w Godocie (bez Pythona i BLE) – do ręcznych testów rozłączenia:
##   godot --headless --path game --script res://tests/integration/fake_bridge.gd -- --port=8767 --seconds=12
## Przyjmuje połączenia gry, wysyła status "sim" i dane (stała moc) co 250 ms, a po --seconds
## kończy pracę – dla gry wygląda to jak zerwany mostek. Drugie uruchomienie = mostek wrócił.
## Opcje: --port=N (8767), --seconds=S (12), --power=W (200).
## Spirala ERG (test straży ERG): --cadence-drop-at=S – od S sekund przez --drop-s=D (8) kadencja
## spada do 35 obr/min, a moc do 75% zadanego ERG. Poza tym w ERG atrapa trzyma zadaną moc.

var _server := TCPServer.new()
var _peers: Array[WebSocketPeer] = []
var _seconds := 12.0
var _power := 200.0
var _elapsed := 0.0
var _next_frame := 0.0
var _drop_at := -1.0
var _drop_s := 8.0
var _erg := 0.0


func _initialize() -> void:
	var port := 8767
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
		elif arg.begins_with("--seconds="):
			_seconds = float(arg.substr(10))
		elif arg.begins_with("--power="):
			_power = float(arg.substr(8))
		elif arg.begins_with("--cadence-drop-at="):
			_drop_at = float(arg.substr(18))
		elif arg.begins_with("--drop-s="):
			_drop_s = float(arg.substr(9))
	var err := _server.listen(port, "127.0.0.1")
	print("fake_bridge: port %d, %.0f s, błąd=%d" % [port, _seconds, err])
	if err != OK:
		quit(1)


func _process(delta: float) -> bool:
	_elapsed += delta
	while _server.is_connection_available():
		var ws := WebSocketPeer.new()
		ws.accept_stream(_server.take_connection())
		_peers.append(ws)
		print("fake_bridge: gra połączona")
	var send := _elapsed >= _next_frame
	if send:
		_next_frame = _elapsed + 0.25
	for ws in _peers:
		ws.poll()
		if ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
			continue
		if not ws.has_meta("greeted"):
			ws.set_meta("greeted", true)
			ws.send_text(JSON.stringify({"type": "status", "state": "sim", "device": "ATRAPA", "erg": null, "grade": null}))
		while ws.get_available_packet_count() > 0:
			var text := ws.get_packet().get_string_from_utf8()
			print("fake_bridge: %.1f s od gry %s" % [_elapsed, text])
			var cmd: Variant = JSON.parse_string(text)
			if cmd is Dictionary and str((cmd as Dictionary).get("cmd", "")) == "erg":
				_erg = float((cmd as Dictionary).get("watts", 0.0))
		if send:
			var dropping := _drop_at >= 0.0 and _elapsed >= _drop_at and _elapsed < _drop_at + _drop_s
			var power := _erg if _erg > 0.0 else _power
			var cadence := 88.0
			if dropping:
				cadence = 35.0
				power *= 0.75
			ws.send_text(JSON.stringify({"type": "data", "power": power, "cadence": cadence, "speed": 30.0, "timestamp": Time.get_unix_time_from_system()}))
	if _elapsed >= _seconds:
		print("fake_bridge: koniec (symulowane zerwanie)")
		for ws in _peers:
			ws.close()
		_server.stop()
		return true
	return false
