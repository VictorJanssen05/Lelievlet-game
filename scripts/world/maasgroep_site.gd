class_name MaasgroepSite
extends RefCounted
## Indeling van het terrein van Maasgroep 18 (naar satellietfoto en foto's):
## kade met betonstrook, bovenste steiger met vingersteigers, lange onderste steiger
## met lelievletten en MS Bink, sloepen haaks op de kade, gebouwen, ingang met hek.
##
## Eén plek voor de maten, gebruikt door MaasgroepBuilder (3D), Walker (lopen) en
## BoatPhysics.static_obstacles (niet meer door de kade/steigers heen zeilen).
##
## Terrein-assen (site-lokaal, meter):
##   a = langs de kade (+a = wereld-"v", zuidwaarts bij de huidige startplek)
##   d = haaks op de kade (+d = het water op, -d = landinwaarts); kaderand op d = 0
## In 3D: site_xform() zet lokaal X = d, Y = omhoog, Z = a.

const A0 := -50.0        # noordrand terrein
const A1 := 32.0         # zuidrand terrein (ook kade, daar is open water)
const D0 := -78.0        # westrand (ingang met hek)
const QUAY_H := 0.70     # bovenkant kade / terrein boven het water (m)
const JETTY_H := 0.69    # bovenkant steigerdek
const WALL_T := 0.3      # dikte kademuur (beschoeiing)

const VLET_HALF_LEN := 2.75
const VLET_HALF_BEAM := 0.9
const BINK_LEN := 26.0
const BINK_BEAM := 4.6

var origin := Vector2.ZERO   # wereld-xz van (a=0, d=0)
var u := Vector2(1, 0)       # wereld-richting van +d (het water op)
var v := Vector2(0, 1)       # wereld-richting van +a (langs de kade)

## Steigers in site-lokaal: [a1, d1, a2, d2, breedte]
var jetties: Array = []
## Ligplaatsen: {"a", "d", "dir": Vector2(da, dd) richting van de boeg, "kind": "vlet" | "bink"}
var berths: Array = []
## Ligplaats van jouw eigen vlet (Vrij rondzeilen) + waar je op de steiger begint
var player_berth := {}
var player_spawn := Vector2.ZERO


func _init(lake: LakeData) -> void:
	var st: Dictionary = lake.start_point if lake != null else {}
	if not st.is_empty():
		origin = Vector2(float(st["sx"]), float(st["sz"]))
		u = Vector2(-float(st["gx"]), -float(st["gz"])).normalized()
		v = Vector2(-u.y, u.x)
	_layout()


func _layout() -> void:
	jetties.clear()
	berths.clear()
	# Bovenste steiger: haaks op de kade het water op, aan het eind een stuk zuidwaarts,
	# met 5 korte vingersteigers naar het zuiden.
	jetties.append([-22.0, -0.2, -22.0, 38.0, 2.4])
	jetties.append([-23.2, 37.0, -11.0, 37.0, 2.0])
	for k in 5:
		var dd := 8.0 + 6.0 * float(k)
		jetties.append([-22.0, dd, -15.5, dd, 0.8])
	# Onderste lange steiger
	jetties.append([12.0, -0.2, 12.0, 44.0, 2.4])

	# Bovenste steiger, noordkant: rij vletten met de kop naar het noorden
	var dd2 := 5.0
	while dd2 <= 34.5:
		berths.append({"a": -22.0 - 1.2 - VLET_HALF_LEN - 0.35, "d": dd2, "dir": Vector2(-1, 0), "kind": "vlet"})
		dd2 += 3.3
	# Tussen de vingers: drie vletten evenwijdig aan de vingers
	for k in 3:
		berths.append({"a": -18.6, "d": 11.0 + 6.0 * float(k), "dir": Vector2(1, 0), "kind": "vlet"})
	# Drie sloepen haaks op de kade (kop naar de kade)
	for aa in [-7.0, -3.0, 1.0]:
		berths.append({"a": aa, "d": VLET_HALF_LEN + 0.6, "dir": Vector2(0, -1), "kind": "vlet"})
	# Onderste steiger, noordkant: 9 lelievletten zij aan zij, kop naar het noorden
	for k in 9:
		berths.append({"a": 12.0 - 1.2 - VLET_HALF_LEN - 0.35, "d": 14.0 + 3.2 * float(k), "dir": Vector2(-1, 0), "kind": "vlet"})
	# Onderste steiger, zuidkant: MS Bink langszij, kop het water op
	berths.append({"a": 12.0 + 1.2 + BINK_BEAM * 0.5 + 0.3, "d": 1.5 + BINK_LEN * 0.5, "dir": Vector2(0, 1), "kind": "bink"})
	# Jouw vlet: zuidkant van de onderste steiger, voorbij MS Bink, kop het water op
	player_berth = {"a": 12.0 + 1.2 + VLET_HALF_BEAM + 0.7, "d": 37.5, "dir": Vector2(0, 1)}
	player_spawn = Vector2(12.0, 35.0)


# ---------------------------------------------------------------- omrekenen
func to_world(a: float, d: float) -> Vector2:
	return origin + v * a + u * d


func to_local(x: float, z: float) -> Vector2:   # -> Vector2(a, d)
	var r := Vector2(x, z) - origin
	return Vector2(r.dot(v), r.dot(u))


## Wereld-yaw (rotation.y) voor iets waarvan lokaal +X langs `dir` (da, dd) moet wijzen.
func yaw_of(dir: Vector2) -> float:
	var w := v * dir.x + u * dir.y
	return -atan2(w.y, w.x)


## Transform van het terrein: lokaal X = d (water op), Y = omhoog, Z = a (langs de kade).
func site_xform() -> Transform3D:
	var bx := Vector3(u.x, 0.0, u.y)
	var bz := Vector3(v.x, 0.0, v.y)
	return Transform3D(Basis(bx, Vector3.UP, bz), Vector3(origin.x, 0.0, origin.y))


# ---------------------------------------------------------------- vragen
## Ligt (x, z) op het kadeterrein (met extra rand `margin`)?
func contains(x: float, z: float, margin: float = 0.0) -> bool:
	var l := to_local(x, z)
	return l.x >= A0 - margin and l.x <= A1 + margin and l.y >= D0 - margin and l.y <= margin


## Hoogte van wat je hier betreedt (kade of steigerdek), of NAN als het hier water/elders is.
func deck_h(x: float, z: float) -> float:
	var l := to_local(x, z)
	if l.x >= A0 and l.x <= A1 and l.y >= D0 and l.y <= 0.0:
		return QUAY_H
	for j: Array in jetties:
		if _seg_dist(l, Vector2(j[0], j[1]), Vector2(j[2], j[3])) <= float(j[4]) * 0.5:
			return JETTY_H
	return NAN


func on_jetty(x: float, z: float) -> bool:
	var l := to_local(x, z)
	for j: Array in jetties:
		if _seg_dist(l, Vector2(j[0], j[1]), Vector2(j[2], j[3])) <= float(j[4]) * 0.5:
			return true
	return false


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Botsbare capsules voor BoatPhysics.static_obstacles: kademuren, steigers, afgemeerde boten.
## Formaat zoals BoatPhysics.obstacles: {"a": Vector2, "b": Vector2, "r": float} in wereld-XZ.
func obstacles() -> Array:
	var out: Array = []
	var hw := WALL_T * 0.5
	# Kade langs het water (oost), de zuidkant (open water) en de noordkant
	out.append(_cap(A0, -hw, A1, -hw, hw))
	out.append(_cap(A1 - hw, 0.0, A1 - hw, D0, hw))
	out.append(_cap(A0 + hw, 0.0, A0 + hw, D0, hw))
	for j: Array in jetties:
		out.append(_cap(j[0], j[1], j[2], j[3], float(j[4]) * 0.5))
	for b: Dictionary in berths:
		var half := (BINK_LEN * 0.5 - BINK_BEAM * 0.5) if b["kind"] == "bink" else (VLET_HALF_LEN - VLET_HALF_BEAM)
		var r := (BINK_BEAM * 0.5) if b["kind"] == "bink" else VLET_HALF_BEAM
		var dir: Vector2 = b["dir"]
		out.append(_cap(float(b["a"]) - dir.x * half, float(b["d"]) - dir.y * half, float(b["a"]) + dir.x * half, float(b["d"]) + dir.y * half, r))
	return out


func _cap(a1: float, d1: float, a2: float, d2: float, r: float) -> Dictionary:
	return {"a": to_world(a1, d1), "b": to_world(a2, d2), "r": r}
