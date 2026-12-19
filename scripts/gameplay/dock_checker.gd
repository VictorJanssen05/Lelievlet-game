class_name DockChecker
extends RefCounted
## WP-3.3 — Beoordeelt aanleggen aan een steiger (hoger wal / lager wal) en het oppikken van een drenkeling (MOB).
## Puur logica in 2D wereldcoördinaten (x = Oost, y = wereld-Z/Zuid), zonder nodes of physics, zodat het headless
## te testen is (tests/test_dock.gd). CourseRunner maakt er één per "dock"/"mob"-punt (zie CourseLoader._parse_dock).
##
## Aanleggen (type "dock"):
##   - Live kleur in het aanlegvak op de vaarsnelheid: groen < 0,4 m/s, geel < 0,8 m/s, rood daarboven.
##   - Aanraking met de steiger: de naderingssnelheid loodrecht op de steiger komt van BoatPhysics.impact
##     (report_impact). < 0,4 m/s = zachte touch, tot 0,8 m/s = flinke tik, daarboven = harde klap (direct gemeld).
##   - Klaar als de boot `hold_s` (3) seconden stil (< 0,25 m/s) in het vak ligt, met de boeg goed langs de steiger.
##   - Aankomstsnelheid = hoogste vaarsnelheid op het moment dat de romp de steiger raakt, of (zonder aanraking)
##     de snelheid waarmee je in het vak tot stilstand kwam.
## Drenkeling (type "mob"): opgepikt als de pop binnen `radius` van de romp is en de boot < 0,8 m/s vaart.

signal event(kind: String, text: String)

enum Phase { APPROACH, IN_ZONE, DONE }

const SPEED_GREEN := 0.4
const SPEED_YELLOW := 0.8
const STILL_SPEED := 0.25
const MOB_MAX_SPEED := 0.8
## Halve romplengte / halve breedte (m), gelijk aan BoatPhysics.HULL_HALF_LEN/HULL_HALF_BEAM.
const HULL_HALF_LEN := 2.2
const HULL_HALF_BEAM := 0.8

var zone: Dictionary
var kind: String
var phase: int = Phase.APPROACH
## Gefilterde vaarsnelheid over de grond (m/s).
var speed: float = 0.0
var inside: bool = false
var hold_t: float = 0.0
## Hoek tussen boeg en de gevraagde richting langs de steiger (graden, 0 = perfect).
var angle_err_deg: float = 0.0
var arrival_speed: float = -1.0
var touch_speed: float = -1.0      # vaarsnelheid bij de eerste aanraking met deze steiger
var max_impact: float = 0.0        # hoogste naderingssnelheid loodrecht op de steiger
var hard_hits: int = 0
var overshoots: int = 0
var too_fast_passes: int = 0
var done_time: float = 0.0

var _prev_pos: Vector2
var _prev_t: float = 0.0
var _has_prev: bool = false
var _hold_start_speed: float = 0.0
var _told_fast: bool = false


func _init(zone_def: Dictionary) -> void:
	zone = zone_def
	kind = str(zone["type"])


## Kleurniveau voor een snelheid: 0 = groen (veilig), 1 = geel (bijna goed), 2 = rood (te hard).
static func speed_level(v: float) -> int:
	if v < SPEED_GREEN:
		return 0
	if v < SPEED_YELLOW:
		return 1
	return 2


static func level_color(level: int) -> Color:
	match level:
		0: return Color(0.25, 0.9, 0.45)
		1: return Color(1.0, 0.82, 0.2)
	return Color(1.0, 0.3, 0.25)


func is_done() -> bool:
	return phase == Phase.DONE


func level() -> int:
	return speed_level(speed)


## Eén stap: pos/fwd in wereld-XZ, t = simulatietijd. Snelheid wordt uit de positie afgeleid.
func update(pos: Vector2, fwd: Vector2, t: float) -> void:
	if not _has_prev:
		_prev_pos = pos
		_prev_t = t
		_has_prev = true
		return
	var dt := t - _prev_t
	if dt <= 1e-6:
		return
	var v_now := pos.distance_to(_prev_pos) / dt
	_prev_pos = pos
	_prev_t = t
	speed = lerpf(speed, v_now, clampf(dt * 6.0, 0.0, 1.0))
	if phase == Phase.DONE:
		return
	var f := fwd.normalized() if fwd.length() > 1e-3 else Vector2.RIGHT
	if kind == "mob":
		_update_mob(pos, f, t)
	else:
		_update_dock(pos, f, dt, t)


## Botsing gemeld door BoatPhysics (signaal `impact`): naderingssnelheid loodrecht (m/s) en waar.
func report_impact(normal_speed: float, what: String, point: Vector2) -> void:
	if phase == Phase.DONE or not owns_impact(what, point):
		return
	max_impact = maxf(max_impact, normal_speed)
	if touch_speed < 0.0:
		touch_speed = maxf(speed, normal_speed)
	if normal_speed >= SPEED_YELLOW:
		hard_hits += 1
		event.emit("hard_hit", "Harde klap tegen de steiger (%s m/s)! Haal eerder vaart terug." % _num(normal_speed))
	elif normal_speed >= SPEED_GREEN:
		event.emit("bump", "Flinke tik tegen de steiger (%s m/s)." % _num(normal_speed))
	else:
		event.emit("touch", "Zacht tegen de steiger aan. Netjes!")


## Hoort deze botsing bij de steiger van dit aanlegvak?
func owns_impact(what: String, point: Vector2) -> bool:
	if kind != "dock" or what != "steiger" or (zone.get("jetty", {}) as Dictionary).is_empty():
		return false
	return _dist_to_jetty(point) < 1.5


## Uitslag voor Scoring: sterren 0–3 en korte tips.
func result() -> Dictionary:
	var stars := grade()
	return {
		"type": kind,
		"label": str(zone.get("label", "")),
		"wal": str(zone.get("wal", "")),
		"done": is_done(),
		"arrival_speed": maxf(arrival_speed, 0.0),
		"max_impact": max_impact,
		"angle_err_deg": angle_err_deg,
		"hard_hits": hard_hits,
		"overshoots": overshoots,
		"stars": stars,
		"tips": tips(),
	}


## Sterren voor dit aanlegpunt (0 = niet gelukt).
func grade() -> int:
	if not is_done():
		return 0
	var v := maxf(arrival_speed, 0.0)
	var s := 3 if v < SPEED_GREEN else (2 if v < SPEED_YELLOW else 1)
	if kind == "dock":
		if angle_err_deg > float(zone.get("max_angle_deg", 25.0)):
			s -= 1
		if hard_hits > 0:
			s = 1
	return clampi(s, 1, 3)


func tips() -> Array[String]:
	var out: Array[String] = []
	var label := str(zone.get("label", ""))
	if not is_done():
		out.append("%s: niet gelukt." % label)
		return out
	var v := maxf(arrival_speed, 0.0)
	if kind == "mob":
		out.append("Drenkeling opgepikt met %s m/s%s" % [_num(v), "." if v < SPEED_GREEN else ": iets te hard, probeer bijna stil te liggen."])
		return out
	var wal := str(zone.get("wal", ""))
	if hard_hits > 0:
		out.append("Te hard tegen de steiger (%s m/s). %s" % [_num(max_impact), _wal_tip(wal)])
	elif v >= SPEED_GREEN:
		out.append("Aangekomen met %s m/s: voor 3 sterren onder 0,4 m/s. %s" % [_num(v), _wal_tip(wal)])
	else:
		out.append("Zacht aangelegd (%s m/s)." % _num(v))
	if angle_err_deg > float(zone.get("max_angle_deg", 25.0)):
		out.append("Je lag %d° scheef langs de steiger: kom evenwijdiger aan." % int(angle_err_deg))
	return out


# ---------------------------------------------------------------------------------------------


func _update_dock(pos: Vector2, fwd: Vector2, dt: float, t: float) -> void:
	var c: Vector2 = zone["center"]
	var dir: Vector2 = zone["dir"]
	var n: Vector2 = zone["normal"]
	var out := (pos - c).dot(n)
	var half_l := float(zone["length"]) * 0.5
	var depth := float(zone["depth"])
	# Hele romp in het vak (boeg en spiegel), midscheeps binnen de diepte.
	var bow_al := (pos + fwd * HULL_HALF_LEN - c).dot(dir)
	var stern_al := (pos - fwd * HULL_HALF_LEN - c).dot(dir)
	var now_inside := out > 0.0 and out <= depth and absf(bow_al) <= half_l + 0.3 and absf(stern_al) <= half_l + 0.3
	var ref_dir: Vector2 = (-n) if bool(zone.get("approach_head_in", false)) else dir
	var a := rad_to_deg(acos(clampf(fwd.dot(ref_dir), -1.0, 1.0)))
	if bool(zone.get("bow_either_way", false)):
		a = minf(a, 180.0 - a)
	angle_err_deg = a
	var past_end := absf(bow_al) > half_l + 0.3 or absf(stern_al) > half_l + 0.3
	if inside and not now_inside and past_end and out > 0.0 and out <= depth:
		overshoots += 1
		event.emit("overshoot", "Doorgeschoten! Je bent het aanlegvak uit. Draai en probeer opnieuw.")
	if now_inside and not inside:
		phase = Phase.IN_ZONE
		event.emit("in_zone", "In het aanlegvak. Vaart eruit en blijf %d s stil liggen." % int(float(zone["hold_s"])))
	if not now_inside and inside:
		phase = Phase.APPROACH
		hold_t = 0.0
	inside = now_inside
	if not inside:
		_told_fast = false
		return
	if speed < STILL_SPEED:
		if hold_t == 0.0:
			_hold_start_speed = speed
		hold_t += dt
		if hold_t >= float(zone["hold_s"]):
			_finish(t, maxf(touch_speed, _hold_start_speed))
			var stars := grade()
			event.emit("docked", "Aangelegd! %s" % Scoring.star_string(stars))
	else:
		hold_t = 0.0
		if speed >= SPEED_YELLOW and not _told_fast:
			_told_fast = true
			event.emit("too_fast", "Te hard in het aanlegvak (%s m/s)! Vaart eruit." % _num(speed))


func _update_mob(pos: Vector2, fwd: Vector2, t: float) -> void:
	var c: Vector2 = zone["center"]
	var d := _dist_to_segment(c, pos - fwd * HULL_HALF_LEN, pos + fwd * HULL_HALF_LEN) - HULL_HALF_BEAM
	var was_inside := inside
	inside = d <= float(zone["radius"])
	if not inside:
		if was_inside:
			_told_fast = false
		return
	if speed < MOB_MAX_SPEED:
		_finish(t, speed)
		event.emit("picked_up", "Drenkeling aan boord! %s" % Scoring.star_string(grade()))
	elif not _told_fast:
		_told_fast = true
		too_fast_passes += 1
		event.emit("too_fast", "Te hard (%s m/s): je vaart de drenkeling voorbij. Kom bijna stil naast hem." % _num(speed))


func _finish(t: float, arrive: float) -> void:
	phase = Phase.DONE
	done_time = t
	arrival_speed = arrive


func _dist_to_jetty(p: Vector2) -> float:
	var j: Dictionary = zone["jetty"]
	return _dist_to_segment(p, j["a"], j["b"]) - float(j["r"])


static func _wal_tip(wal: String) -> String:
	match wal:
		"hoger": return "Hoger wal: loef op tijd op en laat de boot in de wind uitschieten tot naast de steiger."
		"lager": return "Lager wal: haal ver van tevoren de zeilen los (of strijk ze) en drijf langzaam aan."
	return "Haal op tijd vaart terug met losse schoten."


static func _dist_to_segment(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 < 1e-9:
		return p.distance_to(a)
	var tt := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * tt)


static func _num(v: float) -> String:
	return ("%.2f" % v).replace(".", ",")
