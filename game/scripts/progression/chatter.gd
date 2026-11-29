class_name Chatter
extends RefCounted
## Gadające głowy: postacie ze świata gry (docs/swiat.md) komentują to, co się dzieje.
## Tutaj jest tylko obsada i kwestie; okienko z popiersiem rysuje TalkingHead.
## Kwestie są krótkie – mają się dać przeczytać z 3 metrów w trakcie jazdy.

const BARON := "baron"
const SLAVE := "slave"
const MECH := "mech"
const PRIEST := "priest"
const RAIDER := "raider"

const CAST := {
	BARON: {"name": "BARON SMALEC", "role": "Tłusty. Sam nie pedałuje.", "color": Color("ff6a55")},
	SLAVE: {"name": "CHUDY", "role": "pedalarz z galery", "color": Color("ffd98a")},
	MECH: {"name": "ZĘBATKA", "role": "mechaniczka z twojej osady", "color": Color("5ff0e0")},
	PRIEST: {"name": "BRAT OBRÓT", "role": "Kościół Świętej Kadencji", "color": Color("d8c9ff")},
	RAIDER: {"name": "ISKRA", "role": "gang z pustkowi", "color": Color("ff9a4a")},
}

## zdarzenie -> lista [kto, kwestia]. Kolejne wywołania biorą kolejne kwestie.
const LINES := {
	"start": [
		[MECH, "Brama za tobą. Wracaj z pełną skrzynią."],
		[MECH, "Radio działa? Dobra. Kręć równo, ja pilnuję reszty."],
		[MECH, "Pamiętaj: kto stoi, tego zasypie piasek. Jedziemy."],
		[PRIEST, "Nowy dzień, nowe obroty. Niech kadencja będzie z tobą."],
	],
	"lore": [
		[MECH, "Żarłok zjadł ropę i baterie. Zostały nogi. Twoje."],
		[MECH, "Prądu nie da się schować. Co wykręcisz teraz, tym jedziesz teraz."],
		[PRIEST, "Świat stanął, bo ludzie przestali kręcić. Nie powtarzaj ich błędu."],
		[MECH, "Tu nikt nie pyta o imię. Pytają: ile ciągniesz?"],
		[BARON, "Podobno ktoś tu pedałuje SAM. Żałosne. Ja mam od tego ludzi."],
		[MECH, "Czystego paliwa się nie pali. No, chyba że w dopalaczu. Krótko."],
		[PRIEST, "Dziewięćdziesiąt obrotów, synu. Kto mieli, ten grzeszy."],
		[MECH, "Burza iskrowa ładuje kondensatory. Odważni wjeżdżają w nią celowo."],
		[SLAVE, "Na galerze Smalca kręci się po dwanaście godzin. Bez przerwy na wodę."],
		[MECH, "Większe FTP, większa ranga. Słabych nie wpuszczają za góry."],
		[BARON, "Każdy wat w tych pustkowiach jest mój. Twoje też będą."],
		[MECH, "Kilodżule to jedyna waluta, której nie da się ukraść."],
	],
	"crew": [
		[SLAVE, "Kręcimy z tobą, szefie. Lepszy wikt niż u Smalca."],
		[SLAVE, "Załoga na ławkach. Dokładamy swoje waty!"],
	],
	"convoy_sighted": [
		[MECH, "Konwój Smalca przed tobą! Dogoń go, zanim zniknie za wydmą."],
		[MECH, "Widzę galerę. Pełna klatka ludzi i kanistrów. Gazu!"],
	],
	"convoy_engaged": [
		[BARON, "Kto to się tam wlecze? Rozjechać go! GAZU, chudzielce!"],
		[BARON, "Znowu ty? Straż! Beczki na drogę!"],
	],
	"convoy_hint": [
		[MECH, "Nie strzelaj w klatkę! Zrównaj się ze sprzęgiem i wal w sworzeń."],
		[MECH, "Odetnij ogon, potem ciągnik. Galera zostanie nasza."],
	],
	"pace_fast": [
		[BARON, "GAZU! Kto zwolni, ten idzie na smar!"],
		[BARON, "Szybciej, patyki! Bat lubi leniwych!"],
		[SLAVE, "On nas pogania! Trzymaj się nas, nie odpuszczaj!"],
		[BARON, "Kręcić! Płacę wam przecież powietrzem!"],
	],
	"pace_slow": [
		[BARON, "PO HAMULCACH! Niech się wyłoży na naszym zderzaku!"],
		[SLAVE, "Hamujemy! Odpuść, bo nas miniesz!"],
		[BARON, "Stać! Niech przeleci bokiem jak głupi!"],
		[SLAVE, "Zwalniamy... nogi mi odpadają..."],
	],
	"window": [
		[MECH, "Jesteś przy sprzęgu! Teraz! Ogień!"],
		[SLAVE, "Tu, tu! W ten żółty sworzeń! Wal!"],
	],
	"hitch_rear": [
		[MECH, "Ogon odcięty! Miny z głowy. Teraz przedni sprzęg."],
		[BARON, "Moja straż! Kto mi odda moją straż?!"],
	],
	"hitch_front": [
		[SLAVE, "Jesteśmy wolni! HAMUJ, HAMUJ, zabierz nas!"],
		[BARON, "MOJA GALERA! Zapłacisz mi za każdy łańcuch!"],
	],
	"guard_destroyed": [
		[MECH, "Ogon w drzazgi! Trochę złomu się zmarnowało, ale ładnie."],
		[BARON, "To był mój ulubiony strażnik! Miałem drugiego. Też go rozbiłeś."],
	],
	"tractor_destroyed": [
		[BARON, "Mój tron! Mój ciągnik! Moje... aaa!"],
		[MECH, "Rozwaliłeś ciągnik Barona?! Łup razy półtora. Szalony jesteś."],
	],
	"cage_hit": [
		[SLAVE, "NIE W NAS, BARANIE! W sprzęg!"],
		[SLAVE, "Au! Celuj w sworzeń, nie w ludzi!"],
		[MECH, "Trafiasz w klatkę! Każdy ranny to wolne ręce mniej w załodze."],
	],
	"mine": [
		[BARON, "Beczka dla gościa! Smacznego!"],
		[RAIDER, "Łap prezent, pedałku!"],
	],
	"bump": [
		[BARON, "Ha! Pocałował mój zderzak!"],
		[MECH, "Nie wjeżdżaj w nich! Trzymaj boczny pas."],
	],
	"capture": [
		[MECH, "Galera stoi! Zwolnij poniżej 18 km/h i trzymaj się wagonu."],
		[SLAVE, "Podjedź bliżej! Skaczemy na pokład!"],
	],
	"captured": [
		[SLAVE, "Wolni! Od dziś kręcimy dla ciebie!"],
		[MECH, "Galera nasza. Ludzie na pokład, kanistry do skrzyni. Pięknie."],
		[SLAVE, "Myślałem, że umrę przy tej korbie. Dzięki, szefie."],
	],
	"captured_clean": [
		[MECH, "Czyste cięcie, oba sprzęgi! Chirurg, nie kierowca."],
	],
	"partial": [
		[MECH, "Przeleciałeś! Wagon został w tyle. Zgarnęliśmy tylko resztki."],
		[SLAVE, "Hej! Wracaj! ...Pojechał. No pięknie."],
	],
	"outrun": [
		[BARON, "Pa, pa, chudzielcu! Popracuj nad nogami!"],
		[MECH, "Uciekli. Za mało watów. Następnym razem dociśnij albo użyj dopalacza."],
	],
	"fortress": [
		[BARON, "Brama zamknięta! Wróć, jak urośniesz."],
		[MECH, "Dojechali do twierdzy. Za długo to trwało."],
	],
	"passed": [
		[MECH, "Wyprzedziłeś ich o kilometr. Konwój skręcił i tyle go widzieli."],
	],
	"escort": [
		[RAIDER, "Baron płaci za twój złom. Oddawaj!"],
		[RAIDER, "Zjedź z drogi, to konwój Smalca!"],
	],
	"raider": [
		[RAIDER, "Ładny wózek. Zaraz będzie mój."],
		[RAIDER, "Hej, pedałku! Zostaw trochę złomu dla Iskry!"],
		[RAIDER, "Mam cię na celowniku zderzaka!"],
	],
	"raider_destroyed": [
		[RAIDER, "Mój lakier! Dopiero co osmaliłem!"],
		[MECH, "Jeden mniej. Zbieraj to, co z niego wypadło."],
		[RAIDER, "Aaa! To nie fair, ty masz działko!"],
	],
	"ram_hit": [
		[RAIDER, "Dzięki za złom, frajerze!"],
		[MECH, "Zepchnął cię! Trzymaj moc, to kondensatory się naładują."],
	],
	"ram_blocked": [
		[RAIDER, "Co to za iskry?! Mój zderzak!"],
	],
	"boost": [
		[MECH, "Wtrysk! Trzymaj kierownicę!"],
		[SLAVE, "Czyste paliwo! Czuć je aż tutaj!"],
		[MECH, "Dopalacz poszedł. Wykorzystaj każdą sekundę."],
	],
	"boost_empty": [
		[MECH, "Dopalacz pusty. Zbierz kanister z drogi."],
	],
	"overheat": [
		[MECH, "Za mocno! Spalisz uzwojenia. Zejdź w widełki."],
		[PRIEST, "Pycha kroczy przed przegrzaniem, synu."],
	],
	"weak": [
		[MECH, "Zasilanie siada. Dociśnij do widełek."],
		[PRIEST, "Lenistwo to pierwszy stopień do postoju. A kto stoi..."],
	],
	"erg_relief": [
		[MECH, "Zdjęłam opór – rozkręć nogi, potem wrócimy do planu."],
		[MECH, "Kadencja siada. Luzuję hamulec, kręć szybciej."],
	],
	"erg_stop": [
		[MECH, "Stoisz? Zdjęłam prawie cały opór. Ruszaj spokojnie."],
	],
	"erg_back": [
		[MECH, "Nogi kręcą. Dokładam opór z powrotem, po trochu."],
	],
	"cadence_low": [
		[PRIEST, "Mielisz, synu. Zrzuć bieg i kręć szybciej."],
		[PRIEST, "Słyszę, jak cierpi twój łańcuch. Wyższa kadencja!"],
	],
	"cadence_good": [
		[PRIEST, "Dziewięćdziesiąt obrotów. Kościół patrzy z uznaniem."],
		[PRIEST, "Równo jak w zegarku. Błogosławiona noga."],
	],
	"contract": [
		[MECH, "Zlecenie odhaczone. Osada płaci złomem."],
		[MECH, "Dobra robota. Następne czeka na liście."],
		[SLAVE, "Szef dowozi! Tak trzymać."],
	],
	"streak": [
		[MECH, "Czysta jazda! Mnożnik rośnie, tylko się nie rozbij."],
		[PRIEST, "Kto jedzie bez skazy, temu złom sam wpada do skrzyni."],
	],
	"streak_lost": [
		[RAIDER, "I po passie! Ha!"],
		[MECH, "Passa przepadła. Zbieraj od nowa."],
	],
	"crate": [
		[MECH, "Skrzynia sprzed zarazy! Nigdy nie wiadomo, co w środku."],
		[SLAVE, "Ooo, co tam było? Pokaż!"],
	],
	"record": [
		[MECH, "Tyle jeszcze nie wykręciłeś! Zapisuję na ścianie warsztatu."],
		[PRIEST, "Nowy rekord. Nogi rosną, synu."],
		[BARON, "Rekord? Phi. Moi ludzie kręcą tyle przez sen."],
	],
	"boss_start": [
		[BARON, "Ty?! Na MOJEJ drodze? Zmielę cię na smar!"],
		[MECH, "To machina Barona. Trzymaj widełki w każdym natarciu, resztę zrobi działko."],
	],
	"boss_round": [
		[BARON, "Gazu, chudzielce! Rozjechać go!"],
		[MECH, "Natarcie! Równo, w widełkach. Każda sekunda go kruszy."],
		[BARON, "Jeszcze dyszysz? Zaraz przestaniesz!"],
		[SLAVE, "Wal w niego! Trzymamy kciuki zza krat!"],
	],
	"boss_rest": [
		[MECH, "Oddychaj. Odjechał, ale wróci. Zbierz siły."],
		[BARON, "Uciekam? Ja tylko nabieram rozpędu!"],
	],
	"boss_dead": [
		[BARON, "Moja machina! Moi ludzie! To się nie godzi!"],
		[SLAVE, "Wolni! Baron leży w piachu!"],
	],
	# --- Finał kampanii: szturm na twierdzę Barona (FortressView) ---
	"fortress_start": [
		[BARON, "Moja twierdza stała, zanim Żarłok zjadł prąd. I będzie stać!"],
		[MECH, "Twierdza Barona na horyzoncie. Każde natarcie to szturm na mury."],
		[SLAVE, "Widzisz koła na wieżach? To my w nich kręcimy. Wyciągnij nas!"],
	],
	"fortress_round": [
		[MECH, "Szturm! Trzymaj widełki, działko bije w mury."],
		[BARON, "Na mury! Smoła, kamienie, wszystko! Nie wpuścić go!"],
		[SLAVE, "Mur się pali! Jeszcze, jeszcze!"],
		[BARON, "Kręcić szybciej, chudzielce! Wieże mają strzelać!"],
	],
	"fortress_rest": [
		[MECH, "Oddychaj. Mury dymią, ale stoją. Zbierz siły na następny szturm."],
		[BARON, "Łatać mury, chudzielce! Zaraz znów podjedzie!"],
	],
	"fortress_burning": [
		[BARON, "Moja wieża! Gasić, chudzielce, GASIĆ!"],
		[SLAVE, "Komin runął! Dozorcy uciekają z murów!"],
		[MECH, "Pół twierdzy w ogniu. Nie zwalniaj, trzymaj równo."],
	],
	"fortress_fallen": [
		[BARON, "Brama... MOJA brama! To się nie godzi!"],
		[SLAVE, "Brama padła! Koła stoją, jesteśmy wolni!"],
		[MECH, "Twierdza zdobyta. Dojedź trening, wjedziemy przez bramę."],
	],
	"fortress_enter": [
		[SLAVE, "Wszyscy wyszli na mury! To dla ciebie, szefie!"],
		[MECH, "Przez zdobytą twierdzę prosto do osady. Tak się wraca."],
	],
	"fortress_standing": [
		[BARON, "Ha! Mury stoją. Wróć, jak urośniesz w nogach."],
		[MECH, "Twierdza nadpalona, ale stoi. Następnym razem brama padnie."],
		[SLAVE, "Prawie... Widziałem ogień na wieżach. Wróć po nas."],
	],
	"ramp_start": [
		[PRIEST, "Cała osada patrzy. Kręć równo, stopień po stopniu."],
	],
	"ramp_step": [
		[PRIEST, "Kolejny stopień. Nie patrz w dół, patrz na obroty."],
		[MECH, "Jeszcze jeden! Każdy stopień to waty do twojej rangi."],
		[PRIEST, "Piecze? To znaczy, że próg jest blisko."],
	],
	"ramp_done": [
		[PRIEST, "Stało się. Osada zna twoją liczbę. Nosisz ją z dumą."],
		[MECH, "Zapisane na bramie. Tyle ciągniesz i ani wata mniej."],
	],
	"raid_scout": [
		[MECH, "Osada przy zjeździe. Zerknij na kartę zwiadu i zdecyduj."],
	],
	"raid_start": [
		[MECH, "Wieże cię widzą! Zmieniaj pasy i wal w bramę."],
	],
	"raid_done": [
		[MECH, "Łup w magazynie. Będzie z czego spawać."],
	],
	"home_sight": [
		[MECH, "Widzę twoje światła! Brama otwarta, wjeżdżaj."],
		[SLAVE, "Osada! Tam jest woda i cień. Jeszcze kawałek!"],
		[MECH, "Już cię widać z wieży. Grzeję lutownicę."],
	],
	"last_minute": [
		[MECH, "Minuta do osady! Zostaw na drodze wszystko, co masz."],
		[PRIEST, "Ostatnie obroty są najświętsze."],
	],
	"finish": [
		[MECH, "Jesteś w domu. Rozładunek i do warsztatu."],
		[MECH, "Dobra robota. Zjeżdżaj do garażu, coś ci przykręcę."],
	],
	# --- Starcia w treningu: konwój i osada jadą rozkładem twojego planu ---
	"plan_upcoming_convoy": [
		[MECH, "Za chwilę interwał. Na horyzoncie kurzy konwój Smalca."],
		[MECH, "Konwój przed nami. Ruszy razem z interwałem, bądź gotów."],
		[SLAVE, "Słyszysz bęben? Baron zaraz każe nam gnać."],
	],
	"plan_upcoming_raid": [
		[MECH, "Za chwilę interwał. Osada gangu leży prosto na trasie."],
		[RAIDER, "Ktoś jedzie na naszą bramę? Wieże, przygotować się!"],
	],
	"plan_convoy_start": [
		[MECH, "Konwój jedzie rytmem twojego planu. Trzymaj widełki, a nadążysz."],
		[MECH, "Nic nie klikaj, jeśli nie chcesz. Kręć w widełkach, działko piłuje sworzeń."],
		[BARON, "Myślisz, że utrzymasz moje tempo? Moi chudzi kręcą tak od świtu!"],
	],
	"plan_column_start": [
		[MECH, "Wpinasz się w kolumnę Smalca. Równo w widełkach, trzymaj się sprzęgu."],
		[SLAVE, "Jedziesz obok nas? To nie odstawaj. Równo, jak my."],
	],
	"plan_pace_fast": [
		[BARON, "Rozkład się zmienia! GAZU, chudzielce!"],
		[SLAVE, "Przyspieszamy! Trzymaj się nas, nie odpuszczaj!"],
		[BARON, "Teraz gnamy! Kto odpadnie, ten zostaje w piachu!"],
	],
	"plan_pace_slow": [
		[BARON, "Zwolnić! Niech przeleci bokiem jak głupi!"],
		[SLAVE, "Oddech... zwalniamy. Ty też odpuść, zostań przy nas."],
		[MECH, "Konwój zwalnia razem z planem. Zejdź do widełek."],
	],
	"plan_behind": [
		[MECH, "Za słabo, konwój odjeżdża! Wróć w widełki."],
		[SLAVE, "Zostajesz z tyłu! Dociśnij do celu!"],
	],
	"plan_ahead": [
		[MECH, "Za mocno! Przelatujesz sprzęg i grzejesz generator."],
		[PRIEST, "Pycha mocy to też grzech, synu. Wróć do celu."],
	],
	"plan_window": [
		[MECH, "Jesteś przy sprzęgu. Trzymaj widełki, działko robi swoje."],
		[SLAVE, "Sworzeń puszcza! Jeszcze trochę!"],
	],
	"plan_tractor_hint": [
		[MECH, "Chcesz więcej? Wyceluj prawą gałką w ciągnik Barona."],
	],
	"plan_captured": [
		[SLAVE, "Sworzeń pękł! Jesteśmy wolni, siadamy na twoje ławki!"],
		[MECH, "Galera nasza. A interwał zrobiony co do sekundy."],
		[BARON, "Moja galera! Kto kręcił za moimi plecami?!"],
	],
	"plan_partial": [
		[MECH, "Sworzeń nie puścił. Zgarnij, co wypadło z wozu."],
		[BARON, "Ha! Galera zostaje moja. Weź sobie resztki."],
	],
	"plan_lost": [
		[BARON, "Mój rozkład za ciężki? Moi niewolnicy trzymają go codziennie!"],
		[MECH, "Uciekli. Następny interwał to następna szansa."],
	],
	"plan_raid_start": [
		[MECH, "Interwał to szturm. Trzymaj widełki, kondensatory zatrzymają pociski."],
		[RAIDER, "Do bram! Ktoś chce przejechać przez naszą osadę!"],
	],
	"plan_raid_done": [
		[MECH, "Interwał zaliczony, skarbiec osady pusty."],
		[RAIDER, "Nasz złom! Dorwę cię na następnym odcinku!"],
	],
	"plan_loot": [
		[MECH, "Regeneracja. Lekko kręć i zbieraj, co wypadło z konwoju."],
		[SLAVE, "Łup leży na drodze! Zjedź po niego, szefie."],
	],
}

var _counts: Dictionary = {}


## Następna kwestia dla zdarzenia: {"who", "name", "role", "color", "text"} albo {} gdy brak.
func line(event: String) -> Dictionary:
	var pool: Array = LINES.get(event, [])
	if pool.is_empty():
		return {}
	var n: int = int(_counts.get(event, 0))
	_counts[event] = n + 1
	var entry: Array = pool[n % pool.size()]
	return make(str(entry[0]), str(entry[1]))


static func make(who: String, text: String) -> Dictionary:
	var c: Dictionary = CAST[who]
	return {"who": who, "name": c["name"], "role": c["role"], "color": c["color"], "text": text}


## Ile sekund kwestia ma wisieć na ekranie (czas na przeczytanie z daleka).
static func read_time_s(text: String) -> float:
	return clampf(2.2 + text.length() * 0.05, 3.0, 7.0)
