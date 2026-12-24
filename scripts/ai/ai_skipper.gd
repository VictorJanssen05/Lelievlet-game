class_name AISkipper
extends RefCounted
## An AI lelievlet that really sails: the 4-DOF physics (BoatPhysics4: forces on sails, hull, board and
## rudder) moves the boat; this skipper only does what a helmsman does: steers with the rudder towards
## the next mark, trims the sheets to the apparent wind, beats up in tacks when the mark lies in the
## no-go zone and tacks back before the shore. Nothing here sets speed or position.
##
## Compass angles: 0 = north (-z), +PI/2 = east (+x), as BoatPhysics.get_compass_heading().

const HARDE_WIND := 9.0               # m/s
const WEND_MAX := 8.0                 # s: is hij dan nog niet door de wind, dan lukt het niet
const AANLOOP := 7.0                  # s
const AANLOOP_KOERS := deg_to_rad(68.0)
const NO_GO := deg_to_rad(44.0)       # closer to the wind than this it cannot sail
const BEAT := deg_to_rad(50.0)        # close-hauled course off the true wind
const RUN_MAX := deg_to_rad(165.0)    # no dead run: it would gybe back and forth
const MARK_R := 18.0                  # m, mark rounded
const LANE := 45.0                    # m, tack back after this far off the line to the mark
const AF_DE_KANT := -9.0              # m land_sdf: zo dicht op de oever eerst weg zien te komen
const SHORE := -22.0                  # m land_sdf: shore this close ahead -> tack / bear away

var phys := BoatPhysics4.new()
var marks: Array[Vector2] = []
var mark_i := 0
var tack := 1.0                       # +1 = wind over starboard (bow right of the wind), -1 = port
var rudder := 0.0
var sheet := 0.5
var jib_sheet := 0.5
var board := 1.0
var solver_dt := 1.0 / 30.0           # fixed physics step: same course and speed as 1/120 s (checked), 4x cheaper
var lane := LANE                      # m, zo ver mag hij opzij bij het kruisen
var mark_r := MARK_R                  # m, wedstrijd: krapper ronden
var wijk_koers := NAN                 # rad, kompaskoers om voor een ander uit te wijken (Vaarregels); NAN = niet nodig
var _haalt_vaart := false             # bijna stil bij de wind: eerst afvallen en snelheid maken
var _wendt := false                   # midden in een overstag: afmaken, niet halverwege terugdraaien
var _wend_t := 0.0                    # s bezig met deze overstag
var _aanloop := 0.0                   # s: overstag mislukt, eerst op een ruimere koers vaart maken
var _from := Vector2.ZERO
var nieuw_punt := false               # net een ander doel: kies bij het kruisen eerst de boeg die er het meest heen wijst
static var _ingelopen := false


## Reken op de hoofddraad met een proefboot alles een keer door, voordat de AI-boten op meer kernen tegelijk varen.
## Godot vult een bewerking op een waarde zonder vast type (k += e.K) pas in bij het eerste gebruik. Doen twee kernen
## dat tegelijk, dan crasht het spel (signal 11). Daarna wordt die code alleen nog gelezen en is het veilig.
## Daarom ook standen die een echte boot zelden heeft: gijp, vuile wind, tegen de oever, bijna om.
static func loop_in(env: EnvState, lake: LakeData) -> void:
	if _ingelopen:
		return
	_ingelopen = true
	var rng := RandomNumberGenerator.new()      # eigen toeval, zodat de rest van het spel niets merkt
	rng.seed = 7
	var kant: Array[Vector2] = [Vector2.ZERO]
	if lake != null:
		for i in 400:
			var q := Vector2(rng.randf_range(-700.0, 700.0), rng.randf_range(-700.0, 700.0))
			if absf(lake.land_sdf(q.x, q.y)) < 25.0:
				kant.append(q)
	var sk := AISkipper.new()
	for i in 160:
		var p := kant[i % kant.size()]
		var ver := p + Vector2.from_angle(rng.randf() * TAU) * (10.0 if i % 8 == 0 else 150.0)
		var route: Array[Vector2] = [p, ver]
		sk.setup(route, 0, env)
		var s := sk.phys.solver
		s.psi = rng.randf_range(-PI, PI)
		s.phi = rng.randf_range(-1.1, 1.1)
		s.u = rng.randf_range(-1.0, 3.0)
		s.v = rng.randf_range(-0.6, 0.6)
		s.r = rng.randf_range(-0.5, 0.5) if i % 4 > 0 else 0.0
		s.sail.delta_main = rng.randf_range(-1.4, 1.4)
		s.sail.delta_jib = rng.randf_range(-1.4, 1.4)
		s.sail.omega_main = rng.randf_range(-4.0, 4.0)
		var buren := []
		for k in i % 3:
			var d := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.0, 22.0)
			buren.append({"x": p.x + d.x, "z": p.y + d.y, "yaw": rng.randf_range(-PI, PI)})
		for k in 2:
			sk.step(env, lake, buren, sk.solver_dt * 1.01)


## Start on the route at mark i, heading for the next one.
func setup(route: Array[Vector2], start_i: int, env: EnvState) -> void:
	marks = route
	mark_i = (start_i + 1) % marks.size()
	_from = marks[start_i]
	var to := marks[mark_i]
	var hd := atan2(to.x - _from.x, -(to.y - _from.y))
	var twa := wrapf(hd - env.wind_from, -PI, PI)
	if absf(twa) < BEAT:
		hd = env.wind_from + (BEAT if twa >= 0.0 else -BEAT)
	tack = 1.0 if twa >= 0.0 else -1.0
	phys.reset_state(_from.x, _from.y, hd)
	phys.solver.dt_fixed = solver_dt
	phys.solver.u = 1.5


func pos2() -> Vector2:
	return Vector2(phys.pos.x, phys.pos.z)


func heading() -> float:
	return phys.solver.psi


## World velocity (m/s) in Godot x-z.
func velocity() -> Vector2:
	var w := phys._world_velocity()
	return Vector2(w.x, w.z)


func step(env: EnvState, lake: LakeData, fleet: Array, dt: float) -> void:
	var p := pos2()
	var to := marks[mark_i]
	if p.distance_to(to) < mark_r:
		_from = to
		mark_i = (mark_i + 1) % marks.size()
		to = marks[mark_i]
		nieuw_punt = true
	var w_from := env.wind_from
	var bearing := atan2(to.x - p.x, -(to.y - p.y))
	var rel := wrapf(bearing - w_from, -PI, PI)
	var target := bearing
	var boeg := tack
	var speed := velocity().length()
	if nieuw_punt:
		nieuw_punt = false
		if not _wendt and absf(rel) < NO_GO and absf(rel) > deg_to_rad(12.0):
			tack = signf(rel)
	if absf(rel) < NO_GO or absf(rel) > RUN_MAX:
		# Beat (or run): stay on this tack (gybe) until off the lane or near the shore, then change.
		# A helmsman tacks with way on: not below 1 m/s unless the shore is close.
		var hd_now := w_from + tack * (BEAT if absf(rel) < NO_GO else RUN_MAX)
		var line := (to - _from).normalized()
		var off := (p - _from).cross(line)          # + = right of the line seen towards the mark
		var lane_out := off * _side_of(line, Vector2(sin(hd_now), -cos(hd_now))) > lane
		# Oever vooruit: over de andere boeg, behalve als het daar net zo krap is. Anders blijft hij heen en weer draaien.
		var shore := _shore_ahead(lake, p, hd_now) and _ruimte(lake, p, 2.0 * w_from - hd_now) > _ruimte(lake, p, hd_now) + 4.0
		if shore or (lane_out and speed > 1.0):
			tack = -tack
		target = w_from + tack * (BEAT if absf(rel) < NO_GO else RUN_MAX)
	else:
		tack = 1.0 if rel >= 0.0 else -1.0
		if _shore_ahead(lake, p, target):
			target = w_from + tack * BEAT
	if is_finite(wijk_koers):
		var uit := wrapf(wijk_koers - w_from, -PI, PI)
		target = wijk_koers if absf(uit) > BEAT else w_from + (1.0 if uit >= 0.0 else -1.0) * BEAT
		if _shore_ahead(lake, p, target):
			target = w_from + tack * BEAT
	var u := phys.solver.u
	var twa := wrapf(heading() - w_from, -PI, PI)
	var doel := wrapf(target - w_from, -PI, PI)
	# Overstag: ligt het doel over de andere boeg en is de weg door de wind de korte, dan eerst vaart en daarna in een
	# keer door. Halverwege niet van gedachten veranderen, want dan blijf je in de wind hangen.
	if _wendt:
		tack = boeg
		_wendt = twa * tack < deg_to_rad(38.0)
	elif doel * twa < 0.0 and absf(doel) + absf(twa) < PI:
		_wendt = true
		tack = signf(doel)
	# Bij harde wind blijft een vlet zonder genoeg vaart steken. Niet blijven duwen: afvallen, vaart maken en opnieuw.
	_wend_t = _wend_t + dt if _wendt else 0.0
	if env.wind_speed > HARDE_WIND and _wend_t > WEND_MAX and absf(twa) > deg_to_rad(25.0):
		_wendt = false
		_aanloop = AANLOOP
	_aanloop = maxf(0.0, _aanloop - dt)
	if _aanloop > 0.0:
		_wendt = false
		tack = 1.0 if twa >= 0.0 else -1.0
		target = w_from + tack * AANLOOP_KOERS
	if _wendt:
		target = w_from + tack * BEAT
	# Tegen de oever: naar open water, zo hoog als dat kan.
	if lake != null and lake.land_sdf(p.x, p.y) > AF_DE_KANT:
		var weg := Vector2(lake.land_sdf(p.x - 4.0, p.y) - lake.land_sdf(p.x + 4.0, p.y), lake.land_sdf(p.x, p.y - 4.0) - lake.land_sdf(p.x, p.y + 4.0))
		var kant := wrapf(atan2(weg.x, -weg.y) - w_from, -PI, PI)
		tack = 1.0 if kant >= 0.0 else -1.0
		target = w_from + tack * maxf(absf(kant), BEAT)
		_wendt = false
	# Bijna stil bij de wind pakt het roer niet meer. Dan doet een schipper het met de zeilen: grootschoot los, fok
	# strak (of bak als je in de wind hangt). De wind duwt de boeg weg en daarna komt de vaart terug.
	if u < 0.45 and absf(twa) < deg_to_rad(65.0):
		_haalt_vaart = true
		_wendt = false
	elif u > 1.2 or absf(twa) > deg_to_rad(110.0):
		_haalt_vaart = false
	if _haalt_vaart:
		tack = 1.0 if twa >= 0.0 else -1.0
		target = w_from + tack * deg_to_rad(80.0)
	# Helm: heading error and yaw rate (SNAME r: + = bow turning to starboard = clockwise).
	var err := wrapf(target - heading(), -PI, PI)
	var vol := 0.3 if _haalt_vaart else (0.6 if _wendt else 0.75)
	rudder = clampf(1.6 * err - 0.9 * phys.solver.r, -vol, vol) * (-1.0 if u < -0.05 else 1.0)
	# Sheets to the apparent wind, as a crew watching the telltales: in close-hauled, out on a run.
	var awa := absf(rad_to_deg(float(phys.last.get("apparent_angle", deg_to_rad(90.0)))))
	sheet = clampf((awa - 22.0) / 125.0, 0.04, 1.0)
	jib_sheet = clampf((awa - 18.0) / 110.0, 0.06, 1.0)
	board = 1.0 if awa < 120.0 else 0.4
	var bak := false
	if _haalt_vaart and absf(twa) < deg_to_rad(70.0):
		sheet = 1.0
		jib_sheet = 0.12
		bak = absf(twa) < deg_to_rad(40.0)
	elif env.wind_speed > HARDE_WIND and err * twa > 0.0 and absf(twa) < deg_to_rad(75.0):
		# met een strak grootzeil wil een vlet in harde wind niet afvallen: vieren tot de boeg meekomt
		sheet = lerpf(sheet, 0.9, smoothstep(deg_to_rad(4.0), deg_to_rad(16.0), absf(err)))
	phys.fleet = fleet
	phys.step({"rudder": rudder, "sheet": sheet, "jib_sheet": jib_sheet, "jib_mode": "bak" if bak else "normal", "board": board}, env, lake, dt)


## +1 if dir points to the right of line (seen along line), -1 if to the left.
func _side_of(line: Vector2, dir: Vector2) -> float:
	return 1.0 if dir.cross(line) < 0.0 else -1.0


func _shore_ahead(lake: LakeData, p: Vector2, hd: float) -> bool:
	if lake == null:
		return false
	var d := Vector2(sin(hd), -cos(hd))
	for k in [12.0, 25.0]:
		var q: Vector2 = p + d * k
		if lake.land_sdf(q.x, q.y) > SHORE:
			return true
	return false


## Meters water 25 m verderop in richting hd (0 = op de oever).
func _ruimte(lake: LakeData, p: Vector2, hd: float) -> float:
	var q := p + Vector2(sin(hd), -cos(hd)) * 25.0
	return maxf(0.0, -lake.land_sdf(q.x, q.y))


## Pose state for BoatBuilder.pose_boat (same keys as the player's and peers' boats).
func pose_state(st: Dictionary, env: EnvState) -> void:
	var s := phys.solver
	var yaw := phys.yaw
	var vel := velocity()
	var wind := env.wind_vec_at(phys.pos.x, phys.pos.z, env.sim_time) * env.wind_speed
	var fwd := Vector2(cos(yaw), -sin(yaw))
	var right := Vector2(sin(yaw), cos(yaw))
	st["boom"] = s.sail.delta_main
	st["jib"] = s.sail.delta_jib
	st["side"] = signf(s.sail.delta_main) if s.sail.delta_main != 0.0 else 1.0
	st["jside"] = signf(s.sail.delta_jib) if s.sail.delta_jib != 0.0 else st["side"]
	st["rudder"] = rudder
	st["board"] = board
	st["heel"] = -s.phi
	st["fa"] = wind.dot(fwd) - vel.dot(fwd)
	st["fr"] = wind.dot(right) - vel.dot(right)
	st["sail_force"] = float(phys.last.get("main_f", 160.0)) + float(phys.last.get("jib_f", 0.0))
	st["jib_f"] = float(phys.last.get("jib_f", 50.0))
	st["flap"] = clampf(1.0 - absf(float(phys.last.get("alpha_main", 0.3))) / deg_to_rad(8.0), 0.0, 1.0)


func transform() -> Transform3D:
	var b := Basis(Vector3.UP, phys.yaw) * Basis(Vector3.BACK, phys.pitch) * Basis(Vector3.RIGHT, phys.solver.phi)
	return Transform3D(b, phys.pos)
