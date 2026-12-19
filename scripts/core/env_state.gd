class_name EnvState
extends RefCounted
## Shared wind, gust, and 8-component Gerstner wave mathematics.
## Identical to shaders/water.gdshader so boat physics and rendered water match 1-to-1.

const G := 9.81
const RHO_W := 1000.0
const RHO_A := 1.225
const GUST_L := 120.0

## Wave shape: [dir_offset_rad, wavelength_m, relative_amplitude, phase_rad]
const WAVE_SHAPE: Array = [
	[0.0, 3.6, 1.0, 0.0],
	[0.62, 2.7, 0.62, 1.7],
	[-0.71, 2.3, 0.58, 4.1],
	[0.27, 1.55, 0.42, 2.6],
	[-0.38, 1.25, 0.33, 5.3],
	[1.05, 1.9, 0.3, 0.9],
	[-1.12, 3.1, 0.36, 3.4],
	[0.14, 5.2, 0.45, 6.0],
]

var wind_from: float = deg_to_rad(225.0)       # meteorological: where wind comes FROM (SW)
var wind_base_from: float = deg_to_rad(225.0)
var wind_speed: float = 6.2                    # m/s (≈ 4 Bft)
var sim_time: float = 0.0
var waves: Array = []                          # Array of Dictionaries: dx, dz, k, a, w, ph, q

var amp_scale_cb: Callable = Callable()        # (x, z) -> 0..1 wave amplitude scale near shore/fetch
var shelter_cb: Callable = Callable()          # (x, z) -> 0..1 wind shadow behind trees
var fetch_cb: Callable = Callable()            # (x, z) -> fetch distance in metres (0..480)

var _rng_seed: int = 1337


func _init() -> void:
	rebuild_waves()


func reset_rng(seed_val: int = 1337) -> void:
	_rng_seed = seed_val


func rnd() -> float:
	_rng_seed = (_rng_seed * 16807) % 2147483647
	return float(_rng_seed) / 2147483647.0


static func smooth_step(a: float, b: float, x: float) -> float:
	var t := clampf((x - a) / (b - a), 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)


## Direction the air moves TOWARDS in world XZ (unit vector).
func wind_vec() -> Vector2:
	return Vector2(-sin(wind_from), cos(wind_from))


static func hash2(x: float, y: float) -> float:
	var h: float = sin(x * 127.1 + y * 311.7) * 43758.5453
	return h - floorf(h)


static func vnoise(x: float, y: float) -> float:
	var ix: float = floorf(x)
	var iy: float = floorf(y)
	var fx: float = x - ix
	var fy: float = y - iy
	var ux: float = fx * fx * (3.0 - 2.0 * fx)
	var uy: float = fy * fy * (3.0 - 2.0 * fy)
	var a := hash2(ix, iy)
	var b := hash2(ix + 1.0, iy)
	var c := hash2(ix, iy + 1.0)
	var d := hash2(ix + 1.0, iy + 1.0)
	return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy


static func fbm2(x: float, z: float) -> float:
	return 0.6 * vnoise(x, z) + 0.3 * vnoise(x * 2.1 + 7.0, z * 2.1 + 3.0) + 0.1 * vnoise(x * 4.3, z * 4.3)


func gust_raw(x: float, z: float, t: float) -> float:
	var w := wind_vec()
	var adv := wind_speed * 0.85 * t
	var qx := (x - w.x * adv) / GUST_L + t * 0.004
	var qz := (z - w.y * adv) / GUST_L - t * 0.003
	var wx := vnoise(qx * 0.6 + 3.1, qz * 0.6 + 1.7) - 0.5
	var wz := vnoise(qx * 0.6 + 7.7, qz * 0.6 + 4.2) - 0.5
	qx += wx * 1.4
	qz += wz * 1.4
	var v := 0.55 * vnoise(qx, qz) + 0.3 * vnoise(qx * 2.07 + 5.3, qz * 2.07 + 2.9) + 0.15 * vnoise(qx * 4.3 + 9.1, qz * 4.3 + 6.4)
	return 1.0 + (v - 0.5) * 1.25 * minf(1.0, wind_speed / 3.0)


func gust_at(x: float, z: float, t: float) -> float:
	var g := gust_raw(x, z, t)
	if shelter_cb.is_valid():
		g *= float(shelter_cb.call(x, z))
	return clampf(g, 0.3, 1.8)


func wind_dir_offset(x: float, z: float, t: float) -> float:
	var w := wind_vec()
	var adv := wind_speed * 0.6 * t
	return (vnoise((x - w.x * adv) / 420.0 + 11.3, (z - w.y * adv) / 420.0 + 5.1) - 0.5) * 0.42


func wind_vec_at(x: float, z: float, t: float) -> Vector2:
	var a := wind_from + wind_dir_offset(x, z, t)
	return Vector2(-sin(a), cos(a))


func fetch_at(x: float, z: float) -> float:
	if fetch_cb.is_valid():
		return float(fetch_cb.call(x, z))
	return 240.0


func rebuild_waves() -> void:
	var wv := wind_vec()
	var base := atan2(wv.y, wv.x)
	var a0 := minf(0.09, 0.0029 * pow(maxf(wind_speed, 0.0), 1.5))
	waves.clear()
	for entry in WAVE_SHAPE:
		var off: float = entry[0]
		var L: float = entry[1]
		var ra: float = entry[2]
		var ph: float = entry[3]
		var k := TAU / L
		var a := a0 * ra
		waves.append({
			"dx": cos(base + off),
			"dz": sin(base + off),
			"k": k,
			"a": a,
			"w": sqrt(G * k),
			"ph": ph,
			"q": 0.5 / (k * maxf(a, 1e-4) * float(WAVE_SHAPE.size())),
		})


func gerstner(x: float, z: float, t: float) -> Vector3:
	var dx := 0.0
	var dy := 0.0
	var dz := 0.0
	var sc := 1.0
	if amp_scale_cb.is_valid():
		sc = float(amp_scale_cb.call(x, z))
	for W in waves:
		var ph: float = W.k * (W.dx * x + W.dz * z) - W.w * t + W.ph
		var a: float = W.a * sc
		var c := cos(ph)
		var s := sin(ph)
		var qa := minf(W.q, 1.0) * a
		dx += qa * W.dx * c
		dz += qa * W.dz * c
		dy += a * s
	return Vector3(dx, dy, dz)


func water_height(x: float, z: float, t: float) -> float:
	var px := x
	var pz := z
	for _i in range(3):
		var g := gerstner(px, pz, t)
		px = x - g.x
		pz = z - g.z
	return gerstner(px, pz, t).y
