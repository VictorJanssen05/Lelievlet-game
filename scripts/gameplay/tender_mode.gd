class_name TenderMode
extends Node
## RIB-tender (2,5 m, motor 25 pk) als bestuurbare boot naast je lelievlet.
## Fysica: RibPhysics (scripts/physics/rib_physics.gd), model: RibBuilder.
## Voorlopig alleen via een ontwikkeltoets op te roepen; later via de motor in de groene loods.
##
## Besturing aan boord: W gas · S achteruit · A/D sturen · Q/E motor in-/uittrimmen · Enter uitstappen.

const BOARD_R := 2.6
const RIGHT_AFTER := 2.0          # s omgeslagen → weer rechtop gezet

var main: Node
var net: NetClient = null         # samen zeilen: de server rekent de RIB, wij rekenen vooruit
var rib := RibPhysics.new()
var model := RibBuilder.new()
var node: Node3D
var driver: Sailor
var active := false               # ligt in het water
var driving := false              # jij zit erin
var throttle_cmd := 0.0
var wheelie_t := 0.0              # s, huidige wheelie (boeg > 10° los van het water)
var best_wheelie := 0.0
var steer_cmd := 0.0
var trim_cmd := 0.4
var best_air := 0.0
var _uit: Variant = null          # samen zeilen: hier sta je straks aan wal, zodra de server je uit de RIB laat
var _prev := {}                   # waar je vandaan kwam (te voet of in de vlet)
var _cap_t := 0.0
var _t := 0.0
var prompts: InteractPrompts
var feel := RibFeel.new()
var _warn_lbl: Label
var _rpm := 0.0

# HUD
var _hud: CanvasLayer
var _speed_lbl: Label
var _info_lbl: Label
var _air_lbl: Label
var _hint: Label

# Motorgeluid
var _motor_klank: MotorKlank


func setup(m: Node) -> void:
	main = m
	var site := _site()
	if site != null:
		rib.water_override = func(x: float, z: float) -> bool: return site.near_inlet(x, z, 0.4)
	node = model.build()
	node.visible = false
	main.add_child(node)
	var look: Dictionary = {}
	var crew: Array = main.player_boat["parts"]["crew"]
	if crew.size() > 0:
		look = (crew[0]["node"] as Sailor).look
	driver = Sailor.new(look)
	driver.word_mens()
	driver.visible = false
	node.add_child(driver)
	_build_hud()
	_build_sound()
	net = main.net
	prompts = InteractPrompts.new()
	add_child(prompts)
	prompts.setup(main, self)
	if site != null and site.rib_klaar:
		if net == null:
			_leg_klaar(site)
		else:
			_lig = RibBuilder.new().build()      # zolang niemand een RIB in deze box heeft
			main.add_child(_lig)


var _lig: Node3D


func _leg_klaar(site: MaasgroepSite) -> void:
	var l := site.rib_launch()
	var p: Vector2 = l["p"]
	rib.reset_state(p.x, p.y, float(l["hdg"]), 0.0)
	rib.trim = 0.4
	throttle_cmd = 0.0
	steer_cmd = 0.0
	best_air = 0.0
	active = true
	node.visible = true


## Samen zeilen: het beeld van de RIB in zijn box, zolang daar geen echte ligt.
func _lig_beeld() -> void:
	var l := _site().rib_launch()
	var p: Vector2 = l["p"]
	_lig.visible = not active
	for id: int in net.rib_standen:
		var s := net.kijk_rib(id)
		_lig.visible = _lig.visible and (s["pos"] as Vector3).distance_to(Vector3(p.x, 0.0, p.y)) > 4.0
	_lig.position = Vector3(p.x, main.env.water_height(p.x, p.y, main.env.sim_time), p.y)
	_lig.rotation = Vector3(0.0, PI * 0.5 - float(l["hdg"]), 0.0)


# ------------------------------------------------------------------ invoer
## De oproeptoets: alleen in Vrij rondzeilen.
func _input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo and Toetsen.code(ev) == KEY_F6:
		if driving:
			_despawn()
		else:
			_spawn_and_board()
		get_viewport().set_input_as_handled()


## true = deze toets is door de tender afgehandeld (aangeroepen vanuit main._unhandled_input)
func handle_key(ev: InputEventKey) -> bool:
	if not driving and prompts != null and prompts.handle_key(ev):
		return true
	var code := Toetsen.code(ev)
	if code == KEY_ENTER:
		if driving:
			_leave()
			return true
		if active and main.walker != null and main.walker.on_foot and _foot_dist() < BOARD_R:
			_board()
			return true
	if driving and code in [KEY_SPACE, KEY_F, KEY_Z, KEY_7, KEY_8, KEY_L, KEY_K, KEY_U]:
		return true   # zeiltoetsen doen niets in de RIB
	return false


func _foot_dist() -> float:
	var w = main.walker
	return Vector2(w.p.x - rib.pos.x, w.p.z - rib.pos.z).length()


# ------------------------------------------------------------------ spawnen, in- en uitstappen
func _site() -> MaasgroepSite:
	var wb = main.get("world_builder")
	return wb.site if wb != null else null


## De motor van de motorbok in de loods pakken: de RIB ligt daarna in het insteekhaventje
## langs de kade. Loop erheen en stap in met Enter.
func launch_from_shed() -> void:
	var site := _site()
	if site == null or driving:
		return
	if main.helling != null and main.helling.in_gebruik():
		_flash("De helling is bezet: er staat een vlet op de kar.")
		return
	var l := site.rib_launch()
	var p: Vector2 = l["p"]
	if net != null:
		net.vraag_rib("water")
		_flash("De RIB ligt %s. Loop erheen en stap in met Enter." % site.rib_plek)
		return
	_leg_klaar(site)
	var w = main.walker
	_prev = {"on_foot": true, "p": w.p if w != null else Vector3(p.x, 0.7, p.y), "hdg": w.hdg if w != null else 0.0}
	_flash("De RIB ligt %s. Loop erheen en stap in met Enter." % site.rib_plek)


## Terug naar de box (R vasthouden of het menu): de RIB ligt weer in het haventje, met jou erin.
func naar_box() -> void:
	throttle_cmd = 0.0
	steer_cmd = 0.0
	if net != null:
		net.vraag_reset()
		_flash("De RIB ligt weer %s" % _site().rib_plek)
		return
	var site := _site()
	var l := site.rib_launch()
	var p: Vector2 = l["p"]
	var hdg := float(l["hdg"])
	# staat er een vlet op de kar of ligt je vlet daar, dan ervoor op het water
	var vol: bool = main.helling != null and main.helling.in_gebruik() or p.distance_to(Vector2(main.phys.pos.x, main.phys.pos.z)) < site.rib_ruimte
	if vol:
		p = _find_spot(Vector3(p.x, 0.0, p.y))
		hdg = _out_heading(p)
	rib.reset_state(p.x, p.y, hdg, 0.0)
	rib.trim = 0.4
	trim_cmd = 0.4
	_cap_t = 0.0
	wheelie_t = 0.0
	feel.reset(main.camera)
	main.cam_yaw = yaw() + PI
	_flash("De plek is bezet: de RIB ligt er vlak voor" if vol else "De RIB ligt weer %s" % site.rib_plek)


## RIB weer uit het water halen (de motor hangt dan weer op de bok).
func retrieve() -> void:
	if not active or driving:
		return
	if net != null:
		net.vraag_rib("weg")
	active = false
	node.visible = false
	_flash("De RIB is opgeruimd; de motor hangt weer op de bok.")


func _spawn_and_board() -> void:
	var w = main.walker
	var ph = main.phys
	var on_foot: bool = w != null and w.on_foot
	var ref: Vector3 = w.p if on_foot else ph.pos
	_prev = {"on_foot": on_foot, "p": ref, "hdg": w.hdg if on_foot else ph.get_compass_heading()}
	if net != null:
		net.vraag_rib("in")
		return
	var spot := _find_spot(ref)
	rib.reset_state(spot.x, spot.y, _out_heading(spot), 0.02)
	rib.trim = 0.4
	best_air = 0.0
	active = true
	node.visible = true
	_board()


func _board() -> void:
	if net != null and not net.op_rib():
		net.vraag_rib("in")      # zodra de server het goedvindt: _net_beeld
		return
	var w = main.walker
	var ph = main.phys
	if w != null:
		if not w.on_foot and w.moor == null and w.neuslijn == null:
			w.moor = {"x": ph.pos.x, "z": ph.pos.z, "hdg": ph.get_compass_heading()}   # vlet blijft liggen
		w.on_foot = false
		w.away = true
		w.sailor.visible = false
	_achter_het_stuur()


func _achter_het_stuur() -> void:
	driving = true
	driver.visible = true
	_hud.visible = true
	if main.hud != null:
		main.hud.visible = false
	main.cam_dist = 7.5
	main.cam_pitch = 0.2
	var f := rib.basis.x
	main.cam_yaw = atan2(-f.z, f.x) + PI


func _leave() -> void:
	if rib.speed > 1.5:
		_flash("Eerst gas eraf en bijna stil liggen.")
		return
	var w = main.walker
	var best = null
	var bd := 1e9
	for a in 24:
		for r in [1.4, 2.0, 2.8]:
			var ang := float(a) / 24.0 * TAU
			var x: float = rib.pos.x + cos(ang) * r
			var z: float = rib.pos.z + sin(ang) * r
			var s: Dictionary = w.surface_at(x, z)
			if not w.droog(s, rib.pos):
				continue
			if r < bd:
				bd = r
				best = Vector2(x, z)
	if best == null:
		_flash("Te ver van de steiger of de kant: vaar er tot ~2 m naartoe.")
		return
	var bv: Vector2 = best
	if net != null:
		_uit = bv
		net.vraag_rib("uit")
		return
	_stap_uit(bv)


func _stap_uit(bv: Vector2) -> void:
	var w = main.walker
	_exit_driving()
	w._to_foot(Vector3(bv.x, 0.0, bv.y), atan2(bv.x - rib.pos.x, -(bv.y - rib.pos.z)))
	_flash("De RIB blijft hier liggen. Enter bij de RIB = weer instappen.")


func _despawn() -> void:
	if net != null and net.op_rib():
		net.vraag_rib("weg")
		return
	_exit_driving()
	active = false
	node.visible = false
	var w = main.walker
	if w == null:
		return
	if bool(_prev.get("on_foot", false)):
		w._to_foot(_prev["p"], float(_prev["hdg"]))
	else:
		w.on_foot = false
		if net == null or not net.droog:
			w.moor = null
		main.cam_dist = 12.0


func _exit_driving() -> void:
	driving = false
	throttle_cmd = 0.0
	steer_cmd = 0.0
	rib.throttle = 0.0
	rib.steer = 0.0
	driver.visible = false
	feel.reset(main.camera)
	_hud.visible = false
	if main.hud != null:
		main.hud.visible = true
	if main.walker != null:
		main.walker.away = false


## open water dicht bij ref: niet op het land en vrij van kade, steigers, boten en je vlet
func _find_spot(ref: Vector3) -> Vector2:
	var lake: LakeData = main.lake
	for r in [5.0, 8.0, 12.0, 16.0, 22.0, 30.0, 42.0, 60.0]:
		for k in 16:
			var ang := float(k) / 16.0 * TAU
			var p := Vector2(ref.x + cos(ang) * r, ref.z + sin(ang) * r)
			if lake.land_sdf(p.x, p.y) > -3.0:
				continue
			if _clear(p, 2.2):
				return p
	return Vector2(ref.x, ref.z)


func _clear(p: Vector2, margin: float) -> bool:
	for ob: Dictionary in main.phys.static_obstacles + main.phys.obstacles + main.phys.havens.bij(p.x, p.y):
		var a: Vector2 = ob["a"]
		var b: Vector2 = ob["b"]
		var ab := b - a
		var tt := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
		if p.distance_to(a + ab * tt) < float(ob["r"]) + margin:
			return false
	return p.distance_to(Vector2(main.phys.pos.x, main.phys.pos.z)) > 5.0


func _out_heading(p: Vector2) -> float:
	var g: Vector2 = main.lake.land_grad(p.x, p.y)
	if g.length() < 1e-4:
		return main.phys.get_compass_heading()
	return atan2(-g.x, g.y)   # weg van de kant


# ------------------------------------------------------------------ samen zeilen
## Bediening zoals hij naar de server gaat (de trim van de motor reist mee als "outhaul").
func bediening() -> Dictionary:
	return {"rudder": steer_cmd, "lever": throttle_cmd, "outhaul": trim_cmd}


## In- en uitstappen zoals de server het ziet.
func _net_beeld() -> void:
	var ik := net.op_rib()
	if ik != driving:
		if ik:
			trim_cmd = rib.trim
			best_air = 0.0
			active = true
			if _prev.is_empty():
				_prev = {"on_foot": main.walker.on_foot, "p": main.walker.p, "hdg": main.walker.hdg}
			_uit = null
			_board()
			_flash("Je vaart de RIB. W = gas, A/D = sturen, Q/E = motor trimmen. Enter = uitstappen bij de kant")
		elif _uit != null:
			_stap_uit(_uit)
			_uit = null
		else:
			_despawn()
	active = net.rib_standen.has(net.mijn_id)
	node.visible = active
	if _lig != null:
		_lig_beeld()
	if active and not ik:
		var s := net.kijk_rib(net.mijn_id)
		NetProtocol.zet_rib(rib, s)
		rib.throttle = 0.0
		rib.steer = s["steer"]
		rib.trim = s["trim"]
		rib.pos.y += main.lake.water_y(main.env, rib.pos.x, rib.pos.z, main.env.sim_time) - main.lake.water_y(main.env, rib.pos.x, rib.pos.z, net.kijk_tik * NetProtocol.TIK)


func _net_stap(dt: float) -> void:
	NetWereld.stuur_rib(rib, NetProtocol.lees_invoer(NetProtocol.pak_invoer(bediening())))
	var los: bool = rib.airborne and rib.air_time > 0.15
	var geraakt := rib.impact_count
	var vaart := rib.speed
	rib.step(main.env, main.lake, dt)
	if driving and rib.impact_count > geraakt:
		if main.audio_sys != null:
			main.audio_sys.botsing(vaart)
	if los and not rib.airborne:
		Pad.tril(0.5, 0.9, 0.22)
	best_air = maxf(best_air, rib.air_time)
	wheelie_t = wheelie_t + dt if rib.wheelie > 0.0 and rib.speed > 3.0 else 0.0
	best_wheelie = maxf(best_wheelie, wheelie_t)


## Ontwikkelmodus en de turbo allebei aan (Esc > Instellingen > Scherm en hulp).
static func turbo_aan() -> bool:
	return OntwikkelPaneel.staat_aan() and bool(Voorkeuren.wil("rib_turbo"))


# ------------------------------------------------------------------ elke physics-stap (60 Hz)
func physics(dt: float) -> void:
	if not active:
		return
	rib.turbo = net == null and turbo_aan()      # bij samen zeilen rekent de server, met de gewone motor
	if net != null:
		if not net.op_rib():
			return
		_net_stap(dt)      # met precies de bediening die net verstuurd is
	else:
		trim_cmd = rib.trim
	var thr := 0.0
	var st := 0.0
	if driving:
		if Toetsen.ingedrukt("rib_gas"):
			thr += 1.0
		if Toetsen.ingedrukt("rib_achteruit"):
			thr -= 1.0
		if Toetsen.ingedrukt("rib_links"):
			st -= 1.0
		if Toetsen.ingedrukt("rib_rechts"):
			st += 1.0
		if Toetsen.ingedrukt("rib_trim_in"):
			trim_cmd = clampf(trim_cmd - dt * 0.5, 0.0, 1.0)
		if Toetsen.ingedrukt("rib_trim_uit"):
			trim_cmd = clampf(trim_cmd + dt * 0.5, 0.0, 1.0)
		thr = clampf(thr + Pad.gas - Pad.rem, -1.0, 1.0)
		st = clampf(st + Pad.stuur, -1.0, 1.0)
	throttle_cmd = move_toward(throttle_cmd, thr, dt * (1.6 if absf(thr) > absf(throttle_cmd) else 2.5))
	steer_cmd = move_toward(steer_cmd, st, dt * (3.5 if st != 0.0 else 4.5))
	if net != null:
		return
	rib.throttle = throttle_cmd
	rib.steer = steer_cmd
	rib.trim = trim_cmd
	# botsen met kade/steigers/afgemeerde boten en met je eigen vlet
	var ph = main.phys
	var f: Vector3 = ph.get_forward_xz()
	var c := Vector2(ph.pos.x, ph.pos.z)
	var fv := Vector2(f.x, f.z)
	rib.obstacles = ph.static_obstacles + [{"a": c - fv * 2.2, "b": c + fv * 2.2, "r": 0.9}] + ph.havens.bij(rib.pos.x, rib.pos.z)
	var los: bool = rib.airborne and rib.air_time > 0.15
	var geraakt := rib.impact_count
	var vaart := rib.speed
	rib.step(main.env, main.lake, dt)
	if driving and rib.impact_count > geraakt:
		if main.audio_sys != null:
			main.audio_sys.botsing(vaart)
	if driving and los and not rib.airborne:
		Pad.tril(0.5, 0.9, 0.22)      # klap van het neerkomen
	best_air = maxf(best_air, rib.air_time)
	wheelie_t = wheelie_t + dt if rib.wheelie > 0.0 and rib.speed > 3.0 else 0.0
	best_wheelie = maxf(best_wheelie, wheelie_t)
	# omgeslagen of gezonken: na even weer rechtop
	if rib.is_capsized() or rib.pos.y < -2.0 or is_nan(rib.pos.x):
		_cap_t += dt
		if _cap_t > RIGHT_AFTER:
			_cap_t = 0.0
			var p := rib.pos if not is_nan(rib.pos.x) else Vector3(_prev["p"])
			rib.reset_state(p.x, p.z, rib.get_compass_heading() if not is_nan(rib.pos.x) else 0.0, 0.05)
			rib.pos.y += main.lake.peil(p.x, p.z, main.env.sim_time)
			_flash("Omgeslagen! De RIB is weer rechtop gezet.")
	else:
		_cap_t = 0.0


# ------------------------------------------------------------------ elke frame: model, bestuurder, HUD, geluid
func update_visual(dt: float) -> void:
	if net != null:
		_net_beeld()
	if prompts != null:
		prompts.update(dt)
	var wb = main.get("world_builder")
	var sb: MaasgroepBuilder = wb.site_builder if wb != null else null
	if sb != null and sb.motor_stand != null:
		var mm := sb.motor_stand.get_node_or_null("RibMotor")
		if mm != null:
			mm.visible = not active      # de motor zit op de RIB zolang die in het water ligt
	if not active:
		return
	_t += dt
	node.transform = rib.get_transform()
	var target_rpm := 0.0 if not driving else 900.0 + 4800.0 * absf(throttle_cmd) * (1.0 if rib.thrust > 0.0 or throttle_cmd == 0.0 else 1.15)
	if rib.airborne or rib.thrust == 0.0 and absf(throttle_cmd) > 0.1:
		target_rpm = 900.0 + 5600.0 * absf(throttle_cmd)   # schroef uit het water: toeren schieten omhoog
	target_rpm += 1700.0 * rib.vent * absf(throttle_cmd)    # schroef slaat door: motor giert
	target_rpm = minf(target_rpm, 6600.0)                    # toerenbegrenzer
	_rpm = lerpf(_rpm, target_rpm, minf(1.0, dt * (9.0 if target_rpm > _rpm else 4.0)))   # tweetakt: toeren schieten op
	model.pose(rib.uitslag(), lerpf(-0.05, 0.12, rib.trim), _rpm, dt)
	if driving:
		feel.update(dt, rib, main.camera, throttle_cmd)
		_pose_driver()
		_update_hud()
	_feed_sound()


func _pose_driver() -> void:
	# voorover bij opplaneren en wheelie, achterover geduwd bij een gasstoot
	zet_bestuurder(driver, model, rib.steer, _t, 0.15 * clampf(rib.trim_angle * 6.0, -0.5, 1.0) + 0.6 * clampf(rib.wheelie, 0.0, 1.0) - 0.3 * clampf(feel.accel / 7.0, -0.6, 1.0), rib.hang)


## Zit op de bakboordtube, benen naar binnen, rechterhand aan het draaigas van de helmstok.
static func zet_bestuurder(d: Sailor, m: RibBuilder, stuur: float, t: float, voorover: float = 0.0, opzij: float = 0.0) -> void:
	if d.mens != null:
		_zet_mens(d, m, stuur, t, voorover, opzij)
		return
	d.pose({"mode": "stand", "t": t})
	d.position = Vector3(-0.42, RibBuilder.TUBE_Y + RibBuilder.TUBE_R + 0.03 - Sailor.HIP_H, -0.47)
	d.rotation = Vector3(-0.05 - stuur * 0.04, -0.35, 0.0)
	for l in d.legs:
		(l["thigh"] as Node3D).rotation.z = 1.35
		(l["knee"] as Node3D).rotation.z = -1.5
	d.chest.rotation.z = -0.12 - voorover
	d.reach(1, m.tiller_grip.global_position)


## Hetzelfde voor een echt mens: billen op de tube, voeten op de vloer tussen de tubes, linkerhand op de knie.
static func _zet_mens(d: Sailor, m: RibBuilder, stuur: float, t: float, voorover: float, opzij: float) -> void:
	var heup := Vector3(-0.42, RibBuilder.TUBE_Y + RibBuilder.TUBE_R + MensZit.ZIT_HOOGTE - 0.015, -0.49)
	d.basis = Basis(Vector3.RIGHT, opzij) * Basis.from_euler(Vector3(-0.05 - stuur * 0.04, -0.75, 0.0))      # leunt vanaf de heup de bocht in
	d.position = heup - d.basis * Vector3(0.0, Sailor.HIP_H, 0.0)
	var naar := d.transform.affine_inverse()
	var p := d.mens
	p.begin(Vector3(0.0, Sailor.HIP_H, 0.0), Basis(Vector3.RIGHT, -0.08))
	p.romp(0.16 + voorover + 0.012 * sin(t * 1.6), Basis.IDENTITY, 0.55 + 0.10 * sin(t * 0.42), 0.02)
	p.voet(0, naar * Vector3(0.02, RibBuilder.DECK_Y + Mens.ENKEL, -0.17), Vector3(1.0, 0.0, -0.10))
	p.voet(1, naar * Vector3(-0.16, RibBuilder.DECK_Y + Mens.ENKEL, 0.0), Vector3(1.0, 0.0, 0.15))
	if d.is_inside_tree():
		p.hand(1, d.to_local(m.tiller_grip.global_position), 1.0)
	p.hand(0, p.knie(0).lerp(p.heupgewricht(0), 0.28) + Vector3(0.0, 0.075, 0.0), 0.0)


func yaw() -> float:
	var f := rib.basis.x
	return atan2(-f.z, f.x)


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	_hud.visible = false
	add_child(_hud)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5; box.anchor_right = 0.5
	box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.offset_left = -260; box.offset_right = 260
	box.offset_top = -210; box.offset_bottom = -34
	box.alignment = BoxContainer.ALIGNMENT_END
	_hud.add_child(box)
	_warn_lbl = _lbl(box, 26, Color(1.0, 0.3, 0.22))
	_air_lbl = _lbl(box, 30, Color(1.0, 0.85, 0.15))
	_speed_lbl = _lbl(box, 44, Color.WHITE)
	_info_lbl = _lbl(box, 17, Color(0.92, 0.95, 1.0))
	_hint = _lbl(box, 14, Color(1, 1, 1, 0.65))


func _hint_tekst() -> String:
	if Pad.actief:
		return "%s gas · %s achteruit · linkerstick sturen · %s/%s motor trimmen (uitgetrimd + gasstoot = wheelie) · %s uitstappen bij de kant" % [Pad.naam(Pad.TRIGGER_R), Pad.naam(Pad.TRIGGER_L), Pad.naam(JOY_BUTTON_LEFT_SHOULDER), Pad.naam(JOY_BUTTON_RIGHT_SHOULDER), Pad.naam(JOY_BUTTON_X)]
	return "%s gas · %s achteruit · %s/%s sturen · %s/%s motor trimmen (uitgetrimd + gasstoot = wheelie) · %s uitstappen bij de kant" % ["rib_gas", "rib_achteruit", "rib_links", "rib_rechts", "rib_trim_in", "rib_trim_uit", "instappen"].map(Toetsen.naam)


func _lbl(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func _update_hud() -> void:
	_hint.text = _hint_tekst()
	_speed_lbl.text = "%d km/u" % int(round(rib.speed * 3.6))
	var warn := feel.warning(rib)
	_warn_lbl.text = warn
	_warn_lbl.modulate.a = 1.0 if warn == "" or fmod(_t, 0.5) < 0.33 else 0.35   # knippert
	var gas := int(round(absf(throttle_cmd) * 100.0))
	var bar := ""
	for i in 10:
		bar += "|" if float(i) < absf(throttle_cmd) * 10.0 - 0.01 else "·"
	var state := "VLIEGEN" if rib.airborne else ("PLANEREN" if rib.planing else ("varen" if rib.speed > 0.5 else "stil"))
	_info_lbl.text = ("TURBO 100 pk   ·   " if rib.turbo else "") + "%s [%s] %d%%   ·   trim %d%%   ·   %s   ·   %d tpm" % ["Achteruit" if throttle_cmd < -0.01 else "Gas", bar, gas, int(rib.trim * 100.0), state, int(_rpm / 10.0) * 10]
	if wheelie_t > 0.3:
		var deg := int(rad_to_deg(rib.wheelie))
		_air_lbl.text = "WHEELIE %d°  %.1f s" % [deg, wheelie_t]
	elif rib.airborne and rib.air_time > 0.12:
		_air_lbl.text = "VLIEGEN! %.1f s" % rib.air_time
	elif feel.stopwatch_text() != "":
		_air_lbl.text = feel.stopwatch_text()
	elif best_wheelie > 0.5 or best_air > 0.12:
		var parts := []
		if best_air > 0.12:
			parts.append("langste vlucht %.1f s" % best_air)
		if best_wheelie > 0.5:
			parts.append("langste wheelie %.1f s" % best_wheelie)
		_air_lbl.text = "   ·   ".join(parts)
	else:
		_air_lbl.text = ""


func _flash(txt: String) -> void:
	if main.hud != null and main.hud.has_method("flash_tip"):
		main.hud.flash_tip(txt)


# ------------------------------------------------------------------ motorgeluid (opname van een echte buitenboordmotor)
func _build_sound() -> void:
	_motor_klank = MotorKlank.new()
	add_child(_motor_klank)
	_motor_klank.setup("rib_laag", 900.0, "rib_hoog", 4500.0, 0.55)


func _feed_sound() -> void:
	var aan: bool = active and driving and main.audio_sys != null and main.audio_sys.enabled
	var cam: Camera3D = main.camera
	var dist := cam.global_position.distance_to(rib.pos) if cam != null else 5.0
	_motor_klank.update(aan, _rpm, clampf(1.6 / maxf(dist * 0.25, 1.0), 0.05, 1.0) * (0.45 + 0.55 * absf(throttle_cmd)))
