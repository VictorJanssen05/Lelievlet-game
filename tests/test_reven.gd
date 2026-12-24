extends SceneTree
## Rolrif en stormfok (inputs "rif" in slagen en "stormfok"): maten, zeilpunt, kracht en gewicht gaan mee, het gaat stap voor
## stap, en samen zeilen en het beeld kennen het ook.
## godot --headless --path . --script res://tests/test_reven.gd

const DT := 1.0 / 60.0
var _fout := 0
var _model := ModelData.new()


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fout += 1


func _boot(rif := 0.0, storm := false) -> BoatPhysics:
	var p := BoatPhysics.new()
	p.load_config("res://data/vlet_physics.json")
	p.init_geometry(_model)
	p.zet_rif(rif)
	p.zet_stormfok(storm)
	return p


func _env(wind: float) -> EnvState:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = wind
	env.gust_enabled = false
	env.rebuild_waves()
	return env


## Aan de wind op 55 graden met een vaste schoot. Gemiddelden over de tweede helft.
func _vaar(p: BoatPhysics, wind: float, secs: float, inp: Dictionary) -> Dictionary:
	var env := _env(wind)
	var h := deg_to_rad(225.0 + 55.0)
	p.reset_state(0.0, 0.0, h)
	p.u = 1.5
	var som := {"v": 0.0, "hel": 0.0, "kantel": 0.0, "kracht": 0.0, "ce_y": 0.0, "roer": 0.0, "nan": false}
	var n := int(secs / DT)
	var ei := 0.0
	for i in n:
		var er := angle_difference(p.get_compass_heading(), h)
		ei = clampf(ei + er * DT, -0.6, 0.6)
		var uit := p.step(inp.merged({"rudder": p.pilot_helm(er * 2.6 + ei * 1.1 + p.r * 1.4), "jib_sheet": 0.15}), env, null, DT)
		env.sim_time += DT
		som["nan"] = som["nan"] or not p.pos.is_finite()
		if i >= n / 2:
			som["v"] += float(uit["speed"]) / (n - n / 2)
			som["hel"] += rad_to_deg(absf(p.phi)) / (n - n / 2)
			som["kantel"] += absf(p.vlm.total_torque.x) / (n - n / 2)
			som["kracht"] += p.vlm.main_force.length() / (n - n / 2)
			som["roer"] += rad_to_deg(p.rudder * p.rudder_max_angle_rad) / (n - n / 2)      # + = tegen het oploeven in
			som["ce_y"] += p.vlm.ce_local.y / (n - n / 2)
	return som


func _initialize() -> void:
	print("=== TEST REVEN EN STORMFOK ===")
	_model.load_from_file("res://data/lelievlet.json")
	_maten()
	_varen()
	_stap_voor_stap()
	_net()
	_beeld()
	print("=== %s ===" % ("ALLES GOED" if _fout == 0 else "%d FOUT" % _fout))
	quit(1 if _fout > 0 else 0)


func _maten() -> void:
	var heel := _boot()
	var een := _boot(1.0)
	var twee := _boot(5.0, true)      # diep gereefd met de stormfok
	var opp: Array[float] = []
	var strook := true
	for n in 7:
		opp.append(_boot(n).vlm.spec_area_main)
		if n > 0:
			var weg := opp[n - 1] - opp[n]
			strook = strook and weg > 0.5 and weg < 0.75
	print("    grootzeil per rif %s m2, fok %.2f / %.2f m2" % [opp.map(func(x: float) -> String: return "%.2f" % x), heel.vlm.spec_area_jib, twee.vlm.spec_area_jib])
	_check(heel.rif_max == 6 and is_equal_approx(opp[0], 8.15) and strook, "elk rif is een slag: ongeveer 0,6 m2 van het grootzeil")
	_check(absf(een.main_cloth.rif_m - 0.22) < 0.01, "een slag is de omtrek van de giek (%.2f m)" % een.main_cloth.rif_m)
	var a := [opp[0], opp[1], opp[5]]
	var zakt := twee.main_cloth.rif_m
	# het echte doek, los van de formule: oppervlak en zwaartepunt van het net
	var c0 := SailCentroid.of_cloth(heel.main_cloth)
	twee.main_cloth.reset_to_side(1.0)
	heel.main_cloth.reset_to_side(1.0)
	c0 = SailCentroid.of_cloth(heel.main_cloth)
	var c2 := SailCentroid.of_cloth(twee.main_cloth)
	_check(absf(c2.w / c0.w - a[2] / a[0]) < 0.02, "het doek zelf is net zoveel kleiner (%.3f, oppervlak %.3f)" % [c2.w / c0.w, a[2] / a[0]])
	_check(c0.y - c2.y > 0.45, "het zeilpunt van het grootzeil zakt %.2f m" % (c0.y - c2.y))
	_check(twee.main_cloth.pos[0].distance_to(heel.main_cloth.pos[0]) < 0.001, "de hals blijft op de giek")
	_check(absf(heel.main_cloth.pos[24].y - twee.main_cloth.pos[24].y - zakt) < 0.001, "de gaffel zakt net zoveel als er om de giek zit (%.2f m)" % zakt)
	heel.hydro.update_crew_mass(0.0, 0.0, false, 0.0)
	twee.hydro.update_crew_mass(0.0, 0.0, false, 0.0)
	_check(heel.hydro.cg_local.y > twee.hydro.cg_local.y + 0.005, "het zwaartepunt van de boot zakt mee (%.1f cm)" % (100.0 * (heel.hydro.cg_local.y - twee.hydro.cg_local.y)))
	var los := _boot(1.0, true)
	los.zet_rif(0.0)
	los.zet_stormfok(false)
	_check(los.main_cloth.rest_u == heel.main_cloth._base_u_len and los.vlm.spec_area_main == heel.vlm.spec_area_main
		and los.jib_cloth.jib_head == heel.jib_cloth.jib_head and los.jib_cloth.sheet_table == heel.jib_cloth.sheet_table, "rif eruit: precies het oude zeil terug")
	var schouw := BoatPhysics.new()
	schouw.load_config("res://data/schouw_physics.json")
	_check(not schouw.kan_reven() and not schouw.heeft_stormfok(), "de lelieschouw heeft geen rif en geen stormfok")


func _varen() -> void:
	var boten := {}
	for x: Array in [["heel zeil", 0, false], ["rif 1", 1, false], ["rif 4", 4, false], ["rif 4 + stormfok", 4, true]]:
		var b := _vaar(_boot(x[1], x[2]), NetWereld.WINDKRACHT[4], 14.0, {"rif": x[1], "stormfok": x[2], "sheet": 0.2 if x[2] else 0.1})
		boten[x[0]] = b
		print("    6 Bft %s: %.2f m/s, helling %.1f gr, roer %+.1f gr, zeilpunt %.2f m hoog" % [x[0], b["v"], b["hel"], b["roer"], b["ce_y"]])
		_check(not b["nan"] and b["v"] > 1.2, "de boot vaart gewoon door")
	var heel: Dictionary = boten["heel zeil"]
	var een: Dictionary = boten["rif 1"]
	var vier: Dictionary = boten["rif 4"]
	var klein: Dictionary = boten["rif 4 + stormfok"]
	_check(een["hel"] < heel["hel"] - 0.7 and een["hel"] > 0.8 * heel["hel"], "een rif scheelt maar een beetje helling")
	_check(vier["hel"] < 0.75 * heel["hel"] and klein["hel"] < 0.55 * heel["hel"], "rif 4 scheelt veel, en met de stormfok nog meer")
	_check(vier["kracht"] < 0.75 * heel["kracht"], "minder kracht op het grootzeil")
	_check(vier["ce_y"] < heel["ce_y"] - 0.2, "het zeilpunt ligt lager")
	_check(heel["roer"] > 1.0 and vier["roer"] < -3.0, "heel zeil is loefgierig, rif 4 met de gewone fok lijgierig")
	_check(klein["roer"] > vier["roer"] + 4.0, "de stormfok haalt de lijgierigheid er weer uit")


func _stap_voor_stap() -> void:
	var p := _boot()
	_vaar(p, 6.2, 4.0, {"sheet": 0.1})
	var env := _env(6.2)
	env.sim_time = 4.0
	var inp := {"rudder": 0.0, "sheet": 0.2, "jib_sheet": 0.2, "rif": 4.0, "stormfok": true}
	var sprong := 0.0
	var gewisseld_op := -1.0
	var klaar := -1.0
	for i in int(24.0 / DT):
		var was := p.main_cloth.pos.duplicate()
		var storm := p.stormfok
		var hoog := p.jib_hoist
		p.step(inp, env, null, DT)
		env.sim_time += DT
		for k in was.size():
			sprong = maxf(sprong, was[k].distance_to(p.main_cloth.pos[k]))
		if p.stormfok and not storm:
			gewisseld_op = i * DT
			_check(hoog <= 0.0, "de fok wisselt pas als hij beneden is")
		if klaar < 0.0 and p.rif == 4.0:
			klaar = i * DT
	_check(gewisseld_op > 6.0 and gewisseld_op < 14.0, "stormfok aangeslagen na %.1f s" % gewisseld_op)
	_check(p.jib_hoist == 1.0, "en weer gehesen")
	_check(klaar > 10.0 and klaar < 20.0, "rif 4 zit erin na %.1f s" % klaar)
	_check(sprong < 0.12 and p.pos.is_finite(), "het zeil verspringt niet tijdens het rollen (%.3f m per stap)" % sprong)
	inp["stormfok"] = false
	for i in 30:
		p.step(inp, env, null, DT)
	inp["stormfok"] = true
	for i in int(6.0 / DT):
		p.step(inp, env, null, DT)
	_check(p.stormfok and p.jib_hoist == 1.0, "bedacht je je op tijd, dan gaat dezelfde fok weer omhoog")


func _net() -> void:
	var uit := NetProtocol.lees_invoer(NetProtocol.pak_invoer({"rif": 5, "stormfok": true, "bailing": true}))
	_check(uit["rif"] == 5.0 and uit["stormfok"] and uit["bailing"], "samen zeilen: de bediening komt over")
	uit = NetProtocol.lees_invoer(NetProtocol.pak_invoer({}))
	_check(uit["rif"] == 0.0 and not uit["stormfok"], "samen zeilen: zonder keuze gewoon het hele zeil")
	var p := _boot(4.5, true)
	var b := PackedByteArray()
	b.resize(NetProtocol.STAND_BYTES + 4)
	b.encode_u32(NetProtocol.STAND_BYTES, 0xABCDEF01)
	NetProtocol.pak_stand(b, 0, 7, 0, 0, NetProtocol.stand_van(p))
	var s := NetProtocol.lees_stand(b, 0)
	_check(absf(float(s["rif"]) - 4.5) < 0.001 and s["stormfok"], "samen zeilen: de stand van de boot komt over")
	_check(b.decode_u32(NetProtocol.STAND_BYTES) == 0xABCDEF01, "STAND_BYTES klopt")


func _beeld() -> void:
	var bouwer := BoatBuilder.new(_model, Vector3(0.4, 0.8, 0.2))
	var boot := bouwer.build_lelievlet({"fsi": true, "crew": false})
	var delen: Dictionary = boot["parts"]
	var p := _boot()
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	var top0: float = delen["gaff_piv"].position.y
	var uv0: PackedVector2Array = delen["main"]["uvs_front"]
	var vallen: Array = delen["ropes"].filter(func(x: Dictionary) -> bool: return x["fb"] == "gaff")
	var piek_op: float = vallen[0]["a"].y
	var klauw_op: float = vallen[1]["a"].y
	p.zet_rif(3.0)
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	_check(vallen[0]["a"].y == piek_op and piek_op > klauw_op, "beeld: tot rif 3 gaat de piekenval door het bovenste blok")
	p.zet_rif(4.0)
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	_check(vallen[0]["a"].y == klauw_op and vallen[1]["a"].y == piek_op, "beeld: vanaf rif 4 zijn piekenval en klauwval omgewisseld")
	p.zet_stormfok(true)
	p.main_cloth.reset_to_side(1.0)
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	_check(absf(top0 - delen["gaff_piv"].position.y - p.main_cloth.rif_m) < 0.001, "beeld: de gaffel zakt mee")
	_check((delen["rif_rol"] as Node3D).visible, "beeld: er zit een rol om de giek")
	var uv1: PackedVector2Array = delen["main"]["uvs_front"]
	_check(uv1[0].y < uv0[0].y - 0.15 and uv1[uv1.size() - 1].is_equal_approx(uv0[uv0.size() - 1]), "beeld: de onderkant van de zeiltekening verdwijnt in de rol, de piek blijft")
	p.zet_rif(0.0)
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	bouwer.pose_boat_fsi(delen, p, 0.0, false)
	var terug: PackedVector2Array = delen["main"]["uvs_front"]
	_check(vallen[0]["a"].y == piek_op, "beeld: rif eruit, vallen weer gewoon")
	var ver := 0.0
	for i in uv0.size():
		ver = maxf(ver, uv0[i].distance_to(terug[i]))
	_check(ver < 1e-5 and not (delen["rif_rol"] as Node3D).visible, "beeld: rif eruit, zeil weer heel")
	# een andere speler (pose_boat)
	bouwer.pose_boat(delen, {"rif": 5.0, "stormfok": true}, 0.0)
	bouwer.pose_boat(delen, {"rif": 5.0, "stormfok": true}, 0.0)
	_check(delen["stormfok"] and absf(float(delen["rif_m"]) - _boot(5.0).main_cloth.rif_m) < 0.001, "beeld: ook bij een andere speler")
	(boot["group"] as Node).free()
