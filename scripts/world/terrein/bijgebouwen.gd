class_name Bijgebouwen
extends RefCounted
## De kleinere gebouwen volgens de goedgekeurde schets: welpenlokaal, tussengang, buitenkant van de groene loods,
## afdak met rondhout, fietsenplek, vlaggenmast, en de buren (Stella Maris, Aeolus/RWV met de witte tent).
## Assen als in de schets: X = richting water, Z = richting Aeolus, y = 0 op de tegels.

var b := TerreinBouwer.new()
var m := {}


func maak(ouder: Node3D, mats: TerreinMaterialen) -> void:
	m = mats.m
	b.facet = mats.facetten()
	_welpen()
	_loods()
	_afdak_en_fietsen()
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
	# tussengang met deur
	b.doos(-40.6, -39.2, 0, 2.5, -9.4, -4.4, m.kiezel)
	b.doos(-40.6, -39.2, 2.5, 2.6, -9.4, -4.3, m.dak)
	b.doos(-40.42, -39.38, 0, 2.15, -4.42, -4.36, m.wit)
	b.doos(-40.34, -39.46, 0.04, 2.08, -4.40, -4.335, m.deurrood)
	b.buis(Vector3(-39.6, 1.05, -4.33), Vector3(-39.6, 1.05, -4.28), 0.012, 0.012, m.rvs, 8)
	b.buis(Vector3(-39.6, 1.05, -4.28), Vector3(-39.74, 1.05, -4.28), 0.011, 0.011, m.rvs, 8)


func _loods() -> void:
	# Groene golfplaat, dak loopt af van het erf. De deuropening zit in de muur naar de poort (z = 10);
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
	b.vlak([Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h + 0.45, z0), Vector3(x0, h + 0.45, z0)], Vector3(0, 0, -1), m.golf_groen)
	for x in [x0, x1]:
		b.vlak([Vector3(x, h, z0), Vector3(x, h + 0.45, z0), Vector3(x, h, z1)], Vector3(signf(x - x0 - 0.1), 0, 0), m.golf_groen)
	for x in [x0, x1]:
		for z in [z0, z1]:
			b.doos(x - 0.05, x + 0.05, 0, h + (0.45 if z == z0 else 0.0), z - 0.05, z + 0.05, m.deurgroen)
	# golfplaten dak: golven van hoog naar laag
	b.golf(Vector3(x0 - 0.3, h + 0.53, z0 - 0.4), Vector3(x1 - x0 + 0.6, 0, 0), Vector3(0, -0.53, z1 - z0 + 0.7), m.eterniet)
	b.doos(x0 - 0.3, x1 + 0.3, h - 0.12, h - 0.02, z1 + 0.28, z1 + 0.38, m.zink)
	b.buis(Vector3(x1 + 0.1, 0.02, z1 + 0.2), Vector3(x1 + 0.1, h - 0.05, z1 + 0.3), 0.04, 0.04, m.zink)
	# omlijsting van de deur en de rail
	for x in [dx0, dx1]:
		b.doos(x - 0.05, x + 0.05, 0, 2.3, z0 - 0.02, z0 + t + 0.02, m.deurgroen)
	b.doos(dx0 - 0.05, dx1 + 0.05, 2.28, 2.38, z0 - 0.02, z0 + t + 0.02, m.deurgroen)
	b.doos(dx0 - 0.1, dx1 + float(s["door_w"]) + 0.2, 2.40, 2.48, z0 - 0.12, z0 - 0.03, m.staal)


func _afdak_en_fietsen() -> void:
	# afdak tegen de loods met het rondhout
	b.golf(Vector3(-36.5, 2.78, 12), Vector3(0, 0, 5), Vector3(3.7, -0.42, 0), m.eterniet)
	for z in [12.1, 16.9]:
		b.buis(Vector3(-32.95, 0, z), Vector3(-32.95, 2.34, z), 0.07, 0.065, m.paal)
	b.balk(Vector3(-32.95, 2.34, 12), Vector3(-32.95, 2.34, 17), 0.07, 0.14, m.paal)
	for r in 4:
		for i in 5 - r:
			var x := -36.2 + i * 0.2 + r * 0.1
			b.buis(Vector3(x, 0.15 + r * 0.175, 12.3 + 0.1 * ((i * 3 + r) % 4)), Vector3(x, 0.15 + r * 0.175, 16.4 + 0.13 * ((i + r * 2) % 4)), 0.1, 0.085, m.paal, 10)
	# boottrailer onder het afdak
	for x in [-34.75, -33.35]:
		b.doos(x - 0.04, x + 0.04, 0.45, 0.53, 13, 16.2, m.zink)
	for z in [13.0, 14.4, 15.8]:
		b.doos(-34.75, -33.35, 0.46, 0.52, z - 0.03, z + 0.03, m.zink)
	b.doos(-34.09, -34.01, 0.45, 0.53, 15.8, 17.0, m.zink)
	for x in [-34.95, -33.15]:
		b.buis(Vector3(x - 0.09, 0.31, 14.2), Vector3(x + 0.09, 0.31, 14.2), 0.31, 0.31, m.rubber, 20)
		b.buis(Vector3(x - 0.095, 0.31, 14.2), Vector3(x + 0.095, 0.31, 14.2), 0.17, 0.17, m.zink, 14)
	var kl := [Color(0.16, 0.37, 0.66), Color(0.80, 0.80, 0.80), Color(0.12, 0.12, 0.12), Color(0.55, 0.12, 0.12), Color(0.15, 0.40, 0.24), Color(0.45, 0.45, 0.45), Color(0.70, 0.52, 0.10)]
	for i in 7:
		_fiets(-32.1 + i * 0.58, 15.6, kl[i])
	for i in 4:
		_fiets(-32.1 + i * 0.58, 13.5, kl[(i * 3 + 2) % 7])


func _fiets(x: float, z: float, kleur: Color) -> void:
	var lak := TerreinMaterialen.std(kleur, 0.35, 0.3)
	for q in [-0.52, 0.52]:
		var c := Vector3(x, 0.35, z + q)
		for i in 18:
			var a := TAU * i / 18.0
			var e := TAU * (i + 1) / 18.0
			b.buis(c + Vector3(0, cos(a), sin(a)) * 0.335, c + Vector3(0, cos(e), sin(e)) * 0.335, 0.018, 0.018, m.rubber, 5)
			if i % 3 == 0:
				b.buis(c, c + Vector3(0, cos(a), sin(a)) * 0.32, 0.003, 0.003, m.rvs, 3)
	var v := {"a": Vector3(x, 0.35, z - 0.52), "v": Vector3(x, 0.35, z + 0.52), "t": Vector3(x, 0.30, z - 0.06), "z": Vector3(x, 0.92, z - 0.24), "b": Vector3(x, 0.92, z + 0.33)}
	for q in [["a", "t"], ["t", "z"], ["t", "b"], ["z", "b"], ["a", "z"], ["b", "v"]]:
		b.buis(v[q[0]], v[q[1]], 0.016, 0.016, lak, 7)
	b.buis(v.b, v.b + Vector3(0, 0.16, -0.04), 0.013, 0.013, m.rvs, 6)
	b.buis(v.b + Vector3(-0.28, 0.15, -0.12), v.b + Vector3(0, 0.16, -0.04), 0.012, 0.012, m.rvs, 6)
	b.buis(v.b + Vector3(0.28, 0.15, -0.12), v.b + Vector3(0, 0.16, -0.04), 0.012, 0.012, m.rvs, 6)
	b.doos(x - 0.07, x + 0.07, 1.0, 1.05, z - 0.40, z - 0.14, m.rubber)
	b.doos(x - 0.06, x + 0.06, 0.72, 0.74, z - 0.80, z - 0.36, m.rvs)


func _vlaggenmast(_ouder: Node3D) -> void:
	# mast zonder stagen, ra langs z, gaffel naar het land (de vlag hangt MaasgroepBuilder eraan)
	var p := Vector3(-17.8, 0, 6.9)
	b.buis(p, p + Vector3(0, 11, 0), 0.11, 0.055, m.pijp, 16)
	b.buis(p + Vector3(0, 11, 0), p + Vector3(0, 11.12, 0), 0.07, 0.07, m.pijp, 12)
	b.buis(p + Vector3(0, 9, -1.9), p + Vector3(0, 9, 1.9), 0.035, 0.035, m.pijp, 10)
	b.buis(p + Vector3(0, 8.2, 0), p + Vector3(-1.7, 10.2, 0), 0.035, 0.028, m.pijp, 10)
	b.doos(p.x - 0.25, p.x + 0.25, 0.0, 0.12, p.z - 0.25, p.z + 0.25, m.beton)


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
