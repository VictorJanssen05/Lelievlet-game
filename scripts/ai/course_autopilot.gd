class_name CourseAutopilot
extends RefCounted
## WP-3.2 — Eenvoudige "stuurautomaat" die een parkoers vaart op de echte BoatPhysics: stuurt op het volgende
## poortje of de volgende boei, kruist op (overstag) als het doel in de wind ligt, gijpt mee als de koers dat vraagt
## en trimt de schoten op de ware windhoek. Gebruikt in de headless parkoerstests om sterrentijden te ijken
## (tests/test_tier1.gd) en later als basis voor AI-vletten (WP-7.x).
##
## Gebruik: ap = CourseAutopilot.new(); elke stap: var c := ap.controls(gate, pos_xz, phys, env, dt); phys.step(c, ...)
## Puur stuurlogica: geen nodes, en de physics-kern wordt alleen uitgelezen.

## Scherpste koers bij opkruisen (graden van de wind af).
const BEAT_DEG := 55.0
## Overstag als het doel zo veel graden "aan de andere kant" van de wind ligt.
const TACK_SPREAD_DEG := 22.0
## Minimale tijd tussen twee wendingen (s), zodat de vlet weer vaart kan maken.
const MIN_LEG_S := 22.0
## Afstand tot het doel waaronder alleen nog op de layline gewend wordt (m).
const LAYLINE_DIST := 45.0
## Pas overstag met minstens zoveel vaart (m/s), anders blijft de vlet in de wind hangen.
const TACK_MIN_SPEED := 0.9
## Na zoveel seconden nog niet door de wind: wending afbreken en terugvallen op de oude boeg.
const TACK_TIMEOUT_S := 18.0
## Afstand waarop een boei gerond wordt (m).
const MARK_RADIUS := 12.0

var tack_side: float = 0.0     # +1 = wind over stuurboord-kant van de koers (kompas: koers > wind), -1 andersom, 0 = niet aan de wind
var leg_time: float = 0.0
var tacks: int = 0
var gybes: int = 0
var failed_tacks: int = 0
var tacking: bool = false      # bezig met een overstag (vol roer, fok bak zodra de boeg door de wind is)
var speed: float = 0.0         # laatste vaart (m/s), gezet door controls()
var _tack_time: float = 0.0
var _err_i: float = 0.0
var _last_side: float = 0.0


func reset() -> void:
	tack_side = 0.0
	leg_time = 0.0
	tacks = 0
	gybes = 0
	failed_tacks = 0
	tacking = false
	speed = 0.0
	_tack_time = 0.0
	_err_i = 0.0
	_last_side = 0.0


## Stuurinput voor BoatPhysics.step(). gate = runner.next_gate(), pos = Vector2(x, z).
func controls(gate: Dictionary, pos: Vector2, phys: BoatPhysics, env: EnvState, dt: float) -> Dictionary:
	var hdg := phys.get_compass_heading()
	speed = phys.u
	var want := hdg
	if not gate.is_empty():
		want = desired_heading(gate, pos, hdg, env.wind_from, dt)
	var rel := wrapf(hdg - env.wind_from, -PI, PI)
	var want_rel := wrapf(want - env.wind_from, -PI, PI)
	if not tacking and absf(rel) > 0.1 and signf(want_rel) != signf(rel) and absf(rel) + absf(want_rel) < PI:
		# De nieuwe koers ligt aan de andere kant van de wind en de kortste draai gaat door de wind: overstag.
		if speed >= TACK_MIN_SPEED:
			tacking = true
			_tack_time = 0.0
			tacks += 1
			tack_side = signf(want_rel)
			leg_time = 0.0
		else:
			# Eerst vaart maken op de huidige boeg.
			want = fposmod(env.wind_from + signf(rel) * maxf(absf(rel), deg_to_rad(BEAT_DEG + 10.0)), TAU)
	var err := wrapf(want - hdg, -PI, PI)
	_err_i = clampf(_err_i + err * dt, -0.5, 0.5)
	var rudder := clampf(err * 2.2 + _err_i * 0.8 - phys.r * 1.4, -1.0, 1.0)
	var jib_mode := "normal"
	if tacking:
		# Overstag zoals op de vlet geleerd: vol roer, en zodra de boeg door de wind is de fok bak
		# zodat die de boeg verder op de nieuwe boeg duwt.
		_tack_time += dt
		var past := rel * tack_side   # > 0: boeg al door de wind
		rudder = signf(err) if absf(err) > 0.05 else rudder
		if past > 0.0 and past < deg_to_rad(40.0):
			jib_mode = "bak"
		if past > deg_to_rad(BEAT_DEG * 0.75):
			tacking = false
			_err_i = 0.0
		elif _tack_time > TACK_TIMEOUT_S:
			# In de wind blijven hangen: terug naar de oude boeg en opnieuw vaart maken.
			tacking = false
			failed_tacks += 1
			tack_side = -tack_side
			leg_time = 0.0
			_err_i = 0.0
	var irons := false
	if not tacking and absf(rel) < deg_to_rad(40.0) and phys.u < 0.5:
		# In de wind blijven hangen ("in irons"): grootschoot los en fok bak, zodat de boeg wegdraait
		# naar de kant waar hij al heen wijst. Daarna die boeg aanhouden.
		irons = true
		jib_mode = "bak"
		if tack_side != 0.0 and signf(rel) != tack_side:
			tack_side = signf(rel)
			leg_time = 0.0
		rudder = signf(rel) if phys.u >= 0.0 else -signf(rel)
	var side := signf(rel)
	if _last_side != 0.0 and side != _last_side and absf(rel) > deg_to_rad(120.0):
		gybes += 1
	if side != 0.0:
		_last_side = side
	var sheet := sheet_for(rad_to_deg(absf(rel)))
	var main_sheet := 1.0 if irons else sheet
	return {
		"rudder": rudder * BoatPhysics.HELM_HARD_OVER,
		"sheet": main_sheet, "jib_sheet": sheet, "jib_mode": jib_mode, "board": 1.0,
		"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45,
		"crew_trim_x": 0.0, "crew_hike_z": 0.0, "crew_count": 2, "auto_hike": true, "bailing": false,
	}


## Gewenste kompaskoers (rad) naar het doel, met opkruisen als het doel in de wind ligt.
func desired_heading(gate: Dictionary, pos: Vector2, hdg: float, wind_from: float, dt: float) -> float:
	leg_time += dt
	var aim := aim_dir(gate, pos)
	var want := CourseLoader.dir_to_compass(aim)
	var dist := (gate["center"] as Vector2).distance_to(pos)
	var beat := deg_to_rad(BEAT_DEG)
	var diff := wrapf(want - wind_from, -PI, PI)   # > 0: doel ligt rechts van de wind (kompas)
	if absf(diff) >= beat and not tacking:
		tack_side = 0.0
		return want
	# Doel ligt in de "dode hoek": opkruisen.
	if tack_side == 0.0:
		var cur := wrapf(hdg - wind_from, -PI, PI)
		tack_side = signf(cur) if absf(cur) > 0.05 else signf(diff)
		leg_time = 0.0
	var spread := deg_to_rad(TACK_SPREAD_DEG)
	var other_side_by := -diff * tack_side   # hoeveel het doel aan de andere kant van de wind ligt
	var go := false
	if dist < LAYLINE_DIST or other_side_by > beat - deg_to_rad(6.0):
		go = other_side_by > beat - deg_to_rad(6.0)   # op de layline
	else:
		go = other_side_by > spread and leg_time > MIN_LEG_S
	if go and not tacking and speed >= TACK_MIN_SPEED:
		tack_side = -tack_side
		leg_time = 0.0
		tacks += 1
		tacking = true
		_tack_time = 0.0
	return fposmod(wind_from + tack_side * beat, TAU)


## Richting (wereld-XZ) waar de boot heen wil: poortje recht doorvaren, boei ronden op ~12 m in de goede richting.
static func aim_dir(g: Dictionary, p: Vector2) -> Vector2:
	var c: Vector2 = g["center"]
	if g["type"] == "mark":
		var r := p - c
		var d := r.length()
		var sgn := 1.0 if g["rounding"] == "port" else -1.0
		if d > MARK_RADIUS * 1.6:
			var to := (c - p).normalized()
			return ((c + Vector2(-to.y, to.x) * MARK_RADIUS * sgn) - p).normalized()
		var tang := Vector2(r.y, -r.x).normalized() * sgn   # CCW (noord-boven) = bakboord
		return (tang - r.normalized() * clampf((d - MARK_RADIUS) * 0.1, -0.7, 0.7)).normalized()
	var gd: Vector2 = g["dir"]
	var along := (p - c).dot(gd)
	var aim := c - gd * clampf(-along * 0.35, 0.0, 12.0) if along < -1.0 else c + gd * 25.0
	return (aim - p).normalized()


## Schoot (0 = strak, 1 = helemaal gevierd) bij een ware windhoek in graden.
static func sheet_for(twa: float) -> float:
	var pts := [[40.0, 0.12], [55.0, 0.16], [90.0, 0.56], [135.0, 0.85], [160.0, 0.96], [180.0, 0.98]]
	if twa <= pts[0][0]:
		return pts[0][1]
	for i in range(1, pts.size()):
		if twa <= pts[i][0]:
			var f: float = (twa - pts[i - 1][0]) / (pts[i][0] - pts[i - 1][0])
			return lerpf(pts[i - 1][1], pts[i][1], f)
	return 0.98
