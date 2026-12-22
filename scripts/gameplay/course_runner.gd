class_name CourseRunner
extends RefCounted
## WP-3.1 — Spelregels van één parkoersrit: startlijn, poortjes in volgorde, boeironding (bakboord/stuurboord),
## boei-raak-straf, tijdslimiet en finish. Puur logica in 2D wereldcoördinaten (x = Oost, y = wereld-Z/Zuid):
## geen nodes en geen physics, zodat het headless te testen is (tests/test_course.gd).
##
## Gebruik: runner = CourseRunner.new(course); elke physics-stap runner.update(pos_xz, fwd_xz, sim_tijd).
## Luister naar het signaal `event` voor meldingen en lees `state`, `next_index`, `elapsed()` voor de HUD.
## WP-3.3: "dock"- en "mob"-punten worden beoordeeld door een DockChecker (current_checker()); botsingen uit
## BoatPhysics.impact komen binnen via report_impact().

signal event(kind: String, text: String)

enum State { READY, RUNNING, FINISHED, FAILED }

## Halve lengte / halve breedte van de lelievlet voor de boei-raak-check (m).
const BOAT_HALF_LEN := 2.4
const BOAT_HALF_BEAM := 0.95
## Grotere sprong dan dit in één update = reset/teleport: niet als doorvaart meetellen.
const TELEPORT_DIST := 30.0
## Een geraakte boei telt pas opnieuw als de boot eerst zo ver weg is geweest (m).
const BUOY_REARM_DIST := 8.0

var course: Dictionary
var state: int = State.READY
var next_index: int = 0
var start_time: float = 0.0
var end_time: float = 0.0
var now: float = 0.0
var penalty_s: float = 0.0
var buoy_hits: int = 0
var splits: Array[float] = []
var fail_reason: String = ""
## Harde klappen (≥ 0,8 m/s) tegen steiger of wal buiten een actief aanlegpunt.
var hard_impacts: int = 0
var checkers: Dictionary = {}    # gate-index → DockChecker

var _prev_pos: Vector2 = Vector2.ZERO
var _has_prev: bool = false
var _buoys: Array = []           # [{pos: Vector2, gate: int, armed: bool}]
var _mark_inside: bool = false
var _mark_sweep: float = 0.0
var _mark_last_ang: float = 0.0
var _wrong_way_told: bool = false
var _has_start_line: bool = true
var _clock_pending: bool = false
var _prev_t: float = 0.0


func _init(course_def: Dictionary) -> void:
	course = course_def
	reset()


func reset() -> void:
	state = State.READY
	next_index = 0
	start_time = 0.0
	end_time = 0.0
	now = 0.0
	penalty_s = 0.0
	buoy_hits = 0
	splits.clear()
	fail_reason = ""
	_has_prev = false
	_reset_mark()
	_buoys.clear()
	hard_impacts = 0
	checkers.clear()
	var gates: Array = course["gates"]
	for i in range(gates.size()):
		var g: Dictionary = gates[i]
		if g["type"] == "dock" or g["type"] == "mob":
			var chk := DockChecker.new(g)
			chk.event.connect(func(kind: String, text: String): event.emit(kind, text))
			checkers[i] = chk
		elif g["type"] == "mark":
			_boei_erbij(g["center"], i)
		elif g["type"] in ["start", "gate", "finish"]:
			_boei_erbij(g["left"], i)
			_boei_erbij(g["right"], i)
	if gates.is_empty() or gates[0]["type"] != "start":
		# Geen startlijn: de klok loopt vanaf de eerste update.
		state = State.RUNNING
		_has_start_line = false
		_clock_pending = true
	else:
		_has_start_line = true
		_clock_pending = false


## Een boei die je vaker rondt (twee rondes, start = finish) ligt er maar één keer, dus ook maar één keer straf.
func _boei_erbij(p: Vector2, poort: int) -> void:
	for b: Dictionary in _buoys:
		if (b["pos"] as Vector2).distance_to(p) < 0.5:
			return
	_buoys.append({"pos": p, "gate": poort, "armed": true})


## Eén stap. pos/fwd in wereld-XZ (Vector2(x, z)), t = simulatietijd (s).
func update(pos: Vector2, fwd: Vector2, t: float) -> void:
	now = t
	if not _has_prev:
		_prev_pos = pos
		_prev_t = t
		_has_prev = true
		if _clock_pending:
			_clock_pending = false
			start_time = t
			event.emit("start", "Gestart! Vaar naar %s." % _label(next_index))
		return
	var p0 := _prev_pos
	var t0 := _prev_t
	_prev_pos = pos
	_prev_t = t
	if p0.distance_to(pos) > TELEPORT_DIST:
		_reset_mark()
		return
	if state == State.FINISHED or state == State.FAILED:
		return

	var gates: Array = course["gates"]
	if state == State.READY:
		var res := _cross(gates[0], p0, pos)
		if res["hit"] and res["forward"]:
			state = State.RUNNING
			start_time = lerpf(t0, t, float(res["frac"]))
			next_index = 1
			event.emit("start", "Start! De klok loopt. Vaar naar %s." % _label(next_index))
		elif res["hit"]:
			event.emit("wrong_way", "Verkeerde kant! Vaar de startlijn over in de richting van de pijl.")
		return

	# RUNNING
	_check_buoy_hits(pos, fwd)
	if elapsed() > float(course["time_limit_s"]):
		state = State.FAILED
		end_time = t
		fail_reason = "Tijd voorbij (%s)." % Scoring.format_time(float(course["time_limit_s"]))
		event.emit("fail", fail_reason)
		return
	if next_index >= gates.size():
		return
	var g: Dictionary = gates[next_index]
	if checkers.has(next_index):
		var chk: DockChecker = checkers[next_index]
		chk.update(pos, fwd, t)
		if chk.is_done():
			_pass_gate(chk.done_time)
	elif g["type"] == "mark":
		_update_mark(g, pos)
	else:
		var res := _cross(g, p0, pos)
		if res["hit"] and res["forward"]:
			var t_cross := lerpf(t0, t, float(res["frac"]))
			_pass_gate(t_cross)
		elif res["hit"] and not _wrong_way_told:
			_wrong_way_told = true
			event.emit("wrong_way", "Verkeerd om door %s! Draai en vaar er in de richting van de pijl doorheen." % g["label"])


func elapsed() -> float:
	if state == State.READY:
		return 0.0
	if state == State.FINISHED or state == State.FAILED:
		return end_time - start_time
	return now - start_time


func net_time() -> float:
	return Scoring.net_time(elapsed(), penalty_s)


func is_done() -> bool:
	return state == State.FINISHED or state == State.FAILED


## DockChecker van het actieve aanleg-/MOB-punt, of null.
func current_checker() -> DockChecker:
	if state == State.RUNNING and checkers.has(next_index):
		return checkers[next_index]
	return null


## Botsing uit BoatPhysics.impact (naderingssnelheid loodrecht, m/s; "steiger" of "wal").
func report_impact(normal_speed: float, what: String, point: Vector2) -> void:
	if state != State.RUNNING:
		return
	var chk := current_checker()
	if chk != null and chk.owns_impact(what, point):
		chk.report_impact(normal_speed, what, point)
		return
	if normal_speed >= DockChecker.SPEED_YELLOW:
		hard_impacts += 1
		event.emit("hard_hit", "Harde klap tegen de %s (%s m/s)! Max. 1 ster." % [what, ("%.1f" % normal_speed).replace(".", ",")])


func next_gate() -> Dictionary:
	var gates: Array = course["gates"]
	if next_index < gates.size():
		return gates[next_index]
	return {}


## Aantal "echte" doelen (zonder startlijn) en hoeveel daarvan al gehaald zijn, voor "Poortje 2/3".
func progress() -> Vector2i:
	var gates: Array = course["gates"]
	var first := 1 if _has_start_line else 0
	var total := gates.size() - first
	var done := clampi(next_index - first, 0, total)
	if state == State.READY:
		done = 0
	return Vector2i(done, total)


## Ruwe uitslag voor Scoring.evaluate().
func result() -> Dictionary:
	return {
		"finished": state == State.FINISHED,
		"elapsed": elapsed(),
		"penalty": penalty_s,
		"buoy_hits": buoy_hits,
		"splits": splits.duplicate(),
		"reason": fail_reason,
		"hard_impacts": hard_impacts,
		"docks": checkers.keys().map(func(k): return (checkers[k] as DockChecker).result()),
	}


## Geeft op (bv. Esc of opnieuw beginnen).
func abort(reason: String = "Gestopt.") -> void:
	if is_done():
		return
	if state == State.READY:
		start_time = now
	state = State.FAILED
	end_time = now
	fail_reason = reason


# ---------------------------------------------------------------------------------------------


func _pass_gate(t_cross: float) -> void:
	var gates: Array = course["gates"]
	var g: Dictionary = gates[next_index]
	splits.append(t_cross - start_time)
	_wrong_way_told = false
	_reset_mark()
	next_index += 1
	if next_index >= gates.size():
		state = State.FINISHED
		end_time = t_cross
		event.emit("finish", "Finish! Tijd %s" % Scoring.format_time(elapsed()))
	else:
		var verb := "gehaald"
		match g["type"]:
			"mark": verb = "gerond"
			"dock": verb = "aangelegd"
			"mob": verb = "opgepikt"
		event.emit("mark" if g["type"] == "mark" else "gate", "%s %s (%s). Nu naar %s." % [g["label"], verb, Scoring.format_time(splits[-1]), _label(next_index)])


## Segment p0→p1 tegen de poortlijn: {"hit": binnen de boeien overgestoken, "forward": in pijlrichting, "frac": 0..1}.
func _cross(g: Dictionary, p0: Vector2, p1: Vector2) -> Dictionary:
	var c: Vector2 = g["center"]
	var d: Vector2 = g["dir"]
	var s0 := (p0 - c).dot(d)
	var s1 := (p1 - c).dot(d)
	var out := {"hit": false, "forward": false, "frac": 0.0}
	if (s0 < 0.0 and s1 >= 0.0) or (s0 > 0.0 and s1 <= 0.0):
		var f := s0 / (s0 - s1)
		var x := p0 + (p1 - p0) * f
		var right := Vector2(-d.y, d.x)
		if absf((x - c).dot(right)) <= float(g["width"]) * 0.5:
			out["hit"] = true
			out["forward"] = s0 < 0.0
			out["frac"] = f
	return out


func _update_mark(g: Dictionary, pos: Vector2) -> void:
	var c: Vector2 = g["center"]
	var dist := pos.distance_to(c)
	var radius := float(g["radius"])
	if dist > radius * 1.15:
		_reset_mark()
		return
	if dist > radius and not _mark_inside:
		return
	# Hoek in "noord-boven"-wiskunde: tegen de klok in (CCW) = boei aan bakboord.
	var ang := atan2(-(pos.y - c.y), pos.x - c.x)
	if not _mark_inside:
		_mark_inside = true
		_mark_sweep = 0.0
		_mark_last_ang = ang
		return
	_mark_sweep += wrapf(ang - _mark_last_ang, -PI, PI)
	_mark_last_ang = ang
	var need := deg_to_rad(float(g["sweep_deg"]))
	var sgn := 1.0 if g["rounding"] == "port" else -1.0
	if _mark_sweep * sgn >= need:
		_pass_gate(now)
	elif _mark_sweep * sgn <= -need:
		var side := "bakboord (boei links van je)" if g["rounding"] == "port" else "stuurboord (boei rechts van je)"
		event.emit("wrong_way", "%s verkeerd om gerond! Rond hem over %s." % [g["label"], side])
		_mark_sweep = 0.0


func _reset_mark() -> void:
	_mark_inside = false
	_mark_sweep = 0.0
	_mark_last_ang = 0.0


func _check_buoy_hits(pos: Vector2, fwd: Vector2) -> void:
	var f := fwd.normalized() if fwd.length() > 0.01 else Vector2.RIGHT
	var bow := pos + f * BOAT_HALF_LEN
	var stern := pos - f * BOAT_HALF_LEN
	var hit_r := CourseLoader.BUOY_RADIUS + BOAT_HALF_BEAM
	for b in _buoys:
		var bp: Vector2 = b["pos"]
		var d := _dist_to_segment(bp, stern, bow)
		if b["armed"] and d < hit_r:
			b["armed"] = false
			buoy_hits += 1
			var pen := float(course["penalties"]["buoy_hit_s"])
			penalty_s += pen
			event.emit("penalty", "Boei geraakt! +%d s straf." % int(pen))
		elif not b["armed"] and d > BUOY_REARM_DIST:
			b["armed"] = true


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-9:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _label(i: int) -> String:
	var gates: Array = course["gates"]
	if i < gates.size():
		return str(gates[i]["label"])
	return "de finish"
