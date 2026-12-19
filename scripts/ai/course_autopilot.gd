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
## Aanleg-/oppikplan voor het huidige "dock"/"mob"-doel (zie _plan_for).
var _plan: Dictionary = {}
## Laatste fase bij aanleggen/oppikken: "nav" (er naartoe zeilen) of "final" (uitschieten / laten afdrijven).
var dock_phase: String = ""
var _stall_t: float = 0.0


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
	_plan = {}
	dock_phase = ""
	_stall_t = 0.0


## Stuurinput voor BoatPhysics.step(). gate = runner.next_gate(), pos = Vector2(x, z).
func controls(gate: Dictionary, pos: Vector2, phys: BoatPhysics, env: EnvState, dt: float) -> Dictionary:
	var hdg := phys.get_compass_heading()
	speed = phys.u
	if not gate.is_empty() and gate["type"] in ["dock", "mob"]:
		var fin := _dock_step(gate, pos, env.wind_from, dt)
		if fin.is_empty():
			gate = _plan["nav_gate"]
		else:
			return _final_controls(fin, hdg, phys, dt)
	else:
		_plan = {}
		dock_phase = ""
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
	var jib_sheet := jib_sheet_for(rad_to_deg(absf(rel)))
	var main_sheet := 1.0 if irons else sheet
	return {
		"rudder": rudder * BoatPhysics.HELM_HARD_OVER,
		"sheet": main_sheet, "jib_sheet": jib_sheet, "jib_mode": jib_mode, "board": 1.0,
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
	# Uitlijnen: richt op een punt vóór het poortje op de lijn (bij een aanloop naar een steiger verder terug).
	var lu: float = float(g.get("lineup", 12.0))
	var aim := c - gd * clampf(-along * (0.35 if lu <= 12.0 else 0.7), 0.0, lu) if along < -1.0 else c + gd * 25.0
	return (aim - p).normalized()


## Schoot (0 = strak, 1 = helemaal gevierd) bij een ware windhoek in graden.
## Grootschoot per TWA (graden). Na het echte roer (dec 2026) zijn de snelste standen verschoven: aan de wind
## en halve wind strakker, want loefgierigheid kost nu echte roerweerstand (gezocht met de fysica, zie UPDATES.md).
static func sheet_for(twa: float) -> float:
	return _lerp_table([[40.0, 0.10], [55.0, 0.12], [90.0, 0.35], [135.0, 0.85], [160.0, 0.96], [180.0, 0.98]], twa)


## Fokkenschoot per TWA (graden): de fok mag aan de wind veel strakker dan het grootzeil.
static func jib_sheet_for(twa: float) -> float:
	return _lerp_table([[40.0, 0.02], [55.0, 0.04], [90.0, 0.25], [135.0, 0.85], [160.0, 0.95], [180.0, 0.98]], twa)


static func _lerp_table(pts: Array, twa: float) -> float:
	if twa <= pts[0][0]:
		return pts[0][1]
	for i in range(1, pts.size()):
		if twa <= pts[i][0]:
			var f: float = (twa - pts[i - 1][0]) / (pts[i][0] - pts[i - 1][0])
			return lerpf(pts[i - 1][1], pts[i][1], f)
	return 0.98


# ---- WP-3.4: aanleggen en drenkeling oppikken ---------------------------------------------------------------
## Aanpak volgens de CWO-lesstof:
##  - hoger wal (steiger bovenwinds) en drenkeling: aan de wind aankomen, op tijd oploeven met killende zeilen
##    en uitschieten tot je stil ligt, de steiger / drenkeling aan de loefzijde ("oploeven en uitschieten");
##  - lager wal (wind waait je op de steiger): bovenwinds van de steiger evenwijdig aan de steiger komen,
##    grootzeil laten killen (op de vlet: strijken) en rustig op de steiger laten afdrijven.

## Glijweg bij uitschieten ≈ GLIDE_K · v² + 2 m (afgesteld op de lelievlet, sheets los).
const GLIDE_K := 3.5
## Laatste koers bij uitschieten: zo veel graden van de wind af.
const SHOOT_DEG := 12.0
## Bij lager wal: zo ver (m) van de steigerkant aanvaren en zo ver vóór het vak de grootschoot los.
const LEE_OFFSET := 4.0
const LEE_EASE := 34.0


## Plan voor dit doel (één keer per doel uitgerekend).
func _plan_for(g: Dictionary, pos: Vector2, wind_from: float) -> Dictionary:
	var key: Vector2 = g["center"]
	if not _plan.is_empty() and (_plan["key"] as Vector2).is_equal_approx(key):
		return _plan
	var p := {"key": key, "kind": "shoot"}
	var c: Vector2 = g["center"]
	var windward := CourseLoader.compass_to_dir(wind_from)   # wijst naar waar de wind vandaan komt
	if g["type"] == "dock" and str(g.get("wal", "")) != "hoger":
		var d: Vector2 = g["dir"]
		var n: Vector2 = g["normal"]
		p["kind"] = "drift"
		p["heading"] = CourseLoader.dir_to_compass(d)
		p["target"] = c + n * (DockChecker.HULL_HALF_BEAM + 0.4)
		var lane := c + n * LEE_OFFSET - d * LEE_EASE
		p["nav_gate"] = {"type": "gate", "label": "aanloop", "center": lane, "dir": d, "width": 6.0, "lineup": 30.0}
	else:
		var s := 1.0
		if g["type"] == "dock":
			s = signf(wrapf(CourseLoader.dir_to_compass(g["dir"]) - wind_from, -PI, PI))
		else:
			s = signf(wrapf(CourseLoader.dir_to_compass(c - pos) - wind_from, -PI, PI))
		if s == 0.0:
			s = 1.0
		var hf := fposmod(wind_from + s * deg_to_rad(SHOOT_DEG), TAU)
		var fdir := CourseLoader.compass_to_dir(hf)
		var side := (windward - fdir * windward.dot(fdir)).normalized()   # loefzijde van de boot
		var target: Vector2
		if g["type"] == "dock":
			target = c + (g["normal"] as Vector2) * (DockChecker.HULL_HALF_BEAM + 0.45)
		else:
			# Drenkeling aan loef binnenhalen: richt iets bovenwinds van de pop, want bij weinig vaart drijf je af.
			target = c + side * 1.5
		var happ: float
		var q: Vector2
		if g["type"] == "dock":
			# Hoger wal: ruim aan de wind (35° schuin op de steiger) naar een punt 2,5 m naast en 7 m vóór het vak,
			# dan oploeven langs de steiger.
			var dh := CourseLoader.dir_to_compass(g["dir"])
			happ = fposmod(dh + s * deg_to_rad(35.0), TAU)
			q = c + (g["normal"] as Vector2) * 2.5 - (g["dir"] as Vector2) * 7.0
		else:
			# Drenkeling: ruim aan de wind erheen, het laatste stuk oploeven.
			happ = fposmod(wind_from + s * deg_to_rad(BEAT_DEG), TAU)
			q = target - CourseLoader.compass_to_dir(happ) * 25.0
		p["side"] = s
		p["max_rel"] = deg_to_rad(60.0 if g["type"] == "dock" else 45.0)
		p["heading"] = hf
		p["target"] = target
		p["nav_gate"] = {"type": "gate", "label": "aanloop", "center": q, "dir": CourseLoader.compass_to_dir(happ), "width": 6.0, "lineup": 30.0}
	_plan = p
	dock_phase = "nav"
	_stall_t = 0.0
	return p


## Geeft {} terug zolang de boot nog naar de aanloop zeilt, anders de instellingen voor de laatste fase.
func _dock_step(g: Dictionary, pos: Vector2, wind_from: float, dt: float) -> Dictionary:
	var p := _plan_for(g, pos, wind_from)
	var target: Vector2 = p["target"]
	var nav: Dictionary = p["nav_gate"]
	var dist := pos.distance_to(target)
	if dock_phase == "nav":
		var along := (pos - (nav["center"] as Vector2)).dot(nav["dir"])
		if p["kind"] == "drift":
			if along > -1.0 and absf((pos - (nav["center"] as Vector2)).dot(Vector2(-nav["dir"].y, nav["dir"].x))) < 6.0:
				dock_phase = "final"
		elif pos.distance_to(nav["center"]) < 4.0 or dist < 7.0 or (along > -0.5 and dist < 14.0):
			dock_phase = "final"
		if dock_phase == "nav":
			return {}
	# Laatste fase. Blijft de boot ver van het doel stilliggen, dan opnieuw aanvaren.
	# Geen voortgang meer (stil of kruipend en niet dichterbij): opnieuw aanvaren.
	if dist < float(_plan.get("best", INF)) - 0.3:
		_plan["best"] = dist
		_stall_t = 0.0
	elif dist > 3.0:
		_stall_t += dt
	if _stall_t > 8.0 or (speed < 0.15 and dist > 4.5 and _stall_t > 3.0):
		_plan.erase("best")
		dock_phase = "nav"
		_stall_t = 0.0
		leg_time = 0.0
		return {}
	var hf := float(p["heading"])
	if p["kind"] == "drift":
		# Evenwijdig aan de steiger blijven, grootzeil killend, fok een beetje bij voor stuurbaarheid.
		# Bijliggen en laten afdrijven: fok bak, grootzeil killend (piek laten zakken), zwaard grotendeels op en
		# roer naar loef. De vlet valt (bijna) stil en drijft zijwaarts tegen de steiger. Met de fok regel je
		# waar je uitkomt: nog vóór het vak = fok even normaal bij, er voorbij = fok bak.
		var toward_wind := signf(wrapf(wind_from - hf, -PI, PI))
		var along := (pos - (g["center"] as Vector2)).dot(g["dir"])
		var jib_mode := "bak"
		var jib := 0.25
		var turn := 18.0
		var off := (pos - (g["center"] as Vector2)).dot(g["normal"]) - DockChecker.HULL_HALF_BEAM
		if along < -1.0 and speed < 0.35:
			jib_mode = "normal"
			jib = 0.55
			turn = 8.0 - clampf((off - 1.0) * 8.0, -10.0, 22.0)   # ver van de steiger: iets afvallen ernaartoe
		elif along < 1.0:
			jib_mode = "normal"
			jib = 1.0
			turn = 8.0
		return {"heading": fposmod(hf + toward_wind * deg_to_rad(turn), TAU), "main": 1.0, "jib": jib, "jib_mode": jib_mode,
			"board": 0.25, "piekeval": 0.0}
	var s := float(p["side"])
	# Snelheid regelen met de schoten (CWO: "snelheidsregeling zichtbaar"): zoveel vaart als nog nodig is om
	# bij het doel uit te schieten; te snel = schoten los (zeilen killen), te langzaam = schoten bij.
	var aim := CourseLoader.dir_to_compass(target + CourseLoader.compass_to_dir(hf) * 1.5 - pos)
	var rel := clampf(wrapf(aim - wind_from, -PI, PI) * s, deg_to_rad(10.0), float(p["max_rel"]))
	var v_need := clampf(sqrt(maxf(dist - 1.0, 0.0) / GLIDE_K), 0.0, 1.3)
	var sheet := 1.0
	if speed < minf(v_need - 0.1, 0.6) and rel > deg_to_rad(30.0):
		sheet = sheet_for(rad_to_deg(rel))
	if speed > v_need or dist < 1.8:
		rel = deg_to_rad(14.0)   # te veel vaart of er al naast: oploeven tot bijna in de wind, zeilen killen
	return {"heading": fposmod(wind_from + rel * s, TAU), "main": sheet, "jib": sheet, "jib_mode": "normal"}


func _final_controls(fin: Dictionary, hdg: float, phys: BoatPhysics, dt: float) -> Dictionary:
	var err := wrapf(float(fin["heading"]) - hdg, -PI, PI)
	_err_i = clampf(_err_i + err * dt, -0.5, 0.5)
	var k := 1.0 if phys.u >= 0.0 else -1.0   # achteruit werkt het roer andersom
	return {
		"rudder": clampf((err * 2.2 + _err_i * 0.8) * k - phys.r * 1.4, -1.0, 1.0) * BoatPhysics.HELM_HARD_OVER,
		"sheet": float(fin["main"]), "jib_sheet": float(fin["jib"]), "jib_mode": str(fin["jib_mode"]), "board": float(fin.get("board", 1.0)),
		"piekeval": float(fin.get("piekeval", 0.55)), "outhaul": 0.5, "jib_lead": 0.45,
		"crew_trim_x": 0.0, "crew_hike_z": 0.0, "crew_count": 2, "auto_hike": true, "bailing": false,
	}
