class_name DockClearance
extends RefCounted
## Meet voor elk moment de exacte afstand (in meters) tussen ALLE randen van de echte
## lelievlet-romp (boeg, spiegel, bakboord- en stuurboorddolboord) en een steiger-rechthoek.
##
## Gebruikt dezelfde 2D wereldcoördinaten (x = Oost, y = wereld-Z/Zuid) als CourseLoader / DockChecker.
##   - clearance_m > 0.0 : boot is vrij van de steiger (0.05..0.35 m = "precies een eitje ertussen!")
##   - clearance_m < 0.0 : boot steekt in of door de steiger!
##   - speed_kmh         : totale grondsnelheid in km/u
##   - normal_speed_kmh  : naderingssnelheid loodrecht op de steiger in km/u (hoe hard je tegen de kant ligt!)

## Exacte romprand-/berghout-contour (lokaal: +X = boeg, +Y = stuurboord), gemeten op het echte 3D-model
## van de stalen lelievlet (Berghout-boegtip x = +2,875 m, max halve breedte 0,930 m).
const HULL_OUTLINE: Array[Vector2] = [
	Vector2(2.875, 0.000),   # exacte punt Berghout/boeg (steven)
	Vector2(2.750, 0.266),
	Vector2(2.500, 0.455),
	Vector2(2.250, 0.603),
	Vector2(2.000, 0.723),
	Vector2(1.500, 0.854),
	Vector2(1.000, 0.917),
	Vector2(0.500, 0.930),
	Vector2(0.000, 0.925),
	Vector2(-0.500, 0.894),
	Vector2(-1.000, 0.844),
	Vector2(-1.500, 0.773),
	Vector2(-2.000, 0.675),
	Vector2(-2.500, 0.559),
	Vector2(-2.760, 0.495),  # spiegel SB
	Vector2(-2.760, 0.000),  # spiegel midden
	Vector2(-2.760, -0.495), # spiegel BB
	Vector2(-2.500, -0.559),
	Vector2(-2.000, -0.675),
	Vector2(-1.500, -0.773),
	Vector2(-1.000, -0.844),
	Vector2(-0.500, -0.894),
	Vector2(0.000, -0.925),
	Vector2(0.500, -0.930),
	Vector2(1.000, -0.917),
	Vector2(1.500, -0.854),
	Vector2(2.000, -0.723),
	Vector2(2.250, -0.603),
	Vector2(2.500, -0.455),
	Vector2(2.750, -0.266),
]

## "Eitje"-drempels (m) voor de eindspeling in de voorbeeldlesjes.
const EGG_MIN_M := 0.03
const EGG_MAX_M := 0.45

var min_clearance_m: float = INF
var min_clearance_t: float = 0.0
var last_clearance_m: float = INF
var last_closest_hull_pt: Vector2 = Vector2.ZERO
var last_speed_ms: float = 0.0
var last_speed_kmh: float = 0.0
var last_normal_speed_ms: float = 0.0
var last_normal_speed_kmh: float = 0.0
var max_normal_impact_kmh: float = 0.0
var last_impact_kmh: float = 0.0
var last_angle_err_deg: float = 0.0
var hit_count: int = 0
var _was_touching: bool = false


func reset() -> void:
	min_clearance_m = INF
	min_clearance_t = 0.0
	last_clearance_m = INF
	last_closest_hull_pt = Vector2.ZERO
	last_speed_ms = 0.0
	last_speed_kmh = 0.0
	last_normal_speed_ms = 0.0
	last_normal_speed_kmh = 0.0
	max_normal_impact_kmh = 0.0
	last_impact_kmh = 0.0
	last_angle_err_deg = 0.0
	hit_count = 0
	_was_touching = false


## Berekent de wereld-XZ posities van alle punten langs de echte lelievlet-romprand.
static func hull_points_world(pos: Vector2, fwd: Vector2) -> Array[Vector2]:
	var f := fwd.normalized() if fwd.length() > 1e-4 else Vector2.RIGHT
	# In 2D (x = Oost, y = Zuid): stuurboord ligt rechts van boeg = (-f.y, f.x)
	var stbd := Vector2(-f.y, f.x)
	var out: Array[Vector2] = []
	for lp in HULL_OUTLINE:
		out.append(pos + f * lp.x + stbd * lp.y)
	return out


## Signed distance van een 2D-punt tot de georiënteerde steiger-rechthoek {a, b, r}.
## Positief = buiten de steiger (vrije ruimte in m), negatief = binnenin/door de steiger!
static func signed_distance_to_jetty(pt: Vector2, jetty: Dictionary) -> float:
	var a: Vector2 = jetty["a"]
	var b: Vector2 = jetty["b"]
	var r := float(jetty["r"])
	var ab := b - a
	var seg_len := ab.length()
	var d := ab / seg_len if seg_len > 1e-5 else Vector2.RIGHT
	var n := Vector2(-d.y, d.x)
	var c := (a + b) * 0.5
	var rel := pt - c
	var lx := absf(rel.dot(d)) - seg_len * 0.5
	var lz := absf(rel.dot(n)) - r
	var outside := Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length()
	var inside := minf(maxf(lx, lz), 0.0)
	return outside + inside


## Meet de exacte afstand van de hele romprand (ook tussenpunten langs de rand) tot de steiger.
## Retourneert {clearance_m, closest_pt, hull_edge_dist_ok}.
static func measure(pos: Vector2, fwd: Vector2, jetty: Dictionary) -> Dictionary:
	var pts := hull_points_world(pos, fwd)
	var best_d := INF
	var best_pt := pos
	var n := pts.size()
	for i in range(n):
		var p0 := pts[i]
		var d0 := signed_distance_to_jetty(p0, jetty)
		if d0 < best_d:
			best_d = d0
			best_pt = p0
		# Controleer ook het midden van elke rompsegment voor maximale nauwkeurigheid
		var pm := (p0 + pts[(i + 1) % n]) * 0.5
		var dm := signed_distance_to_jetty(pm, jetty)
		if dm < best_d:
			best_d = dm
			best_pt = pm
	return {"clearance_m": best_d, "closest_pt": best_pt}


## Werk de live meting bij op tijdstip t.
## vel_xz = (vx, vz) in m/s (wereldcoördinaten), dock_normal = eenheidsvector van steiger het water in.
func update(pos: Vector2, fwd: Vector2, vel_xz: Vector2, jetty: Dictionary, dock_normal: Vector2, dock_dir: Vector2, t: float) -> Dictionary:
	var m := measure(pos, fwd, jetty)
	var d := float(m["clearance_m"])
	last_clearance_m = d
	last_closest_hull_pt = m["closest_pt"]
	if d < min_clearance_m:
		min_clearance_m = d
		min_clearance_t = t

	var spd := vel_xz.length()
	last_speed_ms = spd
	last_speed_kmh = spd * 3.6

	# Loodrechte snelheid richting de steiger (positief = naar de steiger toe!)
	var nrm := dock_normal.normalized() if dock_normal.length() > 1e-4 else Vector2.UP
	var v_toward := maxf(0.0, -vel_xz.dot(nrm))
	last_normal_speed_ms = v_toward
	last_normal_speed_kmh = v_toward * 3.6

	# Hoek tussen boot-boeg en steiger-richting (0° = parallel langs de steiger)
	var f := fwd.normalized() if fwd.length() > 1e-4 else Vector2.RIGHT
	var dd := dock_dir.normalized() if dock_dir.length() > 1e-4 else Vector2.RIGHT
	var a := rad_to_deg(acos(clampf(f.dot(dd), -1.0, 1.0)))
	last_angle_err_deg = minf(a, 180.0 - a)

	# Registreer aanraking / impact (binnen 0,05 m van de steiger of erdoorheen)
	var touching := d <= 0.05
	if touching and not _was_touching:
		hit_count += 1
		max_normal_impact_kmh = maxf(max_normal_impact_kmh, last_normal_speed_kmh)
	elif touching:
		max_normal_impact_kmh = maxf(max_normal_impact_kmh, last_normal_speed_kmh)
	_was_touching = touching

	return summary()


## Registreer een echte fysieke steigerbotsing vanuit BoatPhysics.impact (speed in m/s).
func record_impact(speed_ms: float) -> void:
	var kmh := maxf(0.0, speed_ms) * 3.6
	last_impact_kmh = kmh
	max_normal_impact_kmh = maxf(max_normal_impact_kmh, kmh)
	hit_count += 1


func summary() -> Dictionary:
	return {
		"clearance_m": last_clearance_m,
		"min_clearance_m": min_clearance_m,
		"min_clearance_t": min_clearance_t,
		"speed_ms": last_speed_ms,
		"speed_kmh": last_speed_kmh,
		"normal_speed_ms": last_normal_speed_ms,
		"normal_speed_kmh": last_normal_speed_kmh,
		"last_impact_kmh": last_impact_kmh,
		"max_normal_impact_kmh": max_normal_impact_kmh,
		"angle_to_dock_deg": last_angle_err_deg,
		"hit_count": hit_count,
		"collided": min_clearance_m < 0.0,
		"egg_fit": min_clearance_m >= EGG_MIN_M and last_clearance_m <= EGG_MAX_M,
	}


## Korte Nederlandstalige live meetregel voor in de Manoeuvre-Lab UI.
func format_status() -> String:
	var c_txt := "%.2f m" % maxf(0.0, last_clearance_m) if last_clearance_m >= 0.0 else "IN STEIGER (%.2f m)" % last_clearance_m
	var imp_ms := max_normal_impact_kmh / 3.6
	var imp_txt := ("  ·  Aanleg/botsing: %.2f m/s (%.1f km/u)" % [imp_ms, max_normal_impact_kmh]) if max_normal_impact_kmh > 0.05 else ""
	return "Speling: %s (min %.2f m)  ·  %.2f m/s (%.1f km/u) · loodrecht: %.2f m/s%s" % [
		c_txt, min_clearance_m, last_speed_ms, last_speed_kmh, last_normal_speed_ms, imp_txt
	]
