extends SceneTree
## Atrapa mostka trenażera w Godocie (bez Pythona i BLE) – do ręcznych testów rozłączenia:
##   godot --headless --path game --script res://tests/integration/fake_bridge.gd -- --port=8767 --seconds=12
## Przyjmuje połączenia gry, wysyła status "sim" i dane (stała moc) co 250 ms, a po --seconds
## kończy pracę – dla gry wygląda to jak zerwany mostek. Drugie uruchomienie = mostek wrócił.
## Opcje: --port=N (8767), --seconds=S (12), --power=W (200).

var _server := TCPServer.new()
var _peers: Array[WebSocketPeer] = []
var _seconds := 12.0
var _power := 200.0
var _elapsed := 0.0
var _next_frame := 0.0


func _initialize() -> void:
	var port := 8767
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--port="):
			port = int(arg.substr(7))
		elif arg.begins_with("--seconds="):
			_seconds = float(arg.substr(10))
		elif arg.begins_with("--power="):
			_power = float(arg.substr(8))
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
			print("fake_bridge: od gry ", ws.get_packet().get_string_from_utf8())
		if send:
			ws.send_text(JSON.stringify({"type": "data", "power": _power, "cadence": 88.0, "speed": 30.0, "timestamp": Time.get_unix_time_from_system()}))
	if _elapsed >= _seconds:
		print("fake_bridge: koniec (symulowane zerwanie)")
		for ws in _peers:
			ws.close()
		_server.stop()
		return true
	return false
