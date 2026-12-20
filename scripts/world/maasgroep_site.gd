class_name MaasgroepSite
extends RefCounted
## Indeling van de twee scoutingterreinen aan de haven, opgemeten op de satellietfoto
## (schaal ~0,1 m per pixel, gecorrigeerd voor de schuine opname) en de foto's:
##
##   noord  Scoutinggroep Stella Maris: bruin houten gebouw, betonnen erf met vuurplaats,
##          grasveld, bovenste steiger met vingersteigers en witte boten.
##   ----   hek (gescheiden terreinen)
##   midden Maasgroep 18: groene loods (lang), A-framehal met glasgevel naar het water,
##          drie sloepen tegen de kade, onderste steiger met lelievletten (noordkant) en
##          MS Bink (zuidkant), insteekhaventje met drijvende steiger, grasveld, ingang.
##   ----   hek
##   zuid   Rotterdamse Watersportvereniging met witte tent.
##
## Eén plek voor de maten, gebruikt door MaasgroepBuilder (3D), Walker (lopen + botsen met
## gebouwen/hekken), WorldBuilder (grond) en BoatPhysics.static_obstacles (kade/steigers).
##
## Terrein-assen (site-lokaal, meter):
##   a = langs de kade (+a = zuid, -a = noord / Stella Maris)
##   d = haaks op de kade (+d = het water op, -d = landinwaarts); kaderand op d = 0
## In 3D: site_xform() zet lokaal X = d, Y = omhoog, Z = a.

const A0 := -34.0        # noordrand (Stella Maris)
const A1 := 38.0         # zuidrand (RWV)
const D0 := -52.0        # westrand (Langepad, ingang)
const QUAY_H := 0.70     # bovenkant kade / terrein boven het water (m)
const JETTY_H := 0.69    # bovenkant steigerdek
const WALL_T := 0.3      # dikte kademuur (beschoeiing)
const B_SM := -1.0       # grens Stella Maris | Maasgroep 18
const B_RWV := 24.0      # grens Maasgroep 18 | RWV
## Insteekhaventje bij de A-framehal (water tot in het terrein): a0, a1, d0 (kop), d1 = 0
const INLET := [16.0, 19.5, -8.5]

const VLET_HALF_LEN := 2.75
const VLET_HALF_BEAM := 0.9
const BINK_LEN := 25.0
const BINK_BEAM := 4.6

## Groene loods (Maasgroep 18): hol gebouw met een deur aan de zuidkant (grasveld)
const SHED := {"a0": 0.5, "a1": 6.5, "d0": -40.0, "d1": -24.0, "h": 3.2, "door_d": -29.0, "door_w": 2.6}

var origin := Vector2.ZERO   # wereld-xz van (a=0, d=0)
var u := Vector2(1, 0)       # wereld-richting van +d (het water op)
var v := Vector2(0, 1)       # wereld-richting van +a (langs de kade)

## Steigers in site-lokaal: [a1, d1, a2, d2, breedte]
var jetties: Array = []
## Ligplaatsen: {"a", "d", "dir": Vector2(da, dd) richting van de boeg, "kind": "vlet" | "wit" | "motor" | "bink"}
var berths: Array = []
## Massieve gebouwen: {"name", "a0", "a1", "d0", "d1"} (niet doorheen lopen)
var buildings: Array = []
## Hekken en losse muren: [a1, d1, a2, d2] (niet doorheen lopen)
var walls: Array = []
## Ligplaats van jouw eigen vlet (Vrij rondzeilen) + waar je op de steiger begint
var player_berth := {}
var player_spawn := Vector2.ZERO
var shed_door_open := false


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
	buildings.clear()
	walls.clear()
	# ---- Stella Maris: bovenste steiger met T-kop en 5 vingersteigers naar het zuiden
	jetties.append([-12.3, -0.2, -12.3, 33.5, 1.8])
	jetties.append([-13.2, 33.5, -3.4, 33.5, 1.8])
	for dd: float in [8.5, 13.2, 18.0, 22.7, 27.4]:
		jetties.append([-12.3, dd, -7.4, dd, 0.7])
	# ---- Maasgroep 18: onderste steiger + drijvende steiger in het haventje
	jetties.append([12.0, -0.2, 12.0, 37.5, 1.8])
	jetties.append([float(INLET[0]) + 0.4, float(INLET[2]) + 0.3, float(INLET[0]) + 0.4, -0.3, 0.8])

	# Stella Maris: witte boten aan de noordkant van hun steiger, kop naar het noorden
	for k in 9:
		berths.append({"a": -12.3 - 0.9 - VLET_HALF_LEN - 0.3, "d": 4.5 + 3.2 * float(k), "dir": Vector2(-1, 0), "kind": "wit"})
	for dd: float in [10.85, 15.6, 20.35]:
		berths.append({"a": -9.6, "d": dd, "dir": Vector2(1, 0), "kind": "wit"})
	berths.append({"a": -8.2, "d": 35.7, "dir": Vector2(1, 0), "kind": "motor"})
	# Maasgroep 18: drie sloepen naast elkaar langs de kade, kop naar het noorden
	for dd: float in [2.3, 5.9, 9.5]:
		berths.append({"a": 5.8, "d": dd, "dir": Vector2(-1, 0), "kind": "vlet"})
	# Onderste steiger, noordkant: 10 lelievletten zij aan zij, kop naar het noorden
	for k in 10:
		berths.append({"a": 12.0 - 0.9 - VLET_HALF_LEN - 0.3, "d": 13.5 + 2.6 * float(k), "dir": Vector2(-1, 0), "kind": "vlet"})
	# Onderste steiger, zuidkant: MS Bink langszij, kop het water op (vrij van de monding van het haventje)
	berths.append({"a": 12.0 + 0.9 + BINK_BEAM * 0.5 + 0.3, "d": 5.5 + BINK_LEN * 0.5, "dir": Vector2(0, 1), "kind": "bink"})
	# RWV: drie witte boten met de kop naar de kade (satellietfoto, onderrand)
	for aa: float in [28.0, 31.4, 34.8]:
		berths.append({"a": aa, "d": 3.2, "dir": Vector2(0, -1), "kind": "wit"})
	# Jouw vlet: zuidkant van de onderste steiger, voorbij MS Bink, kop het water op
	player_berth = {"a": 12.0 + 0.9 + VLET_HALF_BEAM + 0.4, "d": 34.0, "dir": Vector2(0, 1)}
	player_spawn = Vector2(12.0, 31.8)

	# ---- gebouwen (massief)
	buildings.append({"name": "stella_maris", "a0": -31.0, "a1": -16.0, "d0": -29.0, "d1": -8.0})
	buildings.append({"name": "aframe", "a0": 1.6, "a1": 15.4, "d0": -22.2, "d1": -4.8})
	buildings.append({"name": "tussenlid", "a0": 1.2, "a1": 5.5, "d0": -24.0, "d1": -22.0})
	buildings.append({"name": "rwv", "a0": 26.0, "a1": 37.0, "d0": -38.0, "d1": -15.0})
	buildings.append({"name": "tent", "a0": 28.0, "a1": 31.5, "d0": -13.0, "d1": -5.0})
	# ---- groene loods: muren met een deuropening (de deur zelf zit in blocked())
	var s := SHED
	var a0: float = s["a0"]; var a1: float = s["a1"]; var d0: float = s["d0"]; var d1: float = s["d1"]
	var dd0: float = float(s["door_d"]) - float(s["door_w"]) * 0.5
	var dd1: float = float(s["door_d"]) + float(s["door_w"]) * 0.5
	walls.append([a0, d0, a0, d1]); walls.append([a0, d0, a1, d0]); walls.append([a0, d1, a1, d1])
	walls.append([a1, d0, a1, dd0]); walls.append([a1, dd1, a1, d1])
	# ---- hekken: grens met Stella Maris en met de RWV, westrand met de ingang (poort a 7..10)
	walls.append([B_SM, D0, B_SM, -0.6])
	walls.append([B_RWV, D0, B_RWV, -0.6])
	walls.append([A0, D0, B_SM - 4.0, D0]); walls.append([B_SM - 1.5, D0, 7.0, D0])
	walls.append([10.0, D0, A1, D0])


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


## In (of binnen `margin` van) het insteekhaventje?
func in_inlet_local(l: Vector2, margin: float = 0.0) -> bool:
	return l.x >= float(INLET[0]) - margin and l.x <= float(INLET[1]) + margin and l.y >= float(INLET[2]) - margin and l.y <= 0.0 + margin


func near_inlet(x: float, z: float, margin: float) -> bool:
	return in_inlet_local(to_local(x, z), margin)


## Hoogte van wat je hier betreedt (kade of steigerdek), of NAN als het hier water/elders is.
func deck_h(x: float, z: float) -> float:
	var l := to_local(x, z)
	for j: Array in jetties:
		if _seg_dist(l, Vector2(j[0], j[1]), Vector2(j[2], j[3])) <= float(j[4]) * 0.5:
			return JETTY_H
	if l.x >= A0 and l.x <= A1 and l.y >= D0 and l.y <= 0.0 and not in_inlet_local(l):
		return QUAY_H
	return NAN


func on_jetty(x: float, z: float) -> bool:
	var l := to_local(x, z)
	for j: Array in jetties:
		if _seg_dist(l, Vector2(j[0], j[1]), Vector2(j[2], j[3])) <= float(j[4]) * 0.5:
			return true
	return false


## Loopt hier een muur, hek of gebouw (niet doorheen lopen)?
func blocked(x: float, z: float, r: float = 0.28) -> bool:
	var l := to_local(x, z)
	if l.x < A0 - 2.0 or l.x > A1 + 2.0 or l.y < D0 - 2.0 or l.y > 1.0:
		return false
	for b: Dictionary in buildings:
		if l.x > float(b["a0"]) - r and l.x < float(b["a1"]) + r and l.y > float(b["d0"]) - r and l.y < float(b["d1"]) + r:
			return true
	for w: Array in walls:
		if _seg_dist(l, Vector2(w[0], w[1]), Vector2(w[2], w[3])) < r + 0.1:
			return true
	if not shed_door_open:
		var dd0: float = float(SHED["door_d"]) - float(SHED["door_w"]) * 0.5
		var dd1: float = float(SHED["door_d"]) + float(SHED["door_w"]) * 0.5
		if _seg_dist(l, Vector2(SHED["a1"], dd0), Vector2(SHED["a1"], dd1)) < r + 0.1:
			return true
	return false


## Staat (x, z) binnen in de groene loods?
func in_shed(x: float, z: float) -> bool:
	var l := to_local(x, z)
	return l.x > float(SHED["a0"]) and l.x < float(SHED["a1"]) and l.y > float(SHED["d0"]) and l.y < float(SHED["d1"])


## Wereldpositie van het midden van de loodsdeur (aan de buitenkant) en van de motorstandaard binnen.
func shed_door_world() -> Vector2:
	return to_world(float(SHED["a1"]) + 0.6, float(SHED["door_d"]))


func shed_motor_local() -> Vector2:   # (a, d)
	return Vector2(float(SHED["a0"]) + 3.0, float(SHED["door_d"]) - 3.0)


## Waar de RIB te water gaat als je de Mariner van de bok pakt: in het insteekhaventje,
## naast de drijvende steiger, met de kop naar buiten. -> {"p": wereld-xz, "hdg": kompaskoers}
func rib_launch() -> Dictionary:
	var p := to_world(float(INLET[1]) - 1.2, -4.2)
	var w := u
	return {"p": p, "hdg": atan2(w.x, -w.y)}


static func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Botsbare capsules voor BoatPhysics.static_obstacles: kademuren, steigers, afgemeerde boten.
## Formaat zoals BoatPhysics.obstacles: {"a": Vector2, "b": Vector2, "r": float} in wereld-XZ.
func obstacles() -> Array:
	var out: Array = []
	var hw := WALL_T * 0.5
	var ia0: float = INLET[0]; var ia1: float = INLET[1]; var id0: float = INLET[2]
	# Kade langs het water, onderbroken door het haventje, plus de wanden van het haventje
	out.append(_cap(A0, -hw, ia0, -hw, hw))
	out.append(_cap(ia1, -hw, A1, -hw, hw))
	out.append(_cap(ia0 - hw, 0.0, ia0 - hw, id0, hw))
	out.append(_cap(ia1 + hw, 0.0, ia1 + hw, id0, hw))
	out.append(_cap(ia0, id0 - hw, ia1, id0 - hw, hw))
	# Zij-kades (noord en zuid)
	out.append(_cap(A1 - hw, 0.0, A1 - hw, D0, hw))
	out.append(_cap(A0 + hw, 0.0, A0 + hw, D0, hw))
	for j: Array in jetties:
		out.append(_cap(j[0], j[1], j[2], j[3], float(j[4]) * 0.5))
	for b: Dictionary in berths:
		var kind: String = b["kind"]
		var half := (BINK_LEN * 0.5 - BINK_BEAM * 0.5) if kind == "bink" else (VLET_HALF_LEN - VLET_HALF_BEAM)
		var r := (BINK_BEAM * 0.5) if kind == "bink" else (1.1 if kind == "motor" else VLET_HALF_BEAM)
		var dir: Vector2 = b["dir"]
		out.append(_cap(float(b["a"]) - dir.x * half, float(b["d"]) - dir.y * half, float(b["a"]) + dir.x * half, float(b["d"]) + dir.y * half, r))
	return out


func _cap(a1: float, d1: float, a2: float, d2: float, r: float) -> Dictionary:
	return {"a": to_world(a1, d1), "b": to_world(a2, d2), "r": r}
