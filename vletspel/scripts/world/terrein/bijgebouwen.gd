class_name Bijgebouwen
extends RefCounted
## De kleinere gebouwen volgens de goedgekeurde schets: welpenlokaal, tussengang, buitenkant van de groene loods,
## vlaggenmast, en de buren (Stella Maris, Aeolus/RWV met de witte tent).
## Het erf ervoor (overkapping, pionierpalen, betonnen 18, welpenvlaggenmast, helling) staat in erf.gd.
## Assen als in de schets: X = richting water, Z = richting Aeolus, y = 0 op de tegels.

var b := TerreinBouwer.new()
var m := {}


func maak(ouder: Node3D, mats: TerreinMaterialen) -> void:
	m = mats.m
	b.facet = mats.facetten()
	_welpen()
	_loods()
	_vlaggenmast(ouder)
	_buren()
	b.klaar(ouder)


## Raam in een gevel. as = "x": gevel in het vlak x = k (kijkt naar kant s), u langs z. as = "z": andersom.
func raam(as_: String, k: float, s: float, u0: float, u1: float, y0: float, y1: float, mat: Material, br := 0.08) -> void:
	for v in [[u0, u1, y0, y0 + br], [u0, u1, y1 - br, y1], [u0, u0 + br, y0 + br, y1 - br], [u1 - br, u1, y0 + br, y1 - br]]:
		_plak(as_, k - 0.03 * s, k + 0.045 * s, v[0], v[1], v[2], v[3], mat)
	_plak(as_, k, k + 0.09 * s, u0 - 0.04, u1 + 0.04, y0 - 0.05, y0, m.zink)
	var g := k + 0.008 * s
	var p := []
	for q in [[u0, y0], [u1, y0], [u1, y1], [u0, y1]]:
		p.append(Vector3(g, q[1], q[0]) if as_ == "x" else Vector3(q[0], q[1], g))
	b.vlak(p, Vector3(s, 0, 0) if as_ == "x" else Vector3(0, 0, s), m.glasdicht)


func _plak(as_: String, k0: float, k1: float, u0: float, u1: float, y0: float, y1: float, mat: Material) -> void:
	if as_ == "x":
		b.doos(minf(k0, k1), maxf(k0, k1), y0, y1, u0, u1, mat)
	else:
		b.doos(u0, u1, y0, y1, minf(k0, k1), maxf(k0, k1), mat)


func _welpen() -> void:
	# welpenlokaal: nok langs de z-as, kopgevel met twee ramen naar de poort
	b.doos(-47, -40.6, 0, 2.7, -8.6, 4, m.kiezel)
	b.doos(-47.02, -40.58, 0, 0.16, -8.62, 4.02, m.plint)
	for z in [[-8.6, -1], [4.0, 1]]:
		b.vlak([Vector3(-47, 2.7, z[0]), Vector3(-43.8, 3.9, z[0]), Vector3(-40.6, 2.7, z[0])], Vector3(0, 0, z[1]), m.kiezel)
	for k in [-1.0, 1.0]:
		b.golf(Vector3(-43.8, 3.97, -9.0), Vector3(0, 0, 13.4), Vector3(3.65 * k, -1.37, 0), m.eterniet)
		for z in [-9.0, 4.4]:
			b.balk(Vector3(-43.8, 3.95, z), Vector3(-43.8 + 3.65 * k, 2.58, z), 0.03, 0.17, m.wit)
		b.doos(-43.8 + 3.65 * k - 0.05, -43.8 + 3.65 * k + 0.05, 2.46, 2.56, -9.0, 4.4, m.zink)
	raam("z", 4, 1, -46.2, -44.1, 1, 2.4, m.wit)
	raam("z", 4, 1, -43.6, -41.4, 1, 2.4, m.wit)
	b.doos(-44.5, -43.1, 2.75, 3.1, 4, 4.05, m.bord)
	raam("x", -40.6, 1, -1, 1.2, 1, 2.4, m.wit)
	raam("x", -40.6, 1, 1.5, 3.6, 1, 2.4, m.wit)
	for z in [-5.5, -2.2]:
		raam("x", -47, -1, z, z + 2.0, 1, 2.4, m.wit)
	for z in [-0.08, 1.35]:
		b.doos(-40.6, -40.595, 0.16, 2.7, z - 0.01, z + 0.01, m.naad)
	# tussengang: loopt gelijk met de gevel van het Ravennest, de deuren zitten daarin (foto's december 2026)
	b.doos(-40.6, -39.2, 0, 2.72, -9.4, -3.3, m.kiezel)
	b.doos(-40.6, -39.2, 2.72, 2.8, -9.4, -3.3, m.dak)
	b.doos(-39.2, -39.185, 0.16, 2.7, -3.31, -3.296, m.naad)


func _loods() -> void:
	# Groene golfplaat, dak loopt af van de overkapping. De deuropening zit in de muur naar de poort (z = 10);
	# vloer, werkbank, motorbok en de schuifdeur zelf maakt MaasgroepBuilder.
	var s := MaasgroepSite.SHED
	var off := MaasgroepSite.SCHETS_A
	var x0: float = s["d0"]; var x1: float = s["d1"]; var z0: float = float(s["a0"]) - off; var z1: float = float(s["a1"]) - off
	var h: float = s["h"]
	var dx0: float = float(s["door_d"]) - float(s["door_w"]) * 0.5
	var dx1: float = float(s["door_d"]) + float(s["door_w"]) * 0.5
	var t := 0.12
	for v in [[x0, dx0, 0.0, h], [dx1, x1, 0.0, h], [dx0, dx1, 2.3, h]]:
		b.doos(v[0], v[1], v[2], v[3], z0, z0 + t, m.golf_groen)
	b.doos(x0, x1, 0, h, z1 - t, z1, m.golf_groen)
	b.doos(x0, x0 + t, 0, h, z0, z1, m.golf_groen)
	b.doos(x1 - t, x1, 0, h, z0, z1, m.golf_groen)
	for z in [z0, z1]:
		b.vlak([Vector3(x0, h, z), Vector3(x1, h, z), Vector3(x1, h + 0.45, z)], Vector3(0, 0, signf(z - z0 - 0.1)), m.golf_groen)
	b.vlak([Vector3(x1, h, z0), Vector3(x1, h + 0.45, z0), Vector3(x1, h + 0.45, z1), Vector3(x1, h, z1)], Vector3(1, 0, 0), m.golf_groen)
	for x in [x0, x1]:
		for z in [z0, z1]:
			b.doos(x - 0.05, x + 0.05, 0, h + (0.45 if x == x1 else 0.0), z - 0.05, z + 0.05, m.loodsgroen)
	# golfplaten dak: hoog aan de kant van de overkapping, aflopend naar het hek
	b.golf(Vector3(x1 + 0.1, h + 0.50, z0 - 0.2), Vector3(0, 0, z1 - z0 + 0.4), Vector3(x0 - x1 - 0.4, -0.47, 0), m.dak_mos)
	b.doos(x0 - 0.38, x0 - 0.28, h - 0.12, h - 0.02, z0 - 0.2, z1 + 0.2, m.zink)
	# omlijsting van de deur en de rail
	for x in [dx0, dx1]:
		b.doos(x - 0.05, x + 0.05, 0, 2.3, z0 - 0.02, z0 + t + 0.02, m.loodsgroen)
	b.doos(dx0 - 0.05, dx1 + 0.05, 2.28, 2.38, z0 - 0.02, z0 + t + 0.02, m.loodsgroen)
	b.doos(dx0 - 0.1, dx1 + float(s["door_w"]) + 0.2, 2.40, 2.48, z0 - 0.12, z0 - 0.03, m.staal)


func _vlaggenmast(_ouder: Node3D) -> void:
	# witte mast in een groene stalen voet, precies tussen de rails; ra langs z, gaffel naar het land
	# (de vlaggen hangt MaasgroepBuilder eraan)
	var p := Vector3(MaasgroepSite.VLAGGENMAST_D, 0, MaasgroepSite.SLIP_A - MaasgroepSite.SCHETS_A)
	b.buis(p + Vector3(0, 0.08, 0), p + Vector3(0, 11, 0), 0.11, 0.055, m.pijp, 16)
	b.buis(p + Vector3(0, 11, 0), p + Vector3(0, 11.12, 0), 0.07, 0.07, m.pijp, 12)
	b.buis(p + Vector3(0, 9, -1.9), p + Vector3(0, 9, 1.9), 0.035, 0.035, m.pijp, 10)
	b.buis(p + Vector3(0, 8.2, 0), p + Vector3(-1.7, 10.2, 0), 0.035, 0.028, m.pijp, 10)
	var groen := TerreinMaterialen.std(Color(0.05, 0.20, 0.17), 0.6, 0.3)
	var rood := TerreinMaterialen.std(Color(0.35, 0.08, 0.05), 0.7)
	b.doos(p.x - 0.2, p.x + 0.2, 0.0, 0.05, p.z - 0.2, p.z + 0.2, groen)
	for k in [-1.0, 1.0]:
		b.doos(p.x - 0.09, p.x + 0.09, 0.05, 1.15, p.z + 0.14 * k - 0.02, p.z + 0.14 * k + 0.02, groen)
		# toppenanten van de ra naar de top, en de vlaggenlijnen naar beneden
		b.buis(p + Vector3(0, 9, 1.8 * k), p + Vector3(0, 11, 0), 0.006, 0.006, m.pijp, 5)
		for r in [1.8, 1.0]:
			b.buis(p + Vector3(0, 9, r * k), p + Vector3(0, 1.3, 0.12 * k), 0.006, 0.006, m.pijp, 5)
	for y in [0.35, 1.0]:
		b.buis(p + Vector3(0, y, -0.19), p + Vector3(0, y, 0.19), 0.025, 0.025, rood, 8)


func _buren() -> void:
	# Stella Maris: bruin houten gebouw
	b.doos(-32, -10, 0, 3.2, -30.5, -22, m.planken_bruin)
	b.doos(-32.4, -9.6, 3.2, 3.45, -30.9, -21.6, m.dak)
	for i in 6:
		if i == 3:
			b.doos(-32 + 1.5 + i * 3.3, -32 + 2.7 + i * 3.3, 0, 2.2, -22, -21.93, m.wit)
			b.doos(-32 + 1.6 + i * 3.3, -32 + 2.6 + i * 3.3, 0.04, 2.12, -22, -21.90, m.deurgroen)
		else:
			raam("z", -22, 1, -30.5 + i * 3.3, -28.6 + i * 3.3, 1, 2.3, m.wit)
	for z in [-29.0, -25.5]:
		raam("x", -10, 1, z, z + 2.2, 1, 2.3, m.wit)
	# Rotterdamse Watersportvereniging
	b.doos(-34, -17.5, 0, 3, 18.6, 28.5, m.beton)
	b.doos(-34.3, -17.2, 3, 3.3, 18.3, 28.8, m.roodlat)
	b.doos(-34.2, -17.3, 3.3, 3.34, 18.4, 28.7, m.dak)
	for i in 12:
		var x := -32.5 + (i % 6) * 2.2
		var z := 20.0 + floorf(i / 6.0) * 3.4
		b.balk_as(Vector3(x + 1.0, 3.75, z + 1.4), Vector3(0.98, 0, 0), Vector3(0, 0.02, 0.01), Vector3(0, -0.35, 1.3), m.zonnepaneel)
	for i in 6:
		raam("z", 18.6, -1, -33 + i * 2.6, -31 + i * 2.6, 1, 2.2, m.wit)
	for z in [19.6, 22.4, 25.2]:
		raam("x", -17.5, 1, z, z + 2.2, 0.6, 2.4, m.wit)
	# witte tent
	b.doos(-12, -4.5, 0, 2.2, 20, 25, m.wittent)
	for k in [-1.0, 1.0]:
		b.vlak([Vector3(-12.2, 3.5, 22.5), Vector3(-4.3, 3.5, 22.5), Vector3(-4.3, 2.12, 22.5 + 2.75 * k), Vector3(-12.2, 2.12, 22.5 + 2.75 * k)], Vector3(0, 1, 0.5 * k).normalized(), m.wittent)
	for x in [-12.0, -4.5]:
		b.vlak([Vector3(x, 2.2, 20), Vector3(x, 3.48, 22.5), Vector3(x, 2.2, 25)], Vector3(signf(x + 8), 0, 0), m.wittent)
