class_name HudMessageQueue
extends RefCounted
## Kolejka komunikatów HUD (wyskakujące napisy i duże komunikaty). Zasady:
## - naraz widać jeden komunikat; kolejne czekają w krótkiej kolejce według ważności;
## - ten sam tekst nie ustawia się drugi raz w kolejce – łączy się z widocznym
##   albo czekającym (licznik „×2”, dłuższy czas);
## - gdy czeka komunikat co najmniej tak ważny, bieżący ustępuje po minimalnym czasie
##   pokazu (mniej ważny czeka do końca bieżącego);
## - przerwany przez ważniejszy wraca do kolejki z resztą czasu;
## - drobne (MINOR) są krótkie i przepadają, jeśli czekają za długo – ważne nigdy.

enum Priority { MINOR, NORMAL, IMPORTANT }

## Ile komunikatów może czekać (ważne mogą przekroczyć limit – nie giną).
var max_waiting := 3
## Minimalny czas pokazu [s] według ważności, zanim komunikat ustąpi następnemu.
var min_show_s: Array[float] = [0.5, 1.0, 1.6]
## Czas, po którym czekający drobny komunikat jest już nieaktualny.
var minor_stale_s := 2.0
## Ważniejszy komunikat przerywa bieżący po tylu sekundach.
var preempt_s := 0.35
## Przerwany komunikat wraca do kolejki, jeśli zostało mu co najmniej tyle sekund.
var resume_min_s := 0.8
## Długość wygaszania na końcu [s].
var fade_s := 0.5

var current: Dictionary = {}
var waiting: Array[Dictionary] = []


## Dodaje komunikat. seconds = pełny czas pokazu, gdy nikt nie czeka.
func push(text: String, color: Color = Color.WHITE, seconds: float = 1.6, priority: int = Priority.NORMAL) -> void:
	if text == "":
		return
	priority = clampi(priority, Priority.MINOR, Priority.IMPORTANT)
	if not current.is_empty() and str(current["text"]) == text:
		current["count"] = int(current["count"]) + 1
		current["left"] = maxf(float(current["left"]), seconds)
		return
	for w in waiting:
		if str(w["text"]) == text:
			w["count"] = int(w["count"]) + 1
			w["left"] = maxf(float(w["left"]), seconds)
			w["priority"] = maxi(int(w["priority"]), priority)
			return
	var e := {"text": text, "color": color, "left": seconds, "priority": priority, "count": 1, "age": 0.0, "shown": 0.0}
	if current.is_empty():
		current = e
		return
	_insert(e, false)


## Wstawia do kolejki według ważności: za równymi (nowy) albo przed nimi (wznowiony).
func _insert(e: Dictionary, ahead_of_equal: bool) -> void:
	var priority := int(e["priority"])
	var at := waiting.size()
	for i in waiting.size():
		var p := int(waiting[i]["priority"])
		if priority > p or (ahead_of_equal and priority == p):
			at = i
			break
	waiting.insert(at, e)
	# Nadmiar: odpada ostatni (najmniej ważny, najświeższy z nich), ale nigdy ważny.
	while waiting.size() > max_waiting and int(waiting[waiting.size() - 1]["priority"]) < Priority.IMPORTANT:
		waiting.pop_back()


func tick(delta: float) -> void:
	for w in waiting:
		w["age"] = float(w["age"]) + delta
	waiting = waiting.filter(func(w: Dictionary) -> bool:
		return not (int(w["priority"]) == Priority.MINOR and float(w["age"]) > minor_stale_s))
	if current.is_empty():
		_next()
		return
	current["shown"] = float(current["shown"]) + delta
	current["left"] = float(current["left"]) - delta
	if not waiting.is_empty() and int(waiting[0]["priority"]) >= int(current["priority"]):
		var need := min_show_s[int(current["priority"])]
		if int(waiting[0]["priority"]) > int(current["priority"]):
			need = minf(need, preempt_s)
		if float(current["shown"]) >= need:
			var back := current
			var preempted := int(waiting[0]["priority"]) > int(back["priority"])
			_next()
			# Przerwany przez ważniejszy (np. „ATAK Z LEWEJ!”) nie przepada: wraca na
			# początek swojej grupy ważności z resztą czasu, jeśli coś jeszcze zostało.
			if preempted and float(back["left"]) >= resume_min_s:
				back["age"] = 0.0
				_insert(back, true)
			return
	if float(current["left"]) <= 0.0:
		_next()


func is_showing() -> bool:
	return not current.is_empty()


## Tekst do pokazania (z licznikiem powtórzeń), "" = nic.
func text() -> String:
	if current.is_empty():
		return ""
	var t := str(current["text"])
	var n := int(current["count"])
	return t if n <= 1 else "%s  ×%d" % [t, n]


func color() -> Color:
	return current.get("color", Color.WHITE)


## Krycie: wygasza się w ostatnich fade_s sekundach.
func alpha() -> float:
	if current.is_empty():
		return 0.0
	return clampf(float(current["left"]) / fade_s, 0.0, 1.0) if fade_s > 0.0 else 1.0


func clear() -> void:
	current = {}
	waiting.clear()


func _next() -> void:
	current = {} if waiting.is_empty() else waiting.pop_front()
	if not current.is_empty():
		current["shown"] = 0.0
