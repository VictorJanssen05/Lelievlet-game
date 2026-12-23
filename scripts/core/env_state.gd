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
var gust_enabled: bool = true                  # false for exact uniform-wind polar wind-tunnel benchmarks
var sim_time: float = 0.0
var waves: Array = []                          # Array of Dictionaries: dx, dz, k, a, w, ph, q (for water shader)
var _w_dx: PackedFloat32Array = PackedFloat32Array()
var _w_dz: PackedFloat32Array = PackedFloat32Array()
var _w_k: PackedFloat32Array = PackedFloat32Array()
var _w_a: PackedFloat32Array = PackedFloat32Array()
var _w_w: PackedFloat32Array = PackedFloat32Array()
var _w_ph: PackedFloat32Array = PackedFloat32Array()
var _w_qa: PackedFloat32Array = PackedFloat32Array()
var _w_count: int = 0

var amp_scale_cb: Callable = Callable()        # (x, z) -> 0..1 wave amplitude scale near shore/fetch
var shelter_cb: Callable = Callable()          # (x, z) -> 0..1 wind shadow behind trees
var fetch_cb: Callable = Callable()            # (x, z) -> fetch distance in metres (0..480)
## Windgolven van de plas (GolfVeld): golf_map_cb(U10, wind_from) rekent het Hs/Tp-veld uit en geeft het
## Tp-bereik terug, golf_at_cb(x, z) geeft Hs en Tp op een punt. Zonder (tests) de oude 8 golven.
var golf_map_cb: Callable = Callable()
var golf_at_cb: Callable = Callable()
var spec_on := false
var spec_f := PackedFloat32Array()     # frequentie per band (Hz)
var spec_df := PackedFloat32Array()    # bandbreedte (Hz)
var _s_dx := PackedFloat32Array()
var _s_dz := PackedFloat32Array()
var _s_k := PackedFloat32Array()
var _s_w := PackedFloat32Array()
var _s_ph := PackedFloat32Array()
var _s_kx := PackedFloat32Array()      # k dx
var _s_kz := PackedFloat32Array()
var _s_ux := PackedFloat32Array()      # uitwijking opzij per m hoogte: dx coth(k h), in ondiep water zijn de rondjes plat
var _s_uz := PackedFloat32Array()
var spec_tab := PackedFloat32Array()   # GolfVeld.tabel
var spec_tp := Vector2(0.5, 1.5)       # eerste en laatste Tp in de tabel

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
	if not gust_enabled:
		return 1.0
	var g := gust_raw(x, z, t)
	if shelter_cb.is_valid():
		g *= float(shelter_cb.call(x, z))
	return clampf(g, 0.3, 1.8)


func wind_dir_offset(x: float, z: float, t: float) -> float:
	if not gust_enabled:
		return 0.0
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
	spec_on = false
	if GolfSpectrum.woest == 0 and golf_map_cb.is_valid():
		_bouw_spectrum(golf_map_cb.call(wind_speed, wind_base_from))
		return
	if GolfSpectrum.woest > 0:      # instelling "Soort golven" > Woest (scripts/core/golf_spectrum.gd)
		_zet_golven(GolfSpectrum.build_waves(wind_speed, wind_from))
		return
	var wv := wind_vec()
	var base := atan2(wv.y, wv.x)
	var a0 := minf(0.09, 0.0029 * pow(maxf(wind_speed, 0.0), 1.5))
	waves.clear()
	_w_count = WAVE_SHAPE.size()
	_w_dx.resize(_w_count); _w_dz.resize(_w_count); _w_k.resize(_w_count)
	_w_a.resize(_w_count); _w_w.resize(_w_count); _w_ph.resize(_w_count); _w_qa.resize(_w_count)
	for wi in range(_w_count):
		var entry: Array = WAVE_SHAPE[wi]
		var off: float = entry[0]
		var L: float = entry[1]
		var ra: float = entry[2]
		var ph: float = entry[3]
		var k := TAU / L
		var a := a0 * ra
		var dx_v := cos(base + off)
		var dz_v := sin(base + off)
		var w_v := sqrt(G * k)
		var q_v := 0.5 / (k * maxf(a, 1e-4) * float(_w_count))
		_w_dx[wi] = dx_v; _w_dz[wi] = dz_v; _w_k[wi] = k
		_w_a[wi] = a; _w_w[wi] = w_v; _w_ph[wi] = ph; _w_qa[wi] = minf(q_v, 1.0) * a
		waves.append({
			"dx": dx_v,
			"dz": dz_v,
			"k": k,
			"a": a,
			"w": w_v,
			"ph": ph,
			"q": q_v,
		})


## Het golfveld van de plas (GolfVeld): vaste componenten voor de Tp's op de plas; de amplitudes volgen per
## punt uit de lokale Hs en Tp.
func _bouw_spectrum(tp_bereik: Vector2) -> void:
	var sp := GolfVeld.componenten(tp_bereik.x, tp_bereik.y, wind_base_from)
	spec_f = sp["f"]
	spec_df = sp["df"]
	var comp: Array = sp["comp"]
	var n := comp.size()
	for arr: PackedFloat32Array in [_s_dx, _s_dz, _s_k, _s_w, _s_ph, _s_kx, _s_kz, _s_ux, _s_uz]:
		arr.resize(n)
	for c in range(n):
		var d: Dictionary = comp[c]
		_s_dx[c] = d["dx"]; _s_dz[c] = d["dz"]; _s_k[c] = d["k"]; _s_w[c] = d["w"]; _s_ph[c] = d["ph"]
		_s_kx[c] = _s_k[c] * _s_dx[c]; _s_kz[c] = _s_k[c] * _s_dz[c]
		var plat := 1.0 / tanh(_s_k[c] * GolfVeld.DIEPTE_PLAS)
		_s_ux[c] = _s_dx[c] * plat; _s_uz[c] = _s_dz[c] * plat
	spec_tp = Vector2(tp_bereik.x, maxf(tp_bereik.y, tp_bereik.x + 0.01))
	spec_tab = GolfVeld.tabel(spec_tp.x, spec_tp.y, spec_f, spec_df, _s_k)
	waves.clear()
	_w_count = 0
	spec_on = true


## De golven op (x, z): amplitude per frequentie, dan de scherpte van de toppen en de opzet (zo blijft het water gemiddeld op 0).
## Leeg als het daar vlak is. Elke vraag krijgt zijn eigen lijst: op de server rekenen meer kernen tegelijk met dezelfde
## EnvState, en een gedeelde lijst geeft een boot dan de golven van een ander.
func _spec_amps(x: float, z: float) -> PackedFloat32Array:
	var uit := PackedFloat32Array()
	var g: Vector2 = golf_at_cb.call(x, z)
	var hs := g.x
	if hs <= 1e-3:
		return uit
	uit.resize(GolfVeld.NF + 2)
	var r := clampf((g.y - spec_tp.x) / (spec_tp.y - spec_tp.x), 0.0, 0.99999) * (GolfVeld.TP_N - 1)
	var o := int(r) * GolfVeld.RIJ
	r -= int(r)
	for i in GolfVeld.NF:
		uit[i] = hs * lerpf(spec_tab[o + i], spec_tab[o + i + GolfVeld.RIJ], r)
	o += GolfVeld.NF
	var lam := minf(1.0, GolfVeld.SCHERP / (hs * lerpf(spec_tab[o], spec_tab[o + GolfVeld.RIJ], r)))
	uit[GolfVeld.NF] = lam
	uit[GolfVeld.NF + 1] = lam * hs * hs * lerpf(spec_tab[o + 1], spec_tab[o + 1 + GolfVeld.RIJ], r)
	return uit


## Rustplek van het waterdeeltje dat nu op (x, z) ligt, tot op ongeveer 1 cm. De rest vangt _spec_hoogte op.
func _spec_rust(amp: PackedFloat32Array, x: float, z: float, t: float) -> Vector2:
	var dx := 0.0
	var dz := 0.0
	var c := 0
	var klein := 0.0
	for i in GolfVeld.NF:
		klein = maxf(klein, amp[i])
	klein *= 0.12
	for i in GolfVeld.NF:
		var a := amp[i]
		if a < klein:      # de kleinste golfjes doen er voor de plek niet toe
			c += GolfVeld.ND
			continue
		for _j in GolfVeld.ND:
			var s := a * sin(_s_kx[c] * x + _s_kz[c] * z - _s_w[c] * t + _s_ph[c])
			dx += s * _s_ux[c]
			dz += s * _s_uz[c]
			c += 1
	return Vector2(x + amp[GolfVeld.NF] * dx, z + amp[GolfVeld.NF] * dz)


## Waterhoogte op (x, z). diep: zoveel m onder water, waar de druk van een golf met exp(-k d) is afgenomen.
func _spec_hoogte(x: float, z: float, t: float, diep: float) -> float:
	var amp := _spec_amps(x, z)
	if amp.is_empty():
		return 0.0
	var p := _spec_rust(amp, x, z, t)
	var lam := amp[GolfVeld.NF]
	var eta := 0.0
	var dx := 0.0
	var dz := 0.0
	var hx := 0.0
	var hz := 0.0
	var c := 0
	for i in GolfVeld.NF:
		var a := amp[i]
		if a < 1e-5:
			c += GolfVeld.ND
			continue
		var demp := exp(-_s_k[c] * diep) if diep > 0.0 else 1.0
		for _j in GolfVeld.ND:
			var ph := _s_kx[c] * p.x + _s_kz[c] * p.y - _s_w[c] * t + _s_ph[c]
			var s := a * sin(ph)
			eta += demp * a * cos(ph)
			dx += s * _s_ux[c]
			dz += s * _s_uz[c]
			hx -= demp * s * _s_kx[c]
			hz -= demp * s * _s_kz[c]
			c += 1
	# het deeltje van p ligt nu op p - lam d; het laatste stukje naar (x, z) gaat over de helling
	return amp[GolfVeld.NF + 1] + eta + hx * (x - p.x + lam * dx) + hz * (z - p.y + lam * dz)


## Neemt een kant-en-klare lijst golven over (dx, dz, k, a, w, q, ph), zoals de woeste golven.
func _zet_golven(lijst: Array) -> void:
	waves = lijst
	_w_count = waves.size()
	_w_dx.resize(_w_count); _w_dz.resize(_w_count); _w_k.resize(_w_count)
	_w_a.resize(_w_count); _w_w.resize(_w_count); _w_ph.resize(_w_count); _w_qa.resize(_w_count)
	for wi in range(_w_count):
		var w: Dictionary = waves[wi]
		_w_dx[wi] = w["dx"]; _w_dz[wi] = w["dz"]; _w_k[wi] = w["k"]
		_w_a[wi] = w["a"]; _w_w[wi] = w["w"]; _w_ph[wi] = w["ph"]
		_w_qa[wi] = minf(float(w["q"]), 1.0) * float(w["a"])


func gerstner(x: float, z: float, t: float) -> Vector3:
	if spec_on:
		return _spec_deeltje(x, z, t)
	var dx := 0.0
	var dy := 0.0
	var dz := 0.0
	var sc := 1.0
	if amp_scale_cb.is_valid():
		sc = float(amp_scale_cb.call(x, z))
	for i in range(_w_count):
		var ph := _w_k[i] * (_w_dx[i] * x + _w_dz[i] * z) - _w_w[i] * t + _w_ph[i]
		var a := _w_a[i] * sc
		var qa := _w_qa[i] * sc
		var c := cos(ph)
		dx += qa * _w_dx[i] * c
		dz += qa * _w_dz[i] * c
		dy += a * sin(ph)
	return Vector3(dx, dy, dz)


## Verplaatsing van het waterdeeltje dat in rust op (x, z) ligt, precies zoals de shader het tekent.
func _spec_deeltje(x: float, z: float, t: float) -> Vector3:
	var amp := _spec_amps(x, z)
	if amp.is_empty():
		return Vector3.ZERO
	var d := Vector3(0.0, amp[GolfVeld.NF + 1], 0.0)
	var lam := amp[GolfVeld.NF]
	for c in _s_k.size():
		var a := amp[c / GolfVeld.ND]
		var ph := _s_kx[c] * x + _s_kz[c] * z - _s_w[c] * t + _s_ph[c]
		d += Vector3(-lam * a * _s_ux[c] * sin(ph), a * cos(ph), -lam * a * _s_uz[c] * sin(ph))
	return d


## Alles wat shaders/plasgolven.gdshaderinc nodig heeft om hetzelfde te tekenen.
func zet_golf_shader(m: ShaderMaterial) -> void:
	var a: Array[Vector4] = []
	var b: Array[Vector3] = []
	for c in _s_k.size():
		a.append(Vector4(_s_kx[c], _s_kz[c], _s_w[c], _s_ph[c]))
		b.append(Vector3(_s_ux[c], _s_uz[c], _s_k[c]))
	var img := Image.create_from_data(GolfVeld.RIJ / 4, GolfVeld.TP_N, false, Image.FORMAT_RGBAF, spec_tab.to_byte_array())
	m.set_shader_parameter("u_golf", a)
	m.set_shader_parameter("u_golf2", b)
	m.set_shader_parameter("u_golf_tab", ImageTexture.create_from_image(img))
	m.set_shader_parameter("u_golf_tp", Vector3(spec_tp.x, spec_tp.y, GolfVeld.TP_N))
	m.set_shader_parameter("u_kop", GolfVeld.schuimgrens(wind_speed))


func water_height(x: float, z: float, t: float) -> float:
	if spec_on:
		return _spec_hoogte(x, z, t, 0.0)
	var sc := 1.0
	if amp_scale_cb.is_valid():
		sc = float(amp_scale_cb.call(x, z))
	if sc <= 1e-4 or _w_count == 0:
		return 0.0
	# Fast 2-pass flat-array Gerstner inversion (<0.1 mm accuracy, 5x faster than Dictionary lookups!)
	var px := x; var pz := z
	for _it in range(2):
		var dx := 0.0; var dz := 0.0
		for i in range(_w_count):
			var ph := _w_k[i] * (_w_dx[i] * px + _w_dz[i] * pz) - _w_w[i] * t + _w_ph[i]
			var qac := _w_qa[i] * sc * cos(ph)
			dx += qac * _w_dx[i]
			dz += qac * _w_dz[i]
		px = x - dx
		pz = z - dz
	var dy := 0.0
	for i in range(_w_count):
		var ph := _w_k[i] * (_w_dx[i] * px + _w_dz[i] * pz) - _w_w[i] * t + _w_ph[i]
		dy += _w_a[i] * sc * sin(ph)
	return dy


## Golfhoogte zoals een romp hem op diepte d (m) voelt: de druk van een golf neemt af met exp(-k d) (Smith).
func golfdruk(x: float, z: float, d: float, t: float) -> float:
	if spec_on:
		return _spec_hoogte(x, z, t, d)
	return water_height(x, z, t)


## Exact 3D Gerstner/Airy water-particle orbital velocity (m/s) with exponential depth decay exp(k * y).
## On wave crests (sin(ph) = +1), water particles move forward with the wave (authentic surf-riding!).
func wave_orbital_vel(x: float, z: float, y: float, t: float) -> Vector3:
	if spec_on:
		var amp := _spec_amps(x, z)
		if amp.is_empty():
			return Vector3.ZERO
		var ys := clampf(y, -4.0, 0.0)
		var p := _spec_rust(amp, x, z, t)
		var ox := 0.0; var oy := 0.0; var oz := 0.0
		var c := 0
		for i in GolfVeld.NF:
			var a := amp[i]
			if a < 1e-5:
				c += GolfVeld.ND
				continue
			var av := a * _s_w[c] * exp(_s_k[c] * ys)
			for _j in GolfVeld.ND:
				var ph := _s_kx[c] * p.x + _s_kz[c] * p.y - _s_w[c] * t + _s_ph[c]
				var h := av * cos(ph)
				ox += h * _s_ux[c]
				oz += h * _s_uz[c]
				oy += av * sin(ph)
				c += 1
		return Vector3(ox, oy, oz)
	var sc := 1.0
	if amp_scale_cb.is_valid():
		sc = float(amp_scale_cb.call(x, z))
	if sc <= 1e-4 or _w_count == 0:
		return Vector3.ZERO
	var y_sub := clampf(y, -4.0, 0.0)
	var vx := 0.0; var vy := 0.0; var vz := 0.0
	for i in range(_w_count):
		var k := _w_k[i]
		var ph := k * (_w_dx[i] * x + _w_dz[i] * z) - _w_w[i] * t + _w_ph[i]
		var amp_v := _w_w[i] * _w_a[i] * sc * exp(k * y_sub)
		var vh := amp_v * sin(ph)
		vx += vh * _w_dx[i]
		vz += vh * _w_dz[i]
		vy -= amp_v * cos(ph)
	return Vector3(vx, vy, vz)
