extends "onderdeel.gd"
# De motorboten waar je zelf mee vaart (RIB, Baldur, Thor, de Avontuur uit avontuur.gd, en in Harderhaven de Whaly en de Animal) in losse delen, met de stuurman erin, en motorboot_beeld.json: waar elk
# deel om draait, en de ligplaatsen. Gelezen door zeilkern/spel/motorboot_beeld.cpp, getekend door VletMotorboot.cpp.
# Heeft een scherm nodig (xvfb-run), anders staat de stuurman niet goed. De maten voor het varen haalt meet_motorboten.gd op.

const Avontuur = preload("avontuur.gd")
const LANG := 3.0                      # m tube van de RIB per plaatje
const ROND := TAU * RibBuilder.TUBE_R  # m, een keer om de tube heen

var _doek := {}
var _boten := []

func motorboten(pal) -> void:
	await _rib(pal)
	await _baldur(pal)
	var site: MaasgroepSite = v._shore.site
	for soort: String in [Bijboot.WHALY, Bijboot.ANIMAL]: if not _ligplaats(soort).is_empty(): await _helmstok(pal, soort)
	if not _ligplaats("thor").is_empty(): await _thor(pal)
	if not _ligplaats("wachtschip").is_empty(): await Avontuur.leg(self, _ligplaats("wachtschip"), pal)      # altijd als laatste: het nummer telt mee bij samen zeilen
	var i: Array = MaasgroepSite.INLET
	var insteek := [[i[0], i[2], i[1], 0.0], [12.0, 0.3, 33.0, 4.0]] if site.near_inlet(site.to_world(i[0], -1.0).x, site.to_world(i[0], -1.0).y, 1.0) else []
	var f := FileAccess.open(UIT + "motorboot_beeld.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"boten": _boten, "nul": _twee(site.origin), "langs": _twee(site.v), "uit": _twee(site.u),
		"water": insteek}, "\t"))      # hier is water, ook al zegt de kaart land: het haventje en de kade
	f.close()

func _twee(p: Vector2) -> Array: return [p.x, p.y]

func _ligplaats(soort: String) -> Array:
	var site: MaasgroepSite = v._shore.site
	for b: Dictionary in site.berths:
		if b["kind"] == soort:
			var p := site.to_world(b["a"], b["d"])
			return [p.x, p.y, PI * 0.5 - site.yaw_of(b["dir"])]
	return []

# ---------------------------------------------------------------- de boten
func _rib(pal) -> void:
	var bouwer := RibBuilder.new()
	var boot := bouwer.build()
	v.add_child(boot)
	bouwer.pose(0.0, -0.05, 0.0, 0.0)
	var man := _man(boot)
	for q in 4:      # een skelet neemt zijn houding pas een beeld later over
		TenderMode.zet_bestuurder(man, bouwer, 0.0, 100.0 + q)
		await v.get_tree().process_frame
	var l: Dictionary = v._shore.site.rib_launch()
	_leg_vast("rib", "RIB", boot, [l["p"].x, l["p"].y, l["hdg"]], pal, [
		["motor", bouwer.motor_pivot, "romp", [[Vector3.UP, "roer", 1.0], [Vector3.BACK, "trim", 0.17]]],
		["schroef", bouwer.prop, "motor", [[Vector3.RIGHT, "schroef", 1.0]]],
		["man", man, "romp", []]], {"oog": [-1.0, 1.35, 0.0], "kijk": 7.5, "vorm": [-0.75, 0.75, 0.75]})

func _baldur(pal) -> void:
	var bouwer := BaldurBuilder.new()
	var boot := bouwer.build()
	v.add_child(boot)
	bouwer.toon(0.0, 0.0, 0.0, 0.0)
	var man := _man(boot)
	for q in 4:
		bouwer.zet_stuurman(man, 0.0, 0.0, 100.0 + q)
		await v.get_tree().process_frame
	var as_ := BaldurBuilder.BORD_N.normalized()
	_leg_vast("baldur", "Baldur", boot, _ligplaats("baldur"), pal, [
		["motor", bouwer.motor.pivot, "romp", [[Vector3.UP, "roer", 1.0]]],
		["schroef", bouwer.motor.prop, "motor", [[Vector3.RIGHT, "schroef", 1.0]]],
		["wiel", bouwer.wiel, "romp", [[as_, "roer", -BaldurBuilder.wiel_hoek(1.0)]]],
		["hendel", bouwer._hendel, "romp", [[Vector3.BACK, "hendel", -0.85]]],
		["man", man, "romp", [[Vector3.RIGHT, "hang", 1.0 / 0.95]]]],
		{"oog": arr3(bouwer.oog()), "kijk": 8.5, "vorm": _vorm(BaldurPhysics.new())})

## De Whaly en de Animal: een motor met een helmstok, en de stuurman zit.
func _helmstok(pal, soort: String) -> void:
	var bouwer := Bijboot.bouwer(soort)
	var boot := bouwer.build()
	v.add_child(boot)
	bouwer.toon(0.0, 0.0, 0.0, 0.0)
	var man := _man(boot)
	for q in 4:
		bouwer.zet_stuurman(man, 0.0, 0.0, 100.0 + q)
		await v.get_tree().process_frame
	_leg_vast(soort, Bijboot.naam(soort), boot, _ligplaats(soort), pal, [
		["motor", bouwer.motor.pivot, "romp", [[Vector3.UP, "roer", 1.0]]],
		["schroef", bouwer.motor.prop, "motor", [[Vector3.RIGHT, "schroef", 1.0]]],
		["man", man, "romp", [[Vector3.RIGHT, "hang", 1.0 / 0.45]]]],
		{"oog": arr3(bouwer.oog()), "kijk": 8.0, "vorm": _vorm(Bijboot.fysica(soort))})

func _thor(pal) -> void:
	var bouwer := ThorBuilder.new()
	var boot := bouwer.build()
	v.add_child(boot)
	bouwer.toon(0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
	var man := _man(boot)
	var wiel := ThorBuilder.WIEL + Vector3(-0.04, 0.09, 0.0)
	for q in 4:
		man.pose({"mode": "stand", "t": 100.0 + q})
		man.position = ThorBuilder.STUURPLEK
		for kant in 2: man.reach(kant, boot.global_transform * (wiel + Vector3(0.0, 0.0, (kant * 2.0 - 1.0) * ThorBuilder.WIEL_R * 0.9)))
		await v.get_tree().process_frame
	var naald := Vector3(-0.80, 0.60, 0.0)
	_leg_vast("thor", "Thor", boot, _ligplaats("thor"), pal, [
		["schroef", bouwer.schroef, "romp", [[Vector3.RIGHT, "schroef", 1.0]]],
		["roer", bouwer.roer, "romp", [[Vector3.UP, "roer", 1.0]]],
		["wiel", bouwer._wiel, "romp", [[bouwer._wiel.basis.x.normalized(), "roer", ThorBuilder.wiel_hoek(1.0)]]],
		["hendel", bouwer._handel, "romp", [[Vector3.BACK, "hendel", -0.75]]],
		["naald", bouwer._naald, "romp", [[naald, "toeren", 4.4 / 3000.0]]],
		["roos", bouwer._roos, "romp", [[Vector3.UP, "koers", 1.0]]],
		["deur", bouwer.deur, "romp", [[Vector3.UP, "deur", ThorBuilder.DEUR_OPEN]]],
		["man", man, "romp", []]], {"oog": arr3(ThorBuilder.OOG), "kijk": 13.0, "vorm": _vorm(ThorPhysics.new())})

func _man(boot: Node3D) -> Sailor:
	var man := Sailor.new(v.boat["parts"]["crew"][0]["node"].look)
	boot.add_child(man)
	return man

## Zijn romp als langwerpige vorm: van en tot langs de boot, en de halve breedte.
func _vorm(b) -> Array:
	b.reset_state(0.0, 0.0, 0.0 if b is ThorPhysics else PI * 0.5)
	var c: Dictionary = b.capsule()
	return [c["a"].x, c["b"].x, c["r"]]

# ---------------------------------------------------------------- losse delen
## delen: [naam, knoop of knopen, zit vast aan, [[as in de boot, welke waarde, zoveel rad per eenheid], ...], [[richting, welke waarde], ...], weg als deze
## waarde 1 is]; de laatste twee hoeven niet. Doorzichtige ruiten van de Avontuur worden een eigen deel met _glas erachter. Elk deel blijft in de assen van de boot
## staan, met zijn draaipunt op nul: dan is de stand gewoon ouder x plek x draaien.
func _leg_vast(sleutel: String, naam: String, boot: Node3D, lig: Array, pal, delen: Array, erbij_: Dictionary) -> void:
	var thuis := boot.global_transform.affine_inverse()
	var plek := {"romp": Vector3.ZERO}
	var bakken := {"romp": Bak.new(), "glas": Bak.new()}
	var glas := {"romp": "glas"}
	for d: Array in delen:
		bakken[d[0]] = Bak.new()
		glas[d[0]] = d[0] + "_glas"
		bakken[glas[d[0]]] = Bak.new()
		plek[d[0]] = thuis * (d[1][0] if d[1] is Array else d[1]).global_position
	for n: MeshInstance3D in boot.find_children("*", "MeshInstance3D", true, false):
		var bij := "romp"
		for d: Array in delen:
			for k: Node3D in (d[1] if d[1] is Array else [d[1]]): if k == n or k.is_ancestor_of(n): bij = d[0]      # het laatste deel wint: de schroef zit in de motor
		var naar: Transform3D = Transform3D(Basis.IDENTITY, -plek[bij]) * thuis
		_neem(bakken["glas"] if bij == "romp" and _is_glas(n) else bakken[bij], n, naar, pal)
	if sleutel == "avontuur": for bij: String in glas: Avontuur.ruim_op(bakken[bij], bakken[glas[bij]])
	if sleutel == "thor": _keer_naambord(bakken["romp"])
	var uit := []
	var alles := [["romp", boot, "", []], ["glas", boot, "romp", []]]
	for d: Array in delen: alles.append_array([d, [glas[d[0]], d[1], d[0], [], [], d[5] if d.size() > 5 else ""]])
	for d: Array in alles:
		if bakken[d[0]].delen.is_empty(): continue
		if UIT == BRON or not FileAccess.file_exists(BRON + sleutel + "_" + d[0] + ".glb"): bewaar(bakken[d[0]], sleutel + "_" + d[0])      # de RIB en de Baldur zijn overal gelijk
		uit.append({"deel": d[0], "ouder": d[2], "plek": arr3(plek[d[0]] - plek[d[2]]) if d[2] != "" and plek.has(d[0]) else [0, 0, 0],
			"draai": d[3].map(func(q): return {"as": arr3(q[0]), "wat": q[1], "maal": q[2]})})
		if d.size() > 4 and not d[4].is_empty(): uit[-1]["schuif"] = d[4].map(func(q): return {"langs": arr3(q[0]), "wat": q[1]})
		if d.size() > 5 and d[5] != "": uit[-1]["weg"] = d[5]
	_boten.append({"sleutel": sleutel, "naam": naam, "ligplaats": lig, "delen": uit}.merged(erbij_))
	boot.free()

## Het naambord van de Thor heeft uitgespaarde letters. Aan bakboord staan die in het 3D-model in
## spiegelschrift, terwijl de letters zelf goed staan. Keer daar dus alleen het bord om.
func _keer_naambord(b: Bak) -> void:
	const VAK := AABB(Vector3(-0.15, 1.05, -1.112), Vector3(0.63, 0.17, 0.045))
	const TWEEMAAL_MIDDEN := 0.32632668
	for verf in b.delen:
		var d: Array = b.delen[verf]
		var om := {}
		for i in d[0].size():
			if VAK.has_point(d[0][i]): om[i] = true
		if om.size() != 567: continue      # 567 punten is het bord, de letters hebben er 790
		for i in om:
			d[0][i].x = TWEEMAAL_MIDDEN - d[0][i].x
			d[1][i].x *= -1.0
		for t in range(0, d[3].size(), 3):
			if not om.has(d[3][t]): continue
			var q: int = d[3][t + 1]
			d[3][t + 1] = d[3][t + 2]
			d[3][t + 2] = q
		return
	push_error("naambord van de Thor niet gevonden")

func _is_glas(n: MeshInstance3D) -> bool:
	var m = n.material_override if n.material_override else (n.get_active_material(0) if n.mesh != null and n.mesh.get_surface_count() > 0 else null)
	return m is StandardMaterial3D and m.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA and m.albedo_texture == null

func _neem(b: Bak, n: MeshInstance3D, naar: Transform3D, pal) -> void:
	var mt = n.material_override if n.material_override else (n.get_active_material(0) if n.mesh != null else null)
	if mt is ShaderMaterial and mt.shader.resource_path.ends_with("/rib.gdshader"):
		_neem_rib(b, n, naar)
		return
	erin(b, n, naar, pal)

func _neem_rib(b: Bak, n: MeshInstance3D, naar: Transform3D) -> void:
	if not n.is_visible_in_tree(): return
	for s in n.mesh.get_surface_count():
		var m: ShaderMaterial = n.material_override if n.material_override else n.get_active_material(s)
		var a := n.mesh.surface_get_arrays(s)
		var uv := PackedVector2Array()
		var verf
		if int(m.get_shader_parameter("finish")) == RibBuilder.Afwerking.DOEK:
			verf = _tube(m)
			for q in a[Mesh.ARRAY_TEX_UV]: uv.append(Vector2(q.x / LANG, q.y / ROND))
		else: verf = vlak("rib", m.get_shader_parameter("tint"), m.get_shader_parameter("dry_roughness"))
		erbij(b, verf, a, naar * n.global_transform, uv)

## Het doek met de schuine banen en de lichte boeg, zoals shaders/rib.gdshader ze tekent.
func _tube(m: ShaderMaterial) -> StandardMaterial3D:
	if _doek.has(m): return _doek[m]
	var im := Image.create(2048, 256, false, Image.FORMAT_RGB8)
	var kleur: Color = m.get_shader_parameter("tint")
	var boeg: Color = m.get_shader_parameter("bow_color")
	for y in 256:
		for x in 2048:
			var s := (x + 0.5) / 2048.0 * LANG + 0.2 * sin((y + 0.5) / 256.0 * TAU)
			var rand := minf(maxf(0.62 - s, s - 0.92), 1.42 - s)
			var c := boeg.lerp(kleur, smoothstep(-0.001, 0.001, rand))
			im.set_pixel(x, y, c.darkened(0.08) if absf(rand) < 0.005 else c)
	_doek[m] = beeldmat("rib_doek", ImageTexture.create_from_image(im), 0.48)
	return _doek[m]
