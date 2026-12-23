class_name BoegGolf
extends RefCounted
## The two arms of the V behind a boat, as they lie on the water. Every stretch of the arm left the bow
## at some moment and then runs on by itself, in the direction the boat had THEN: in a turn the V bends
## and the old part stays where it was made. Kelvin: a wave on the edge of the wake travels on with 1/3
## of the boat's speed ahead (its energy moves at half its crest speed), and outwards so that behind a
## boat sailing straight on the arm makes the angle of EigenGolf.kelvinhoek (19.5 deg in deep water).
## The shaders (bootgolven.gdshaderinc, bw_arms) draw the light on these lines, no height.

const BOTEN := 8                 # player + 7 others
const PUNTEN := 16               # per arm, at fixed distances behind the bow
const BOEG := 2.35               # m, waterline entry ahead of the boat's origin
const VOORUIT := 1.0 / 3.0       # share of the boat's speed the wave keeps going ahead
const AF := [0.0, 0.4, 0.85, 1.5, 2.3, 3.2, 4.2, 5.3, 6.5, 7.8, 9.2, 10.7, 12.2, 13.8, 15.4, 17.0]   # m behind the bow
const STAP := 0.3                # m sailed between two stored bow positions
const OUD := 24.0                # s, then a wave has died out

var _spoor := {}                 # id -> Array of [bow pos, direction, speed, time, distance sailed]
var _lijn := PackedVector4Array()   # x, z, strength, metres behind the bow; per boat arm +, then arm -
var _cirkel := PackedVector4Array() # x, z, radius, 1 = on


func _init() -> void:
	_lijn.resize(BOTEN * PUNTEN * 2)
	_cirkel.resize(BOTEN)


func wis() -> void:
	_spoor.clear()


## Half-width of the V per metre behind the bow; grows when the boat nears the speed of the longest
## waves on 2 m of water (samples of EigenGolf.kelvinhoek).
static func helling(v: float) -> float:
	# Boven de kritische snelheid wordt de ondiepwaterkegel weer smaller.
	# tan(asin(c/v)), begrensd rond Fr_h = 1 voor een eindig tekendomein.
	if v > 4.25:
		var c2 := 9.81 * 2.0
		var kegel := sqrt(c2 / maxf(v * v - c2, c2 / 4.0))
		return lerpf(1.17, kegel, smoothstep(4.25, 4.5, v))
	return 0.354 + 0.013 * smoothstep(2.5, 3.0, v) + 0.073 * smoothstep(3.0, 3.5, v) \
		+ 0.264 * smoothstep(3.5, 4.0, v) + 0.466 * smoothstep(4.0, 4.25, v)


func kent(id: String) -> bool:
	return _spoor.has(id)


## New position of a boat. pos = its origin (x, z), dir = where it goes, v in m/s, t in s.
func volg(id: String, pos: Vector2, dir: Vector2, v: float, t: float, voor := BOEG) -> void:
	var boeg := pos + dir * voor
	var s: Array = _spoor.get(id, [])
	if not s.is_empty() and ((s[-1][0] as Vector2).distance_to(boeg) > 8.0 or t < float(s[-1][3])):
		s = []
	if s.is_empty():
		# As if it had been sailing straight on like this, otherwise the V would have to grow first.
		for k in range(int(ceil(OUD / 0.5)), 0, -1):
			s.append([boeg - dir * v * 0.5 * k, dir, v, t - 0.5 * k, -v * 0.5 * k])
		s.append([boeg, dir, v, t, 0.0])
		_spoor[id] = s
		return
	# The last entry is the live bow; it is kept for good once the boat is STAP further (or 1 s later).
	var vast: Array = s[-2]
	var weg := float(vast[4]) + (vast[0] as Vector2).distance_to(boeg)
	s[-1] = [boeg, dir, v, t, weg]
	if weg - float(vast[4]) >= STAP or t - float(vast[3]) >= 1.0:
		s.append(s[-1])
	while s.size() > 3 and t - float(s[1][3]) > OUD:
		s.pop_front()


## Forget the boats that are gone.
func houd(ids: Array) -> void:
	for id in _spoor.keys():
		if not ids.has(id):
			_spoor.erase(id)


## Where the wave lies now that left the bow at entry e: [centre of the two arms, half-width, metres behind].
static func _plek(e: Array, t: float) -> Array:
	var d := float(e[2]) * maxf(t - float(e[3]), 0.0)
	var af := d * (1.0 - VOORUIT)
	var opzij := af * helling(float(e[2])) + 0.44 * smoothstep(0.0, 1.5, af)
	return [(e[0] as Vector2) + (e[1] as Vector2) * d * VOORUIT, opzij, af]


## One arm (kant +1 / -1) of a boat: PUNTEN points (x, z, strength, metres behind the bow).
func arm(id: String, kant: float) -> PackedVector4Array:
	var uit := PackedVector4Array()
	var s: Array = _spoor.get(id, [])
	if s.is_empty():
		uit.resize(PUNTEN)
		return uit
	var t := float(s[-1][3])
	var i := s.size() - 1
	for af: float in AF:
		var doel := float(s[-1][4]) - af / (1.0 - VOORUIT)
		while i > 0 and float(s[i - 1][4]) > doel:
			i -= 1
		var b: Array = s[i]
		var a: Array = s[maxi(i - 1, 0)]
		var f := clampf(inverse_lerp(float(a[4]), float(b[4]), doel), 0.0, 1.0) if float(b[4]) - float(a[4]) > 1e-4 else 1.0
		var e := [(a[0] as Vector2).lerp(b[0], f), (a[1] as Vector2).lerp(b[1], f).normalized(),
			lerpf(a[2], b[2], f), lerpf(a[3], b[3], f)]
		var p := _plek(e, t)
		var dir: Vector2 = e[1]
		var pt: Vector2 = p[0] + Vector2(-dir.y, dir.x) * kant * float(p[1])
		var sterk := smoothstep(0.55, 2.1, float(e[2])) * (1.0 - smoothstep(OUD - 8.0, OUD - 1.0, t - float(e[3])))
		uit.append(Vector4(pt.x, pt.y, sterk, float(p[2])))
	return uit


## Hand the lines of all boats to the water materials.
func zet(mats: Array) -> void:
	var n := 0
	for id in _spoor:
		if n >= BOTEN:
			break
		var lo := Vector2(INF, INF)
		var hi := -lo
		var top := 0.0
		for k in 2:
			var pts := arm(id, 1.0 - 2.0 * k)
			for j in PUNTEN:
				var q := pts[j]
				_lijn[(n * 2 + k) * PUNTEN + j] = q
				lo = lo.min(Vector2(q.x, q.y))
				hi = hi.max(Vector2(q.x, q.y))
				top = maxf(top, q.z)
		if top < 0.002:
			continue
		var c := (lo + hi) * 0.5
		_cirkel[n] = Vector4(c.x, c.y, lo.distance_to(hi) * 0.5 + 1.8, 1.0)
		n += 1
	for m: ShaderMaterial in mats:
		m.set_shader_parameter("u_arm_n", n)
		if n > 0:
			m.set_shader_parameter("u_arm", _lijn)
			m.set_shader_parameter("u_arm_cirkel", _cirkel)
