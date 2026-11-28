class_name PowerPauseWatch
extends RefCounted
## Źródło mocy w czasie pauzy wyprawy (drzewo sceny stoi, update() nie jest wołane):
## - łącze jest dalej odpytywane (poll_connection), więc mostek nie zrywa połączenia,
##   a status trenażera jest aktualny,
## - pauza wywołana utratą źródła kończy się sama, gdy źródło wróci – trening leci dalej
##   bez szukania przycisku. Pauza gracza (Start/Esc) czeka na gracza.

enum Action { NONE, RESUME, UPDATE_REASON }

## Wywołuje kontroler: co ile sekund (czasu rzeczywistego) odpytywać źródło w pauzie.
const INTERVAL_S := 0.25

## true, gdy obecną pauzę wywołała utrata źródła mocy.
var paused_by_power := false


## Jeden takt w czasie pauzy. Zwraca, co ma zrobić kontroler.
func tick(power: PowerSource) -> Action:
	if power == null:
		return Action.NONE
	power.poll_connection()
	if not paused_by_power:
		return Action.NONE
	if power.get_status() == PowerSource.Status.ACTIVE:
		paused_by_power = false
		return Action.RESUME
	return Action.UPDATE_REASON
