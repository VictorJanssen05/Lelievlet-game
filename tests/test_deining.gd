extends SceneTree
## Afgemeerde boten schommelen op de golven van langsvarende boten (scripts/render/boot_deining.gd), en die golven zijn
## hoog genoeg om te zien (GolfSporen.HOGER).

const TIK := 1.0 / 60.0
var fails := 0


func _ok(c: bool, msg: String) -> void:
	print("  [%s] %s" % ["PASS" if c else "FAIL", msg])
	if not c:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	GolfSporen.laad()
	var stil := GolfSporen.naar_buiten("vlet", [Vector3(-1, 0, 0.4), Vector3(1, 0, 0.4)], 0.0)
	var snel := GolfSporen.naar_buiten("vlet", [Vector3(-1, 0, 0.4), Vector3(1, 0, 0.4)], 2.0)
	_ok(is_equal_approx(stil[0].z, stil[1].z) and snel[1].z > snel[0].z * 1.1, "varend drukt een vlet harder bij de boeg, stil niet")
	var rib := _langs("rib", 5.0, 6.0)
	var thor := _langs("thor", 3.4, 6.0)
	var vlet := _langs("vlet", 2.0, 6.0)
	_ok(rib[0] > 2.0 and rib[0] < 14.0, "RIB op 5 m/s langs een ligplaats op 6 m: de boot rolt %.1f graden" % rib[0])
	_ok(thor[0] > 4.0 and thor[0] < 14.0 and thor[1] > 5.0 and thor[1] < 40.0, "Thor op 12 km/u: rolt %.1f graden, %.0f cm op en neer" % [thor[0], thor[1]])
	_ok(vlet[0] < thor[0], "een zeilende vlet geeft minder (%.1f graden)" % vlet[0])
	for g: Array in [rib, thor, vlet]:
		_ok(g[2] and g[3] < 0.01, "daarna ligt hij weer precies op zijn plek")
	var ver := _langs("thor", 3.4, 80.0)
	_ok(ver[0] == 0.0, "80 m verderop merkt een boot niets")
	_zelf()
	_tempo()
	await _echt_spel()
	print("=== DONE: %d failure(s) ===" % fails)
	quit(1 if fails > 0 else 0)


func _druk(g: GolfSporen, soort: String, tik: int, x: float, v: float) -> void:
	var xf := Transform3D(Basis.IDENTITY, Vector3(x, 0.0, 0.0))
	match soort:
		"rib": g.druk_rib("b", tik, RibPhysics.bronnen_uit(xf, PackedFloat32Array([0.08, 0.06, 0.03, 0.0, 0.0, 0.0, 0.0])), xf.origin, Vector3(v, 0, 0), Vector3.RIGHT)
		"vlet": g.druk_vlet("b", tik, xf, Vector2(v, 0.0), 0.0, 900.0)
		"thor":
			var t := ThorPhysics.new()
			t.pos = xf.origin
			t.yaw = 0.0
			t.u = v
			g.druk_thor("b", tik, t)


## Vaar langs een boot die op `opzij` m van de baan ligt. Geeft [grootste rol (graden), grootste slag (cm), actief geweest en weer
## stil, afwijking aan het eind].
func _langs(soort: String, v: float, opzij: float) -> Array:
	var g := GolfSporen.new()
	var d := BootDeining.new()
	var n := Node3D.new()
	root.add_child(n)
	n.position = Vector3(0.0, 0.1, opzij)
	var begin := n.transform
	d.meld_vast("stil", begin, 5.7, 2.0, BootDeining.op_node(n, begin))
	var rol := 0.0
	var laag := 0.0
	var hoog := 0.0
	for tik in range(1, 60 * 90):
		if tik % 12 == 0 and tik < 60 * 25:
			_druk(g, soort, tik, v * (tik * TIK - 8.0), v)
		elif tik % 12 == 0:
			g.ruim(tik)
		d.update(TIK, g, tik, Vector3.ZERO)
		rol = maxf(rol, absf(rad_to_deg(asin(n.basis.z.y))))
		laag = minf(laag, n.position.y - 0.1)
		hoog = maxf(hoog, n.position.y - 0.1)
	var uit := [rol, (hoog - laag) * 100.0, d._bezig.is_empty(), n.transform.origin.distance_to(begin.origin) + n.basis.z.distance_to(begin.basis.z)]
	n.free()
	return uit


## Een varende AI-boot schommelt op andermans golven, niet op zijn eigen.
func _zelf() -> void:
	var g := GolfSporen.new()
	var d := BootDeining.new()
	var n := Node3D.new()
	root.add_child(n)
	var top := 0.0
	for tik in range(1, 60 * 12):
		var xf := Transform3D(Basis.IDENTITY, Vector3(2.0 * tik * TIK, 0.0, 0.0))
		if tik % 12 == 0:
			g.druk_vlet("b", tik, xf, Vector2(2.0, 0.0), 0.0, 900.0)
		n.transform = xf
		d.meld("b", xf, Vector2(2.0, 0.0), 5.7, 2.0, BootDeining.op_node(n, xf))
		d.update(TIK, g, tik, xf.origin)
		top = maxf(top, absf(n.position.y))
	_ok(top == 0.0, "een varende boot schommelt niet op zijn eigen golven")
	n.free()


## Een volle haven met drie motorboten erlangs. De rekenkern moet dit ruim binnen een klokslag (200 ms) af hebben.
func _tempo() -> void:
	var g := GolfSporen.new()
	var d := BootDeining.new()
	for i in 260:
		d.meld_vast("h%d" % i, Transform3D(Basis(Vector3.UP, i), Vector3((i % 26) * 4.0 - 50.0, 0.0, 6.0 + (i / 26) * 9.0)), 7.0, 2.5, func(_h: float, _k: Basis) -> void: pass)
	var tel := 0
	var slagen := 0
	var beeld := 0
	for tik in range(1, 60 * 14):
		if tik % 12 == 0:
			for k in 3:
				var xf := Transform3D(Basis.IDENTITY, Vector3(3.4 * tik * TIK - 20.0 - 5.0 * k, 0.0, 2.0 - 3.0 * k))
				g.druk("b%d" % k, tik, BoatWaves.generic_sources(xf, 3.4, 6.35), Vector2(3.4, 0.0), 0.0, Vector2(xf.origin.x, xf.origin.z))
		var t0 := Time.get_ticks_usec()
		d.update(TIK, g, tik, Vector3.ZERO)
		var dt := Time.get_ticks_usec() - t0
		if tik % 12 == 0:
			tel += dt
			slagen += 1
		else:
			beeld += dt
	_ok(d._bezig.size() > 10 and d._bezig.size() <= 3 * BootDeining.MAX, "%d boten schommelen, ook nog even na" % d._bezig.size())
	var per_slag := tel / 1000.0 / slagen
	_ok(per_slag < 100.0, "volle haven, drie motorboten: %.1f ms per 200 ms op een andere kern, %.3f ms per beeldje op de hoofddraad" % [per_slag, beeld / 1000.0 / (60 * 14 - slagen)])


## In het spel zelf: de Thor vaart langs de steigers. Vletten van de vloot, blauwe vletten en havenboten schommelen, en
## liggen daarna weer recht.
func _echt_spel() -> void:
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	while current_scene == null or current_scene.get("deining") == null:
		await process_frame
	var m: Node = current_scene
	var d: BootDeining = m.deining
	var haven := d.vast.filter(func(b: BootDeining.Boot) -> bool: return b.id.begins_with("haven")).size()
	_ok(haven > 150 and d.vast.size() >= haven + 7, "%d boten op een vaste plek aangemeld, waarvan %d in de jachthavens" % [d.vast.size(), haven])
	_ok(m.haven.liggers.size() > 3 and d.los.size() >= m.haven.liggers.size() - 1, "de vloot aan de steiger doet mee (%d)" % d.los.size())
	var doel: Dictionary = m.haven.liggers.filter(func(q: Dictionary) -> bool: return not VlootHaven.in_loods(q))[0]
	var groep: Node3D = doel["group"]
	var recht := groep.basis
	var midden := Vector2(doel["x"], doel["z"])
	var vaar := Vector2(sin(float(doel["hdg"])), -cos(float(doel["hdg"]))).orthogonal()
	var schip := ThorPhysics.new()
	schip.u = 3.4
	schip.yaw = atan2(-vaar.y, vaar.x)
	var rol := 0.0
	var laatste := -1
	# op de klok van de golven, niet per beeldje: hoeveel beeldjes er in een seconde gaan verschilt per computer
	var begin: int = m._golf_tik
	while m._golf_tik - begin < 60 * 14:
		await process_frame
		var tik: int = m._golf_tik
		if tik / 12 != laatste:
			laatste = tik / 12
			var p: Vector2 = midden + vaar.orthogonal() * 6.0 + vaar * (3.4 * (tik - begin) / 60.0 - 24.0)
			schip.pos = Vector3(p.x, 0.0, p.y)
			m.golven.druk_thor("proef", laatste * 12, schip)
		rol = maxf(rol, rad_to_deg(groep.basis.y.angle_to(Vector3.UP)))
	_ok(rol > 3.0, "de Thor vaart langs: %s rolt %.1f graden" % [groep.name, rol])
	m.golven.sporen.clear()
	begin = m._golf_tik
	while m._golf_tik - begin < 60 * 30:
		await process_frame
	var rest := rad_to_deg(groep.basis.get_rotation_quaternion().angle_to(recht.get_rotation_quaternion()))
	_ok(rest < 0.6, "daarna ligt hij weer bijna recht (%.2f graden; AI-boten verderop maken ook golfjes)" % rest)
