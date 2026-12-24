extends SceneTree
## Sleepboot Thor: fysica (topsnelheid 13 km/u, linksdraaiende schroef, sturen, stoppen) en in het spel aan boord
## lopen, door de deur naar binnen, varen en weer rondlopen.
## godot --headless --path . --script res://tests/test_thor.gd

const DT := 1.0 / 60.0
var fails := 0


func _initialize() -> void:
	_verf()
	_fysica()
	_spel()


func _assert(ok: bool, wat: String) -> void:
	print("  [%s] %s" % ["PASS" if ok else "FAIL", wat])
	if not ok:
		fails += 1


func _boot(lever: float, sec: float) -> ThorPhysics:
	var s := ThorPhysics.new()
	s.start_engine()
	s.lever = lever
	for i in int(sec / DT):
		s.step(null, null, DT)
	return s


## De romp heeft het rood van de vletten, en het dek is antislip met een gladde rand langs de kant.
func _verf() -> void:
	print("=== Thor: verf ===")
	var b := ThorBuilder.new()
	b.build()
	var vlet := (BoatMaterials.haal("casco_rood") as ShaderMaterial).get_shader_parameter("u_kleur") as Color
	_assert(((b._mats["rood"] as ShaderMaterial).get_shader_parameter("u_kleur") as Color).is_equal_approx(vlet), "romp in het rood van de vletten")
	var a := ThorData.antislip()
	var img := (a["tex"] as Texture2D).get_image()
	var vak: Vector4 = a["vak"]
	var rand := func(x: float, z: float) -> float:
		return img.get_pixel(int((x - vak.x) / vak.z * img.get_width()), int((z - vak.y) / vak.w * img.get_height())).r * 0.255
	_assert(rand.call(3.0, 0.0) > 0.2 and rand.call(0.0, 0.0) == 0.0, "voordek is antislip, de kajuit niet")
	_assert(rand.call(0.0, 1.25) > 0.03 and absf(rand.call(0.0, 1.25) - rand.call(0.0, -1.25)) < 0.02, "gangboorden aan beide kanten gelijk")
	b.g.free()


func _fysica() -> void:
	print("=== Thor: fysica ===")
	var s := _boot(1.0, 45.0)
	_assert(absf(s.speed * 3.6 - 13.0) < 0.5, "topsnelheid %.1f km/u bij %d tpm (13 km/u)" % [s.speed * 3.6, s.rpm])
	_assert(absf(s.r) < deg_to_rad(0.3), "vol gas met roer midden: vaart (bijna) rechtdoor")
	var half := _boot(0.6, 45.0)
	_assert(half.speed * 3.6 > 9.0 and half.speed * 3.6 < 11.5, "60%% handel: %.1f km/u (golfweerstand loopt steil op)" % [half.speed * 3.6])

	s.lever = -1.0
	var x0 := s.pos
	var t := 0.0
	while s.u > 0.0 and t < 30.0:
		s.step(null, null, DT)
		t += DT
	_assert(t > 3.0 and t < 12.0, "noodstop vanaf 13 km/u: %.1f s, %.1f m" % [t, s.pos.distance_to(x0)])

	for zij: float in [-1.0, 1.0]:
		var b := _boot(1.0, 30.0)
		b.rudder_cmd = zij
		var y0 := b.yaw
		var p0 := b.pos
		t = 0.0
		while absf(b.yaw - y0) < PI and t < 40.0:
			b.step(null, null, DT)
			t += DT
		var d := absf((b.pos - p0).z)
		_assert(signf(y0 - b.yaw) == zij and d > 8.0 and d < 25.0, "hard roer %s: halve cirkel van %.1f m in %.1f s" % ["stuurboord" if zij > 0 else "bakboord", d, t])
		_assert(b.roll * zij > deg_to_rad(1.0), "helt in de bocht %.1f° naar buiten" % rad_to_deg(absf(b.roll)))

	var a := _boot(-0.6, 8.0)
	var hek := (a.pos + a.forward() * ThorPhysics.PROP_X).z
	_assert(a.u < -0.8 and hek > 0.3 and a.yaw > deg_to_rad(4.0), "linksdraaiende schroef: achteruit trekt het hek %.1f m naar stuurboord" % hek)
	var g := ThorPhysics.new()
	g.start_engine()
	g.rudder_cmd = 1.0
	g.lever = 0.5
	for i in int(4.0 / DT):
		g.step(null, null, DT)
	_vaart_en_golven()
	_assert(-g.yaw > deg_to_rad(15.0) and g.pos.x < 4.0, "gasstoot met roer stuurboord: %.0f° draai in %.1f m" % [-rad_to_deg(g.yaw), g.pos.x])


## Inzakken, vertrimmen, golven, schroef onder water, uitdraaien en drijven op de wind.
func _vaart_en_golven() -> void:
	var stil := _boot(0.0, 20.0)
	var snel := _boot(1.0, 45.0)
	var zak := stil.get_transform().origin.y - snel.get_transform().origin.y
	var neus := rad_to_deg(asin(snel.get_transform().basis.x.y) - asin(stil.get_transform().basis.x.y))
	_assert(zak > 0.04 and zak < 0.25 and neus > 1.0 and neus < 4.0, "op topsnelheid %.0f cm dieper en %.1f° boeg omhoog" % [zak * 100.0, neus])
	snel.rudder_cmd = 1.0
	var nat := 1.0
	for i in int(8.0 / DT):
		snel.step(null, null, DT)
		nat = minf(nat, snel.schroef_nat)
	_assert(absf(rad_to_deg(snel.rudder)) > 50.0, "roer tot %.0f°" % absf(rad_to_deg(snel.rudder)))
	_assert(nat > 0.98, "schroef blijft onder water in een harde bocht op topsnelheid")
	snel.rudder_cmd = 0.0
	for i in int(5.0 / DT):
		snel.step(null, null, DT)
	_assert(absf(snel.r) < deg_to_rad(4.0), "roer weer midden: hij stopt met draaien (%.1f°/s na 5 s)" % rad_to_deg(absf(snel.r)))
	var w := NetWereld.new()
	var st: Dictionary = w.lake.start_point
	var weg := Vector2(-float(st["gx"]), -float(st["gz"])).normalized() * 150.0      # open water
	NetWereld.zet_wind(w.env, w.lake, 3, 3.9)
	var d := ThorPhysics.new()
	# de lagerwal-kant van de plas, waar de golven het hoogst zijn
	var beste := Vector2(float(st["x"]), float(st["z"])) + weg
	var hs := 0.0
	for gx in range(-1000, 1001, 100):
		for gz in range(-1000, 1001, 100):
			if w.lake.land_sdf(gx, gz) < -60.0 and float(w.lake.golf_at(gx, gz)[0]) > hs:
				hs = float(w.lake.golf_at(gx, gz)[0])
				beste = Vector2(gx, gz)
	d.reset_state(beste.x, beste.y, 0.0)
	var lo := 9.0
	var hi := -9.0
	var p0 := d.pos
	for i in int(40.0 / DT):
		w.env.sim_time += DT
		d.step(w.env, null, DT)
		if i > int(5.0 / DT):
			lo = minf(lo, d.roll)
			hi = maxf(hi, d.roll)
	var drift := d.pos.distance_to(p0) / 40.0
	_assert(rad_to_deg(hi - lo) > 1.5 and rad_to_deg(hi - lo) < 45.0, "deint op de golven bij windkracht 5: %.1f° heen en weer" % rad_to_deg(hi - lo))
	_assert(drift > 0.2 and drift < 1.2, "motor uit: verlijert %.2f m/s bij 8,6 m/s wind" % drift)


# ------------------------------------------------------------------ in het spel
func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _tap(code: Key) -> void:
	_key(code, true)
	await _wait(2)
	_key(code, false)
	await _wait(2)


## Loop met W in een rechte lijn naar boot-lokaal (x, z); true = aangekomen.
func _loop(m: Node, x: float, z: float, sec := 8.0) -> bool:
	var w: Walker = m.walker
	var th: ThorMode = m.thor
	_key(KEY_W, true)
	await _wait(1)
	var t := 0.0
	var ok := false
	while t < sec:
		var doel := th.ship.get_transform() * Vector3(x, 0.0, z)
		var naar := Vector2(doel.x - w.p.x, doel.z - w.p.z)
		if naar.length() < 0.10:
			ok = true
			break
		m.cam_yaw = atan2(naar.y, -naar.x)
		if naar.length() < 0.4:
			w.hdg = atan2(naar.x, -naar.y)      # vlakbij: niet om het punt heen blijven draaien
		th.physics(DT)
		w.update(DT)
		t += DT
	_key(KEY_W, false)
	await _wait(1)
	w.speed = 0.0
	return ok


func _lok(m: Node) -> Vector3:
	return m.thor.ship.get_transform().affine_inverse() * m.walker.p


func _spel() -> void:
	print("=== Thor: in het spel ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	var m: Node = current_scene
	var w: Walker = m.walker
	var th: ThorMode = m.thor
	_assert(th != null, "de Thor ligt in de haven")
	if th == null:
		quit(1)
		return
	_assert(th._obst_i >= 0, "de Thor staat in de botsing (andere boten varen er niet doorheen)")
	_assert(m.lake.land_sdf(th.ship.pos.x, th.ship.pos.z) < -3.0, "ligt vrij in het water")
	var los := true
	var cap := th.ship.capsule()
	for i in m.phys.static_obstacles.size():
		var o: Dictionary = m.phys.static_obstacles[i]
		if i != th._obst_i:
			var q := Geometry2D.get_closest_points_between_segments(cap["a"], cap["b"], o["a"], o["b"])
			los = los and q[0].distance_to(q[1]) > float(cap["r"]) + float(o["r"]) - 0.02
	_assert(los, "raakt geen steiger of andere boot")

	# van de steiger over het zwemplateau en de kuip naar de deur
	var st := th.ship.get_transform() * Vector3(-4.7, 0.0, -0.68)
	w._to_foot(Vector3(st.x, 0.0, st.z), 0.0)
	_assert(w.site.on_jetty(st.x, st.z), "begin op de steiger achter de Thor")
	await _wait(3)
	_assert(m.tender.prompts.current_text().ends_with("Loop aan boord van de Thor"), "aanwijzing: %s" % m.tender.prompts.current_text())
	_assert(await _loop(m, -3.0, -0.68), "over het zwemplateau aan boord (%.2f m boven water)" % _lok(m).y)
	_assert(th.aan_boord and not w.swim, "je staat op de Thor")
	_assert(await _loop(m, -0.75, -0.68), "door de kuip naar de deur")
	for i in 30:
		w.update(DT)          # van de bank op de vloer gestapt
	_assert(absf(_lok(m).y - 0.04) < 0.08, "op de kuipvloer (%.2f)" % _lok(m).y)
	await _wait(3)
	_assert(m.tender.prompts.current_text() == "E: Deur openen", "aanwijzing: %s" % m.tender.prompts.current_text())
	_assert(not await _loop(m, 0.2, -0.68, 2.0) and _lok(m).x < ThorBuilder.WAND_X, "dichte deur: je blijft buiten")
	await _tap(KEY_E)
	_assert(th.deur_open, "E: deur open")
	await _loop(m, -0.75, 0.6)
	_assert(not await _loop(m, 0.2, 0.75, 2.0) and not th.binnen(), "niet door de achterwand naast de deur")
	await _loop(m, -0.75, -0.68)
	_assert(await _loop(m, 0.25, -0.68) and th.binnen(), "door het deurtje naar binnen (vloer %.2f)" % _lok(m).y)
	_assert(not await _loop(m, 0.25, -1.9, 2.0) and th.binnen(), "niet door de zijwand")
	await _loop(m, 0.3, -0.5)
	_assert(await _loop(m, ThorBuilder.STUURPLEK.x, -0.45), "naar het stuurwiel")
	await _wait(3)
	_assert(m.tender.prompts.current_text() == "Enter: Stuurwiel pakken", "aanwijzing: %s" % m.tender.prompts.current_text())
	_assert(not w.sailor.visible, "binnen kijk je door je eigen ogen")

	# varen
	await _tap(KEY_ENTER)
	_assert(th.driving and m.op_schip() and Toetsen.waar == "schip", "Enter: je stuurt de Thor")
	await _tap(KEY_E)
	_assert(th.ship.running, "E start de motor")
	var ligt := th.ship.pos
	th.ship.lever = 0.5
	for i in 180:
		th.physics(DT)
	_assert(th.ship.pos.distance_to(ligt) < 0.05, "met de trossen vast blijft hij liggen")
	await _tap(KEY_L)
	_assert(not th.moored, "L: trossen los")
	for i in 330:
		th.physics(DT)
	_assert(th.ship.pos.distance_to(ligt) > 2.5 and th.ship.impact_count == 0, "vaart vrij weg uit de box (%.1f m)" % th.ship.pos.distance_to(ligt))
	await _wait(2)
	_assert(not th._lijnen.visible, "lijnen naar de steiger weg")
	_assert((m.phys.static_obstacles[th._obst_i]["a"] as Vector2).distance_to(th.ship.capsule()["a"]) < 0.2, "de botsing vaart mee")

	# midden op de plas: stuurwiel loslaten en naar buiten lopen terwijl de boot nog vaart
	th.ship.reset_state(0.0, 0.0, 0.7)
	th.ship.lever = 0.6
	for i in 600:
		th.physics(DT)
	await _tap(KEY_ENTER)
	_assert(not th.driving and w.on_foot and th.binnen(), "Enter: stuurwiel los, je staat binnen")
	_assert(th.ship.speed > 1.0, "de boot loopt nog uit (%.1f km/u)" % (th.ship.speed * 3.6))
	var l0 := _lok(m)
	for i in 60:
		th.physics(DT)
		w.update(DT)
	_assert(l0.distance_to(_lok(m)) < 0.05, "je vaart mee als je stilstaat")
	await _loop(m, 0.25, -0.5)
	_assert(await _loop(m, 0.1, -0.68) and await _loop(m, -1.2, -0.68) and not th.binnen(), "door de deur naar buiten, varend")
	_assert(th.aan_boord and not w.swim, "nog aan boord")

	# terug naar de box: lopend aan boord, en aan het stuurwiel met je vlet in de sleep
	m.terug_naar_start()
	th.physics(DT)
	w.update(DT)
	_assert(th.in_box() and th.moored and th.aan_boord and not th.ship.running, "terug: de Thor ligt vast in zijn box en jij staat er nog op")
	m.terug_naar_start()
	for i in 5:
		w.update(DT)
	_assert(w.on_foot and not th.aan_boord and w.site.on_jetty(w.p.x, w.p.z), "nog een keer: jij staat op de steiger")
	th._neem_wiel()
	th.moored = false
	th.ship.reset_state(0.0, 0.0, 0.7)
	th.ship.start_engine()
	th.ship.lever = 0.6
	th.sleep.haak("vlet", 6.0)
	_assert(str(m.menu_regels()[0][0]) == "Boot terug naar de box", "Esc-menu: '%s'" % m.menu_regels()[0][0])
	m.terug_naar_start()
	for i in 120:
		th.physics(DT)
	_assert(th.driving and th.in_box() and th.moored and not th.ship.running and th.ship.lever == 0.0, "varend: de Thor ligt vast in zijn box, motor uit")
	_assert(not th.aangehaakt() and m.phys.trek.is_empty(), "de sleep is los")
	print("DONE: %d failures" % fails)
	quit(1 if fails > 0 else 0)
