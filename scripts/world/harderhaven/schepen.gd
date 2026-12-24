class_name Schepen
extends RefCounted
## Eenvoudige schepen op maat: de twee afgemeerde schepen van het Scoutcentrum, binnenvaartschepen in de Lorentzhaven en woonboten.
## Plek, lengte, breedte en kleur komen uit de luchtfoto; opbouw en hoogtes zijn geschat. Assen: +X = boeg, y = 0 op het water.

static var _mats := {}


static func _m(c: Color, ruw := 0.5, metaal := 0.0) -> Material:
	var k := "%s%.2f%.1f" % [c.to_html(), ruw, metaal]
	if not _mats.has(k):
		_mats[k] = TerreinMaterialen.std(c, ruw, metaal)
	return _mats[k]


## Halve breedte op x (-1 achter .. 1 voor): stompe boeg en een ronde kont, zoals een binnenschip.
static func _vorm(x: float, l: float, b: float) -> float:
	var voor := clampf((l * 0.5 - x) / (b * 0.95), 0.0, 1.0)
	var achter := clampf((x + l * 0.5) / (b * 0.55), 0.0, 1.0)
	return b * 0.5 * pow(sin(voor * PI * 0.5), 0.6) * pow(sin(achter * PI * 0.5), 0.45)


static func romp(tb: TerreinBouwer, l: float, b: float, vrij: float, kleur: Material, dek: Material, berghout: Material) -> void:
	var xs: Array = []
	for i in 9:
		xs.append(-l * 0.5 + b * 0.55 * (1.0 - cos(i / 8.0 * PI * 0.5)))
	for i in range(1, 11):
		xs.append(l * 0.5 - b * 0.95 * (1.0 - sin(i / 10.0 * PI * 0.5)))
	xs.sort()
	var y := func(x: float) -> float: return vrij * (1.0 + 0.45 * pow(clampf((x - l * 0.22) / (l * 0.28), 0.0, 1.0), 2.0) + 0.12 * pow(clampf((-x - l * 0.3) / (l * 0.2), 0.0, 1.0), 2.0))
	for i in xs.size() - 1:
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		if x1 - x0 < 0.001:
			continue
		var b0 := _vorm(x0, l, b)
		var b1 := _vorm(x1, l, b)
		var y0: float = y.call(x0)
		var y1: float = y.call(x1)
		for z: float in [-1.0, 1.0]:
			var n := Vector3(-(b1 - b0), 0.0, (x1 - x0) * z).normalized()
			tb.vlak([Vector3(x0, -0.9, b0 * z * 0.94), Vector3(x1, -0.9, b1 * z * 0.94), Vector3(x1, y1, b1 * z), Vector3(x0, y0, b0 * z)], n, kleur)
			tb.vlak([Vector3(x0, y0 - 0.34, b0 * z + n.z * 0.05), Vector3(x1, y1 - 0.34, b1 * z + n.z * 0.05), Vector3(x1, y1 - 0.2, b1 * z + n.z * 0.05), Vector3(x0, y0 - 0.2, b0 * z + n.z * 0.05)], n, berghout)
			tb.vlak([Vector3(x0, y0 - 0.25, b0 * z * 0.97), Vector3(x1, y1 - 0.25, b1 * z * 0.97), Vector3(x1, y1, b1 * z * 0.97), Vector3(x0, y0, b0 * z * 0.97)], -n, kleur)
			tb.vlak([Vector3(x0, y0, b0 * z), Vector3(x1, y1, b1 * z), Vector3(x1, y1, b1 * z * 0.97), Vector3(x0, y0, b0 * z * 0.97)], Vector3.UP, kleur)
		tb.vlak([Vector3(x0, y0 - 0.25, -b0), Vector3(x1, y1 - 0.25, -b1), Vector3(x1, y1 - 0.25, b1), Vector3(x0, y0 - 0.25, b0)], Vector3.UP, dek)


## Doos met ramen rondom (stuurhut, roef). x0..x1 langs, halve breedte hb.
static func huis(tb: TerreinBouwer, x0: float, x1: float, y0: float, y1: float, hb: float, wand: Material, dak: Material, raam_y0: float, raam_y1: float, n: int) -> void:
	tb.doos(x0, x1, y0, y1, -hb, hb, wand)
	tb.doos(x0 - 0.12, x1 + 0.12, y1, y1 + 0.08, -hb - 0.12, hb + 0.12, dak)
	var glas := _m(Color(0.10, 0.13, 0.15), 0.06, 0.3)
	for z: float in [-1.0, 1.0]:
		for i in n:
			var s := (x1 - x0) / n
			tb.doos(x0 + s * i + s * 0.16, x0 + s * (i + 1) - s * 0.16, raam_y0, raam_y1, z * hb, z * (hb + 0.02), glas)
	if raam_y1 - raam_y0 > 0.6:
		tb.doos(x1, x1 + 0.02, raam_y0, raam_y1, -hb * 0.82, hb * 0.82, glas)
		for z: float in [-1.0, 1.0]:      # achterwand: een raam aan weerszijden van de deur
			tb.doos(x0 - 0.02, x0, raam_y0, raam_y1, z * hb * 0.34, z * hb * 0.84, glas)
		tb.doos(x0 - 0.03, x0, y0 + 0.08, raam_y1, -hb * 0.24, hb * 0.24, _m(Color(0.42, 0.27, 0.16), 0.6))


static func _reling(tb: TerreinBouwer, l: float, b: float, van: float, tot: float, y: float, m: Material) -> void:
	var n := int((tot - van) / 1.8)
	for z: float in [-1.0, 1.0]:
		var vorige := Vector3.ZERO
		for i in n + 1:
			var x := lerpf(van, tot, float(i) / n)
			var p := Vector3(x, y, z * (_vorm(x, l, b) - 0.12))
			tb.balk(p, p + Vector3.UP * 0.95, 0.035, 0.035, m, Vector3.RIGHT)
			if i > 0:
				for h: float in [0.5, 0.95]:
					tb.balk(vorige + Vector3.UP * h, p + Vector3.UP * h, 0.03, 0.03, m)
			vorige = p


## Schip aan de grote steiger: groen achterdek, witte stuurhut, lang grijs dek met luiken (foto's 2025 en 2026). 29,4 x 5,0 m.
static func groen_achterdek(l: float, b: float) -> Node3D:
	var g := Node3D.new()
	var tb := TerreinBouwer.new()
	var wit := _m(Color(0.80, 0.81, 0.80), 0.45)
	var groen := _m(Color(0.27, 0.58, 0.47), 0.7)
	var grijs := _m(Color(0.42, 0.44, 0.45), 0.8)
	var licht := _m(Color(0.62, 0.64, 0.64), 0.75)
	var zwart := _m(Color(0.05, 0.055, 0.06), 0.5)
	romp(tb, l, b, 1.15, zwart, licht, wit)
	var a := -l * 0.5
	tb.doos(a + 1.1, a + 5.4, 0.92, 0.98, -b * 0.40, b * 0.40, groen)
	huis(tb, a + 5.6, a + 8.4, 0.9, 3.15, b * 0.36, wit, wit, 1.95, 2.75, 3)
	huis(tb, a + 8.6, a + 13.4, 0.9, 1.75, b * 0.37, grijs, grijs, 1.15, 1.5, 4)
	huis(tb, a + 13.8, a + 24.6, 0.9, 1.65, b * 0.36, licht, licht, 1.08, 1.42, 7)
	for x: float in [a + 16.0, a + 19.5]:
		tb.doos(x, x + 1.5, 1.72, 1.92, -0.6, 0.6, grijs)
	_bijboot(tb, Vector3(a + 22.4, 1.95, -0.6), _m(Color(0.85, 0.27, 0.06), 0.6), grijs)
	tb.doos(a + 25.2, a + 27.2, 1.0, 1.5, -1.0, 1.0, _m(Color(0.32, 0.19, 0.13), 0.7))
	tb.buis(Vector3(a + 7.2, 3.2, 0.0), Vector3(a + 7.2, 6.4, 0.0), 0.05, 0.03, wit, 8)
	tb.buis(Vector3(a + 27.6, 1.2, 0.0), Vector3(a + 27.6, 4.6, 0.0), 0.05, 0.03, wit, 8)
	_reling(tb, l, b, a + 1.2, a + 5.6, 1.1, wit)
	_reling(tb, l, b, a + 13.5, a + 27.5, 1.05, wit)
	tb.klaar(g)
	return g


## Oranje bijbootje op het dek: ronde drijvers met een puntige voorkant.
static func _bijboot(tb: TerreinBouwer, c: Vector3, oranje: Material, binnen: Material) -> void:
	for z: float in [-0.55, 0.55]:
		tb.buis(c + Vector3(-1.2, 0.0, z), c + Vector3(0.55, 0.0, z), 0.2, 0.2, oranje, 10)
		tb.buis(c + Vector3(0.55, 0.0, z), c + Vector3(1.2, 0.08, 0.0), 0.2, 0.17, oranje, 10)
	tb.doos(c.x - 1.05, c.x + 0.75, c.y - 0.12, c.y - 0.06, c.z - 0.5, c.z + 0.5, binnen)
	tb.doos(c.x - 1.15, c.x - 1.05, c.y - 0.15, c.y + 0.25, c.z - 0.42, c.z + 0.42, binnen)
	tb.doos(c.x - 0.35, c.x - 0.1, c.y + 0.05, c.y + 0.1, c.z - 0.5, c.z + 0.5, binnen)


## Schip aan de derde steiger: lichte opbouw achter, dekzeilen over het ruim. 21,5 x 4,2 m.
static func met_dekzeil(l: float, b: float) -> Node3D:
	var g := Node3D.new()
	var tb := TerreinBouwer.new()
	var wit := _m(Color(0.80, 0.79, 0.74), 0.5)
	var blauw := _m(Color(0.27, 0.38, 0.46), 0.85)
	romp(tb, l, b, 1.0, _m(Color(0.07, 0.10, 0.14), 0.5), _m(Color(0.45, 0.42, 0.38), 0.8), wit)
	var a := -l * 0.5
	huis(tb, a + 1.6, a + 3.8, 0.75, 1.5, b * 0.33, wit, wit, 1.0, 1.35, 2)
	huis(tb, a + 4.2, a + 6.4, 0.75, 2.8, b * 0.35, wit, wit, 1.75, 2.45, 3)
	tb.doos(a + 6.8, a + 17.8, 0.75, 1.35, -b * 0.36, b * 0.36, blauw)
	for z: float in [-1.0, 1.0]:      # zeil met een nok
		tb.vlak([Vector3(a + 6.8, 1.35, z * b * 0.37), Vector3(a + 17.8, 1.35, z * b * 0.37), Vector3(a + 17.8, 2.0, 0.0), Vector3(a + 6.8, 2.0, 0.0)], Vector3(0, 0.9, z * 0.4).normalized(), blauw)
	for x: float in [a + 6.8, a + 17.8]:
		tb.vlak([Vector3(x, 1.35, -b * 0.37), Vector3(x, 1.35, b * 0.37), Vector3(x, 2.0, 0.0)], Vector3(signf(x - a - 10.0), 0, 0), blauw)
	tb.buis(Vector3(a + 18.6, 0.8, 0.0), Vector3(a + 18.6, 8.5, 0.0), 0.10, 0.06, _m(Color(0.35, 0.20, 0.09), 0.5), 10)
	_reling(tb, l, b, a + 1.4, a + 6.4, 0.9, wit)
	tb.klaar(g)
	return g


## Binnenvaartschip in de Lorentzhaven: laag ruim met luiken en een stuurhut achter.
static func binnenvaart(l: float, b: float, kl: Color) -> Node3D:
	var g := Node3D.new()
	var tb := TerreinBouwer.new()
	var wit := _m(Color(0.80, 0.80, 0.77), 0.5)
	romp(tb, l, b, 1.5, _m(Color(0.06, 0.07, 0.09), 0.55), _m(Color(0.33, 0.20, 0.15), 0.8), wit)
	var a := -l * 0.5
	if l > 40.0:
		huis(tb, a + 2.0, a + 7.5, 1.2, 2.9, b * 0.40, wit, wit, 1.8, 2.45, 4)
		huis(tb, a + 4.6, a + 7.6, 2.9, 5.0, b * 0.27, wit, wit, 3.7, 4.7, 3)
		tb.doos(a + 9.0, l * 0.5 - b * 1.15, 1.2, 2.5, -b * 0.41, b * 0.41, _m(kl.lerp(Color(0.5, 0.5, 0.5), 0.3), 0.7))
		for i in int((l - 12.0) / 5.0):
			tb.doos(a + 9.2 + i * 5.0, a + 9.3 + i * 5.0, 2.5, 2.62, -b * 0.41, b * 0.41, _m(Color(0.3, 0.3, 0.3), 0.7))
	else:
		huis(tb, a + 2.0, a + 6.5, 1.2, 3.6, b * 0.32, wit, wit, 2.3, 3.2, 3)
		tb.doos(a + 8.0, l * 0.5 - b * 1.1, 1.2, 1.9, -b * 0.38, b * 0.38, _m(kl, 0.7))
	tb.klaar(g)
	return g


## Woonboot: betonnen bak, een verdieping met ramen en een licht hellend dak in de kleur van de foto.
static func woonboot(l: float, b: float, kl: Color) -> Node3D:
	var g := Node3D.new()
	var tb := TerreinBouwer.new()
	var hl := l * 0.5
	var hb := b * 0.5
	var dak := _m(kl.srgb_to_linear().linear_to_srgb(), 0.85)
	var wand := _m([Color(0.72, 0.71, 0.66), Color(0.24, 0.28, 0.25), Color(0.42, 0.30, 0.20), Color(0.55, 0.57, 0.58)][int(l * 7.0) % 4], 0.7)
	tb.doos(-hl, hl, -0.7, 0.45, -hb, hb, _m(Color(0.40, 0.40, 0.39), 0.9))
	huis(tb, -hl + 0.5, hl - 0.5, 0.45, 3.0, hb - 0.55, wand, dak, 1.25, 2.45, maxi(4, int(l / 2.6)))
	for z: float in [-1.0, 1.0]:
		tb.vlak([Vector3(-hl + 0.1, 3.05, z * (hb - 0.1)), Vector3(hl - 0.1, 3.05, z * (hb - 0.1)), Vector3(hl - 0.1, 3.6, 0.0), Vector3(-hl + 0.1, 3.6, 0.0)], Vector3(0, 1, z * 0.12).normalized(), dak)
	for x: float in [-1.0, 1.0]:
		tb.vlak([Vector3(x * (hl - 0.12), 3.05, -hb + 0.1), Vector3(x * (hl - 0.12), 3.05, hb - 0.1), Vector3(x * (hl - 0.12), 3.6, 0.0)], Vector3(x, 0, 0), wand)
	tb.klaar(g)
	return g


## Zwart werkponton met banden langs de rand.
static func ponton(l: float, b: float) -> Node3D:
	var g := Node3D.new()
	var tb := TerreinBouwer.new()
	var zwart := _m(Color(0.055, 0.06, 0.065), 0.75)
	tb.doos(-l * 0.5, l * 0.5, -0.5, 0.42, -b * 0.5, b * 0.5, zwart)
	tb.doos(-l * 0.5 + 0.1, l * 0.5 - 0.1, 0.42, 0.45, -b * 0.5 + 0.1, b * 0.5 - 0.1, _m(Color(0.16, 0.17, 0.17), 0.95))
	for i in 6:
		for z: float in [-1.0, 1.0]:
			var x := lerpf(-l * 0.45, l * 0.45, i / 5.0)
			tb.buis(Vector3(x, 0.05, z * b * 0.5), Vector3(x, 0.05, z * (b * 0.5 + 0.18)), 0.3, 0.3, _m(Color(0.03, 0.03, 0.03), 0.95), 10)
	tb.doos(-0.8, 0.8, 0.45, 0.95, -0.3, 0.3, _m(Color(0.35, 0.25, 0.17), 0.9))
	tb.klaar(g)
	return g
