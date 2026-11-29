# Wasteland Rider – świat, kierunek graficzny i filary rozgrywki

Ustalenia z 2026-11-21. Ten dokument jest źródłem prawdy dla fabuły, wyglądu gry
i priorytetów projektowych. Założenia techniczne i etapy są w [CLAUDE.md](../CLAUDE.md).

## Historia: dlaczego wszyscy pedałują

### Żarłok

Gdy ropa się kończyła, koncerny wyhodowały bakterię do sprzątania wycieków. Wymknęła się
z laboratoriów i zmutowała. Żarłok zjada wszystko, co magazynuje energię: paliwo w baku
gnije w kilka dni, a baterie puchną i wybuchają. Elektrownie stanęły, bo nie było czym
dowieźć części ani jak przechować prądu.

Działa tylko energia zużyta w tej samej sekundzie, w której powstała. Jedyny napęd, który
przetrwał, to mięsień → generator → silnik. Kto nie kręci, ten stoi. Kto stoi, tego zasypie
piasek albo znajdzie gang.

### Waty to status

Ludzi nie pyta się o imię, tylko „ile ciągniesz?”. FTP to ranga: decyduje, do jakiego
konwoju cię wezmą, na jakie tereny wpuszczą i kto usiądzie obok ciebie przy ognisku.
Test FTP to rytuał przejścia, który odbywa się publicznie i na oczach całej osady.

### Tłuści

Watażkowie pustkowi sami nie pedałują. Ich machiny wojenne napędzają dziesiątki skutych
niewolników na galerach pedałowych: im większa machina, tym więcej ludzi w łańcuchach pod
pokładem. Tłuści to bossowie. Rozbicie machiny uwalnia pedalarzy, a część z nich może
dołączyć do załogi gracza.

### Czyste paliwo

Zaplombowane kanistry sprzed zarazy są święte i bezcenne. Po otwarciu Żarłok dobiera się
do nich w kilka godzin, więc nikt nie jeździ na nich na co dzień. Służą za walutę, a w walce
do miotaczy ognia, dopalaczy i innych jednorazowych zastosowań. Dopalacz to wtrysk
otwartego właśnie kanistra prosto do silnika: kilka sekund potężnej mocy i po paliwie.

### Burze iskrowe

Piasek niesie ładunek elektryczny. Burza iskrowa to ściana pyłu z wyładowaniami, przez
którą prawie nic nie widać. Kto przez nią przejedzie, ten ładuje kondensatory, dlatego
najodważniejsi wjeżdżają w burzę celowo. W grze burza to interwał, a obrona pojazdu bierze się
z trzymania mocy.

### Kościół Świętej Kadencji

Fanatycy wierzą, że świat skończył się, bo ludzkość przestała kręcić. Jeżdżą na stałym
90 obr./min, noszą liczniki kadencji jak relikwie i gardzą każdym, kto „mieli”.
Bywają sojusznikami albo wrogami, zależnie od tego, jak gracz jeździ.

### Wyprawa: z osady do osady

Nie ma „mety”. Każda jazda to kurs między osadami, a jej długość wynika z treningu:

- **Jazda swobodna** to wypad po złom w oknie między burzami. Okno trwa tyle, ile gracz
  wybrał w garażu (15–60 min).
- **Trening** to kurs z rozkładem: plan (interwały, regeneracja) jest rozkładem jazdy,
  którego trzeba się trzymać. Interwał to burza iskrowa, regeneracja to spokojny odcinek.
- W obu przypadkach wyprawa zaczyna się wyjazdem przez bramę własnej osady (Zębatka żegna
  przez radio), a pod koniec czasu na horyzoncie pojawia się osada docelowa. Stoi tam,
  dokąd gracz dojedzie w chwili, gdy czas się skończy, więc każdy trening kończy się
  wjazdem na plac, niezależnie od tempa. Ludzie machają, płoną ogniska, łup idzie do
  magazynu.
- Przerwanie jazdy to „powrót przed czasem”: zebrany łup też się zapisuje.


Słaby jeździ sam i oddaje złom każdemu, kto go dogoni. Żeby to zmienić, trzeba trzech
rzeczy naraz, i wszystkie biorą się z nóg:

- **Ranga (FTP).** Waty to status. Wyższe FTP to wyższa ranga (Piechur → Kręciciel →
  Ciągnik → Lokomotywa → Turbina → Reaktor → Legenda Pustkowi), wstęp na dalsze tereny
  i szacunek osady. FTP nie da się kupić za złom, trzeba je wyjeździć.
- **Praca (kilodżule).** Większego podwozia nie udźwignie ktoś, kto mało jeździ: rama
  wymaga wypracowanych kilodżuli. To jedyna waluta, której nie da się ukraść.
- **Ludzie.** Każda rozbita galera to uwolnieni pedalarze. Siadają na ławkach twojego
  pojazdu i dokładają swoje waty. Baron Smalec ma setki skutych nóg, ty masz na razie
  dwie. Każda wyprawa zmienia ten rachunek.

Cel na horyzoncie: zebrać załogę i machinę, przed którą Tłuści zamykają bramy, i rozbić
twierdzę Barona.

### Postacie (gadające głowy)

Zdarzenia w grze komentują postacie w okienku z popiersiem. Mówią krótko, żeby dało się
to przeczytać z 3 metrów. Kwestie: `game/scripts/progression/chatter.gd`.

| Postać | Kim jest | Kiedy się odzywa |
|---|---|---|
| **Baron Smalec** | Tłusty, watażka. Sam nie pedałuje, jeździ na tronie na ciągniku. | pogania i hamuje konwój, drwi, rozpacza po stracie galery |
| **Chudy** | pedalarz przykuty do korby na galerze, głos całej klatki | ostrzega przed tempem, krzyczy, gdy strzelasz w klatkę, woła o przesiadkę |
| **Zębatka** | mechaniczka z osady gracza, głos w radiu | podpowiada taktykę, komentuje dopalacz i widełki, opowiada o świecie |
| **Brat Obrót** | kaznodzieja Kościoła Świętej Kadencji | ocenia kadencję: gani mielenie, chwali równe 90 obr./min |
| **Iskra** | gangster z pustkowi | zaczepia, gdy nadjeżdża gang albo eskorta, lamentuje po rozbiciu |

### Jak fabuła tłumaczy mechaniki

| Mechanika | Wyjaśnienie w świecie |
|---|---|
| Moc z nóg = prędkość | jedyny działający napęd, generator pedałowy |
| Obrona zależna od trzymania mocy | kondensatory ładowane równą pracą generatora; naładowane oddają wyładowanie, które odrzuca napastnika i detonuje miny przed maską |
| Za duża moc szkodzi (widełki) | przegrzanie generatora |
| Interwał = burza piaskowa | burza iskrowa ładuje kondensatory |
| Paliwo jako druga waluta | czyste paliwo w zaplombowanych kanistrach |
| Tereny odblokowane przez FTP | waty to ranga, słabszych nie wpuszcza się dalej |
| Bossowie w kampanii | Tłuści i ich machiny na galerach pedałowych; interwał w widełkach = obrażenia |
| Test FTP ustawia rangę | Rytuał Progu: publiczny test narastający na koniec kampanii |
| Przegrana nigdy nie kończy jazdy | kto stanie, ten ginie, więc zawsze jedzie się dalej |
| Wyprawa na czas, bez mety | okno między burzami albo rozkład kursu; na końcu czeka osada |
| Dopalacz (chwilowy zastrzyk mocy) | wtrysk świeżo otwartego kanistra czystego paliwa |
| Załoga jako stały mnożnik mocy | uwolnieni pedalarze kręcą razem z tobą |
| Konwój na zmianę ucieka i hamuje | Baron pogania skutych pedalarzy albo każe im stanąć, żebyś się wyłożył |
| W treningu konwój jedzie rytmem planu | Baron trzyma się rozkładu jazdy, a twój plan to ten sam rozkład |
| Trening liczy tylko moc z nóg | paliwo i załoga pomagają pojazdowi, nie twojej formie |

## Kierunek graficzny: dzień, burza i noc

Obecna grafika jest za prosta i za bajkowa. Docelowy wygląd łączy trzy nastroje, które
zmieniają się w trakcie gry. Kamera patrzy z góry pod kątem.

| Nastrój | Kiedy | Wygląd |
|---|---|---|
| **Dzień – „Fury Road”** | spokojne odcinki, zbieranie łupu | ostry kontrast pomarańczowego piasku i turkusowych cieni, ściana burzy na horyzoncie, wielkie wybuchy |
| **Burza iskrowa** | interwały, ucieczki, bossowie | mrok, widoczność tylko w świetle reflektorów, błyskawice, sylwetki wrogów z czerwonymi światłami |
| **Noc – „Nocny konwój”** | część wypraw i etapów kampanii | światło księżyca, smugi pocisków, flary, ogień; walki najlepiej widoczne, dobre na OLED |

Wymagania wspólne:

- Pustynia, burza piaskowa, widok z góry, epickie walki.
- Koniec z gładkimi bryłami bez tekstur: prawdziwe tekstury, brud, rdza, kurz, mocne
  światło i cienie.
- Pojazd gracza zawsze czytelny z 3 m na telewizorze, także w burzy i w nocy.
- Trasa z zakrętami i prawdziwymi wzniesieniami w 3D (nie przez pochylanie świata).
- Droga nie może być jednym asfaltem: nawierzchnia zmienia się co odcinek (asfalt, szuter
  z koleinami, betonowe płyty, stalowe maty).

Stan wdrożenia (2026-11-21): w grze są tekstury i brud na wszystkich powierzchniach,
zakręty, wzniesienia i wydmy, odcinki kanionu i otwartej pustyni, trzy pory z płynnymi
przejściami, burza z błyskawicami, reflektory i ściana burzy na horyzoncie. Pora jest
do wyboru w garażu: zmienna (start za dnia, w połowie zachód słońca, końcówka nocą),
dzień albo noc. Nie ma „tarczy” ani pól siłowych: obroną są kondensatory, a odparty atak to wyładowanie i snop iskier.

Pojazdy: wrogowie to seryjne auta (sedan, SUV, pickup) przerobione na tarany – osmalony
lakier, kolczaste zderzaki, zaspawane okna. Buggy gracza ma koła terenowe, łataną blachę,
klatkę, generator z korbą i kierowcę, który naprawdę kręci nogami w tempie kadencji.

Ludzie (stan 2026-11-22): wszyscy mają ludzkie proporcje, łachmany, gogle, chusty, kaptury
i brud; nic nie jest kanciastą figurką. Kierowca siedzi w otwartej klatce (bez dachu,
wieżyczka na przednim pałąku), żeby z kamery było go widać: rdzawy kask z pomarańczowym
grzebieniem, bursztynowe gogle, pomarańczowa chusta. Uwolnieni pedalarze siedzą na ławkach
nad kołami – po dwie na każdą oś, korba spięta łańcuchem z piastą koła – i noszą turkusowe
szarfy osady, czytelne od tyłu także nocą. Puste ławki widać jako siodełko z korbą: miejsce
na kolejnych ludzi z galer. W galerze skuci pedalarze w obrożach kręcą korbami na wale, a po
odcięciu wagonu podnoszą ręce. W osadzie ludzie stoją przy drodze, machają, część trzyma
pochodnie. Popiersia gadających głów mają różne sylwetki: Baron (wielka tłusta głowa, cygaro,
korona z zębatek, monokl), Chudy (wąska ogolona czaszka z bliznami, obroża z łańcuchem),
Zębatka (czerwona chusta z węzłem, gogle spawalnicze na czole, słuchawka), Brat Obrót
(szpiczasty kaptur, trupio pobielona twarz, licznik „90” na czole, aureola z zębatki),
Iskra (czerwony irokez, czerwone gogle, maska z filtrami, kolce na naramiennikach). Przy
mówieniu rusza się szczęka i głowa, oczy mrugają.

Czytelność (stan 2026-11-29): w burzy i nocą pojazd, załoga, wrogowie, konwoje i mieszkańcy
dostają obrys krawędzi od świateł świata – bursztynowy od łuny iskier w burzy, chłodny od
księżyca nocą, biało-niebieski w chwili błyskawicy – i lekkie podbicie własnych kolorów.
Tło (skały, droga) zostaje ciemne, nie dochodzi żadne światło. Buggy ma czerwone lampy
z tyłu i bursztynowe na klatce, które nocą i w burzy świecą mocniej. Mieszkańcy osady stoją
tuż przy poboczu w większej skali, każdy w swoim rytmie: machają, wiwatują z podskokiem,
wznoszą pięść, rozglądają się albo kołyszą z pochodnią; gdy pojazd jest blisko, wiwatują
głośniej. Popiersia mają skórę ze zmarszczkami i porami (proceduralna mapa normalnych),
Baron ma bruzdy na czole, bliznę na policzku i nos z grzbietem zamiast kulki.

Do zrobienia: kampania nie steruje jeszcze porą dnia, ściana burzy na horyzoncie jest
płaska.

## Filary rozgrywki

### 1. Rozwój i ulepszanie pojazdu (największy nacisk)

Pojazd jest głównym bohaterem i główną nagrodą. Każda wyprawa ma przybliżać do kolejnej
części, a każda część ma być widoczna na pojeździe i odczuwalna w jeździe.

- Droga od jednoosiowego buggy do pustynnej machiny pancernej: kolejne osie, wieżyczki,
  pancerz, zawieszenie, generator, kondensatory, dopalacz. Przyczepy nie ciąga się na
  stałe: to tymczasowe zadanie („dowieź łup”) po napadzie.
- Stan wdrożenia (2026-11-21): podwozie w trzech stopniach (buggy, druga oś, trzecia oś)
  i 8 modułów po 2–5 poziomów; podwozie wymaga łącznej pracy (4 i 13 godzin na poziomie
  FTP, przeliczane na kJ od FTP jeźdźca) i ogranicza poziomy modułów. Jest układ napędowy:
  moc na kołach = moc z nóg ×
  akceleratory (generator, załoga) × dopalacz, a załoga rośnie z każdą przejętą galerą
  (ławki: 2, 4, 6 według podwozia – po dwie nad kołami każdej osi; załogę widać na
  pojeździe). Do zrobienia: części z napadów i od bossów.
- Uwolnieni pedalarze jako załoga i źródło nowych możliwości.
- Części zdobywane nie tylko za złom: z napadów, od bossów i za wyniki w kampanii.
- Odblokowania powiązane z realną formą (FTP).

### 2. Decyzje na trasie i zwiad

Gracz wybiera, którędy jedzie i co atakuje, a z daleka widzi, czego się spodziewać.

- Około 500 m przed rozwidleniem cel jest widoczny na horyzoncie. Karta zwiadu pokazuje
  łup, obronę i koszt wysiłku liczony od FTP (np. „3 min na 105%”).
- Obronę widać też w świecie: flagi to gang, reflektory to wieże, dym to osada już
  splądrowana. Lornetka daje dokładniejszy podgląd.
- Wybór lewą gałką w strefie decyzji. Brak wyboru to jazda główną drogą bez kary.
- Napad ma fazy: podjazd pod ostrzałem, wyłom bramy, plądrowanie na czas, ucieczka.
  Przegrana to odparcie i utrata części łupu, nigdy śmierć.
- Bogatsze sterowanie: moduły na LB/RB (taran, dym, miny), zmiana broni, lornetka, hak.
- Kierowanie jest płynne: lewa gałka przesuwa pojazd po całej szerokości jezdni, a
  wspomaganie po puszczeniu gałki dociąga do najbliższego pasa i omija wrak tuż przed
  maską. Krzyżak skacze o cały pas. Pasy zostają jako siatka dla przeszkód i wrogów.

Stan wdrożenia (2026-11-21): zwiad z kartą, zjazd skrajnym pasem, trzy stopnie osad,
ostrzał z wież, brama, plądrowanie i dowiezienie łupu na doczepionej przyczepie – w jeździe
swobodnej, a w treningu jako otoczka interwałów (filar 6). Do zrobienia: lornetka.

### 3. Konwoje: walka o tempo i o ludzi

Konwój to najważniejsza walka w grze i jedyna, w której wygrywa się głową i nogami naraz.

- Kolumna jedzie środkowym pasem: **ogon** ze strażnikiem i zrzutnią min, **galera**
  (klatka ze skutymi pedalarzami, którzy napędzają całość, i kanistry czystego paliwa),
  **ciągnik** z tronem Barona. Wagony łączą sprzęgi.
- Celem jest **odczepić galerę**, nie rozstrzelać wszystko. Sprzęg da się trafić tylko
  z bocznego pasa, tuż zza niego. Kto strzela w klatkę, ten rani ludzi i uwalnia mniej.
- **Tempo**: konwój jedzie rytmem liczonym od FTP gracza. Baron na zmianę pogania
  (ok. 100% FTP) i każe hamować (ok. 55% FTP). Żeby utrzymać się przy sprzęgu, trzeba
  naprawdę przyspieszać i zwalniać. Za mało mocy i konwój ucieka. Akceleratory i dopalacz
  zmniejszają waty potrzebne do trzymania tempa.
- **Trzy drogi**: chirurg (tylny sprzęg, potem przedni: pełny łup, jeden uwolniony
  więcej), na skróty (tylko przedni: szybciej, ale ogon zabiera 30% łupu) i rzeźnik
  (rozbić ciągnik: łup ×1,5).
- **Przesiadka**: odcięty wagon wytraca prędkość. Trzeba zwolnić poniżej 18 km/h i zostać
  przy nim kilka sekund. Kto przeleci, zgarnia resztki i nikogo nie uwalnia.
- Zagrożenia: miny z ogona (unik zmianą pasa), wozy eskorty od zewnętrznej strony, zderzak
  kolumny, limit czasu (konwój dojeżdża do twierdzy). Przegrana to utracony łup, nigdy
  koniec jazdy.
- Poziom konwoju rośnie z podwoziem gracza (Cysterna Tłustych, Galera Smalca, Skarbiec
  Barona), a drugi konwój wyprawy jest o stopień cięższy.

Stan wdrożenia (2026-11-22): wszystko powyżej działa w jeździe swobodnej, a w treningu
konwój jest otoczką interwału (filar 6). Załogę widać na pojeździe.

### 4. Co trzyma przy grze

Gra ma wciągać, a nie tylko towarzyszyć pedałowaniu. Mechanizmy, które za to odpowiadają:

| Mechanizm | Jak działa w grze |
|---|---|
| Zawsze widoczny najbliższy cel | trzy zlecenia na wyprawę z postępem w HUD, nagroda co kilka minut |
| Rosnąca stawka | passa: czysta jazda podbija mnożnik złomu do ×2, wpadka go zeruje |
| Niespodzianka | skrzynie z losową nagrodą |
| Popis umiejętności | unik o włos, celowanie w sprzęg, odcinanie konwoju |
| Łup trzeba zdobyć | złom leży w slalomie, przy krawędzi i w przesmykach obok wraków; wypada z rozbitych wraków i wrogów; zasięg zbierania jest wąski |
| Bicie własnych wyników | rekordy mocy 20 s / 1 min / 5 min / 20 min, komunikat na żywo |
| Powód, żeby wrócić jutro | cel tygodnia w TSS i dni z rzędu w garażu, załoga i kilodżule do podwozia |
| Rytm napięcia i oddechu | potyczki, wyzwania, napady, konwoje na zmianę ze spokojnym zbieraniem |
| Odpowiedź na każdy ruch | dźwięki (nuta rośnie z passą), wstrząsy kamery, komentarze postaci |

Interfejs: stalowe płyty ze ściętymi rogami i pomarańczowy akcent. HUD to deska rozdzielcza
na dole (prędkość, moc, strefy Z1–Z7, wskaźnik widełek, zasilanie, kondensatory), a góra ekranu
zostaje wolna, żeby było widać drogę przed pojazdem.

### 5. Kampanie: droga do twierdzy Barona

Kampania to czterotygodniowy blok treningowy opowiedziany jako pościg za Baronem Smalcem.

- Cztery kampanie z prawdziwych, sprawdzonych protokołów: **Baza Pustkowi** (wytrzymałość
  i tempo), **Droga do Progu** (słodki punkt, nad-i-pod progiem, 2×20 na progu), **Kuźnia
  VO2** (5×3, 4×4, 4×8 Seilera, 30/15 Rønnestada) i **Przełęcz Popiołu** (podjazdy i siła
  progowa). Po trzy sesje w tygodniu, w tym lekkie dni wytrzymałości.
- **Przełęcz Popiołu**: pościg za karawaną Barona przez góry, na szczytach burze iskrowe.
  Słodki punkt 3×10, „wspinaczki” 4×6 i 4×8 na progu, krótkie podjazdy 6×3 na 112%, nad-i-pod
  3×9 (2 min 95% / 1 min 105%), dni wytrzymałości i lżejszy tydzień 4. Bossowie: Taran Popiołu
  (3×12 na 95%) i finał Szczyt Iskier (2×20 na 92%) – szturm na twierdzę Barona na szczycie. Niska kadencja na podjazdach to tylko wskazówka
  w opisie sesji – kadencja nie jest mechaniką. Sesje jadą zwykłą trasą (nie wymagają terenu
  do odblokowania), żeby trening był zawsze dostępny.
- Każda sesja ma wariant pełny (35–72 min) i krótki (26–40 min): te same intensywności
  i układ interwałów, mniejsza objętość. Postęp kampanii jest wspólny.
- Sesje jedzie się po kolei; każda ma krótkie wprowadzenie Zębatki. Mapa kampanii w garażu
  pokazuje, co zaliczone, co następne i gdzie czekają bossowie.
- **Bossowie** (dwóch na kampanię) to machiny Barona. Walka nie dokłada żadnego wysiłku
  ponad plan: ciężki interwał to natarcie, moc w widełkach to obrażenia, regeneracja to
  chwila, gdy machina odjeżdża. Wygrywa ten, kto zrobi trening tak, jak jest zapisany.
  Nagroda: złom, paliwo i uwolnieni pedalarze. Niedobity boss ucieka ranny.
- **Rytuał Progu** zamyka każdą kampanię: test narastający na oczach osady. Wynik ustawia
  nowe FTP i rangę, a od FTP zależą cele wszystkich kolejnych sesji – ta sama kampania
  przejechana drugi raz jest odpowiednio cięższa.

Stan wdrożenia (2026-11-22): wszystko powyżej działa, a zwykłe sesje kampanii mają starcia
z filaru 6 (sesje z bossem i Rytuał Progu – nie: ani starć z planu, ani zwykłych potyczek
z wozami gangu, więc nie ma też zlecenia „Rozbij wozy gangu”).

Finał (2026-11-29): drugi boss kampanii (ostatni przed Rytuałem Progu, rozpoznawany
w CampaignCatalog.finale_index) to szturm na twierdzę Barona (FortressView): mury ze złomu,
wieże z kołami galer pedałowych, kominy kuźni i czerwone flagi Tłustych stoją na horyzoncie
i przybliżają się z postępem sesji (w natarciu twierdza podjeżdża najbliżej, a jej odległość dopasowuje się do wzniesień, żeby mury i pożary były pod paskiem HUD). Każde natarcie to szturm – obrażenia bossa widać jako
kolejne pożary, a od 15% obrażeń walą się szczyty wież i kominy. Rozbity boss: brama pada
na drogę jak most, koła galer stają, flagi zmieniają barwy na nasze, a wjazd do osady
prowadzi przez zdobytą twierdzę obok wiwatujących pedalarzy. Niedobity: twierdza stoi
nadpalona za osadą. Plan, ERG i metryki są takie jak w zwykłej walce z bossem; w finale
ciężkie interwały nie mają burzy piaskowej (mury i dym mają być widoczne). Droga do twierdzy
biegnie po łagodnej równinie (wzniesienia ×0,15, najwyżej ok. 1%), a w szturmie twierdza
staje 120 m przed pojazdem – na długich podjazdach korona murów chowała się za paskiem HUD.

Spójność finałów (2026-11-30): we wszystkich czterech kampaniach finałem jest ta sama scena –
twierdza Barona. Tytuł sesji zostaje (Brama Twierdzy, Twierdza Barona, Kuźnia w ogniu,
Szczyt Iskier – miejsce i trening), ale pasek bossa i przycisk w garażu mówią „Twierdza
Barona” (CampaignCatalog.FORTRESS_NAME), opisy sesji mówią o szturmie na twierdzę, a kwestie
postaci w przerwach między szturmami mówią o murach (fortress_rest), nie o odjeżdżającej
machinie. Szczyt Iskier nie obiecuje już burzy iskrowej ani Tarana: burza w finale zgasiłaby
mury i pożary (mrok, gęsty pył), więc zostaje wyłączona, a „iskry” to iskry z kominów kuźni.

### 5a. Ekonomia: płaci względny wysiłek

Dochód ma wynikać z tego, jak ciężko jedziesz względem własnego FTP i jak dokładnie
trzymasz widełki, a nie z bezwzględnych watów. Dwóch jeźdźców o różnym FTP, jadących
ten sam procent FTP, zarabia podobnie. Silniejszy nadal jedzie dalej i szybciej – waty
to status – ale nie zgarnia przez to więcej złomu na minutę. Logika: `game/scripts/sim/economy.gd`,
pomiar: `tools/economy.ps1` (raport przejeżdża wyprawy autopilotem dla FTP 150–300).

| Mechanizm | Jak działa | Uzasadnienie w świecie |
|---|---|---|
| Rewir według rangi | odstępy między złomem, kanistrami, skrzyniami i wrakami rosną z prędkością, jaką jeździec ma przy 65% swojego FTP na danym nachyleniu | osada przydziela drogi według rangi: silniejszy jedzie dalej w pustkowie, gdzie leży rzadziej, bliższe drogi zostają dla słabszych |
| Fracht | przy wjeździe do osady: punkty TSS przejechane w widełkach × stawka × odsetek czasu w widełkach; stawka pełna przy widełkach planu (±5%), ok. 60% przy wyzwaniu, ćwierć w jeździe swobodnej; przerwany kurs bez frachtu | osada płaci za kurs dowieziony według rozkładu; im ciaśniejszy rozkład, tym więcej warta punktualność |
| Praca na podwozie | wymaganie w godzinach pracy na poziomie FTP (4 h i 13 h), przeliczane na kJ od twojego FTP | ramę dźwiga ten, kto wyjeździł godziny, nie ten, kto ma najcięższe nogi |
| Zlecenia | nagroda 4 złomu za minutę wyprawy (40–240, „duże” ×2); cel „rozpędź się” to 1,45 × prędkość przy 100% FTP | zleceniodawca płaci za czas w drodze, a poprzeczkę stawia według rangi |
| Sufit strat | zderzenie zabiera 15% ładunku, ale najwyżej 120; rabunek najwyżej 90, pocisk i mina najwyżej 50 | z rozbitej skrzyni wysypie się tyle, ile się zmieści; gang w biegu przerzuci kilka worków |
| Podjazdy | napęd przy małej prędkości liczony od 0,5 m/s (było 2 m/s): poniżej ~120 W pojazd nie staje już na 6% podjeździe | lekkie przełożenie generatora |

Liczby z raportu (2026-11-22, autopilot, 2 ziarna, pojazd startowy; złom netto po stratach):

| Pomiar | Przed | Po |
|---|---|---|
| Jazda swobodna 85% FTP, 40 min: FTP 150 / FTP 300 | 2284 / 3493 (×1,53) | 4120 / 4236 (×1,03) |
| Słodki punkt 3×10: FTP 150 / FTP 300 | 2563 / 5902 (×2,30) | 5198 / 5772 (×1,11) |
| Wytrzymałość 40: FTP 150 / FTP 300 | 426 / 3533 (×8,3) | 3275 / 3596 (×1,10) |
| Boss Walec: dokładnie / niedbale (FTP 300) | 6320 / 4736 (×1,33) | 7409 / 4471 (×1,66) |
| Dochód na godzinę: jazda swobodna / kampania (FTP 200) | ok. 5300 / ok. 4000 | ok. 5800 / 5300 (boss 7000) |
| Najtańszy moduł / jazda 15 min na FTP 150 | 120 / – | 700 / 1458 |
| Pełna rozbudowa | 4 h (16 560 złomu, 103 paliwa) | 21 h jazdy swobodnej, 28 h kampanii (163 900 złomu, 845 paliwa) |

Największy udział jednego źródła: 36% (trasa w niedbałej sesji kampanii); w jeździe
swobodnej najwięcej dają konwoje (20–30%), w kampanii trasa, fracht i boss (po 20–34%).
Wąskie gardła rozbudowy: złom i praca w kJ (podwozie); paliwa zostaje w nadmiarze.

### 6. Trening zawsze w 100%

Nadrzędna zasada z CLAUDE.md zostaje. W trybie treningowym o wysiłku decyduje plan, a gracz
wybiera tylko, co robi w tym czasie: napad wypada na interwał, objazd na regenerację.
W jeździe swobodnej napad to interwał, który gracz sam sobie wybiera. Cel mocy ma widełki:
za mało i za dużo to błąd.

#### Starcia w treningu: rozkład jazdy Barona

Konwoje i napady wchodzą do treningu jako otoczka odcinków planu, nigdy jako dodatkowy
wysiłek. W świecie gry tłumaczy to rozkład: Baron gna skutych pedalarzy według tego samego
rytmu co twój plan, a osady gangów leżą na trasie kursu. Zasady (`PlanEncounters`):

| Odcinek planu | Starcie |
|---|---|
| ciężki interwał albo seria krótkich (30/15, nad-i-pod progiem) | pościg za konwojem: kolumna jedzie pasem obok, przyspiesza i hamuje razem z celem planu |
| co drugi równy ciężki interwał (od 2 min) | napad na osadę na trasie: podjazd pod ostrzałem, brama, plądrowanie |
| długi równy odcinek w tempie (od 75% FTP, od 5 min) | jazda w kolumnie (ten sam konwój, poza burzą) |
| regeneracja po starciu | odjazd konwoju i zbieranie rozsypanego łupu albo dowiezienie przyczepy z osady |
| krótkie przebudzenia, wytrzymałość, rozgrzewka, schłodzenie | bez starć (zwykła jazda albo burza) |

- Starcie zaczyna się i kończy razem z odcinkiem. Serie dłuższe niż 6 min dzielą się na
  rundy cięte na granicach kroków (najchętniej tuż przed natarciem).
- Jedyną miarą jest czas w widełkach planu (±5%): w widełkach jedziesz przy przednim
  sprzęgu, za słabo – konwój odjeżdża, za mocno – przelatujesz sprzęg i grzejesz generator.
  Starcie nie ma własnego celu mocy ani tempa liczonego od FTP.
- Działko samo piłuje sworzeń. 70% odcinka przy sprzęgu przejmuje galerę (na koniec
  odcinka), 35% daje resztki. Napad: połowa skarbca pewna, druga połowa za czas w widełkach;
  wieże strzelają nie częściej, niż kondensatory zdążą się naładować trzymaniem mocy.
- Na ciężkich odcinkach przez całe starcie działa pole bezpieczne (bez wraków, gangu, min
  i eskorty). Bez dotykania pada starcie się udaje; celowanie prawą gałką w ciągnik
  (łup ×1,5), uniki pocisków i zbieranie łupu dają tylko więcej złomu.
- Plan, ERG, zgodność i metryki nie wiedzą o starciach. Dopalacz i załoga zmieniają moc
  na kołach, nie moc liczoną do treningu.
- Postacie mają osobne kwestie na starcia w treningu (zapowiedź, zmiana tempa, „za słabo”,
  „za mocno”, przejęta galera, łup w regeneracji).

Gra pokazuje wartości treningowe wprost: procent FTP i strefę mocy w HUD, NP, IF, TSS, kJ
i czas w strefach w podsumowaniu, rangę z FTP i trening z ostatnich 7 dni w garażu. Liczą
się zawsze z mocy z nóg, bez akceleratorów i dopalacza.
