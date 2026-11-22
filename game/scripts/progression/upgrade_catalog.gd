class_name UpgradeCatalog
extends RefCounted
## Katalog rozwoju pojazdu: podwozie (kolejne osie) i moduły. Każdy poziom widać na
## pojeździe. Koszty w złomie i paliwie; podwozie wymaga dodatkowo wypracowanych
## kilodżuli – realnej pracy na trenażerze, której nie da się kupić. Większe podwozie
## pozwala montować wyższe poziomy modułów. Efekty liczy Loadout. Czysta logika.

const CHASSIS := "chassis"
const GENERATOR := "generator"
const ARMOR := "armor"
const CAPACITOR := "capacitor"
const TURRET := "turret"
const RAM := "ram"
const SUSPENSION := "suspension"
const GRABBER := "grabber"
const BOOSTER := "booster"

## FTP jeźdźca, od którego liczy się wymagana praca (ustawia App przy wczytaniu ustawień
## i zmianie FTP). Wymaganie podwozia to godziny pracy na poziomie FTP, przeliczone na kJ:
## silniejszy musi wykręcić więcej kJ, ale tyle samo godzin – praca jest względna.
static var rider_ftp_w := Economy.REFERENCE_FTP_W

const ORDER: Array[String] = [CHASSIS, GENERATOR, BOOSTER, ARMOR, CAPACITOR, TURRET, RAM, SUSPENSION, GRABBER]

## id -> definicja. costs[i] = koszt kupna poziomu i+1: [złom, paliwo].
const DEFS := {
	CHASSIS: {
		"name": "Podwozie",
		"desc": "Większa rama udźwignie mocniejsze moduły. Oprócz złomu wymaga wypracowanych kilodżuli – tego nie kupisz, to trzeba wyjeździć. Ile kJ, zależy od twojego FTP: liczą się godziny pracy, nie same waty.",
		"levels": ["druga oś: moduły do poz. 2, generator do 3", "trzecia oś: wszystkie moduły do maksimum"],
		"costs": [[6000, 30], [24000, 120]],
		"requires_ftp_hours": [4.0, 13.0],
	},
	GENERATOR: {
		"name": "Generator",
		"desc": "Akcelerator: mocniejsze uzwojenia, więc z tej samej mocy z nóg więcej trafia na koła. Działa cały czas.",
		"levels": ["+5% mocy na kołach", "+10% mocy na kołach", "+15% mocy na kołach", "+20% mocy na kołach", "+25% mocy na kołach"],
		"costs": [[700, 0], [2400, 10], [6000, 30], [12000, 60], [22000, 100]],
	},
	BOOSTER: {
		"name": "Dopalacz",
		"desc": "Wtrysk czystego paliwa: chwilowy zastrzyk mocy na kołach (RB / X / B). Bez modułu masz jeden słaby wtrysk. Wtryski uzupełniają kanistry z trasy.",
		"levels": ["2 wtryski: +35% mocy przez 8 s", "3 wtryski: +45% mocy przez 9 s", "4 wtryski: +55% mocy przez 10 s"],
		"costs": [[1200, 10], [5000, 35], [12000, 80]],
	},
	ARMOR: {
		"name": "Pancerz",
		"desc": "Blachy na burtach: mniej złomu traconego przy zderzeniach i rabunkach.",
		"levels": ["-30% strat złomu", "-50% strat złomu", "-65% strat złomu"],
		"costs": [[800, 0], [4000, 20], [10000, 50]],
	},
	CAPACITOR: {
		"name": "Kondensator",
		"desc": "Większa bateria kondensatorów: szybciej zbiera ładunek, gdy trzymasz moc w widełkach. Naładowane odrzucają napastnika wyładowaniem i detonują miny przed maską.",
		"levels": ["+35% ładowania kondensatorów", "+70% ładowania kondensatorów", "+110% ładowania kondensatorów"],
		"costs": [[1100, 5], [4500, 25], [11000, 60]],
	},
	TURRET: {
		"name": "Wieżyczka",
		"desc": "Lepsze działko: szybszy ogień, potem podwójna lufa i ciężkie pociski.",
		"levels": ["+25% szybkości ognia", "podwójna lufa: +60% szybkości ognia", "ciężkie pociski: podwójne obrażenia"],
		"costs": [[1300, 5], [5000, 30], [13000, 70]],
	},
	RAM: {
		"name": "Taran",
		"desc": "Stalowy lemiesz z przodu: naładowany taran rozbija wrak, zamiast się o niego rozbić.",
		"levels": ["rozbija wrak bez straty złomu, raz na 30 s", "raz na 12 s i bez utraty prędkości"],
		"costs": [[1500, 5], [7000, 40]],
	},
	SUSPENSION: {
		"name": "Zawieszenie",
		"desc": "Resory i amortyzatory: szybsza zmiana pasa i łagodniejsze zderzenia.",
		"levels": ["+30% szybkości zmiany pasa", "+60% szybkości zmiany pasa, łagodniejsze zderzenia"],
		"costs": [[1000, 0], [4500, 20]],
	},
	GRABBER: {
		"name": "Chwytak",
		"desc": "Bez chwytaka po złom trzeba podjechać dokładnie. Wysięgnik z hakiem zgarnia złom, paliwo i skrzynie leżące obok kół.",
		"levels": ["zgarnia z metra obok kół", "zgarnia z całego pasa i z sąsiednich"],
		"costs": [[1400, 5], [6500, 35]],
	},
}


static func max_level(id: String) -> int:
	return (DEFS[id]["levels"] as Array).size()


static func display_name(id: String) -> String:
	return str(DEFS[id]["name"])


static func description(id: String) -> String:
	return str(DEFS[id]["desc"])


## Opis efektu danego poziomu (1..max).
static func level_effect(id: String, level: int) -> String:
	var levels: Array = DEFS[id]["levels"]
	if level < 1 or level > levels.size():
		return ""
	return str(levels[level - 1])


## Koszt kupna następnego poziomu: {"scrap": int, "fuel": int} albo {} gdy maks.
static func next_cost(id: String, current_level: int) -> Dictionary:
	var costs: Array = DEFS[id]["costs"]
	if current_level >= costs.size():
		return {}
	var c: Array = costs[current_level]
	return {"scrap": int(c[0]), "fuel": int(c[1])}


## Najwyższy poziom modułu, jaki udźwignie podwozie o danym poziomie (0 = buggy).
static func level_cap(id: String, chassis_level: int) -> int:
	if id == CHASSIS or chassis_level >= 2:
		return max_level(id)
	var base := 1 + chassis_level
	if id == GENERATOR:
		base += 1
	return mini(max_level(id), base)


## Praca (kJ) wymagana do kupna następnego poziomu; 0 = bez wymagania. Liczona od FTP
## (ftp_w <= 0: rider_ftp_w): godziny pracy na progu × FTP, zaokrąglone do 10 kJ.
static func required_kj(id: String, current_level: int, ftp_w: float = -1.0) -> int:
	var req: Array = DEFS[id].get("requires_ftp_hours", [])
	if current_level >= req.size():
		return 0
	return roundi(required_ftp_hours(id, current_level) * (ftp_w if ftp_w > 0.0 else rider_ftp_w) * 3.6 / 10.0) * 10


## Wymagana praca w godzinach jazdy na poziomie FTP (0 = bez wymagania).
static func required_ftp_hours(id: String, current_level: int) -> float:
	var req: Array = DEFS[id].get("requires_ftp_hours", [])
	return float(req[current_level]) if current_level < req.size() else 0.0
