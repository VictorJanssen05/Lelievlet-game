class_name P4Fleet
extends RefCounted
## 4-DOF physics (port of src/physics/fleetWind.js): other boats disturb the wind around them (Gentry 1971, fig. 17).
## Zones are fixed to the DISTURBING boat: a = metres ahead of it, b = metres to its leeward side, in boat lengths L.
##   lijboeg (lee bow), 0.2-1.2 L ahead and to leeward: faster, lifted wind
##   vuile wind (dirty air), behind and to leeward up to ~3.5 L: slower, headed wind
##   voor de boeg (ahead of the bow) up to ~2 L: about the same speed, lifted
## Boats are Dictionaries {X, Y, psi} in the SNAME world.

const L := 5.6
const RANGE := 4.2 * L
static var EDGE := deg_to_rad(10.0)
static var ZONES := [
	{"name": "lijboeg", "th0": deg_to_rad(0.0), "th1": deg_to_rad(90.0), "d0": 0.2, "d1": 1.2, "fade": 0.3, "s": [1.25, 1.09], "sh": [8.0, 2.4]},
	{"name": "voor de boeg", "th0": deg_to_rad(-35.0), "th1": deg_to_rad(0.0), "d0": 0.0, "d1": 2.0, "fade": 0.5, "s": [0.99, 1.05], "sh": [6.4, 4.9]},
	{"name": "vuile wind", "th0": deg_to_rad(90.0), "th1": deg_to_rad(200.0), "d0": 0.5, "d1": 3.5, "fade": 0.5, "s": [0.72, 0.97], "sh": [-12.2, -6.4]},
]


## Wind disturbance at a world position. wind = Vector2(x, y) velocity (towards), SNAME world.
static func disturbed_wind_offset(pos_x: float, pos_y: float, others: Array, wind: Vector2) -> Dictionary:
	var speed_scale := 1.0
	var shift := 0.0
	var zone := ""
	var strongest := 0.0
	var wind_from := atan2(-wind.y, -wind.x)
	for o in others:
		var dx: float = pos_x - o.X
		var dy: float = pos_y - o.Y
		var dist := sqrt(dx * dx + dy * dy)
		if dist > RANGE or dist < 1e-3:
			continue
		var c := cos(o.psi)
		var s := sin(o.psi)
		var ax := dx * c + dy * s
		var ay := -dx * s + dy * c
		var gamma_o := P4Math.normalize_angle(wind_from - o.psi)
		var lee := -1.0 if gamma_o >= 0.0 else 1.0
		var a := ax / L
		var b := ay * lee / L
		var d := sqrt(a * a + b * b)
		var th := atan2(b, a)
		var th_w := th + TAU if th < deg_to_rad(-160.0) else th
		var w_sum := 0.0
		var s_acc := 0.0
		var sh_acc := 0.0
		for z in ZONES:
			var w_ang := P4Math.smoothstep_rev(z.th0 - EDGE, z.th0 + EDGE, th_w) * P4Math.smoothstep_rev(z.th1 + EDGE, z.th1 - EDGE, th_w)
			var w_rad := P4Math.smoothstep_rev(z.d1 + z.fade, z.d1, d)
			var w := w_ang * w_rad
			if w <= 1e-4:
				continue
			var t := clampf((d - z.d0) / (z.d1 - z.d0), 0.0, 1.0)
			s_acc += w * (z.s[0] + (z.s[1] - z.s[0]) * t - 1.0)
			sh_acc += w * (z.sh[0] + (z.sh[1] - z.sh[0]) * t)
			w_sum += w
			if w > strongest:
				strongest = w
				zone = z.name
		var n := maxf(1.0, w_sum)
		speed_scale *= 1.0 + s_acc / n
		shift += deg_to_rad(sh_acc / n)
	return {"speed_scale": clampf(speed_scale, 0.5, 1.4), "angle_shift": clampf(shift, deg_to_rad(-15.0), deg_to_rad(15.0)), "zone": zone}


## The true wind this boat's sails feel. Returns {x, y, speed_scale, angle_shift, zone}.
static func apply(wind_x: float, wind_y: float, me_x: float, me_y: float, me_psi: float, others: Array) -> Dictionary:
	var off := disturbed_wind_offset(me_x, me_y, others, Vector2(wind_x, wind_y))
	var out := off.duplicate()
	if off.speed_scale == 1.0 and off.angle_shift == 0.0:
		out.x = wind_x
		out.y = wind_y
		return out
	var gamma := P4Math.normalize_angle(atan2(-wind_y, -wind_x) - me_psi)
	var th: float = (1.0 if gamma >= 0.0 else -1.0) * off.angle_shift
	var c: float = cos(th) * off.speed_scale
	var s: float = sin(th) * off.speed_scale
	out.x = wind_x * c - wind_y * s
	out.y = wind_x * s + wind_y * c
	return out
