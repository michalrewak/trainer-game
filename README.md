# Wasteland Rider

Gra 3D na trenażer rowerowy (Godot 4.7, GDScript). Postapokaliptyczna wyprawa przez kanion:
moc z nóg napędza buggy, pasy, wraki, złom, gangi na buggy, garaż z ulepszeniami.
Pełny opis założeń: [CLAUDE.md](CLAUDE.md).

## Uruchomienie (Windows)

1. Godot 4.7.2: albo własna instalacja, albo wersja przenośna pobierana skryptem
   (oficjalne wydanie z GitHuba, suma SHA-512 sprawdzana automatycznie):

   ```bash
   powershell -ExecutionPolicy Bypass -File tools/get-godot.ps1
   ```

2. Start gry jednym poleceniem (pełny ekran):

   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\start.ps1            # gra z padem
   powershell -ExecutionPolicy Bypass -File tools\start.ps1 -Trainer   # Elite Suito: mostek + gra
   powershell -ExecutionPolicy Bypass -File tools\start.ps1 -Sim       # mostek-symulator + gra (bez sprzętu)
   ```

   Z `-Trainer` / `-Sim` skrypt sprawdza środowisko mostka (`bridge\.venv` albo przenośny Python
   z `.tools\python-3.12` z zależnościami – jeśli go brak, każe raz uruchomić `bridge\setup.ps1`;
   sam niczego nie pobiera), wybiera wolny port (8765, gdy zajęty – 8766, potem 8767), otwiera
   mostek w osobnym oknie, czeka do 20 s, aż port nasłuchuje, uruchamia grę z
   `--trainer --bridge-port=<port>`, a po zamknięciu gry zatrzymuje mostek.
   `-DryRun` tylko wypisuje, co by uruchomił; `-GodotArgs "--hud-scale=1.2 --fps=30"` dopisuje
   opcje gry (po `--`, rozdzielone spacjami); `-Ports "8766,8767"` zmienia kolejność portów.

   Bez skryptu: `.tools/godot-4.7.2/Godot_v4.7.2-stable_win64.exe --path game`.

   Na telewizorze podłączonym przez HDMI: `--screen 1` (numer ekranu) albo w grze **F10**
   (przenosi okno na kolejny ekran i zapamiętuje wybór). **F11** / **Alt+Enter** – pełny ekran.

3. Edytor: otwórz `game/project.godot` w Godot 4.7.

## Sterowanie

| Akcja | Pad (GameSir, układ standardowy) | Klawiatura |
|---|---|---|
| Moc (symulacja trenażera) | **RT** analogowo 0–350 W | – |
| Tempomat (zablokuj moc) | **LB** | C / Spacja |
| Moc ±10 W (włącza tempomat) | krzyżak **↑ / ↓** | W / S, strzałki ↑ / ↓ |
| Kierowanie płynne | **lewa gałka**: pojazd jedzie w dowolnym miejscu jezdni; po puszczeniu wspomaganie dociąga do najbliższego pasa (wyłączane w garażu) | – |
| Skok o pas | krzyżak **← / →** | A / D, strzałki ← / → |
| Celowanie wieżyczki | prawa gałka: czerwona linia pokazuje kierunek; blisko wroga celownik sam go łapie | auto-cel |
| Strzał | **LT** – strzela zawsze: we wroga w celowniku, a bez niego tam, gdzie wskazuje gałka (bez wychylenia prosto) | F |
| Dopalacz (wtrysk czystego paliwa) | **RB** albo **X** | B |
| Pauza / menu wyprawy | **Start** | Esc / P |
| Podgląd wejść pada (w jeździe) | **Back / Select** | F3 |
| Test pada (w garażu) | **Back / Select** | F2 |
| Menu | krzyżak/gałka + **A**, **B** wstecz | strzałki + Enter, Esc |

RT steruje mocą tylko w symulacji. Gdy moc będzie pochodzić z trenażera (etap 5), RT też
będzie strzelał.

### Sprawdź pad przed pierwszą jazdą

W garażu wciśnij **Select** na padzie (albo **F2** na klawiaturze): otwiera się ekran
**TEST PADA**. Na żywo widać nazwę i GUID pada, obie gałki, oba triggery (paski 0–100%,
przy RT także waty), przyciski i krzyżak – przy każdym akcję, którą obsługuje w grze
(opisy biorą się z mapy wejść, więc zawsze zgadzają się z `project.godot`). Zamykasz go
**B** albo **Esc**. Kolejno:

1. Nazwa pada u góry i dopisek „rozpoznany (SDL)”. „NIE WYKRYTO PADA” = pad niesparowany
   albo wyłączony; „NIEROZPOZNANY” = osie mogą być pomieszane (moc wtedy krzyżakiem ↑↓).
2. **RT** wciśnij powoli do oporu: pasek rośnie płynnie do 100% i ~350 W. Same skoki 0/100%
   to cyfrowy trigger (tryb Switch – ekran ostrzeże: przełącz na DS4, Home+B). Ostrzeżenie „dochodzi tylko
   do N%” znaczy, że pełnej mocy z pada nie osiągniesz.
3. Puść RT i LT, zostaw gałki: paski wracają do 0%, kropki do środka. Inaczej po 1,5 s pojawi
   się ostrzeżenie o spoczynku poza zerem (trigger dodawałby mocy, gałka znosiłaby pojazd).
4. Wciśnij po kolei A, B, X, Y, LB, RB, Start i krzyżak – każdy zapala swoją lampkę.

Ekran od razu po starcie gry: `--pad-test` (np. do zrzutu ekranu).

### Pady GameSir po Bluetooth

Po Bluetooth GameSir nie daje trybu XInput. Analogowe triggery są w trybie **DS4**
(z wyłączonego pada: Home+B, niebieska dioda) albo przez **dongle 2,4 GHz** (Home+X). W trybie
Switch (Home+Y) triggery są cyfrowe (0 albo 1). Gra to wykrywa: wtedy przytrzymanie RT podnosi
moc o 40 W/s, a krzyżak ↑/↓ zmienia ją o 10 W. Gdy Steam jest uruchomiony, wyłącz Steam Input
dla tego pada (inaczej pad udaje mysz).

## Rozgrywka

- **Moc → prędkość**: model rowerowy z bezwładnością (opór powietrza, toczenia, podjazdy).
  200 W ≈ 31 km/h, 300 W ≈ 36 km/h.
- **Moc na kołach = moc z nóg × akceleratory × dopalacz.** Akceleratory działają stale:
  generator (moduł, do +25%) i załoga uwolnionych pedalarzy (+2% za osobę, tyle osób, ile
  ławek ma podwozie: 2, 4, 6 – po dwie nad kołami każdej osi, widać ich na pojeździe). Dopalacz to chwilowy wtrysk czystego paliwa (+25–55% na
  6–10 s); wtryski uzupełniają kanistry zebrane na trasie. HUD pokazuje obie liczby, a
  wartości treningowe (kJ, NP, TSS, strefy) liczą się zawsze z samej mocy z nóg.
- **Wyprawa** to kurs z osady do osady. Trwa zadany czas (15/30/45/60 min, test 2 min
  albo długość planu treningowego): zaczyna się wyjazdem przez bramę, a pod koniec czasu
  na horyzoncie pojawia się osada docelowa i jazda kończy się wjazdem na jej plac. Nie ma
  „mety” ani porażki. Zderzenie z wrakiem kosztuje prędkość i część złomu.
- **Nawierzchnia** zmienia się co 200 m: stary asfalt, szuter z koleinami, betonowe płyty,
  stalowe maty.
- **Złom** (kupki złomu ze świecącą zębatką) i **paliwo** (czerwone kanistry) to waluty garażu.
  Złom nie leży na środku pasa: układa się w slalom między pasami, przy samej krawędzi
  jezdni i w przesmykach tuż obok wraków (te kawałki są cenniejsze), a rozbity wrak sypie
  nim na drogę. Bez chwytaka trzeba po niego naprawdę podjechać.
- **Wraki można rozstrzelać**: dwa trafienia rozbijają wrak i zwalniają pas.
- **Gangi** dojeżdżają z boku i taranują. Obrona: wieżyczka, unik zmianą pasa po ostrzeżeniu
  „!” albo wyładowanie kondensatorów. Kondensatory ładują się i działko strzela szybciej, gdy trzymasz moc docelową
  (65% FTP w jeździe swobodnej). Przegrana potyczka to rabunek części złomu.
- **Garaż i rozwój pojazdu**: podwozie (druga i trzecia oś) oraz 8 modułów: generator,
  dopalacz, pancerz, kondensator, wieżyczka, taran, zawieszenie, chwytak. Każdy poziom
  widać na pojeździe. Przyczepa nie jest modułem: doczepiasz ją tylko na czas zadania
  „dowieź łup” po napadzie. Większe podwozie
  pozwala montować wyższe poziomy modułów i wymaga wypracowanej pracy: 4 i 13 godzin na
  poziomie FTP, przeliczone na kJ od twojego FTP (przy FTP 200 W: 2880 i 9360 kJ), więc nie
  da się go kupić samym złomem. Podsumowanie wyprawy
  podpowiada najbliższy cel. Wybór terenu: Kanion Rdzy, Martwe Miasto (wymaga pancerza i
  FTP ≥ 150 W). Ustawienie FTP i auto-ognia.
- **Tryb wolny – wyzwania**: gra sama proponuje wyzwania i dyktuje opór. Podjazd 5% to
  nachylenie (symulacja trenażera), ucieczka przed gangiem w burzy piaskowej i sprint za
  ciężarówką to ERG. Cele liczone są od FTP. Nagrody: złom i paliwo, a nieudana ucieczka
  sprowadza gang. Na padzie ERG jest symulowany (tempomat sam ustawia moc celu).
- **Kampanie treningowe**: w garażu przycisk trybu przełącza jazdę swobodną, kampanię
  i pojedyncze plany. Kampania to 4 tygodnie po 3 sesje z prawdziwych protokołów:
  - **Baza Pustkowi** – wytrzymałość, tempo, pierwszy słodki punkt;
  - **Droga do Progu** – słodki punkt, nad-i-pod progiem, klasyczne 2×20 na progu;
  - **Kuźnia VO2** – 5×3, norweskie 4×4, 4×8 Seilera, 30/15 Rønnestada;
  - **Przełęcz Popiołu** – podjazdy i siła progowa: słodki punkt, wspinaczki 4×6 i 4×8 na progu
    (niska kadencja tylko jako wskazówka), 6×3 na 112%, nad-i-pod 3×9, bossowie 3×12 na 95%
    i 2×20 na 92%, lżejszy tydzień 4.

  Przycisk „Sesja” w trybie kampanii przełącza kampanie po kolei (Przełęcz jest ostatnia).

  Sesje jedzie się po kolei (liczy się sesja dojechana do końca), każda kampania ma własny
  postęp i mapę w garażu. Każda sesja ma dwa warianty, przełączane w garażu przyciskiem
  „Długość”: pełny (35–72 min) i krótki (26–40 min, te same intensywności i układ
  interwałów, mniejsza objętość). Postęp jest wspólny dla obu. Dwie sesje to **bossowie** – machiny Barona Smalca: każdy ciężki
  interwał to natarcie, a każda sekunda natarcia z mocą w widełkach zadaje obrażenia
  (85% czasu natarć w widełkach rozbija machinę; słabszy wynik to boss ranny i mniejszy
  łup). Nie trzeba kierować ani strzelać – trening jest realizowany w 100%. Drugi boss
  (np. „Twierdza Barona: 2×20 na progu”) to **finał**: na horyzoncie stoi twierdza Barona,
  która przybliża się z postępem sesji; natarcia to szturmy – obrażenia widać jako pożary
  i walące się wieże i kominy, rozbity boss obala bramę, a wjazd do osady prowadzi przez
  zdobytą twierdzę z wiwatującymi pedalarzami (niedobity: twierdza stoi nadpalona). W finale
  ciężkie interwały nie mają burzy piaskowej, żeby było widać mury. Ostatnia sesja
  to **Rytuał Progu**: test narastający (co minutę +7,5% FTP), który kończy się sam, gdy
  nie utrzymasz stopnia; nowe FTP = 75% najlepszej minuty i od razu zmienia rangę.
  FTP zmienia tylko test na trenażerze – na padzie wynik jest pokazany, ale FTP zostaje.
- **Napady i zwiad**: ok. 500 m przed zjazdem karta zwiadu pokazuje łup, obronę i koszt
  wysiłku liczony od FTP. Zjazd na skrajny pas = napad: podjazd pod ostrzałem z wież, brama
  (rozstrzelana, wyważona taranem albo sforsowana), plądrowanie, a potem dowiezienie łupu
  na doczepionej przyczepie.
- **Konwoje Tłustych**: środkowym pasem jedzie kolumna spięta sprzęgami: ogon ze strażą,
  galera (klatka z niewolnikami-pedalarzami i kanistrami) i ciągnik z tronem Barona Smalca.
  Cel: odczepić galerę. Sprzęg widać tylko z bocznego pasa, tuż zza niego, a konwój na
  zmianę ucieka (ok. 100% FTP) i hamuje (ok. 55% FTP), więc trzeba naprawdę przyspieszać
  i zwalniać, żeby utrzymać się w oknie. Trzy drogi: tylny sprzęg, potem przedni (czyste
  cięcie: pełny łup i dodatkowy uwolniony), od razu przedni (szybciej, ale ogon zabiera 30%
  łupu) albo rozbicie ciągnika (łup ×1,5, najwięcej pancerza). W klatkę nie wolno strzelać:
  trzy trafienia to jeden uwolniony mniej. Po odcięciu trzeba zwolnić poniżej 18 km/h
  i przytrzymać się wagonu – wtedy pedalarze przeskakują do załogi. Za mało mocy i konwój
  ucieka; po 3,5 min walki dojeżdża do twierdzy. Panel w lewym górnym rogu pokazuje schemat
  kolumny, twoją pozycję i polecenie „przyspiesz / zwolnij”.
- **Starcia w treningu** (plan z pliku i sesje kampanii poza bossami i Rytuałem Progu):
  konwoje i napady są otoczką odcinków planu i nie dokładają wysiłku. Ciężki interwał albo
  seria krótkich interwałów (30/15, nad-i-pod progiem) to **pościg za konwojem**: kolumna
  jedzie pasem obok i rytmem planu – gdy cel rośnie, Baron pogania, gdy spada, hamuje.
  Moc w widełkach planu trzyma cię przy przednim sprzęgu, za słabo – konwój odjeżdża, za
  mocno – mijasz sprzęg. Działko samo piłuje sworzeń; 70% odcinka przy sprzęgu przejmuje
  galerę na koniec odcinka (35% – resztki). Co drugi równy interwał to **napad na osadę**
  na trasie: podjazd pod ostrzałem (pociski zatrzymują kondensatory ładowane trzymaniem
  mocy), brama, plądrowanie, a łup jedzie przyczepą przez regenerację. Długi równy odcinek
  w tempie (od 75% FTP, od 5 min) to **jazda w kolumnie**. Odcinki dłuższe niż 6 min dzielą
  się na rundy. Bez kierowania i strzelania starcie się udaje; celowanie prawą gałką
  w ciągnik (łup ×1,5), uniki i zbieranie łupu w regeneracji dają więcej złomu. ERG,
  zgodność z planem i metryki liczą się wyłącznie z planu i mocy z nóg.
- **Gadające głowy**: zdarzenia komentują postacie ze świata gry – Baron Smalec (Tłusty),
  Chudy (pedalarz z galery), Zębatka (mechaniczka z osady, podpowiada taktykę), Brat Obrót
  (Kościół Świętej Kadencji, komentuje kadencję) i Iskra (gang). W spokojnych chwilach
  opowiadają historię świata.
- **Passa**: zębatki, uniki i rozbite cele bez wpadki podbijają mnożnik złomu (do ×2). Zegar
  passy odnawia każdy punkt; zderzenie, rabunek albo mina zerują ją.
- **Zlecenia**: trzy cele na wyprawę widoczne w prawym górnym rogu (jedno treningowe, np.
  czas w widełkach, i dwa zręcznościowe albo „duże”: konwój, osada). Nagroda w złomie,
  za komplet dodatkowy kanister.
- **Fracht**: osada docelowa płaci za kurs – punkty TSS przejechane w widełkach × stawka
  (pełna przy widełkach planu treningowego, ćwierć w jeździe swobodnej) × odsetek czasu
  w widełkach. Dokładna jazda opłaca się najbardziej; przerwana wyprawa – bez frachtu.
  Dochód liczy się od względnego wysiłku: przy tym samym procencie FTP słabszy i silniejszy
  jeździec zarabiają podobnie (silniejszy jedzie dalej, ale po rzadszej trasie).
- **Skrzynie** ze znakiem zapytania: losowo deszcz zębatek, kanister, pełny dopalacz
  z kondensatorami albo złota zębatka. **Unik o włos** (zjazd z pasa wraku w ostatniej chwili)
  daje punkty passy.
- **Rekordy**: najlepsza moc z 20 s, 1 min, 5 min i 20 min, najwyższa passa, złom i praca
  z wyprawy. Osobne tabele dla pada i trenażera; komunikat na żywo i lista w podsumowaniu.
  Garaż pokazuje cel tygodnia w TSS i liczbę dni z rzędu.
- **Dźwięk**: efekty generowane w grze (bez plików audio); kolejne zębatki grają coraz
  wyższą nutą. Wyłączanie w garażu albo opcją startu --mute.
- **Wartości treningowe**: HUD pokazuje procent FTP i strefę mocy, podsumowanie – NP, IF,
  TSS, kJ i czas w strefach Z1–Z7, garaż – rangę wynikającą z FTP i trening z 7 dni.
- **Obraz 3D** (garaż, „Obraz: 100%”): 100/85/75/60/50%. Słabsza karta graficzna renderuje
  świat w mniejszej rozdzielczości (rozciąganie FSR), a napisy i HUD zostają ostre. Jednorazowo:
  opcja startu `--render-scale=0.6` (albo `60`), bez zapamiętywania.
- **Klatki** (garaż, obok „Obraz”): limit 30/60/90/120 kl./s, domyślnie 60, bez opcji „bez limitu”
  (gra bez limitu potrafi zawiesić sterownik karty). V-Sync jest zawsze włączony. Jednorazowo:
  `--fps=30`. Limit działa tylko z oknem – w trybie `--headless` (testy) gra go nie ustawia;
  z `--max-fps N` silnika (np. `.tools/render.sh`) gra nigdy nie przekroczy N.
- **Skala HUD** (garaż, obok „Klatki”): 90/100/115/130%, działa od następnej wyprawy.
  Przy 130% wszystko mieści się na 1920×1080; na niskim oknie skala sama się ogranicza.
  Na ekranie szerszym niż 16:9 (np. 21:9) HUD zostaje w środkowym pasie 16:9. Jednorazowo:
  `--hud-scale=130` (albo `1.3`).
- **Komunikaty HUD** czekają w kolejce (jeden naraz, ważniejszy pierwszy, powtórzenia łączą się
  w „×2”, drobne są krótkie i przepadają, gdy czekają za długo) i zawsze omijają okno gadającej
  głowy oraz – jeśli się da – panele. W treningu ze starciem lewa kolumna jest odchudzona:
  krok i czas do jego końca, schemat kolumny i jedno polecenie; widełki celu są na desce
  rozdzielczej, a pasek u góry pokazuje tylko stan starcia.

### Zapis postępu

Postęp jest w `%APPDATA%\Godot\app_userdata\Wasteland Rider\progress.json`, ustawienia
(m.in. FTP) w `settings.json` obok. Zapisuje się po każdej wyprawie, także przerwanej albo
zamkniętej oknem. W trakcie jazdy co minutę powstaje checkpoint: po awarii (np. utracie karty
graficznej) wyprawa zostaje dopisana przy następnym starcie – tylko raz, nawet jeśli zdążyła
się zapisać.

- Zapis jest atomowy: najpierw `progress.json.tmp`, sprawdzenie, potem podmiana. Poprzednia
  dobra wersja zostaje w `progress.json.bak`.
- Uszkodzony albo obcięty plik: gra wczytuje kopię `.bak` i pokazuje w garażu czerwony
  komunikat „UWAGA: ZAPIS”. Przepaść mogła najwyżej ostatnia wyprawa.
- Gdy i kopia jest zepsuta: start od zera, ale **nic nie jest kasowane**. Zepsute pliki
  trafiają obok jako `progress_uszkodzony_<data>.json` (i `progress_json_bak_uszkodzony_…`),
  a garaż podaje ich nazwę. Ustawienia działają tak samo (`settings_uszkodzony_…`).
- Starsze zapisy wczytują się bez zmian; brakujące pola dostają wartości domyślne.

## Stan etapów

| Etap | Stan |
|---|---|
| 1. Gra na padzie (kanion, buggy, moc, HUD, zapis) | gotowe |
| 2. Walka (gang, wieżyczka, kondensatory ładowane mocą) | gotowe |
| 3. Garaż, 5 ulepszeń, paliwo, drugi teren | gotowe |
| 4. Tryb treningowy | gotowe: plan prowadzi jazdę, ERG, widełki ±5%, burze = pola bezpieczne, konwoje i napady jako otoczka interwałów |
| 5. Mostek Python do Suito | gra: wybór PAD/TRENAŻER w garażu, czekanie na mostek; mostek – patrz `bridge/` |
| 6. Tryb wolny z wyzwaniami | gotowe |
| 7. Import planów z Garmina (FIT) | parsery JSON/ZWO/FIT gotowe; pliki planów wrzucaj do `%APPDATA%\Godot\app_userdata\Wasteland Rider\plans` |

Cel mocy zawsze ma **widełki**: za mało i za dużo to błąd. W treningu obowiązuje ±5%, w
wyzwaniach ±8%. Powyżej górnej granicy generator się przegrzewa (wolniej ładują się kondensatory, wolniejszy ogień).

Następne kroki: więcej kampanii, balans ekonomii i starć po prawdziwych jazdach.

## Trenażer Elite Suito (etap 5)

Gra łączy się z trenażerem przez mostek w Pythonie (`bridge/`, BLE FTMS ↔ WebSocket).
Szczegóły: [bridge/README.md](bridge/README.md).

1. Raz: `powershell -ExecutionPolicy Bypass -File bridge/setup.ps1` (venv z bleak/websockets/rich;
   użyje Pythona 3.12 z systemu albo przenośnego z `.tools/`).
2. Przed jazdą: `bridge/.venv/Scripts/python -m wasteland_bridge` (prawdziwe Suito) albo z
   `--sim` (symulator bez sprzętu). Suito nie może być w tym czasie połączone z Zwiftem ani
   inną aplikacją. Garmin Edge dalej nagrywa z pomiaru mocy w rowerze.
3. W garażu: **Moc: TRENAŻER**. Gra czeka na mostek (czas wyprawy stoi), a po utracie
   połączenia pauzuje i dalej odpytuje mostek – gdy trenażer wróci, jazda wznawia się sama.
   Po zakończeniu wyprawy gra wyłącza ERG (przy zamknięciu okna – próbuje przed wyjściem).
   Przy trenażerze RT też strzela.

**Straż ERG** (`game/scripts/power/erg_guard.gd`) stoi między celem gry a komendą do trenażera
(tylko trenażer – pad i autopilot bez zmian):

- *Rampa:* zmiana celu między krokami planu (i starć, wyzwań) rozkłada się na ok. 2,5 s,
  w górę i w dół; komendy idą najwyżej co 0,5 s, wyłączenie ERG – od razu. Plan się nie przesuwa.
- *Ochrona przed spiralą:* kadencja < 50 obr/min przez 2 s (albo < 60 obr/min przy mocy
  < 70% celu) – Zębatka zdejmuje opór do 55% celu (min. 50 W), przy zatrzymaniu (kadencja ~0
  przez 1 s) do 40 W, żeby dało się ruszyć. Gdy kadencja wróci > 65 obr/min (albo przez 5 s
  stale ≥ 55 obr/min), opór wraca płynnie do celu w ok. 6 s; nawrót w trakcie powrotu to nowy
  epizod. Przez ok. 5 s po dużym skoku celu warunek „< 60 obr/min i < 70% celu” nie działa
  (trenażer dogania rampę). W czasie ulgi HUD pokazuje „ULGA ERG N W”. Trenażer, który nie
  podaje kadencji – ochrona wyłączona.
- Cel planu, widełki w HUD i metryki (zgodność, NP, TSS) liczą się dalej względem planu
  i z mocy z nóg. Czas z obniżonym oporem widać w podsumowaniu wyprawy („Ulga ERG”).
- *Rytuał Progu (test FTP):* jedna ulga na stopniach jest „gratis” (chwilowe zachwianie),
  a w czasie oddawania oporu moc poniżej celu nie liczy się jako porażka, jeśli kolarz
  dowozi obniżony cel. Druga spirala bez minuty czystej jazdy w celu od poprzedniej kończy
  test – jak pęknięcie bez straży; pojedyncze zachwiania daleko od limitu go nie kończą.

Najprościej: `powershell -ExecutionPolicy Bypass -File tools\start.ps1 -Trainer` (albo `-Sim`) –
uruchamia mostek i grę na tym samym wolnym porcie i zatrzymuje mostek po zamknięciu gry.

Port: domyślnie 8765. Na tym komputerze **8765 zajmuje inny program** (CutLoop). `start.ps1`
sam wybierze wtedy 8766; przy ręcznym starcie uruchom mostek z `--port 8766`, a grę z
`-- --bridge-port=8766`; gra zapamięta port.

## Opcje uruchomienia (po `--`)

```bash
.tools/godot-4.7.2/Godot_v4.7.2-stable_win64.exe --path game -- --test --autostart
```

`--minutes=N`, `--test` (2 min), `--autostart`, `--autopilot` (jazda automatyczna),
`--settings=user://plik.json` (inne ustawienia – testy nie ruszają prawdziwych),
`--time-scale=K`, `--seed=N`, `--quit-on-finish`, `--save=user://plik.json`,
`--screenshots=KATALOG --shot-times=4,12`, `--combat-test`, `--no-combat`,
`--terrain=city`, `--all-upgrades`, `--challenge-test`, `--no-challenges`, `--raid-test`,
`--no-raids`, `--convoy-test` (konwój po 5 s, bez zwiadów i wyzwań), `--no-convoys` (obie flagi
działają też na starcia w treningu), `--mute`,
`--campaign=prog:5` (sesja kampanii: baza/prog/kuznia/przelecz i numer od 0; 11 = test FTP), `--campaign-short` (krótkie warianty),
`--window=1920x1080` (okno zamiast pełnego ekranu, np. podgląd układu telewizora), `--trainer`,
`--plan=res://plans/kanion_4x4.json`, `--time=cycle|day|dusk|night|storm`,
`--render-scale=0.5` (skala obrazu 3D: 0.25–1 albo 25–100; HUD ostry; nie zapamiętywana),
`--fps=30` (limit klatek 15–240; domyślnie z garażu, 60; nie zapamiętywany),
`--hud-scale=130` (skala HUD 80–140%; nie zapamiętywana), `--hud-demo` (do zrzutów: co 8 s
komunikat, napis i mówiąca postać naraz),
`--bridge-port=8766`, `--pad-test` (garaż z otwartym ekranem „Test pada”).
Szczegóły: `game/scripts/app/launch_options.gd`.

## Testy (bez sprzętu)

```bash
powershell -ExecutionPolicy Bypass -File tools/test.ps1
```

Skrypt importuje projekt, kompiluje wszystkie skrypty i sceny, uruchamia testy jednostkowe
(model mocy, pojazd, pasy, trasa, walka, napady, konwoje, układ napędowy, progresja, zapis),
test sterowania (`tests/input_drive.gd`: zdarzenia pada i klawiatury wstrzyknięte do prawdziwego
garażu i wyprawy – RT, tempomat, gałki, krzyżak, LT, RB, Start, test pada)
i trzy testy dymne: pełną wyprawę autopilotem, wyprawę z konwojem oraz plan 20 min ze
starciami (krok sprawdza w logu, że konwoje z planu zostały przejęte), przyspieszone,
z zapisem wyniku. Podgląd gadających głów: `--script res://tests/show_busts.gd -- plik.png`
(zapisuje też `plik_zoom.png` z powiększonymi portretami), a ludzi w świecie – buggy z załogą
na każdym podwoziu, galery i osady: `--script res://tests/show_people.gd -- KATALOG`.
Oba otwierają okno z renderowaniem.
Pojedynczo:

```bash
.tools/godot-4.7.2/Godot_v4.7.2-stable_win64_console.exe --headless --path game --script res://tests/run_tests.gd
```

Rozłączenie trenażera bez sprzętu i bez Pythona: atrapa mostka w Godocie
(`--script res://tests/integration/fake_bridge.gd -- --port=8767 --seconds=12`) kończy pracę
po zadanym czasie jak zerwany mostek. Gra z `--trainer --bridge-port=8767
--settings=user://test_settings.json` pauzuje, a po drugim uruchomieniu atrapy sama jedzie dalej.

Raport ekonomii (dochód złomu i paliwa z podziałem na źródła, przed i po strojeniu, dla FTP
150–300, jazdy swobodnej i sesji kampanii, jeźdźca dokładnego i niedbałego, liczba jazd
na każde ulepszenie i sprawdzenie celów). Pełny trwa kilka minut, `-Quick` około minuty:

```bash
powershell -ExecutionPolicy Bypass -File tools/economy.ps1
```

Zasady ekonomii (rewir według rangi, fracht za kurs, praca na podwozie liczona od FTP) są
opisane w [docs/swiat.md](docs/swiat.md#5a-ekonomia-płaci-względny-wysiłek).

## Struktura

```
game/
  project.godot           ustawienia, Input Map (generowana: tools/generate_input_map.gd)
  scenes/                 sceny .tscn (wyprawa, buggy, garaż, HUD, pauza, podsumowanie)
  scripts/power/          PowerSource (interfejs) + źródła: pad, skrypt (autopilot), trenażer;
                          nowe źródło = nowa klasa + wpis w PowerSourceFactory, bez zmian w kontrolerze
  scripts/sim/            czysta logika: pojazd, pasy, trasa, walka, wyprawa, autopilot
  scripts/progression/    ulepszenia, moduły (Loadout), tereny
  scripts/save/           zapis postępu i ustawień (JSON atomowo, kopia .bak, kwarantanna)
  scripts/view/, ui/      widoki 3D i interfejs
  tests/                  runner testów, testy jednostkowe, kontrola kompilacji
tools/                    get-godot.ps1, test.ps1, economy.ps1 (raport ekonomii)
```

Reszta gry zna tylko interfejs `PowerSource` (`get_power_watts`, `get_cadence`, status,
ERG/nachylenie). Źródło trenażera z etapu 5 wpina się w `PowerSourceFactory` bez zmian w grze.

## Co sprawdzić na padzie

0. W garażu **Select**: ekran „Test pada” (patrz „Sprawdź pad przed pierwszą jazdą”).
1. Ekran garażu: krzyżak przesuwa wybór, A zatwierdza. WYRUSZ! startuje wyprawę.
2. **Back** w trakcie jazdy: podgląd wejść. Sprawdź nazwę pada i czy „RT (oś 5)” płynnie
   rośnie od 0.00 do 1.00 przy powolnym wciskaniu. Same 0/1 oznaczają cyfrowy trigger
   (przełącz pad w tryb DS4: Home+B).
3. RT: moc w HUD rośnie płynnie do 350 W, a po puszczeniu spada.
4. **LB** przy wciśniętym RT: pojawia się „TEMPOMAT xxx W” i moc zostaje po puszczeniu RT.
   Ponowne LB wyłącza tempomat.
5. Krzyżak ↑/↓: ±10 W (przytrzymanie powtarza).
6. Krzyżak ←/→ i lewa gałka: zmiana pasa o jeden. Przytrzymanie przejeżdża dalej, a lekkie
   drgania gałki nie zmieniają pasa.
7. Wjedź w wrak: „-N ZŁOMU”, spadek prędkości, wyprawa trwa dalej.
8. Gang („◀ GANG”, potem „!!”): LT strzela, prawa gałka wybiera cel, zmiana pasa po „!”
   to unik.
9. **Start**: pauza. „Jedź dalej” albo „Zakończ wyprawę” (złom zostaje zapisany).
10. Test 2 min do końca: podsumowanie, a złom trafia do magazynu w garażu.
11. Wyłącz pad w trakcie jazdy: gra pauzuje z komunikatem i wraca po Start.
12. Plan `Szybki test 20 min`: po rozgrzewce konwój jedzie pasem obok. Trzymaj moc w widełkach
    bez dotykania pada – panel pokazuje „PRZY SPRZĘGU” i rosnący procent sworznia. Zejdź
    poniżej widełek: konwój odjeżdża; powyżej: mijasz sprzęg. Prawa gałka w stronę ciągnika
    + LT: ciągnik obrywa (łup ×1,5).
