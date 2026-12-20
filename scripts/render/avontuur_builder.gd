class_name AvontuurBuilder
extends RefCounted
## Avontuur, het wachtschip van Maasgroep 18, naar de foto's: lange donkerrode romp met een volle, bijna halfronde kop en kont, zwart-gele
## berghoutstreep, brede zwarte voorsteven, lange crème roef met patrijspoorten, bruine stuurhut met wit dak, roef achter en groot roer.
## Assen: +X = boeg, +Y = omhoog (0 = waterlijn), +Z = stuurboord. Romp en opbouw staan hier; mast, ankers,
## dekspullen, letters en vlag in AvontuurUitrusting.

const LEN := MaasgroepSite.WACHT_LEN
const BEAM := MaasgroepSite.WACHT_BEAM
const ROEF := [-4.6, 7.0]        # lange roef (x)
const ROEF_B := 1.72             # halve breedte
const ROEF_TOP := 1.98
const HUT := [-7.75, -5.35]      # stuurhut (x)
const HUT_B := 1.28
const HUT_TOP := 3.22
const RAAM_Y := 2.02             # onderkant van het bruine deel met ramen
const ACHTER := [-11.45, -7.75]  # roef achter (x)
const ACHTER_TOP := 2.16

var g := Node3D.new()
var b := TerreinBouwer.new()
var tm: TerreinMaterialen
var fijn := true
var v: BouwVormen
var m := {}


func build(mat: TerreinMaterialen) -> Node3D:
	g.name = "Avontuur"
	tm = mat
	fijn = Grafisch.wil("detail")
	b.facet = tm.facetten()
	v = BouwVormen.new(b, tm.m.rubber, fijn)
	_materialen()
	_romp()
	_dek()
	_roef()
	_achterroef()
	_stuurhut()
	AvontuurUitrusting.new(self).bouw()
	b.klaar(g)
	return g


func _materialen() -> void:
	var lak := BinkBuilder._lak
	m.rood = lak.call(Color(0.285, 0.035, 0.05), 0.42, 0.35)
	m.naad = lak.call(Color(0.13, 0.015, 0.022), 0.7)
	m.geel = lak.call(Color(0.86, 0.64, 0.06), 0.5, 0.2)
	m.zwart = lak.call(Color(0.035, 0.035, 0.04), 0.6)
	m.creme = lak.call(Color(0.84, 0.71, 0.49), 0.6, 0.1)
	m.dak = lak.call(Color(0.78, 0.64, 0.41), 0.85)
	m.dek = lak.call(Color(0.13, 0.14, 0.155), 0.9)
	m.bruin = lak.call(Color(0.17, 0.095, 0.085), 0.5, 0.2)
	m.binnen = lak.call(Color(0.42, 0.27, 0.17), 0.7)
	m.wit = lak.call(Color(0.82, 0.82, 0.79), 0.5)
	m.oranje = lak.call(Color(0.92, 0.20, 0.04), 0.6)
	m.touw = lak.call(Color(0.62, 0.54, 0.38), 0.95)
	# de kop ligt altijd van de zon af: een beetje eigen licht (weerschijn van het water) houdt de vorm zichtbaar
	for k: String in ["rood", "geel", "zwart", "creme"]:
		var mat: StandardMaterial3D = m[k]
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.16
	m.koper = TerreinMaterialen.std(Color(0.36, 0.20, 0.13), 0.45, 0.5)
	var r: StandardMaterial3D = lak.call(Color(0.10, 0.14, 0.15, 0.38), 0.04)
	r.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	r.metallic_specular = 0.8
	m.ruit = r


# ================================================================ lijnen van de romp (s: 0 = achter, 1 = boeg)
static func s_van(x: float) -> float:
	return clampf((x + LEN * 0.5) / LEN, 0.0, 1.0)


## Halve breedte aan de reling: lang recht middenstuk; kop en kont ronden pas in de laatste meters, bijna als een halve cirkel.
const KOP := 0.112        # deel van de lengte waarin de boeg rond loopt
const KONT := 0.105


static func breed(s: float) -> float:
	var f := 1.0 - 0.05 * smoothstep(0.66, 1.0 - KOP, s) - 0.05 * smoothstep(0.34, KONT, s)
	var t := maxf((s - 1.0 + KOP) / KOP, (KONT - s) / KONT)
	if t > 0.0:
		f *= pow(maxf(1.0 - pow(t, 2.15), 0.0), 0.47)
	return maxf(BEAM * 0.5 * f, 0.05)


## s waar de halve breedte aan de reling `w` is, in de kop (voor) of de kont.
static func s_bij(w: float, voor: bool) -> float:
	var t := pow(1.0 - pow(minf(w / (BEAM * 0.5 * 0.95), 1.0), 1.0 / 0.47), 1.0 / 2.15)
	return 1.0 - KOP + KOP * t if voor else KONT - KONT * t


## Hoogte van de reling.
static func reling(s: float) -> float:
	return 0.98 + 1.36 * pow(maxf(s - 0.38, 0.0) / 0.62, 2.1) + 0.50 * pow(maxf(0.35 - s, 0.0) / 0.35, 2.0)


static func dek(s: float) -> float:
	return reling(s) - 0.20 - 0.28 * smoothstep(0.76, 0.95, s)


static func kiel(_s: float) -> float:
	return -0.95


static func huid(s: float, y: float, zij: float) -> Vector3:
	var val := clampf((reling(s) - y) / (reling(s) - kiel(s)), 0.0, 1.0)
	var voor := smoothstep(0.72, 1.0, s)
	var achter := smoothstep(0.26, 0.0, s)
	var n := lerpf(lerpf(7.0, 2.9, voor), 1.75, achter)      # voor vol tot onderaan, achter onder water ingesnoerd
	var z := breed(s) * pow(maxf(1.0 - pow(val, n), 0.0), 1.0 / n)
	var x := -LEN * 0.5 + LEN * s - 0.55 * pow(val, 1.3) * smoothstep(0.84, 1.0, s) + 0.25 * val * achter
	return Vector3(x, y, z * zij)


static func huid_n(s: float, y: float, zij: float) -> Vector3:
	var s0 := maxf(s - 0.004, 0.0)
	var s1 := minf(s + 0.004, 1.0)
	var y0 := clampf(y - 0.015, kiel(s) + 0.004, reling(s) - 0.03)
	var n := (huid(s1, y, zij) - huid(s0, y, zij)).cross(huid(s, y0 + 0.028, zij) - huid(s, y0, zij)).normalized()
	var uit := Vector3(1.0 if s > 0.97 else (-1.0 if s < 0.03 else 0.0), 0.0, zij)
	return n if n.dot(uit) >= 0.0 else -n


## Bovenkant van het berghout: voor en achter vlak onder de reling, midscheeps een stuk lager.
static func lijn(s: float) -> float:
	var mid := smoothstep(0.0, 0.22, s) * smoothstep(1.0, 0.80, s)
	return reling(s) - lerpf(0.30, 0.50, mid)


static func _grens(k: int, s: float) -> float:
	var eind := maxf(smoothstep(0.66, 0.80, s), smoothstep(0.30, 0.18, s))      # midscheeps is de streep helemaal geel
	match k:
		0: return reling(s)
		1: return reling(s) - 0.07
		2: return lijn(s)
		3: return lijn(s) - 0.10
		4: return lijn(s) - 0.10 - lerpf(0.001, 0.06, eind)
		5: return lijn(s) - 0.17 - lerpf(0.001, 0.06, eind)
		6: return 0.07
	return kiel(s)


static func _s_op(i: int, n: int) -> float:
	return 0.5 - 0.5 * cos(PI * float(i) / n)


func _romp() -> void:
	var kleur := [m.zwart, m.rood, m.geel, m.zwart, m.geel, m.rood, m.zwart]
	var rijen := [1, 4, 2, 1, 2, 4, 7]
	var nx := 96 if fijn else 44
	for zij: float in [-1.0, 1.0]:
		for k in 7:
			for j: int in rijen[k]:
				var net := []
				var nor := []
				for f: float in [float(j) / rijen[k], float(j + 1) / rijen[k]]:
					var rij := PackedVector3Array()
					var rn := PackedVector3Array()
					var bol := 0.0      # het berghout steekt iets uit
					if (k == 2 and f > 0.0) or k == 3 or (k == 4 and f < 1.0):
						bol = 0.05
					for i in nx + 1:
						var s := _s_op(i, nx)
						var y := lerpf(_grens(k, s), _grens(k + 1, s), f)
						var n := huid_n(s, y, zij)
						rij.append(huid(s, y, zij) + n * bol)
						if k == 2 and f == 0.0:
							n = (n + Vector3.UP * 0.9).normalized()
						elif k == 4 and f == 1.0:
							n = (n - Vector3.UP * 0.9).normalized()
						rn.append(n)
					net.append(rij)
					nor.append(rn)
				for i in nx:
					var nn := [nor[0][i], nor[0][i + 1], nor[1][i + 1], nor[1][i]]
					b._vlak([net[0][i], net[0][i + 1], net[1][i + 1], net[1][i]], (nn[0] + nn[2]).normalized(), kleur[k], nn)
	_stevens()
	_klossen()
	if fijn:
		_naden()


## Strook over de romp langs een rij s-waarden, van y0(s) tot y1(s), `op` meter boven de huid.
func _strook(ss: Array, zij: float, y0: Callable, y1: Callable, op: float, mat: Material) -> void:
	for i in ss.size() - 1:
		var p := []
		var nn := []
		for q: Array in [[ss[i], y0], [ss[i + 1], y0], [ss[i + 1], y1], [ss[i], y1]]:
			var s: float = q[0]
			var y: float = (q[1] as Callable).call(s)
			var n := huid_n(s, y, zij)
			nn.append(n)
			p.append(huid(s, y, zij) + n * op)
		b._vlak(p, (nn[0] + nn[1] + nn[2] + nn[3]).normalized(), mat, nn)


## Brede zwarte voorsteven, tot boven de reling, en een zwarte achtersteven.
func _stevens() -> void:
	for voor: bool in [true, false]:
		var s := 1.0 if voor else 0.0
		var top := reling(s) + (0.20 if voor else 0.02)
		var r := 1.0 if voor else -1.0
		var vorig := Vector3.ZERO
		for k in 10:
			var y := lerpf(-0.85, top, k / 9.0)
			var p := Vector3(huid(s, minf(y, reling(s)), 1.0).x + r * 0.04, y, 0.0)
			if k > 0:
				b.balk(vorig, p, 0.23 if voor else 0.15, 0.16, m.zwart, Vector3.RIGHT)
			vorig = p


## Gele klossen naast de voorsteven, waar het berghout eindigt; achter een geel halfrond vlak naast het roer.
func _klossen() -> void:
	for zij: float in [-1.0, 1.0]:
		for voor: bool in [true, false]:
			var ss := []
			for i in 9:
				ss.append(s_bij(lerpf(0.02, 0.80, i / 8.0), voor))
			var boven := func(s: float) -> float: return lijn(s) + 0.045
			var onder := func(s: float) -> float: return lijn(s) - 0.265
			_strook(ss, zij, boven, onder, 0.10, m.geel)
			for i in 8:
				for rand_: Array in [[boven, Vector3.UP], [onder, Vector3.DOWN]]:
					var p := []
					for q: Array in [[ss[i], 0.0], [ss[i + 1], 0.0], [ss[i + 1], 0.10], [ss[i], 0.10]]:
						var y: float = (rand_[0] as Callable).call(q[0])
						p.append(huid(q[0], y, zij) + huid_n(q[0], y, zij) * float(q[1]))
					b._vlak(p, rand_[1], m.geel)
			var e: float = ss[8]
			var ya: float = boven.call(e)
			var yb: float = onder.call(e)
			var na := huid_n(e, ya, zij)
			var nb := huid_n(e, yb, zij)
			b._vlak([huid(e, ya, zij), huid(e, ya, zij) + na * 0.10, huid(e, yb, zij) + nb * 0.10, huid(e, yb, zij)], Vector3(-1.0 if voor else 1.0, 0, zij).normalized(), m.geel)
		# halfrond vlak op de kont
		var half := []
		for i in 13:
			half.append(s_bij(lerpf(0.02, 1.15, i / 12.0), false))
		var s_eind: float = half[12]
		_strook(half, zij, func(s: float) -> float: return lijn(s) - 0.20,
			func(s: float) -> float: return lijn(s) - 0.20 - 0.50 * sqrt(maxf(1.0 - pow(breed(s) / breed(s_eind), 2.0), 0.0)), 0.006, m.geel)


## Overlappende huidplaten: dunne donkere naden die met de streep meelopen.
func _naden() -> void:
	var ss := []
	for i in 61:
		ss.append(_s_op(i, 60))
	for zij: float in [-1.0, 1.0]:
		for f: float in [0.34, 0.68]:
			var y0 := func(s: float) -> float: return lerpf(_grens(5, s), 0.07, f)
			var y1 := func(s: float) -> float: return lerpf(_grens(5, s), 0.07, f) - 0.011
			_strook(ss, zij, y0, y1, 0.004, m.naad)


## Punt op de reling, `inw` meter naar binnen.
static func rand(s: float, inw: float, zij: float) -> Vector3:
	var p := huid(s, reling(s), zij)
	var n := huid_n(s, reling(s) - 0.02, zij)
	n.y = 0.0
	p -= n.normalized() * inw
	p.z = zij * maxf(p.z * zij, 0.0)
	return p


func _dek() -> void:
	var nx := 96 if fijn else 44
	for i in nx:
		var s0 := _s_op(i, nx)
		var s1 := _s_op(i + 1, nx)
		for zij: float in [-1.0, 1.0]:
			var u0 := rand(s0, 0.0, zij)
			var u1 := rand(s1, 0.0, zij)
			var i0 := rand(s0, 0.11, zij)
			var i1 := rand(s1, 0.11, zij)
			var op := Vector3(0, 0.03, 0)
			b._vlak([u0 + op, u1 + op, i1 + op, i0 + op], Vector3.UP, m.zwart)
			b.buis(u0 + op * 0.2, u1 + op * 0.2, 0.034, 0.034, m.zwart, 8 if fijn else 5)
			var d0 := Vector3(i0.x, dek(s0), i0.z)
			var d1 := Vector3(i1.x, dek(s1), i1.z)
			b._vlak([i0 + op, i1 + op, d1, d0], Vector3(0, 0, -zij), m.rood)
			b._vlak([d0, d1, Vector3(d1.x, d1.y, 0), Vector3(d0.x, d0.y, 0)], Vector3.UP, m.dek)


# ================================================================ roef
## Licht bol dak tussen x0 en x1 met een donkere rand.
func _bol_dak(x0: float, x1: float, half: float, y: float, bol: float, mat: Material) -> void:
	var n := 12 if fijn else 6
	for j in n:
		var a := -1.0 + 2.0 * j / n
		var c := -1.0 + 2.0 * (j + 1) / n
		var ya := y + bol * (1.0 - a * a)
		var yc := y + bol * (1.0 - c * c)
		var na := Vector3(0, 1, 2.0 * bol * a / half).normalized()
		var nc := Vector3(0, 1, 2.0 * bol * c / half).normalized()
		b._vlak([Vector3(x0, ya, a * half), Vector3(x1, ya, a * half), Vector3(x1, yc, c * half), Vector3(x0, yc, c * half)], Vector3.UP, mat, [na, na, nc, nc])
		for x: float in [x0, x1]:
			b._vlak([Vector3(x, y - 0.06, a * half), Vector3(x, ya, a * half), Vector3(x, yc, c * half), Vector3(x, y - 0.06, c * half)], Vector3(signf(x - x0 - 0.01), 0, 0), mat)


func _patrijspoort(x: float, y: float, z: float, zij: float) -> void:
	var c := Vector3(x, y, z)
	var n := Vector3(0, 0, zij)
	b.buis(c, c + n * 0.012, 0.165, 0.165, tm.m.glasdicht, 24 if fijn else 12)
	v.ring(c + n * 0.012, n, 0.17, 0.026, m.koper, 24 if fijn else 12)
	if fijn:
		for k in 6:
			var h := TAU * k / 6.0
			var p := c + Vector3(cos(h), sin(h), 0) * 0.185
			b.buis(p, p + n * 0.035, 0.010, 0.010, m.koper, 6)


func _roef() -> void:
	var x0: float = ROEF[0]
	var x1: float = ROEF[1]
	b.doos(x0, x1, 0.6, ROEF_TOP, -ROEF_B, ROEF_B, m.creme)
	for x: float in [x0, x1]:
		for zij: float in [-1.0, 1.0]:
			b.buis(Vector3(x, 0.6, zij * ROEF_B), Vector3(x, ROEF_TOP, zij * ROEF_B), 0.035, 0.035, m.creme, 10)
	_bol_dak(x0 - 0.05, x1 + 0.06, ROEF_B + 0.06, ROEF_TOP, 0.09, m.dak)
	for zij: float in [-1.0, 1.0]:
		b.balk(Vector3(x0 - 0.05, ROEF_TOP - 0.02, zij * (ROEF_B + 0.03)), Vector3(x1 + 0.06, ROEF_TOP - 0.02, zij * (ROEF_B + 0.03)), 0.06, 0.06, m.koper)
		for k in 8:
			_patrijspoort(-3.8 + 1.42 * k, 1.56, zij * ROEF_B, zij)
	for x: float in [x0 - 0.02, x1 + 0.03]:
		b.balk(Vector3(x, ROEF_TOP - 0.02, -ROEF_B - 0.06), Vector3(x, ROEF_TOP - 0.02, ROEF_B + 0.06), 0.06, 0.06, m.koper)
	# voorkant: deur met schuifkap, en een raampje
	b.doos(x1, x1 + 0.03, 1.18, 1.90, -1.15, -0.45, m.bruin)
	b.doos(x1 + 0.03, x1 + 0.045, 1.24, 1.84, -0.81, -0.79, tm.m.rubber)
	b.doos(6.15, x1 + 0.12, 2.03, 2.14, -1.20, -0.40, m.bruin)
	b.doos(x1, x1 + 0.02, 1.45, 1.80, 0.55, 1.15, tm.m.glasdicht)
	# koekoek met twee donkere ruiten
	b.doos(2.0, 3.3, 2.0, 2.20, -0.62, 0.62, m.bruin)
	for zij: float in [-1.0, 1.0]:
		var n := Vector3(0, 1, zij * 0.28).normalized()
		var c := Vector3(2.65, 2.27, zij * 0.33)
		b.balk_as(c, Vector3(0.66, 0, 0), n.cross(Vector3.RIGHT) * 0.345, n * 0.022, m.bruin)
		b.balk_as(c + n * 0.024, Vector3(0.56, 0, 0), n.cross(Vector3.RIGHT) * 0.26, n * 0.004, tm.m.zonnepaneel)


## Halve breedte van de roef achter, f = 0 (voor) .. 1 (achter).
static func _achter_b(f: float) -> float:
	return 1.66 * pow(maxf(1.0 - pow(f, 5.5), 0.0), 0.42)


## Omtrek van de roef achter: volgt het ronde achterschip. t = 0 (voor) .. 1 (hartlijn achter).
func _achter_pt(t: float, zij: float) -> Vector2:
	var h := sin(t * PI * 0.5)
	var x: float = lerpf(ACHTER[1], ACHTER[0], smoothstep(0.0, 1.0, t) * 0.25 + 0.75 * h)
	var f := clampf((ACHTER[1] - x) / (ACHTER[1] - ACHTER[0]), 0.0, 1.0)
	return Vector2(x, zij * _achter_b(f))


func _achterroef() -> void:
	var n := 26 if fijn else 12
	for zij: float in [-1.0, 1.0]:
		for i in n:
			var p := _achter_pt(float(i) / n, zij)
			var q := _achter_pt(float(i + 1) / n, zij)
			var nn := []
			for t: float in [float(i) / n, float(i + 1) / n]:
				var r := (_achter_pt(minf(t + 0.01, 1.0), zij) - _achter_pt(maxf(t - 0.01, 0.0), zij)).normalized()
				nn.append(Vector3(-absf(r.y), 0, zij * absf(r.x)))
			b._vlak([Vector3(p.x, 0.8, p.y), Vector3(q.x, 0.8, q.y), Vector3(q.x, ACHTER_TOP, q.y), Vector3(p.x, ACHTER_TOP, p.y)], (nn[0] + nn[1]).normalized(), m.creme, [nn[0], nn[1], nn[1], nn[0]])
			b._vlak([Vector3(p.x, ACHTER_TOP + 0.03, p.y), Vector3(q.x, ACHTER_TOP + 0.03, q.y), Vector3(q.x, ACHTER_TOP + 0.07, 0), Vector3(p.x, ACHTER_TOP + 0.07, 0)], Vector3.UP, m.dak)
			b.buis(Vector3(p.x, ACHTER_TOP, p.y), Vector3(q.x, ACHTER_TOP, q.y), 0.04, 0.04, m.creme, 8)
		# drie ramen per kant, in rubber
		for x: float in [-10.25, -9.35, -8.45]:
			var op := func(p: Vector2, uit: float) -> Vector3:
				var f := clampf((float(ACHTER[1]) - p.x) / (float(ACHTER[1]) - float(ACHTER[0])), 0.0, 1.0)
				return Vector3(p.x, p.y, zij * (_achter_b(f) + uit))
			var vorm := v.rond([Vector2(x - 0.27, 1.58), Vector2(x + 0.27, 1.58), Vector2(x + 0.27, 1.94), Vector2(x - 0.27, 1.94)], 0.09)
			v.lijst(vorm, op, Vector3(0, 0, zij), 0.04, 0.02)
			v.schijf(vorm, op, Vector3(0, 0, zij), 0.008, tm.m.glasdicht)


# ================================================================ stuurhut
func _stuurhut() -> void:
	var x0: float = HUT[0]
	var x1: float = HUT[1]
	const D := 0.04
	# onderkant: rode opbouw, hol, met een vloer
	b.doos(x0, x1, 1.10, 1.14, -HUT_B, HUT_B, m.binnen)
	for zij: float in [-1.0, 1.0]:
		b.doos(x0, x1, 0.75, RAAM_Y, zij * (HUT_B - D), zij * HUT_B, m.rood)
		b.buis(Vector3(x1, 0.75, zij * HUT_B), Vector3(x1, RAAM_Y, zij * HUT_B), 0.03, 0.03, m.rood, 8)
	for x: float in [x0 + D * 0.5, x1 - D * 0.5]:
		b.doos(x - D * 0.5, x + D * 0.5, 0.75, RAAM_Y, -HUT_B + D, HUT_B - D, m.rood)
	b.doos(x1, x1 + 0.025, 1.10, 1.92, -0.35, 0.35, m.rood)
	b.buis(Vector3(x1, 1.62, 0.62), Vector3(x1 + 0.05, 1.62, 0.62), 0.085, 0.085, tm.m.rubber, 16)
	# bruine bovenkant met afgeronde ramen: drie voor, twee opzij (voorste in de deur), drie achter
	const Y1 := HUT_TOP
	var br := 2.0 * HUT_B / 3.0
	for k in 3:
		var z0 := -HUT_B + br * k
		var paneel := [Vector2(z0, RAAM_Y), Vector2(z0 + br, RAAM_Y), Vector2(z0 + br, Y1), Vector2(z0, Y1)]
		var raam := v.rond([Vector2(z0 + 0.10, RAAM_Y + 0.16), Vector2(z0 + br - 0.10, RAAM_Y + 0.16), Vector2(z0 + br - 0.10, Y1 - 0.13), Vector2(z0 + 0.10, Y1 - 0.13)], 0.10)
		for r: float in [1.0, -1.0]:
			var x := x1 if r > 0.0 else x0
			v.wand(paneel, raam, func(p: Vector2, uit: float) -> Vector3: return Vector3(x + r * uit, p.y, p.x), Vector3(r, 0, 0), m.bruin, m.binnen, m.ruit)
	for zij: float in [-1.0, 1.0]:
		var op := func(p: Vector2, uit: float) -> Vector3: return Vector3(p.x, p.y, zij * (HUT_B + uit))
		var n := Vector3(0, 0, zij)
		for deel: Array in [[x0, -6.72], [-6.72, -5.95], [-5.95, x1]]:
			var a: float = deel[0]
			var c: float = deel[1]
			v.wand([Vector2(a, RAAM_Y), Vector2(c, RAAM_Y), Vector2(c, Y1), Vector2(a, Y1)],
				v.rond([Vector2(a + 0.10, RAAM_Y + 0.16), Vector2(c - 0.10, RAAM_Y + 0.16), Vector2(c - 0.10, Y1 - 0.13), Vector2(a + 0.10, Y1 - 0.13)], 0.10), op, n, m.bruin, m.binnen, m.ruit)
		for x: float in [x0, x1]:
			b.buis(Vector3(x, RAAM_Y, zij * HUT_B), Vector3(x, Y1, zij * HUT_B), 0.03, 0.03, m.bruin, 8)
		# deur in het midden: lijst, onderpaneel, klink
		for x: float in [-6.72, -5.95]:
			b.doos(x - 0.025, x + 0.025, 1.05, Y1 - 0.02, zij * HUT_B, zij * (HUT_B + 0.03), m.bruin)
		b.doos(-6.69, -5.98, 1.08, RAAM_Y, zij * HUT_B, zij * (HUT_B + 0.018), m.bruin)
		b.buis(Vector3(-6.60, 1.98, zij * (HUT_B + 0.05)), Vector3(-6.48, 1.98, zij * (HUT_B + 0.05)), 0.012, 0.012, tm.m.rvs, 8)
	b.doos(x1, x1 + 0.03, RAAM_Y - 0.03, RAAM_Y + 0.02, -HUT_B - 0.02, HUT_B + 0.02, m.bruin)
	# wit dak met overstek, twee zonnepanelen
	b.doos(x0 - 0.16, x1 + 0.20, Y1, Y1 + 0.035, -HUT_B - 0.17, HUT_B + 0.17, m.bruin)
	_bol_dak(x0 - 0.18, x1 + 0.22, HUT_B + 0.19, Y1 + 0.095, 0.05, m.wit)
	for zij: float in [-1.0, 1.0]:
		b.doos(x0 - 0.18, x1 + 0.22, Y1 + 0.035, Y1 + 0.10, zij * (HUT_B + 0.17), zij * (HUT_B + 0.19), m.wit)
		b.doos(-6.40, -5.35, Y1 + 0.17, Y1 + 0.20, zij * 0.06, zij * 1.12, tm.m.zonnepaneel)
		for z: float in [0.06, 1.12]:
			b.doos(-6.42, -5.33, Y1 + 0.13, Y1 + 0.205, zij * z - 0.015, zij * z + 0.015, tm.m.zink)
	# stuurstand
	b.doos(-5.95, x1 - D, 1.14, 2.06, -0.75, 0.75, m.binnen)
	var mid := Vector3(-6.12, 2.06, 0.0)
	v.ring(mid, Vector3.RIGHT, 0.36, 0.02, tm.m.bord)
	for k in 8:
		var r := Vector3(0, cos(TAU * k / 8.0), sin(TAU * k / 8.0))
		b.buis(mid, mid + r * 0.46, 0.014, 0.018, tm.m.bord, 6)
