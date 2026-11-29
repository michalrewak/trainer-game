extends SceneTree
## Test sterowania „od wejścia do pojazdu”: wstrzykuje zdarzenia pada i klawiatury
## (Input.parse_input_event) do prawdziwego garażu i prawdziwej sceny wyprawy (bez autopilota)
## i sprawdza, że trafiają do mocy, kierowania, wieżyczki, dopalacza i pauzy.
##   godot --headless --path game --script res://tests/input_drive.gd -- --save=user://test_input.json --settings=user://test_input_settings.json
## Bez prawdziwego pada: GamepadPowerSource.simulated_pad udaje podłączony pad.
## Kroki są w tests/integration/input_drive_steps.gd (wczytywane dopiero, gdy jest autoload App).
## Kod wyjścia: 0 = wszystko działa, 1 = błędy.


func _initialize() -> void:
	var steps: Node = (load("res://tests/integration/input_drive_steps.gd") as GDScript).new()
	steps.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child.call_deferred(steps)
	(func() -> void: steps.run()).call_deferred()
