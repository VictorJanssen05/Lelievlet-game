class_name Aquaduct
extends RefCounted
## Aquaduct Veluwemeer: het water loopt in een bak van 19 m breed en 3 m diep over de N302 heen. De tunnelbak (weg, keermuren,
## middenrail, verhoogd pad) en het fietsviaduct ernaast zijn hier gemaakt; grond en water laten LakeData.droog en de shaders daar weg.
## Vorm uit de BGT en de luchtfoto, hoogtes van de weg uit de AHN. Botsing alleen op de betonnen wanden van de vaargoot.

const R := Vector2(0.8194, 0.5733)        # richting van de weg, naar Harderwijk
const E := Vector2(-0.725, 0.6887)        # richting van de vaargoot
const NW := Vector2(-135.45, 543.15)      # midden van de rand van de tunnelbak, aan de kant van de polder
const ZO := Vector2(-114.3, 557.95)       # en aan de kant van Harderwijk
const LANG_NW := 225.0
const LANG_ZO := 260.0
const HALF := 12.9                         # halve breedte langs E, tot de binnenkant van de keermuur
const WAND_H := 1.65                       # m boven het water, bovenkant beton (AHN)
## Hoogte van de weg (m boven het water) op afstand van het midden, langs R (AHN). Buiten de lijst: gelijk met het land.
const PROFIEL := [[-246.0, 0.85], [-220.0, 0.0], [-20.0, -7.75], [0.0, -8.1], [18.0, -8.15], [40.0, -7.9], [260.0, 0.3], [285.0, 0.9]]
const PAD := [[-246.0, 0.95], [-160.0, -1.0], [-140.0, -1.85], [-100.0, -2.0], [-20.0, -5.2], [40.0, -5.2], [120.0, -2.0], [160.0, -1.8], [220.0, 0.6], [285.0, 1.0]]
const NUL := Vector2(-134.0, 543.5)

## Wanden van de vaargoot: de punt, de bocht, het rechte stuk boven de weg en weer een punt. Binnenkant = kant van het water.
const WAND_NW := [Vector2(-110.7, 512.4), Vector2(-112.0, 516.8), Vector2(-114.0, 521.6), Vector2(-117.0, 527.0), Vector2(-120.3, 531.4), Vector2(-124.2, 535.4),
	Vector2(-143.0, 554.0), Vector2(-149.6, 559.7), Vector2(-155.5, 563.6), Vector2(-161.5, 566.7), Vector2(-167.6, 569.0)]
const WAND_ZO := [Vector2(-82.6, 532.4), Vector2(-88.6, 534.6), Vector2(-94.2, 537.6), Vector2(-99.4, 541.0), Vector2(-106.4, 547.3),
	Vector2(-126.0, 566.7), Vector2(-130.6, 571.6), Vector2(-134.4, 577.0), Vector2(-137.2, 582.6), Vector2(-139.2, 588.6)]
## De buitenste vleugels naar de oever: samen met de wanden vier bladvormige punten met struiken erin
const VLEUGELS := [
	[Vector2(-110.7, 512.4), Vector2(-117.0, 514.6), Vector2(-124.0, 517.8), Vector2(-130.8, 522.7)],
	[Vector2(-167.6, 569.0), Vector2(-166.0, 563.6), Vector2(-163.2, 557.8), Vector2(-159.0, 551.6)],
	[Vector2(-82.6, 532.4), Vector2(-84.6, 538.0), Vector2(-87.8, 543.8), Vector2(-91.9, 550.0)],
	[Vector2(-139.2, 588.6), Vector2(-133.6, 587.0), Vector2(-127.2, 584.0), Vector2(-120.2, 578.8)],
]
const VIADUCT := [Vector2(-77.1, 601.9), Vector2(-56.1, 581.9), Vector2(-44.5, 589.4), Vector2(-65.7, 610.4)]
const VIADUCT_H := 1.75


static func botsing() -> Array:
	var uit: Array = []
	for w: Array in [WAND_NW, WAND_ZO] + VLEUGELS:
		for i in w.size() - 1:
			uit.append({"a": w[i], "b": w[i + 1], "r": 0.35, "mat": "beton"})
	# drijvers met palen bij de jachthaven (luchtfoto 2026)
	uit.append({"a": Vector2(-168.0, 624.0), "b": Vector2(-185.0, 640.0), "r": 0.2})
	return uit


## Waar je te voet niet verder kunt: de keermuren en de inritten.
static func muren() -> Array:
	var uit: Array = []
	for d: Array in [[NW, -LANG_NW], [ZO, LANG_ZO]]:
		var ver: Vector2 = d[0] + R * d[1]
		for s: float in [-1.0, 1.0]:
			var q := E * (HALF + 0.35) * s
			uit.append([d[0] + q, ver + q, 0.25])
		uit.append([ver - E * HALF, ver + E * HALF, 0.2])
	return uit


static func _hoogte(tabel: Array, p: Vector2) -> float:
	var s := (p - NUL).dot(R)
	for i in tabel.size() - 1:
		if s <= float(tabel[i + 1][0]):
			return lerpf(tabel[i][1], tabel[i + 1][1], clampf((s - float(tabel[i][0])) / (float(tabel[i + 1][0]) - float(tabel[i][0])), 0.0, 1.0))
	return tabel[-1][1]


## Punt in de tunnelbak: m langs de weg vanaf de vaargoot (+ = van de goot af) en langs E (- = noordoost, + = zuidwest).
static func _p(deel: int, langs: float, e: float, tabel: Array, y := 0.0) -> Vector3:
	var w: Vector2 = (NW - R * langs if deel == 0 else ZO + R * langs) + E * e
	return Vector3(w.x, _hoogte(tabel, w) + y, w.y)


static func bouw(ouder: Node3D, tm: TerreinMaterialen, lake: LakeData) -> void:
	var g := Node3D.new()
	g.name = "Aquaduct"
	ouder.add_child(g)
	_goot(g, tm)
	for deel in 2:
		_bak(g, tm, deel, lake)
	_onderdoor(g, tm)
	_viaduct(g, tm)


# ------------------------------------------------------------------ vaargoot
static func _goot(g: Node3D, tm: TerreinMaterialen) -> void:
	var tb := TerreinBouwer.new()
	var beton: Material = tm.m.beton
	var staal: Material = tm.m.zink
	for w: Array in [WAND_NW, WAND_ZO] + VLEUGELS:
		_muur(tb, w, 0.72, -3.6, WAND_H, beton)
	# looprooster met leuning boven de tunnelmond, tussen de goot en de weg
	for d: Array in [[NW, -R, WAND_NW, 5], [ZO, R, WAND_ZO, 4]]:
		var a: Vector2 = d[2][d[3]]
		var b: Vector2 = d[2][int(d[3]) + 1]
		var uit: Vector2 = d[1]
		var q := [a + uit * 0.35, b + uit * 0.35, b + uit * 2.3, a + uit * 2.3]
		var boven: Array = q.map(func(w: Vector2) -> Vector3: return Vector3(w.x, WAND_H - 0.12, w.y))
		tb.vlak(boven, Vector3.UP, tm.m.staal)
		tb.vlak(boven.map(func(w: Vector3) -> Vector3: return w + Vector3.DOWN * 5.1), Vector3.DOWN, beton)
		var n := Vector3(uit.x, 0.0, uit.y)
		var u2: Vector3 = boven[2]
		var u3: Vector3 = boven[3]
		tb.vlak([u2 + Vector3.UP * 0.2, u3 + Vector3.UP * 0.2, u3 + Vector3.DOWN * 5.1, u2 + Vector3.DOWN * 5.1], n, beton)      # gevel boven de tunnelmond
		for rand: Array in [[boven[0], boven[1]], [u3, u2]]:
			for y: float in [0.45, 0.8, 1.15]:
				tb.balk(rand[0] + Vector3.UP * y, rand[1] + Vector3.UP * y, 0.05, 0.05, staal)
			var m := int((rand[0] as Vector3).distance_to(rand[1]) / 1.6)
			for i in m + 1:
				var v: Vector3 = (rand[0] as Vector3).lerp(rand[1], float(i) / m)
				tb.balk(v, v + Vector3.UP * 1.17, 0.05, 0.05, staal, Vector3.RIGHT)
	for p: Vector2 in [WAND_NW[0], WAND_NW[-1], WAND_ZO[0], WAND_ZO[-1]]:      # ronde koppen op de punten
		var v := Vector3(p.x, -3.6, p.y)
		tb.buis(v, Vector3(p.x, WAND_H + 0.05, p.y), 0.75, 0.75, beton, 18)
	tb.klaar(g)


## Doorlopende muur met rechte bovenkant langs een lijn, met de hoeken in verstek.
static func _muur(tb: TerreinBouwer, lijn: Array, dik: float, y0: float, y1: float, m: Material) -> void:
	var zij: Array = []
	for i in lijn.size():
		var voor: Vector2 = (lijn[mini(i + 1, lijn.size() - 1)] - lijn[maxi(i - 1, 0)] as Vector2).normalized()
		zij.append(Vector2(-voor.y, voor.x) * dik * 0.5)
	for i in lijn.size() - 1:
		for s: float in [-1.0, 1.0]:
			var a: Vector2 = lijn[i] + zij[i] * s
			var b: Vector2 = lijn[i + 1] + zij[i + 1] * s
			var n := Vector3(zij[i].x, 0.0, zij[i].y).normalized() * s
			tb.vlak([Vector3(a.x, y0, a.y), Vector3(b.x, y0, b.y), Vector3(b.x, y1, b.y), Vector3(a.x, y1, a.y)], n, m)
		var p := [lijn[i] + zij[i], lijn[i + 1] + zij[i + 1], lijn[i + 1] - zij[i + 1], lijn[i] - zij[i]]
		tb.vlak(p.map(func(w: Vector2) -> Vector3: return Vector3(w.x, y1, w.y)), Vector3.UP, m)


# ------------------------------------------------------------------ tunnelbak
static func _bak(g: Node3D, tm: TerreinMaterialen, deel: int, lake: LakeData) -> void:
	var tb := TerreinBouwer.new()
	var lang := LANG_NW if deel == 0 else LANG_ZO
	var beton: Material = tm.m.beton
	var verf := TerreinMaterialen.std(Color(0.84, 0.84, 0.82), 0.7)
	var staal: Material = tm.m.zink
	var n := int(lang / 5.0)
	var naar := (Vector3(E.x, 0.0, E.y)).normalized()
	for i in n:
		var a := lang * i / n
		var b := lang * (i + 1) / n
		var weg := func(e: float, y := 0.0) -> Array: return [_p(deel, a, e, PROFIEL, y), _p(deel, b, e, PROFIEL, y)]
		var pad := func(e: float, y := 0.0) -> Array: return [_p(deel, a, e, PAD, y), _p(deel, b, e, PAD, y)]
		_vier(tb, weg.call(-HALF), weg.call(8.4), Vector3.UP, tm.m.asfalt)
		_vier(tb, pad.call(8.4), pad.call(HALF), Vector3.UP, tm.m.plint)
		_vier(tb, weg.call(8.4), pad.call(8.4, 0.9), -naar, beton)      # muur tussen de weg en het hogere pad
		_vier(tb, pad.call(8.4, 0.9), pad.call(8.62, 0.9), Vector3.UP, beton)
		_vier(tb, pad.call(8.62), pad.call(8.62, 0.9), naar, beton)
		for s: float in [-1.0, 1.0]:      # keermuren, tot boven het land ernaast
			var voet: Array = weg.call(-HALF) if s < 0.0 else pad.call(HALF)
			var top: Array = []
			var buiten: Array = []
			for k in 2:
				var v: Vector3 = voet[k]
				var w := v + naar * s * 0.55
				var land := OmgevingData.hoogte_in(lake._hoogte, w.x + naar.x * s * 2.4, w.z + naar.z * s * 2.4) if not lake._hoogte.is_empty() else 0.9
				var y := clampf(land + 0.75, v.y + 0.3, WAND_H + 0.15)
				top.append(Vector3(v.x, y, v.z))
				buiten.append(Vector3(w.x, y, w.z))
			_vier(tb, voet, top, -naar * s, beton)
			_vier(tb, top, buiten, Vector3.UP, beton)
			_vier(tb, buiten, buiten.map(func(v: Vector3) -> Vector3: return v + Vector3.DOWN * 2.2), naar * s, beton)
		for e: Array in [[-11.6, 0.15], [-3.9, 0.15], [-0.5, 0.15], [7.2, 0.15]]:      # kantstrepen
			_vier(tb, weg.call(e[0], 0.015), weg.call(e[0] + e[1], 0.015), Vector3.UP, verf)
		for e: float in [-2.6, -1.8]:      # vangrail in het midden
			for y: float in [0.62, 0.78]:
				var r: Array = weg.call(e, y)
				tb.balk(r[0], r[1], 0.08, 0.1, staal)
			tb.balk(_p(deel, a, e, PROFIEL), _p(deel, a, e, PROFIEL, 0.8), 0.07, 0.07, staal, Vector3.RIGHT)
		if i % 2 == 0:
			for e: float in [-7.75, 3.35]:
				_vier(tb, [_p(deel, a, e, PROFIEL, 0.015), _p(deel, a + 3.0, e, PROFIEL, 0.015)], [_p(deel, a, e + 0.12, PROFIEL, 0.015), _p(deel, a + 3.0, e + 0.12, PROFIEL, 0.015)], Vector3.UP, verf)
		if i % 7 == 1:      # lantaarns in het midden
			var p := _p(deel, a, -2.2, PROFIEL)
			tb.buis(p, p + Vector3.UP * 9.0, 0.09, 0.05, staal, 8)
			for s: float in [-1.0, 1.0]:
				tb.balk(p + Vector3.UP * 9.0, p + Vector3.UP * 9.15 + naar * s * 1.6, 0.07, 0.07, staal)
	tb.klaar(g, false)


static func _vier(tb: TerreinBouwer, a: Array, b: Array, n: Vector3, m: Material) -> void:
	tb.vlak([a[0], a[1], b[1], b[0]], n, m)


## De weg onder de vaargoot: plafond, wanden en wegdek van de ene bak naar de andere.
static func _onderdoor(g: Node3D, tm: TerreinMaterialen) -> void:
	var tb := TerreinBouwer.new()
	var hoek := func(p: Vector2, e: float, y: float) -> Vector3:
		var w := p + E * e
		return Vector3(w.x, y, w.y)
	var y0 := -8.0
	var y1 := -3.6
	tb.vlak([hoek.call(NW, -HALF, y0), hoek.call(ZO, -HALF, y0), hoek.call(ZO, HALF, y0), hoek.call(NW, HALF, y0)], Vector3.UP, tm.m.asfalt)
	tb.vlak([hoek.call(NW, -HALF, y1), hoek.call(ZO, -HALF, y1), hoek.call(ZO, HALF, y1), hoek.call(NW, HALF, y1)], Vector3.DOWN, tm.m.beton)
	for s: float in [-1.0, 1.0]:
		tb.vlak([hoek.call(NW, HALF * s, y0), hoek.call(ZO, HALF * s, y0), hoek.call(ZO, HALF * s, y1), hoek.call(NW, HALF * s, y1)], Vector3(-E.x, 0.0, -E.y) * s, tm.m.beton)
	tb.vlak([hoek.call(NW, 8.4, y0), hoek.call(ZO, 8.4, y0), hoek.call(ZO, 8.4, y1), hoek.call(NW, 8.4, y1)], Vector3(-E.x, 0.0, -E.y), tm.m.beton)
	tb.klaar(g, false)


# ------------------------------------------------------------------ fietsviaduct
## Weg met groene fietsstroken over de tunnelbak, vlak naast het aquaduct aan de kant van Harderwijk.
static func _viaduct(g: Node3D, tm: TerreinMaterialen) -> void:
	var tb := TerreinBouwer.new()
	var groen := TerreinMaterialen.std(Color(0.22, 0.47, 0.37), 0.9)
	var staal: Material = tm.m.zink
	var op := func(t: float, o: float, y := 0.0) -> Vector3:      # t over de bak heen, o dwars op die weg
		var w := (VIADUCT[0] as Vector2).lerp(VIADUCT[1], t).lerp((VIADUCT[3] as Vector2).lerp(VIADUCT[2], t), o)
		return Vector3(w.x, VIADUCT_H + y, w.y)
	var vlak := func(o0: float, o1: float, y: float, m: Material) -> void:
		tb.vlak([op.call(-0.06, o0, y), op.call(1.06, o0, y), op.call(1.06, o1, y), op.call(-0.06, o1, y)], Vector3.UP if y > -0.5 else Vector3.DOWN, m)
	vlak.call(0.0, 1.0, 0.0, tm.m.asfalt)
	vlak.call(0.04, 0.24, 0.012, groen)
	vlak.call(0.76, 0.96, 0.012, groen)
	vlak.call(0.495, 0.505, 0.012, TerreinMaterialen.std(Color(0.84, 0.84, 0.82), 0.7))
	vlak.call(0.0, 1.0, -1.1, tm.m.beton)
	for o: float in [0.0, 1.0]:
		var a: Vector3 = op.call(-0.06, o)
		var b: Vector3 = op.call(1.06, o)
		tb.balk(a + Vector3.DOWN * 0.45, b + Vector3.DOWN * 0.45, 0.35, 1.35, tm.m.beton)
		for y: float in [0.5, 0.85, 1.2]:
			tb.balk(a + Vector3.UP * y, b + Vector3.UP * y, 0.05, 0.05, staal)
		for i in 20:
			var p := a.lerp(b, (i + 0.5) / 20.0)
			tb.balk(p, p + Vector3.UP * 1.2, 0.05, 0.05, staal, Vector3.RIGHT)
	tb.klaar(g)
