class_name Economy
extends RefCounted
## Ekonomia wyprawy: dochód ma wynikać z WZGLĘDNEGO wysiłku (procent FTP, czas w widełkach,
## TSS), a nie z bezwzględnych watów. Dwóch jeźdźców o różnym FTP, jadących tak samo ciężko
## względem siebie, zarabia podobnie. Czysta logika; liczby sprawdza tests/economy_report.gd.
##
## W świecie gry:
## - REWIR WEDŁUG RANGI. Osada przydziela drogi według rangi: kto ciągnie więcej watów, jedzie
##   dalej w pustkowie, gdzie złom, kanistry i wraki leżą rzadziej (bliższe drogi zostawia się
##   słabszym). Na minutę jazdy wypada więc tyle samo łupu przy tym samym procencie FTP.
## - FRACHT. Osada docelowa płaci za kurs: za każdą minutę jazdy w widełkach celu, tym więcej,
##   im cięższy był odcinek względem FTP (stawka liczona jak TSS) i im węższe widełki – kurs
##   z rozkładem (trening) płaci pełną stawkę, luźny wypad po złom ćwierć. Punktualność się
##   opłaca: całość mnoży odsetek czasu w widełkach. Kurs przerwany przed czasem – bez frachtu.
## - STRATY mają sufit: jedna wpadka pod koniec długiego kursu nie zabiera godziny pracy.

const SRC_TRACK := "track"
const SRC_STREAK := "streak"
const SRC_WRECKS := "wrecks"
const SRC_CRATES := "crates"
const SRC_CONTRACTS := "contracts"
const SRC_CHALLENGES := "challenges"
const SRC_BOSS := "boss"
const SRC_OTHER := "other"
const SRC_COMBAT := "combat"
const SRC_RAIDS := "raids"
const SRC_CONVOYS := "convoys"
const SRC_FRACHT := "fracht"

## FTP odniesienia: przy nim odległości na trasie zostają takie jak w generatorze.
const REFERENCE_FTP_W := 200.0
## Tempo odniesienia rewiru: spokojna jazda swobodna (cel 65% FTP).
const REWIR_PACE := 0.65
## Złom za jeden punkt TSS przejechany w widełkach planu (przed mnożnikiem punktualności).
const FRACHT_PER_TSS := 30.0
## Widełki planu treningowego (±5%) – przy nich stawka jest pełna; szersze płacą mniej.
const FULL_RATE_BAND := 0.1
const MIN_RATE := 0.25

static var _scale_cache: Dictionary = {}


## Mnożnik odległości między obiektami na trasie dla jeźdźca o danym FTP: stosunek prędkości
## przy 65% jego FTP do prędkości przy 65% FTP odniesienia (pojazd bez ulepszeń) na danym
## nachyleniu. Na podjeździe prędkość zależy od mocy prawie liniowo, więc tam różnica jest
## największa – bez tego słabszy jeździec pełzłby pod górę po pustej drodze.
## Ulepszenia (generator, załoga) nadal przyspieszają i dają więcej łupu na minutę – to ich
## nagroda – ale same waty z nóg nie.
static func distance_scale(ftp_w: float, grade: float = 0.0) -> float:
	var ftp := roundi(clampf(ftp_w, 60.0, 600.0))
	var g := roundi(clampf(grade, -0.12, 0.12) * 200.0)
	var key := ftp * 1000 + g
	if not _scale_cache.has(key):
		var v := VehicleModel.new()
		v.grade = g / 200.0
		var base := v.steady_state_speed(REFERENCE_FTP_W * REWIR_PACE)
		_scale_cache[key] = clampf(v.steady_state_speed(ftp * REWIR_PACE) / base, 0.3, 3.0) if base > 0.1 else 1.0
	return float(_scale_cache[key])


## Punkty TSS za odcinek delta_s jazdy z celem target_w (liczone od celu, nie od mocy: kto
## przekracza widełki, nie zarabia więcej).
static func tss_points(delta_s: float, target_w: float, ftp_w: float) -> float:
	if ftp_w <= 0.0 or target_w <= 0.0:
		return 0.0
	var rel := target_w / ftp_w
	return delta_s / 3600.0 * rel * rel * 100.0


## Stawka za szerokość widełek 0.25..1: kurs z rozkładem (trening, ±5%) płaci pełną stawkę,
## wyzwanie (±8%) ok. 60%, luźna jazda swobodna (−10/+40%) ćwierć. Im dokładniej trzeba
## jechać, tym więcej osada płaci za dowiezienie na czas.
static func band_precision(low_tol: float, high_tol: float) -> float:
	var width := maxf(low_tol + high_tol, 0.001)
	return clampf(FULL_RATE_BAND / width, MIN_RATE, 1.0)


## Fracht za kurs: punkty TSS zebrane w widełkach × stawka × punktualność (odsetek czasu
## z celem spędzonego w widełkach, 0..1).
static func fracht(band_tss: float, punctuality: float) -> int:
	return roundi(maxf(band_tss, 0.0) * FRACHT_PER_TSS * clampf(punctuality, 0.0, 1.0))


# --- Straty ----------------------------------------------------------------------
## Górne granice jednej straty. Procent od ładunku zostaje, ale jedna wpadka pod koniec
## długiego kursu nie zabiera już godziny pracy: z rozbitej skrzyni wysypuje się tyle,
## ile się zmieści, a gang w biegu przerzuci tylko kilka worków.
const LOSS_CAP_HIT := 120
const LOSS_CAP_RAID := 90
const LOSS_CAP_SHELL := 50


# --- Zlecenia --------------------------------------------------------------------
## Nagroda za zlecenie rośnie z długością wyprawy (czas to wysiłek), „duże” zlecenia ×2.
const CONTRACT_PER_MIN := 4.0
const CONTRACT_MIN := 40
const CONTRACT_MAX := 240
## Zlecenie prędkości: tyle razy prędkość ustalona przy 100% FTP (zjazd albo dopalacz).
const SPEED_GOAL_FACTOR := 1.45


static func contract_reward(minutes: float) -> int:
	return clampi(roundi(CONTRACT_PER_MIN * minutes / 5.0) * 5, CONTRACT_MIN, CONTRACT_MAX)


## Cel zlecenia „rozpędź się”: od FTP, żeby słabszy jeździec miał tak samo trudno jak silny
## (FTP 200 W ≈ 45 km/h, 150 W ≈ 41, 300 W ≈ 52).
static func speed_goal_kmh(ftp_w: float) -> float:
	var v := VehicleModel.new().steady_state_speed(maxf(ftp_w, 60.0))
	return roundf(v * 3.6 * SPEED_GOAL_FACTOR)
