class_name ErgGuard
extends RefCounted
## Straż ERG: stoi między celem gry (plan, starcie, wyzwanie) a tym, co naprawdę wysyłamy
## do trenażera. Czysta logika, bez sceny.
##
## 1. Rampa: zmiana celu rozkłada się na RAMP_S sekund (w górę i w dół), żeby opór nie
##    szarpał na granicy kroków planu. Sam plan się nie przesuwa – zmienia się tylko komenda.
## 2. Ochrona przed spiralą: w ERG trenażer trzyma waty, więc gdy kadencja spada, opór rośnie,
##    kadencja spada jeszcze bardziej i kolarz staje. Gdy kadencja jest za niska dłużej niż
##    LOW_HOLD_S (albo moc wyraźnie poniżej celu przy słabej kadencji), Zębatka zdejmuje część
##    oporu (RELIEF_FRACTION celu). Przy zatrzymaniu – prawie cały (STOP_W), żeby dało się ruszyć.
##    Po powrocie kadencji powyżej RECOVER_RPM (albo stałym kręceniu co najmniej RECOVER_SLOW_RPM
##    przez RECOVER_SLOW_S) opór wraca płynnie do celu w RECOVER_S sekund. Nawrót spirali
##    w czasie powrotu to nowy epizod.
##
## Nadrzędne: cel planu, widełki w HUD i metryki treningu (zgodność, NP, TSS) liczy się dalej
## względem planu i z mocy z nóg. Straż zmienia wyłącznie komendę ERG, a czas z ulgą jest
## jawnie liczony (relief_s) i trafia do podsumowania wyprawy.
## Źródła bez sterowania oporem (pad, autopilot) idą bez zmian: kontroler woła je wprost.

signal relief_started(stopped: bool)
signal relief_ended

enum Phase { NORMAL, RELIEF, STOPPED, RECOVERING }

## Czas rampy między celami [s].
const RAMP_S := 2.5
## Kadencja poniżej tej wartości przez LOW_HOLD_S = spirala.
const LOW_RPM := 50.0
const LOW_HOLD_S := 2.0
## Albo: kadencja poniżej SAG_RPM i moc poniżej SAG_RATIO celu przez LOW_HOLD_S.
const SAG_RPM := 60.0
const SAG_RATIO := 0.7
## Kadencja poniżej STOP_RPM przez STOP_HOLD_S = zatrzymanie.
const STOP_RPM := 5.0
const STOP_HOLD_S := 1.0
## Powrót: kadencja powyżej RECOVER_RPM, opór wraca do celu w RECOVER_S.
const RECOVER_RPM := 65.0
const RECOVER_S := 6.0
## Albo: kadencja stale co najmniej RECOVER_SLOW_RPM przez RECOVER_SLOW_S (kolarz kręci spokojnie,
## ale już nie spiralą – ulga nie może trwać bez końca, bo HUD pokazuje cel planu).
const RECOVER_SLOW_RPM := LOW_RPM + 5.0
const RECOVER_SLOW_S := 5.0
## Po dużym skoku celu (o więcej niż SAG_JUMP_RATIO) warunek „moc poniżej SAG_RATIO celu” czeka
## tyle sekund: moc trenażera zostaje chwilę w tyle za rampą i to nie jest spirala.
const SAG_GRACE_S := RAMP_S + 2.5
const SAG_JUMP_RATIO := 0.1
## Ulga: tyle celu, ale nie mniej niż RELIEF_MIN_W (i nigdy więcej niż cel).
const RELIEF_FRACTION := 0.55
const RELIEF_MIN_W := 50.0
## Cel przy zatrzymaniu: lekki opór, żeby dało się ruszyć z miejsca.
const STOP_W := 40.0
## Komendy do trenażera najwyżej co tyle sekund (BLE nie lubi zalewu), wyłączenie ERG – od razu.
const SEND_INTERVAL_S := 0.5
## Kolarz „dowozi” obniżony cel, gdy daje co najmniej tyle wysyłanej mocy.
const EXCUSE_RATIO := 0.92

## Rampa i komendy przez straż (tylko źródła sterujące oporem, czyli trenażer).
var smoothing := false
## Ochrona przed spiralą. Uzbraja się dopiero, gdy źródło choć raz poda kadencję > 0
## (trenażer bez czujnika kadencji = ochrona wyłączona, zostaje sama rampa).
var protection := true
var phase := Phase.NORMAL
## Łączny czas, w którym wysyłany cel był obniżony przez ochronę [s].
var relief_s := 0.0
## Ile razy ochrona zdejmowała opór.
var episodes := 0

var _target := 0.0
var _ramp_from := 0.0
var _ramp_t := RAMP_S
var _cap_from := 0.0
var _recover_t := 0.0
var _low_s := 0.0
var _stop_s := 0.0
var _slow_ok_s := 0.0
var _sag_grace := 0.0
var _cadence_seen := false
var _last_power := 0.0
var _sent := -1
var _since_send := 1e9


## Ustawia tryb według źródła mocy: trenażer – rampa i ochrona, reszta – bez zmian.
func configure(source: PowerSource) -> void:
	smoothing = source != null and source.supports_resistance_control()


## Nowy cel gry [W]; 0 = wyłącz ERG (od razu, bez rampy).
func set_target(watts: float) -> void:
	var w := maxf(watts, 0.0)
	if is_equal_approx(w, _target):
		return
	if w <= 0.0 or not smoothing:
		_target = w
		_ramp_t = RAMP_S
		if w <= 0.0:
			_end_relief(false)
		return
	# Rampa startuje od tego, co trenażer trzyma teraz; z wyłączonego ERG – od mocy z nóg
	# (w rozsądnych granicach, żeby pierwszy krok nie był ani skokiem, ani spadkiem do zera).
	if _target > 0.0:
		_ramp_from = ramped_target()
	else:
		_ramp_from = clampf(_last_power, w * 0.5, w * 1.5)
	if absf(w - _ramp_from) > w * SAG_JUMP_RATIO:
		_sag_grace = SAG_GRACE_S
	_target = w
	_ramp_t = 0.0


## Cel gry (planu / starcia) bez rampy i ulgi.
func target() -> float:
	return _target


## Cel po rampie, bez ulgi.
func ramped_target() -> float:
	if _target <= 0.0 or _ramp_t >= RAMP_S:
		return _target
	var k := smoothstep(0.0, 1.0, _ramp_t / RAMP_S)
	return lerpf(_ramp_from, _target, k)


## Wołane co klatkę jazdy z kadencją i mocą z nóg.
func update(delta: float, cadence: float, power_w: float) -> void:
	if delta <= 0.0:
		return
	_last_power = power_w
	_since_send += delta
	_ramp_t = minf(_ramp_t + delta, RAMP_S)
	_sag_grace = maxf(_sag_grace - delta, 0.0)
	if cadence > 0.5:
		_cadence_seen = true
	if not is_armed():
		_low_s = 0.0
		_stop_s = 0.0
		_end_relief(false)
		return
	var goal := ramped_target()
	_stop_s = _stop_s + delta if cadence < STOP_RPM else 0.0
	var low := cadence < LOW_RPM
	if phase == Phase.NORMAL and _sag_grace <= 0.0:
		low = low or (cadence < SAG_RPM and power_w < goal * SAG_RATIO)
	_low_s = _low_s + delta if low else 0.0
	_slow_ok_s = _slow_ok_s + delta if cadence >= RECOVER_SLOW_RPM else 0.0
	match phase:
		Phase.NORMAL, Phase.RECOVERING:
			if _stop_s >= STOP_HOLD_S:
				_enter(Phase.STOPPED)
			elif _low_s >= LOW_HOLD_S:
				_enter(Phase.RELIEF)
			elif phase == Phase.RECOVERING:
				_recover_t += delta
				if _recover_t >= RECOVER_S:
					_end_relief(true)
		Phase.RELIEF:
			if _stop_s >= STOP_HOLD_S:
				_enter(Phase.STOPPED)
			elif cadence > RECOVER_RPM or _slow_ok_s >= RECOVER_SLOW_S:
				_start_recovery()
		Phase.STOPPED:
			if cadence > RECOVER_RPM or _slow_ok_s >= RECOVER_SLOW_S:
				_start_recovery()
	if phase != Phase.NORMAL:
		relief_s += delta


## Czy ochrona przed spiralą działa (trenażer z kadencją i włączony ERG).
func is_armed() -> bool:
	return smoothing and protection and _cadence_seen and _target > 0.0


## Czy wysyłany cel jest teraz obniżony przez ochronę.
func is_relieving() -> bool:
	return phase != Phase.NORMAL


## Kolarz już kręci, a opór dopiero wraca do celu (moc poniżej celu to wtedy zasługa straży).
func is_recovering() -> bool:
	return phase == Phase.RECOVERING


## Czy moc poniżej celu planu jest teraz „winą” straży, nie kolarza: opór dopiero wraca,
## a kolarz dowozi to, co trenażer zadaje. Test narastający nie liczy wtedy porażki.
## W samej uldze (kadencja dalej niska) albo gdy kolarz nie dowozi nawet obniżonego celu – nie.
func excuses_shortfall(power_w: float) -> bool:
	return phase == Phase.RECOVERING and power_w >= output() * EXCUSE_RATIO


## Cel, który powinien teraz trafić do trenażera [W].
func output() -> float:
	var goal := ramped_target()
	if phase == Phase.NORMAL or goal <= 0.0:
		return goal
	return minf(goal, _cap(goal))


## Komenda do wysłania teraz albo -1, gdy nic nowego (zmiany najwyżej co SEND_INTERVAL_S,
## wyłączenie ERG i pierwszy cel po wyłączonym – od razu).
func take_command() -> int:
	var w := roundi(output())
	if w == _sent:
		return -1
	if w > 0 and _sent > 0 and _since_send < SEND_INTERVAL_S:
		return -1
	_sent = w
	_since_send = 0.0
	return w


func _relief_cap(goal: float) -> float:
	return minf(goal, maxf(RELIEF_MIN_W, goal * RELIEF_FRACTION))


func _cap(goal: float) -> float:
	match phase:
		Phase.RELIEF:
			return _relief_cap(goal)
		Phase.STOPPED:
			return minf(goal, STOP_W)
		Phase.RECOVERING:
			var k := smoothstep(0.0, 1.0, _recover_t / RECOVER_S)
			return lerpf(minf(_cap_from, goal), goal, k)
	return goal


func _enter(p: Phase) -> void:
	if p == phase:
		return
	# Z jazdy albo z powrotu (opór już wracał, a kadencja znów siadła) – nowy epizod.
	# Ulga -> postój to ten sam epizod, tylko z mocniejszym zdjęciem oporu.
	var fresh := phase == Phase.NORMAL or phase == Phase.RECOVERING
	phase = p
	_low_s = 0.0
	_slow_ok_s = 0.0
	if fresh:
		episodes += 1
		relief_started.emit(p == Phase.STOPPED)
	elif p == Phase.STOPPED:
		relief_started.emit(true)


func _start_recovery() -> void:
	_cap_from = _cap(ramped_target())
	_recover_t = 0.0
	_low_s = 0.0
	_slow_ok_s = 0.0
	phase = Phase.RECOVERING


func _end_relief(notify: bool) -> void:
	if phase == Phase.NORMAL:
		return
	phase = Phase.NORMAL
	if notify:
		relief_ended.emit()
