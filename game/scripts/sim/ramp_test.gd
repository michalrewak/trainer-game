class_name RampTest
extends RefCounted
## Test FTP jako „Rytuał Progu”: test narastający (ramp test). Po rozgrzewce cel rośnie
## co minutę o stały stopień, aż zawodnik nie utrzyma mocy. Wynik: FTP = 75% najlepszej
## średniej mocy z jednej minuty – standardowy przelicznik testu narastającego.
## Test kończy się sam: gdy moc przez kilka sekund jest wyraźnie poniżej celu, plan zostaje
## obcięty w tym miejscu i dostaje krótkie schłodzenie. Czysta logika.

signal step_reached(number: int, target_w: float)
signal finished(result_ftp_w: float, steps_done: int)

## Moc poniżej tylu celu przez FAIL_S sekund = koniec testu.
const FAIL_RATIO := 0.85
const FAIL_S := 8.0
## Wynik liczy się dopiero po tylu ukończonych stopniach (krótszy test nic nie mówi).
const MIN_STEPS := 4
const FTP_FACTOR := 0.75
const COOLDOWN_S := 180.0
## Ostatni stopień przejechany do końca: test kończy się tyle sekund przed końcem planu,
## żeby wyprawa zdążyła się wydłużyć o schłodzenie (inaczej kończy się razem z planem).
const END_MARGIN_S := 2.0
## Symulowany ERG (pad, autopilot) „pęka” na tylu FTP – sam trzyma cel, więc bez sufitu
## test nigdy by się nie skończył porażką.
const SIM_ERG_CAP := 1.35
## Straż ERG (ErgGuard) może zdjąć opór po chwilowym zachwianiu kadencji – test biegnie dalej.
## Druga spirala w krótkim odstępie (bez CLEAN_RESET_S czystej jazdy w celu pomiędzy) =
## nogi powiedziały dość, test się kończy (inaczej ulga za ulgą ciągnęłaby test minutami ponad
## realny limit). Pojedyncze zachwiania daleko od limitu (picie, wstanie z siodła) nie kończą testu.
const FREE_ERG_RELIEFS := 1
const CLEAN_RESET_S := 60.0

var plan: WorkoutPlan
var ftp_w := 200.0
var done := false
## Ukończone pełne stopnie.
var steps_done := 0
## Nowe FTP [W]; 0 = test za krótki, wynik nieważny.
var result_ftp_w := 0.0

## Ile razy straż ERG zdejmowała opór na stopniach testu.
var erg_reliefs := 0
## Ulgi od ostatniej minuty czystej jazdy w celu (to one decydują o „pęknięciu”).
var erg_strikes := 0

var _below_s := 0.0
var _last_index := 0
var _last_relief_episode := -1
var _cracked := false
var _clean_s := 0.0


func _init(p_plan: WorkoutPlan, p_ftp_w: float) -> void:
	plan = p_plan
	ftp_w = p_ftp_w


## Wołane co klatkę. Zwraca true w klatce, w której test właśnie się zakończył
## (plan jest już wtedy obcięty – wołający powinien skrócić wyprawę do długości planu).
## hold = true, gdy straż ERG właśnie oddaje opór po spirali, a kolarz dowozi obniżony cel
## (ErgGuard.excuses_shortfall): licznik porażki stoi w miejscu – ani nie rośnie, ani się nie zeruje.
func step(delta: float, t: float, power_w: float, metrics: TrainingMetrics, hold: bool = false) -> bool:
	if done or delta <= 0.0:
		return false
	var i := plan.step_index_at(t)
	if i <= 0:
		# Rozgrzewka (krok 0) albo koniec planu bez porażki: zawodnik przeszedł wszystkie stopnie.
		if i < 0:
			_finish(plan.total_duration_s() - 0.01, metrics)
			return true
		return false
	if i != _last_index:
		_last_index = i
		steps_done = i - 1
		step_reached.emit(i, roundf(plan.target_watts_at(t, ftp_w)))
	if i == plan.step_count() - 1 and t >= plan.total_duration_s() - END_MARGIN_S:
		# Ostatni stopień ukończony bez porażki.
		steps_done = i
		_finish(t, metrics)
		return true
	var target := plan.target_watts_at(t, ftp_w)
	if power_w >= target * FAIL_RATIO:
		_below_s = 0.0
		if not hold:
			_clean_s += delta
			if _clean_s >= CLEAN_RESET_S:
				erg_strikes = 0
	elif not hold:
		_below_s += delta
	if _below_s >= FAIL_S or _cracked:
		_finish(t, metrics)
		return true
	return false


## Czy źródło to prawdziwy opór i prawdziwe nogi (trenażer, nie symulator mostka ani pad).
static func real_resistance(power: PowerSource) -> bool:
	return power.supports_resistance_control() and power.sets_records()


## Cel ERG na teście: prawdziwy trenażer dostaje cel planu, symulacja – najwyżej SIM_ERG_CAP × FTP.
static func erg_target(target_w: float, p_ftp_w: float, real_resistance: bool) -> float:
	return target_w if real_resistance else minf(target_w, p_ftp_w * SIM_ERG_CAP)


## Straż ERG zdjęła opór (epizod o numerze `episode`; przejście ulga -> postój to ten sam
## epizod). Liczy się tylko na stopniach testu, nie w rozgrzewce.
func note_erg_relief(episode: int) -> void:
	if done or _last_index <= 0 or episode == _last_relief_episode:
		return
	_last_relief_episode = episode
	erg_reliefs += 1
	if _clean_s >= CLEAN_RESET_S:
		erg_strikes = 0
	erg_strikes += 1
	_clean_s = 0.0
	if erg_strikes > FREE_ERG_RELIEFS:
		_cracked = true


func _finish(t: float, metrics: TrainingMetrics) -> void:
	done = true
	var best_minute := metrics.best_power(1)
	result_ftp_w = roundf(best_minute * FTP_FACTOR) if steps_done >= MIN_STEPS and best_minute > 0.0 else 0.0
	# Plan kończy się tu i teraz: obcięty krok plus schłodzenie.
	var i := plan.step_index_at(t)
	if i >= 0:
		plan.steps[i].duration_s = maxf(1.0, plan.time_in_step_s(t))
		plan.steps.resize(i + 1)
	plan.add_step(WorkoutStep.new(WorkoutStep.Kind.COOLDOWN, COOLDOWN_S, 0.5, 0.4, 0.0, "Schłodzenie"))
	finished.emit(result_ftp_w, steps_done)
