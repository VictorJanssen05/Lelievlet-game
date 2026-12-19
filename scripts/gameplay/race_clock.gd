class_name RaceClock
extends RefCounted
## Wedstrijdklok (voorloper van RaceManager, WP-7.3): verkorte startprocedure 30 s → 10 s → toeter,
## daarna loopt de racetijd. Pure logica, geen UI: roep tick(dt) aan en lees text()/phase.

enum Phase { AFTELLEN, GESTART }

var countdown: float = 30.0
var t: float = 0.0          ## seconden sinds de klok startte (negatief deel = aftellen)
var phase: Phase = Phase.AFTELLEN
var _signals: Array[String] = []


func _init(countdown_s: float = 30.0) -> void:
	countdown = countdown_s


func restart() -> void:
	t = 0.0
	phase = Phase.AFTELLEN
	_signals.clear()


## Tijd tot de start (positief) of racetijd (negatief = al gestart).
func to_start() -> float:
	return countdown - t


func race_time() -> float:
	return maxf(0.0, t - countdown)


func tick(dt: float) -> void:
	var before := to_start()
	t += dt
	var after := to_start()
	for mark in [10.0, 3.0, 2.0, 1.0]:
		if before > mark and after <= mark:
			_signals.append("%d" % int(mark))
	if before > 0.0 and after <= 0.0:
		phase = Phase.GESTART
		_signals.append("TOETER")


## Signalen sinds de vorige aanroep ("10", "3", "2", "1", "TOETER").
func pop_signals() -> Array[String]:
	var out := _signals.duplicate()
	_signals.clear()
	return out


func text() -> String:
	if phase == Phase.AFTELLEN:
		return "Start over %d s" % ceili(to_start())
	var rt := race_time()
	return "Racetijd %d:%04.1f" % [int(rt) / 60, fmod(rt, 60.0)]
