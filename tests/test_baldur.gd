extends SceneTree
## Motorboot Baldur: gewicht, drijven, 36 km/u, sturen, achteruit doorklappen, golven, en in het spel instappen, varen, slepen en
## weer uitstappen.
## godot --headless --path . --script res://tests/test_baldur.gd

const DT := 1.0 / 60.0
var fouten := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_model()
	_fysica()
	_golven()
	_bericht()
	await _spel()
	print("=== Baldur: %s ===" % ("ALLES GOED" if fouten == 0 else "%d FOUT" % fouten))
	quit(mini(fouten, 1))


func _assert(ok: bool, wat: String) -> void:
	print("  [%s] %s" % ["PASS" if ok else "FAIL", wat])
	if not ok:
		fouten += 1


func _vaar(gas: float, sec: float, vinnen := false, wind := 0.0) -> BaldurPhysics:
	var env := EnvState.new()
	env.wind_speed = wind
	env.rebuild_waves()
	var b := BaldurPhysics.new()
	b.vinnen = vinnen
	b.reset_state(0.0, 0.0, PI * 0.5)
	b.start_engine()
	b.lever = gas
	_door(b, env, sec)
	b.set_meta("env", env)
	return b


func _door(b: BaldurPhysics, env: EnvState, sec: float) -> void:
	for i in int(sec / DT):
		b.step(env, null, DT)
		env.sim_time += DT


## Idem, met golven, bij de hoogste van het midden en de twee hoeken van het achterdek.
func _water_op_dek(b: BaldurPhysics, env: EnvState) -> float:
	var hoog := -9.0
	for z: float in [-0.6, 0.0, 0.6]:
		var p := b.pos + b.basis * Vector3(-1.66, 0.0, z)
		var golf := b.golf.hoogte(-1.66, z) if b.golf != null else 0.0
		hoog = maxf(hoog, (env.water_height(p.x, p.z, env.sim_time) + golf - p.y) / b.basis.y.y)
	return hoog


## Hoe hoog het water bij de spiegel tegen de romp staat, in m boven de waterlijn van het model.
func _water_achter(b: BaldurPhysics) -> float:
	return -(b.pos.y + (b.basis * Vector3(-1.66, 0.0, 0.0)).y) / b.basis.y.y


# ------------------------------------------------------------------ model en fysica
func _model() -> void:
	print("=== Baldur: model ===")
	var k := BaldurData.kop()
	_assert(float(k["staal"]) > 330.0 and float(k["staal"]) < 390.0, "3 mm staal weegt %.0f kg" % k["staal"])
	_assert(absf(float(k["kg"]) - BaldurPhysics.MASSA) < 1.0, "met motor, hout, tank en stuurman %.0f kg" % k["kg"])
	var b := BaldurBuilder.new()
	var g := b.build()
	root.add_child(g)
	for naam: String in ["Romp", "Naam", "Stuurwiel", "Gashendel"]:
		_assert(g.get_node_or_null(naam) != null, "onderdeel: %s" % naam)
	_assert(g.is_in_group(BoatBuilder.GROEP) and g.has_meta("bijboot"), "de romp houdt het water buiten")
	var h0 := b.greep.global_position
	b.toon(0.0, 1.0, 3000.0, DT)
	_assert(b.greep.global_position.x > h0.x + 0.05, "gashendel gaat naar voren bij gas")
	var w0 := b.wiel.basis
	b.toon(0.3, 1.0, 3000.0, DT)
	_assert(not b.wiel.basis.is_equal_approx(w0) and b.motor.pivot.rotation.y > 0.25, "stuurwiel en motor draaien mee")
	g.free()


func _fysica() -> void:
	print("=== Baldur: varen ===")
	var stil := _vaar(0.0, 20.0)
	_assert(stil.speed < 0.05 and absf(stil.pos.y) < 0.03, "drijft stil op zijn waterlijn (%.1f cm verschil)" % (stil.pos.y * 100.0))
	_assert(absf(rad_to_deg(asin(stil.basis.z.y))) < 0.5, "ligt recht")
	var snel := _vaar(1.0, 25.0)
	var plaat := _vaar(1.0, 25.0, true)
	_assert(absf(snel.speed * 3.6 - 36.0) < 1.0, "topsnelheid %.1f km/u (36)" % (snel.speed * 3.6))
	_assert(snel.pos.y - stil.pos.y > 0.12 and snel.wet_frac < stil.wet_frac * 0.6, "komt %.0f cm omhoog, nog %.0f%% van de huid nat" % [(snel.pos.y - stil.pos.y) * 100.0, snel.wet_frac * 100.0])
	_assert(snel.vin_kracht == 0.0 and plaat.vin_kracht > 300.0 and snel.trim_angle < plaat.trim_angle + deg_to_rad(1.0), "zonder kimplaten (Victor) ligt hij bijna net zo vlak: %.1f° tegen %.1f°" % [rad_to_deg(snel.trim_angle), rad_to_deg(plaat.trim_angle)])
	# Victor: neus uit het water, kont diep; het water staat achter tussen de waterlijn (0,105) en de gele rand (0,22)
	_assert(_water_achter(snel) > 0.10 and _water_achter(snel) < 0.22, "op topsnelheid staat het water achter op %.0f cm: tussen waterlijn en gele rand" % (_water_achter(snel) * 100.0))
	_assert(rad_to_deg(snel.trim_angle) > 7.0 and rad_to_deg(snel.trim_angle) < 13.0, "de neus blijft hoog (%.1f°)" % rad_to_deg(snel.trim_angle))
	_assert(absf(rad_to_deg(snel.get_compass_heading()) - 90.0) < 1.0, "vaart rechtdoor")
	var half := _vaar(0.4, 20.0)
	_assert(_water_achter(half) > _water_achter(stil) + 0.03 and _water_achter(half) < 0.33, "rustig gas: de kont zakt van %.0f naar %.0f cm, net niet tot het achterdek (33)" % [_water_achter(stil) * 100.0, _water_achter(half) * 100.0])
	_assert(half.speed * 3.6 > 6.0 and half.speed * 3.6 < 14.0, "rustig gas: %.1f km/u" % (half.speed * 3.6))
	var los := _vaar(1.0, 25.0)
	los.lever = 0.0
	_door(los, los.get_meta("env"), 2.5)
	_assert(los.speed * 3.6 < 8.5 and los.pos.y < snel.pos.y - 0.10, "gas los: na 2,5 s teruggevallen naar %.1f km/u, onder de rompsnelheid" % (los.speed * 3.6))
	# daarna loopt hij uit op zijn eigen weerstand: ongeveer 60 N bij 1 m/s, dus eerst vlot en dan steeds rustiger
	_door(los, los.get_meta("env"), 5.0)
	_assert(los.speed * 3.6 > 2.8 and los.speed * 3.6 < 4.5, "na 7,5 s loopt hij nog rustig uit (%.1f km/u)" % (los.speed * 3.6))
	_door(los, los.get_meta("env"), 22.5)
	_assert(los.speed * 3.6 < 1.2, "en na 30 s ligt hij bijna stil (%.1f km/u)" % (los.speed * 3.6))
	for kant: float in [-1.0, 1.0]:
		var b := _vaar(1.0, 18.0)
		b.rudder_cmd = 0.4 * kant
		_door(b, b.get_meta("env"), 3.0)
		var binnen := -rad_to_deg(asin(b.basis.z.y)) * kant
		_assert(binnen > 5.0 and binnen < 20.0, "bocht naar %s op %.0f km/u: leunt %.0f° naar binnen" % ["stuurboord" if kant > 0.0 else "bakboord", b.speed * 3.6, binnen])
	var env: EnvState = snel.get_meta("env")
	var rol := 0.0
	var k0 := snel.get_compass_heading()
	snel.rudder_cmd = 1.0
	for i in 60:
		snel.step(env, null, DT)
		env.sim_time += DT
		rol = maxf(rol, absf(asin(snel.basis.z.y)))
	_assert(angle_difference(k0, snel.get_compass_heading()) > 0.6 and rad_to_deg(rol) < 25.0, "hard roer: draait naar stuurboord, helt hooguit %.0f°" % rad_to_deg(rol))
	# achteruit: onder de 3 km/u netjes rechtuit, daarboven klapt hij door en draait hij om zijn achterdek
	var zacht := _vaar(-0.2, 15.0)
	_assert(zacht.u * 3.6 < -1.5 and zacht.u * 3.6 > -3.2 and absf(angle_difference(zacht.get_compass_heading(), PI * 0.5)) < 0.1, "zachtjes achteruit blijft hij recht (%.1f km/u)" % (-zacht.u * 3.6))
	var terug := _vaar(-1.0, 3.0)
	_assert(terug.u * 3.6 < -4.0 and terug.u > -4.0, "achteruit %.1f km/u" % (-terug.u * 3.6))
	terug.rudder_cmd = 1.0
	var om := 0.0
	var duur := 0.0
	var vorig := terug.get_compass_heading()
	while absf(om) < PI and duur < 20.0:
		_door(terug, terug.get_meta("env"), DT)
		om += angle_difference(vorig, terug.get_compass_heading())
		vorig = terug.get_compass_heading()
		duur += DT
	var draaipunt := -terug.vel.dot(terug.basis.z) / -terug.omega.y
	_assert(duur < 7.0 and draaipunt < -0.5 and draaipunt > -1.66, "met het roer om klapt hij door: een halve slag in %.1f s, om een punt %.1f m achter het midden" % [duur, -draaipunt])
	var ruw := _vaar(1.0, 25.0, false, 7.0)
	_assert(ruw.speed * 3.6 > 29.0 and ruw.basis.y.y > 0.8, "windkracht 4: blijft stabiel, %.1f km/u" % (ruw.speed * 3.6))


## De golven volgen uit zijn weerstand: het hoogst rond de 11 km/u, veel lager als hij planeert.
func _golven() -> void:
	print("=== Baldur: golven ===")
	GolfSporen.laad()
	var top := {}
	for gas: float in [0.45, 1.0]:
		var b := _vaar(gas, 12.0)
		var env: EnvState = b.get_meta("env")
		var golven := GolfSporen.new()
		golven.voelers["x"] = GolfSporen.voeler_vlet()
		var hoog := 0.0
		for i in range(1, 60 * 16):
			b.step(env, null, DT)
			env.sim_time += DT
			golven.op(i)
			if i % GolfSporen.DRUK_ELKE == 0:
				golven.druk_motorboot("baldur", i, b)
				var plek := b.pos - b.forward() * 9.0 + b.starboard() * 3.0
				golven.voel("x", i, Transform3D(Basis.IDENTITY, plek), Vector2(b.vel.x, b.vel.z), 0.0)
			golven.reken("x")
			if i > 600:
				for h: float in (golven.voelers["x"] as GolfSporen.Voeler).nu:
					hoog = maxf(hoog, absf(h))
		top[gas] = hoog
		_assert(hoog > 0.012 and hoog < 0.6, "bij %.0f km/u voelt een vlet erachter golven tot %.0f cm" % [b.speed * 3.6, hoog * 100.0])


func _bericht() -> void:
	var b := _vaar(0.8, 9.0, false, 7.0)
	b.basis = b.basis * Basis(Vector3.RIGHT, 0.2)
	var s := NetProtocol.lees_baldur(NetProtocol.pak_baldur(NetProtocol.baldur_stand_van(b, false)), 0)
	var c := BaldurPhysics.new()
	NetProtocol.zet_baldur(c, s)
	_assert(c.pos.distance_to(b.pos) < 1e-3 and c.basis.is_equal_approx(b.basis) == true or (c.basis.x.distance_to(b.basis.x) < 1e-3 and c.basis.z.distance_to(b.basis.z) < 1e-3), "samen zeilen: de stand komt heel over")
	_assert(NetProtocol.lees_baldur(PackedByteArray([1, 2, 3]), 0).is_empty(), "een kapot bericht telt niet")


# ------------------------------------------------------------------ in het spel
func _wacht(n: int) -> void:
	for i in n:
		await process_frame


func _tik(code: Key) -> void:
	for neer: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = neer
		Input.parse_input_event(e)
		await _wacht(2)


func _spel() -> void:
	print("=== Baldur: in het spel ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wacht(8)
	var m: Node = current_scene
	var w: Walker = m.walker
	var b: BaldurMode = m.baldur
	_assert(b != null and b._obst_i >= 0, "de Baldur ligt in de haven")
	if b == null:
		return
	var c := b.ship.capsule()
	var vrij := true
	for i in m.phys.static_obstacles.size():
		var o: Dictionary = m.phys.static_obstacles[i]
		if i != b._obst_i:
			var q := Geometry2D.get_closest_points_between_segments(c["a"], c["b"], o["a"], o["b"])
			vrij = vrij and q[0].distance_to(q[1]) > float(c["r"]) + float(o["r"]) - 0.02
	_assert(vrij, "raakt geen kade of andere boot")

	var plek := b._wal()
	_assert(plek != Vector2.INF, "je kunt erbij vanaf de kant")
	w._to_foot(Vector3(plek.x, 0.0, plek.y), 0.0)
	await _wacht(4)
	_assert(not w.swim and m.tender.prompts.current_text() == "Enter: In de Baldur stappen", "aanwijzing: %s" % m.tender.prompts.current_text())
	await _tik(KEY_ENTER)
	_assert(b.driving and m.op_schip() and Toetsen.waar == "schip" and b.ship.running, "Enter: je staat aan het stuurwiel, de motor loopt")
	await _wacht(3)
	_assert(b.driver.visible and b.driver.global_position.distance_to(b.ship.pos) < 2.0, "de stuurman staat in de boot")
	var ligt := b.ship.pos
	for i in 120:
		b.physics(DT)
	_assert(b.moored and Vector2(b.ship.pos.x - ligt.x, b.ship.pos.z - ligt.z).length() < 0.02, "zonder gas blijft hij vastliggen")
	b.ship.lever = 0.5
	for i in 420:
		b.physics(DT)
	_assert(not b.moored and b.ship.pos.distance_to(ligt) > 4.0 and b.ship.impact_count == 0, "gas: lijnen los, vaart vrij weg (%.1f m)" % b.ship.pos.distance_to(ligt))
	_assert((m.phys.static_obstacles[b._obst_i]["a"] as Vector2).distance_to(b.ship.capsule()["a"]) < 0.2, "de botsing vaart mee")
	await _tik(KEY_ENTER)
	_assert(b.driving, "varend kun je niet uitstappen")

	# slepen midden op de plas
	w.moor = null
	m.phys.reset_state(0.0, 0.0, PI * 0.5)
	b.ship.reset_state(7.0, 0.0, PI * 0.5)
	b.ship.start_engine()
	_assert(b.kan_aanhaken(), "de vlet ligt dichtbij genoeg om aan te haken")
	await _tik(KEY_9)
	_assert(b.aangehaakt() and m.in_sleep(), "9: de vlet hangt aan de beting")
	b.ship.lever = 0.5
	await _wacht(2)
	var vlet0: Vector3 = m.phys.pos
	var dek := 0.0
	var ruk := 0.0
	for i in 900:
		m._stap_samen(false, false)
		dek = maxf(dek, _water_op_dek(b.ship, m.env))
		ruk = maxf(ruk, b._kracht_lijn(b.lijnen()[0]) if b.aangehaakt() else 0.0)
	_assert(dek < 0.33, "halfgas optrekken met de sleep: water tot %.0f cm, het achterdek (33) blijft droog" % (dek * 100.0))
	_assert(ruk > 100.0 and ruk <= b.sleep.slip, "komt de lijn met een ruk strak, dan slipt hij om de beting (%.0f N)" % ruk)
	_assert(m.phys.pos.distance_to(vlet0) > 10.0 and b.aangehaakt(), "de vlet komt mee (%.0f m in 15 s, %.1f km/u)" % [m.phys.pos.distance_to(vlet0), b.ship.speed * 3.6])
	_assert(b.ship.basis.y.y > 0.95, "de Baldur blijft rechtop met de sleep")
	dek = 0.0
	b.ship.lever = 1.0
	for i in 1200:
		b.ship.rudder_cmd = 0.0 if i < 600 else 0.25
		m._stap_samen(false, false)
		dek = maxf(dek, _water_op_dek(b.ship, m.env))
	_assert(dek < 0.35 and b.aangehaakt(), "vol gas en een bocht met de sleep: water tot %.0f cm, hooguit een spat op het achterdek" % (dek * 100.0))
	b.ship.lever = 0.0
	for i in 600:
		m._stap_samen(false, false)
	await _tik(KEY_9)
	_assert(not b.aangehaakt() and m.phys.trek.is_empty(), "9: sleep los")

	m.terug_naar_start()
	await _wacht(2)
	_assert(b.in_box() and b.moored and b.driving, "terug naar de box: vast naast het haventje, met jou erin")
	await _tik(KEY_ENTER)
	_assert(not b.driving and w.on_foot and not w.swim and not b.ship.running, "Enter: je staat weer op de kant, motor uit")
	await _wacht(20)
	_assert(b.in_box(), "hij blijft liggen")
