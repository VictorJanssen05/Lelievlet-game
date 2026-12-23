class_name P4Math
extends RefCounted
## 4-DOF lelievlet physics (port of the web version, src/physics/math.js): SNAME axes, rotations, helpers.
##
## World (SNAME):        +X = north, +Y = east, +Z = down. Heading psi: 0 = north, +PI/2 = east.
##                       Wind is stored as the velocity it blows TOWARDS (wind from north -> wind_x = -speed).
## Level boat frame (0): origin amidships on the waterline. +x bow, +y starboard (SB), +z down (mast z < 0).
## Heeled frame (b):     heel phi > 0 = SB down, roll rate p = dphi/dt, yaw rate r = dpsi/dt > 0 = bow to SB.
## Vectors are Vector3 (x, y, z) in these SNAME frames, NOT Godot's Y-up world. P4Boat4DOF converts.


static func normalize_angle(a: float) -> float:
	return atan2(sin(a), cos(a))


## Linear interpolation in a table of [x, y] pairs (x ascending), clamped at both ends.
static func interp(table: Array, x: float) -> float:
	var n := table.size()
	if x <= table[0][0]:
		return table[0][1]
	if x >= table[n - 1][0]:
		return table[n - 1][1]
	var i := 0
	while x > table[i + 1][0]:
		i += 1
	var x0: float = table[i][0]
	var y0: float = table[i][1]
	var x1: float = table[i + 1][0]
	var y1: float = table[i + 1][1]
	return y0 + (y1 - y0) * (x - x0) / (x1 - x0)


## Smoothstep that also works with reversed edges (edge0 > edge1 gives a falling curve).
static func smoothstep_rev(edge0: float, edge1: float, x: float) -> float:
	var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## World -> level frame (horizontal). Returns Vector2(x, y).
static func world_to_level(vx_w: float, vy_w: float, psi: float) -> Vector2:
	var c := cos(psi)
	var s := sin(psi)
	return Vector2(vx_w * c + vy_w * s, -vx_w * s + vy_w * c)


static func level_to_world(vx_0: float, vy_0: float, psi: float) -> Vector2:
	var c := cos(psi)
	var s := sin(psi)
	return Vector2(vx_0 * c - vy_0 * s, vx_0 * s + vy_0 * c)


## Heeled frame (b) -> level frame (0)
static func body_to_level(v_b: Vector3, phi: float) -> Vector3:
	var c := cos(phi)
	var s := sin(phi)
	return Vector3(v_b.x, v_b.y * c - v_b.z * s, v_b.y * s + v_b.z * c)


static func level_to_body(v_0: Vector3, phi: float) -> Vector3:
	var c := cos(phi)
	var s := sin(phi)
	return Vector3(v_0.x, v_0.y * c + v_0.z * s, -v_0.y * s + v_0.z * c)
