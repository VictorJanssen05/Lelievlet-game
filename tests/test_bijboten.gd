extends "res://tests/test_baldur.gd"
## De Whaly en de Animal van de zeilschool: model, drijven, snelheid, bochten, golven, en op Harderhaven instappen, varen,
## slepen en weer uitstappen.
## godot --headless --path . --script res://tests/test_bijboten.gd


func _run() -> void:
	for soort: String in [Bijboot.WHALY, Bijboot.ANIMAL]:
		_boot(soort)
	_kielzog()
	await _haven()
	print("=== Whaly en Animal: %s ===" % ("ALLES GOED" if fouten == 0 else "%d FOUT" % fouten))
	quit(mini(fouten, 1))


func _met(soort: String, gas: float, sec: float, wind := 0.0) -> BaldurPhysics:
	var env := EnvState.new()
	env.wind_speed = wind
	env.rebuild_waves()
	var b := Bijboot.fysica(soort)
	b.reset_state(0.0, 0.0, PI * 0.5)
	b.start_engine()
	b.lever = gas
	_door(b, env, sec)
	b.set_meta("env", env)
	return b


func _boot(soort: String) -> void:
	print("=== %s ===" % Bijboot.naam(soort))
	var m: Dictionary = Bijboot.MATEN[soort]
	var bouw := Bijboot.bouwer(soort)
	var g := bouw.build()
	root.add_child(g)
	_assert(g.get_node_or_null("Romp") != null and g.get_node_or_null("Naam") != null and g.is_in_group(BoatBuilder.GROEP) and g.get_meta("bijboot") == soort, "romp en nummer staan erop, het water blijft buiten")
	var h0 := bouw.greep.global_position
	bouw.toon(0.3, 1.0, 3000.0, DT)
	_assert(bouw.greep.global_position.distance_to(h0) > 0.1, "de helmstok draait mee met de motor")
	var maat: AABB = (g.get_node("Romp") as MeshInstance3D).mesh.get_aabb()
	_assert(absf(maat.size.x - float(m["lang"])) < 0.08 and absf(maat.size.z - float(m["breed"])) < 0.12, "%.2f x %.2f m" % [maat.size.x, maat.size.z])
	g.free()
	var schroef := Bijboot.fysica(soort).schroef()
	_assert(schroef.y < -0.2 and schroef.y > -0.5, "de schroef zit %.0f cm onder water" % (-schroef.y * 100.0))

	var stil := _met(soort, 0.0, 15.0)
	_assert(stil.speed < 0.05 and absf(stil.pos.y) < 0.03 and absf(rad_to_deg(asin(stil.basis.z.y))) < 0.5, "drijft stil en recht op zijn waterlijn (%.1f cm verschil)" % (stil.pos.y * 100.0))
	var snel := _met(soort, 1.0, 25.0)
	var doel := 31.0 if soort == Bijboot.WHALY else 60.0
	_assert(absf(snel.speed * 3.6 - doel) < 1.5, "topsnelheid %.1f km/u (%.0f)" % [snel.speed * 3.6, doel])
	_assert(snel.pos.y > stil.pos.y + 0.04 and snel.wet_frac < stil.wet_frac * 0.7, "hij planeert")
	_assert(absf(rad_to_deg(snel.get_compass_heading()) - 90.0) < 1.0, "vaart rechtdoor")
	for kant: float in [-1.0, 1.0]:
		var b := _met(soort, 1.0, 12.0)
		var k0 := b.get_compass_heading()
		b.rudder_cmd = kant
		var rol := 0.0
		for i in 120:
			_door(b, b.get_meta("env"), DT)
			rol = maxf(rol, absf(rad_to_deg(asin(b.basis.z.y))))
		_assert(angle_difference(k0, b.get_compass_heading()) * kant > 0.9 and rol < 25.0, "vol roer op volle vaart: draait naar %s, helt hooguit %.0f graden" % ["stuurboord" if kant > 0.0 else "bakboord", rol])
	var terug := _met(soort, -1.0, 10.0)
	_assert(terug.u < -1.0 and terug.u > -5.0, "achteruit %.1f km/u" % (-terug.u * 3.6))
	var ruw := _met(soort, 1.0, 25.0, 7.0)
	_assert(ruw.speed * 3.6 > doel * 0.75 and ruw.basis.y.y > 0.8, "windkracht 4: blijft rechtop, %.1f km/u" % (ruw.speed * 3.6))
	var s := NetProtocol.lees_baldur(NetProtocol.pak_baldur(NetProtocol.baldur_stand_van(ruw, false)), 0)
	var c := Bijboot.fysica(soort)
	NetProtocol.zet_baldur(c, s)
	_assert(c.pos.distance_to(ruw.pos) < 1e-3 and c.basis.x.distance_to(ruw.basis.x) < 1e-3, "samen zeilen: de stand komt heel over")


func _kielzog() -> void:
	Kielzog.laad()
	for soort: String in [Bijboot.WHALY, Bijboot.ANIMAL]:
		var hoog := 0.0
		for x in range(-30, -4):
			for y in 10:
				hoog = maxf(hoog, absf(Kielzog.patroon(soort, x, y, 3.5)))
		_assert(hoog > 0.03 and hoog < 0.35, "%s: golven tot %.0f cm bij 13 km/u" % [Bijboot.naam(soort), hoog * 100.0])


func _haven() -> void:
	print("=== Harderhaven ===")
	var gs: Node = root.get_node("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	gs.kaart = Kaart.HARDERHAVEN
	change_scene_to_file("res://scenes/main.tscn")
	await _wacht(8)
	var m: Node = current_scene
	var w: Walker = m.walker
	_assert(m.motorboten.map(func(b: BaldurMode) -> String: return b.soort) == Bijboot.SOORTEN, "de Baldur, de Whaly en de Animal liggen in de haven")
	for b: BaldurMode in m.motorboten:
		if b.soort == Bijboot.BALDUR:
			continue
		var c := b.ship.capsule()
		var ruim := 99.0
		for i in m.phys.static_obstacles.size():
			var o: Dictionary = m.phys.static_obstacles[i]
			if i != b._obst_i:
				var q := Geometry2D.get_closest_points_between_segments(c["a"], c["b"], o["a"], o["b"])
				ruim = minf(ruim, q[0].distance_to(q[1]) - float(c["r"]) - float(o["r"]))
		_assert(b._obst_i >= 0 and ruim > 0.2, "%s: ligt vrij, %.1f m tot het dichtstbijzijnde" % [b.naam, ruim])
		var plek := b._wal()
		w._to_foot(Vector3(plek.x, 0.0, plek.y), 0.0)
		await _wacht(4)
		_assert(plek != Vector2.INF and not w.swim and m.tender.prompts.current_text() == "Enter: In de %s stappen" % b.naam, "aanwijzing: %s" % m.tender.prompts.current_text())
		await _tik(KEY_ENTER)
		await _wacht(3)
		_assert(b.driving and m.schip_nu() == b and b.driver.visible and b.driver.global_position.distance_to(b.ship.pos) < 2.0, "Enter: je zit achterin, de motor loopt")
		var ligt := b.ship.pos
		b.ship.lever = 0.5
		for i in 420:
			b.physics(DT)
		_assert(not b.moored and b.ship.pos.distance_to(ligt) > 8.0 and b.ship.impact_count == 0, "gas: vaart vrij weg (%.0f m)" % b.ship.pos.distance_to(ligt))
		await _sleep(m, b)
		m.terug_naar_start()
		await _wacht(2)
		_assert(b.in_box() and b.moored, "terug naar de box")
		await _tik(KEY_ENTER)
		_assert(not b.driving and w.on_foot and not w.swim, "Enter: je staat weer op de steiger")
		await _wacht(5)


func _sleep(m: Node, b: BaldurMode) -> void:
	var st: Dictionary = m.lake.start_point
	m.walker.moor = null
	m.phys.reset_state(float(st["x"]) - 7.0, float(st["z"]), PI * 0.5)
	b.ship.reset_state(float(st["x"]), float(st["z"]), PI * 0.5)
	b.ship.start_engine()
	await _tik(KEY_9)
	_assert(b.aangehaakt() and m.in_sleep() and not m.baldur.aangehaakt(), "9: de vlet hangt achter de %s" % b.naam)
	b.ship.lever = 0.5
	var vlet0: Vector3 = m.phys.pos
	var dek := -9.0
	for i in 900:
		m._stap_samen(false, false)
		var achter := Bijboot.plek(b.soort, Vector3(0.1, 0.0, 0.0))
		var p := b.ship.get_transform() * achter
		dek = maxf(dek, m.env.water_height(p.x, p.z, m.env.sim_time) + b.ship.golf.hoogte(achter.x, 0.0) - p.y)
	_assert(m.phys.pos.distance_to(vlet0) > 10.0 and b.aangehaakt() and b.ship.basis.y.y > 0.9, "de vlet komt mee (%.0f m in 15 s, %.1f km/u)" % [m.phys.pos.distance_to(vlet0), b.ship.speed * 3.6])
	_assert(dek < float(Bijboot.MATEN[b.soort]["dek"]), "het water blijft buiten de spiegel (tot %.0f cm, rand %.0f)" % [dek * 100.0, float(Bijboot.MATEN[b.soort]["dek"]) * 100.0])
	b.ship.lever = 0.0
	for i in 300:
		m._stap_samen(false, false)
	await _tik(KEY_9)
	_assert(not b.aangehaakt() and m.phys.trek.is_empty(), "9: sleep los")
