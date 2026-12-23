extends EnvState
## Proef: de nieuwe golven van de plas uit matlab/golfsimulatie.html (maakGolfveld, waterPunt, schuimDrempel, maakRimpels).
## Verschil met het spel (GolfVeld): waterdeeltjes draaien rondjes (Gerstner), dus scherpe toppen en vlakke dalen; elke golf
## heeft zijn eigen richting; schuim staat waar een top bijna omslaat. Shader: water_nieuw.gdshader rekent dezelfde som.
## Overal dezelfde Hs en Tp: deze testwereld heeft geen oever.

const NF := 16
const ND := 3
const N_NIEUW := NF * ND
const RIMPELS := 24
const DUUR := 12.0            # uur wind
const L_KORT := 0.6           # m, kortste golf die als hoogte getekend wordt

var nieuw := true
var strijk := 1000.0          # m
var diepte := 2.6             # m
var hs_tp := Vector2.ZERO
var lam := 0.0                # scherpte van de toppen (1 = volle Gerstner)
var j_schuim := -1.0          # onder deze Jacobiaan is een top wit
var _n := 0
var _kx := PackedFloat64Array()
var _kz := PackedFloat64Array()
var _w := PackedFloat64Array()
var _f := PackedFloat64Array()
var _a := PackedFloat64Array()
var _k := PackedFloat64Array()
var _c := PackedFloat64Array()      # coth(k h): in ondiep water zijn de rondjes plat
var _rx := PackedFloat64Array()     # lam a coth * richting
var _rz := PackedFloat64Array()
var _op := 0.0                      # houdt het gemiddelde water op 0
var _s := 11


func _toeval() -> float:
	_s = (_s * 16807) % 2147483647
	return _s / 2147483647.0


static func _vorm(f: float, fp: float) -> float:
	var sig := 0.09 if f > fp else 0.07
	return pow(f, -5.0) * exp(-1.25 * pow(fp / f, 4.0)) * pow(3.3, exp(-(f - fp) * (f - fp) / (2.0 * sig * sig * fp * fp)))


func rebuild_waves() -> void:
	hs_tp = GolfVeld.golfgroei(wind_speed, strijk, DUUR, diepte)
	super()
	for lijst in [_kx, _kz, _w, _f, _a, _k, _c, _rx, _rz]:
		lijst.clear()
	_n = 0
	_op = 0.0
	j_schuim = -1.0
	if hs_tp.x <= 0.005:
		return
	_s = 11
	var fp := 1.0 / hs_tp.y
	var f0 := 0.6 * fp
	var f1 := minf(3.0 * fp, sqrt(G / (TAU * L_KORT)))
	var th_m := atan2(cos(wind_base_from), -sin(wind_base_from))
	var som := 0.0
	for i in 6000:
		som += _vorm(0.3 + i * 0.001, 1.0) * 0.001
	var norm := pow(hs_tp.x / 4.0, 2.0) * pow(fp, 4.0) / som
	var steil := 0.0
	for i in NF:
		var fa := f0 * pow(f1 / f0, float(i) / NF)
		var fb := f0 * pow(f1 / f0, float(i + 1) / NF)
		var f := fa + _toeval() * (fb - fa)
		var w := TAU * f
		var k := GolfVeld.golfgetal(w, diepte)
		for _j in ND:
			var th := 0.0
			while true:      # richting uit de cos^2s-spreiding, s = 10
				th = (2.0 * _toeval() - 1.0) * PI / 2.0
				if _toeval() < pow(cos(th / 2.0), 20.0):
					break
			var a := sqrt(2.0 * norm * _vorm(f, fp) * (fb - fa) / ND)
			var coth := 1.0 / tanh(k * diepte)
			_kx.append(k * cos(th_m + th)); _kz.append(k * sin(th_m + th))
			_w.append(w); _k.append(k); _a.append(a); _c.append(coth); _f.append(_toeval() * TAU)
			steil += a * k * coth
	_n = _k.size()
	lam = minf(1.0, 0.95 / maxf(steil, 1e-9))
	for i in _n:
		_rx.append(lam * _a[i] * _c[i] * _kx[i] / _k[i])
		_rz.append(lam * _a[i] * _c[i] * _kz[i] / _k[i])
		_op += 0.5 * lam * _k[i] * _a[i] * _a[i] * _c[i]
	# zoveel wit als op echt water bij deze wind (Monahan & O'Muircheartaigh)
	var wit := minf(0.3, 3.84e-6 * pow(wind_speed, 3.41))
	if wit >= 1e-4:
		_s = 12345
		var js := PackedFloat64Array()
		for i in 3000:
			js.append(_jacobiaan(_toeval() * 400.0, _toeval() * 400.0, _toeval() * 100.0))
		js.sort()
		j_schuim = js[int(wit * js.size())]


func _jacobiaan(x: float, z: float, t: float) -> float:
	var xx := 1.0; var zz := 1.0; var xz := 0.0
	for i in _n:
		var c := cos(_kx[i] * x + _kz[i] * z - _w[i] * t + _f[i])
		xx -= c * _rx[i] * _kx[i]
		zz -= c * _rz[i] * _kz[i]
		xz -= c * _rx[i] * _kz[i]
	return xx * zz - xz * xz


## Rustplek van het waterdeeltje dat nu op (x, z) ligt.
func _rust(x: float, z: float, t: float) -> Vector2:
	var px := x; var pz := z
	for _it in 2:
		var dx := 0.0; var dz := 0.0
		for i in _n:
			var s := sin(_kx[i] * px + _kz[i] * pz - _w[i] * t + _f[i])
			dx -= s * _rx[i]
			dz -= s * _rz[i]
		px = x - dx
		pz = z - dz
	return Vector2(px, pz)


func water_height(x: float, z: float, t: float) -> float:
	if not nieuw:
		return super(x, z, t)
	if _n == 0:
		return 0.0
	var p := _rust(x, z, t)
	var h := _op
	for i in _n:
		h += _a[i] * cos(_kx[i] * p.x + _kz[i] * p.y - _w[i] * t + _f[i])
	return h


func gerstner(x: float, z: float, t: float) -> Vector3:
	if not nieuw:
		return super(x, z, t)
	var d := Vector3(0.0, _op, 0.0)
	for i in _n:
		var ph := _kx[i] * x + _kz[i] * z - _w[i] * t + _f[i]
		d += Vector3(-_rx[i] * sin(ph), _a[i] * cos(ph), -_rz[i] * sin(ph))
	return d


func golfdruk(x: float, z: float, d: float, t: float) -> float:
	return water_height(x, z, t) if nieuw else super(x, z, d, t)


func wave_orbital_vel(x: float, z: float, y: float, t: float) -> Vector3:
	if not nieuw:
		return super(x, z, y, t)
	var p := _rust(x, z, t)
	var v := Vector3.ZERO
	for i in _n:
		var ph := _kx[i] * p.x + _kz[i] * p.y - _w[i] * t + _f[i]
		var u := _a[i] * _w[i] * exp(_k[i] * clampf(y, -4.0, 0.0))
		v += Vector3(u * _c[i] * _kx[i] / _k[i] * cos(ph), u * sin(ph), u * _c[i] * _kz[i] / _k[i] * cos(ph))
	return v


## Alles wat water_nieuw.gdshader nodig heeft.
func zet_shader(m: ShaderMaterial) -> void:
	var a: Array[Vector4] = []
	var b: Array[Vector4] = []
	for i in N_NIEUW:      # van lang naar kort
		a.append(Vector4(_kx[i], _kz[i], _w[i], _f[i]) if i < _n else Vector4(1, 0, 0, 0))
		b.append(Vector4(_a[i], _rx[i], _rz[i], _k[i]) if i < _n else Vector4(0, 0, 0, 1e6))
	m.set_shader_parameter("u_ng", a)
	m.set_shader_parameter("u_ng2", b)
	m.set_shader_parameter("u_op", _op)
	m.set_shader_parameter("u_jd", j_schuim)
	# rimpels: te kort om als hoogte te tekenen, alleen in het licht
	_s = 3
	var th_m := atan2(cos(wind_base_from), -sin(wind_base_from))
	var r: Array[Vector4] = []
	for i in RIMPELS:
		var l := 0.2 * pow(15.0, _toeval())
		var th := th_m + (_toeval() + _toeval() + _toeval() - 1.5) * 1.1
		r.append(Vector4(cos(th), sin(th), TAU / l, _toeval() * TAU))
	m.set_shader_parameter("u_rim", r)
