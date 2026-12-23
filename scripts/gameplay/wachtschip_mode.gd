class_name WachtschipMode
extends Node
## De Avontuur varen (Vrij rondzeilen): loop over de loopplank aan boord, doe de deur van de stuurhut open (E), loop naar
## binnen en pak met Enter het stuurwiel (AvontuurLopen, net als op de Thor).
## Fysica: WachtschipPhysics (scripts/physics/wachtschip_physics.gd). Model: AvontuurBuilder + AvontuurStuurhut.
##
## Besturing: W/S handel (vooruit, neutraal, achteruit; verder = meer toeren) · Q handel neutraal · A/D stuurwiel ·
## E motor starten/stoppen · L trossen los/vast · U stuurhut omhoog/omlaag · Spatie scheepshoorn · C camera
## ("Aan boord" = vanuit de stuurhut, first person) · Enter stuurwiel loslaten (je staat dan in de stuurhut).

const LEVER_RATE := 0.55          # handel per seconde
const WHEEL_RATE := 0.9           # stuurwiel per seconde (−1..1)
const HUT_TIJD := 8.0             # s om de stuurhut te strijken of op te zetten
const WIEL_OMW := 2.0             # omwentelingen van het stuurwiel van midden tot hard over

var main: Node
var ship := WachtschipPhysics.new()
var bouw: AvontuurBuilder
var node: Node3D
var driver: Sailor
var lijnen: AvontuurLijnen         # koplijn, voorspring, achterspring en achterlandvast (echte touwen in de fysica)
var lopen: AvontuurLopen           # over het dek lopen, de deur van de stuurhut open, het stuurwiel pakken
var driving := false
var net: NetClient = null         # samen zeilen: wie stuurt rekent hem uit, de anderen volgen (NetVoet verstuurt)
var _wie := 0                     # samen zeilen: wie hem nu stuurt
var moored := true                # ligt helemaal vast (alle landvasten vast op de ligplaats, of elders aan de kant): schip staat stil
var hut_doel := 0.0               # 0 = stuurhut omhoog, 1 = omlaag
var hut_f := 0.0
var contact := false              # contactsleutel om
var uren := 6711.52               # Hobbs-urenteller (stand op de foto)
var olie := 0.0                   # bar
var temp := 14.0                  # °C koelwater
var amp := 0.0
var _laad := 0.0                  # s sinds het starten (dynamo laadt de accu bij)
var _obst_i := -1                 # plek van de Avontuur in phys.static_obstacles
var _hoorn := false
var _t := 0.0
var _schroef_hoek := 0.0
var _thuis := Vector3.ZERO        # ligplaats aan de onderste steiger (x, yaw, z)

var _hud: CanvasLayer
var _info: Label
var _hint: Label
var _snd: AudioStreamPlayer
var _gen: AudioStreamGeneratorPlayback
var _ph := 0.0
var _hph := 0.0


func setup(m: Node) -> bool:
	main = m
	net = main.net
	var wb = main.get("world_builder")
	var sb = wb.site_builder if wb != null else null
	if sb == null or sb.avontuur == null:
		return false
	bouw = sb.avontuur
	node = bouw.g
	ship.reset_state(node.position.x, node.position.z, node.rotation.y)
	_thuis = Vector3(ship.pos.x, ship.yaw, ship.pos.z)
	# de Avontuur in de vaste botsing opzoeken: die capsule gaat straks met het schip mee
	var c := Vector2(node.position.x, node.position.z)
	var obs: Array = main.phys.static_obstacles
	for i in obs.size():
		var ob: Dictionary = obs[i]
		var mid: Vector2 = (ob["a"] + ob["b"]) * 0.5
		if mid.distance_to(c) < 0.5 and absf(float(ob["r"]) - WachtschipPhysics.BEAM * 0.5) < 0.05:
			_obst_i = i
	var look: Dictionary = {}
	var crew: Array = main.player_boat["parts"]["crew"]
	if crew.size() > 0:
		look = (crew[0]["node"] as Sailor).look
	driver = Sailor.new(look)
	driver.word_mens()
	driver.visible = false
	node.add_child(driver)
	lijnen = AvontuurLijnen.new()
	main.add_child(lijnen)
	lijnen.setup(self, ship.get_transform())
	lopen = AvontuurLopen.new(self)
	if main.walker != null:
		main.walker.schepen.append(lopen)
	_build_hud()
	_build_sound()
	return true


# ------------------------------------------------------------------ invoer
## true = deze toets is door de Avontuur afgehandeld (aangeroepen vanuit main._unhandled_input)
func handle_key(ev: InputEventKey) -> bool:
	var code := Toetsen.code(ev)
	if not driving:
		if code != KEY_ENTER or not lopen.aan_boord:
			return false
		if lopen.bij_wiel() and net != null:
			net.vraag_avontuur(true)      # zie _net_beeld
		elif lopen.bij_wiel():
			_neem_wiel()
		else:
			_flash("Loop door een deur de stuurhut in, naar het stuurwiel, en druk op Enter")
		return true
	match code:
		KEY_ENTER:
			if net != null:
				net.vraag_avontuur(false)
			else:
				_los_wiel()
		KEY_Q:
			ship.lever = 0.0
			_flash("Handel in neutraal")
		KEY_E:
			_motor()
		KEY_U:
			hut_doel = 0.0 if hut_doel > 0.5 else 1.0
			_flash("Stuurhut omlaag: dak eraf, ramen klappen weg" if hut_doel > 0.5 else "Stuurhut omhoog")
		KEY_L:
			_trossen()
		KEY_1, KEY_2, KEY_3, KEY_4:
			lijn_wissel(code - KEY_1)
		KEY_C:
			return false                 # camera: main
		_:
			if code in [KEY_F, KEY_Z, KEY_7, KEY_8, KEY_K, KEY_SPACE, KEY_P, KEY_O, KEY_G, KEY_B, KEY_T]:
				return true              # zeiltoetsen doen niets op de Avontuur
			return false
	return true


func _motor() -> void:
	if ship.running:
		ship.stop_engine()
		contact = false
		_flash("Motor uit (stopkabel)")
		return
	contact = true
	if ship.start_engine():
		_laad = 0.0
		_flash("Bedford start: tuk-tuk-tuk")
	else:
		_flash("Eerst de handel in neutraal (Q), dan starten")


## L: alle landvasten los, of (stil, bij de ligplaats) allemaal vast. Elders vastmaken aan de kant zonder losse lijnen.
func _trossen() -> void:
	if moored or lijnen.aantal_vast() > 0:
		moored = false
		for i in AvontuurLijnen.LIJNEN.size():
			lijnen.zet(i, false)
		_flash("Alle landvasten los: je vaart vrij")
		return
	if ship.speed > 0.4:
		_flash("Eerst stil liggen, dan vastmaken")
		return
	if _dichtbij_thuis(6.0):
		var n := 0
		for i in AvontuurLijnen.LIJNEN.size():
			if lijnen.zet(i, true):
				n += 1
		_flash("%d landvasten vast; de bemanning haalt ze in" % n if n > 0 else "Te ver van de steiger om de lijnen over te geven")
		return
	if _naast_kant() == Vector2.INF:
		_flash("Te ver van de steiger of de kant om vast te maken")
		return
	moored = true
	ship.u = 0.0; ship.v = 0.0; ship.r = 0.0
	_flash("Trossen vast")


## 1–4 (of E bij de bolder): één landvast los of vast.
func lijn_wissel(i: int) -> void:
	if net != null and not driving:      # alleen wie stuurt rekent het schip uit, dus ook de lijnen
		_flash("Pak eerst het stuurwiel, daarna zijn de landvasten van jou")
		return
	var nm := lijnen.naam(i).capitalize()
	if lijnen.vast[i]:
		lijnen.zet(i, false)
		moored = false
		_flash("%s los%s" % [nm, "" if lijnen.aantal_vast() > 0 else ": je vaart vrij"])
	elif lijnen.zet(i, true):
		_flash("%s vast" % nm)
	else:
		_flash("%s: te ver van de bolder op de steiger, of nog te veel vaart" % nm)


## Ligt het midden van het schip binnen r m van zijn ligplaats?
func _dichtbij_thuis(r: float) -> bool:
	return Vector2(ship.pos.x - _thuis.x, ship.pos.z - _thuis.z).length() < r



# ------------------------------------------------------------------ stuurwiel pakken en loslaten
func _neem_wiel() -> void:
	var w = main.walker
	w.on_foot = false
	w.away = true
	w.sailor.visible = false
	lopen.aan_boord = false
	driving = true
	_hud.visible = true
	if main.hud != null:
		main.hud.visible = false
	if main.cam_mode != 2:
		main.cam_dist = 26.0
		main.cam_pitch = 0.32
		main.cam_yaw = ship.yaw + PI
	_flash("E = motor starten, L = trossen los, W = vooruit, U = stuurhut. Enter = stuurwiel loslaten")


## Je laat het stuurwiel los en staat erachter, in de stuurhut (ook midden op de plas: dan drijft hij).
func _los_wiel() -> void:
	driving = false
	ship.lever = 0.0
	ship.rudder_cmd = 0.0
	driver.visible = false
	_hud.visible = false
	if main.hud != null:
		main.hud.visible = true
	var w = main.walker
	var p := ship.get_transform() * AvontuurLopen.STUURPLEK
	w.away = false
	w._to_foot(p, PI * 0.5 - ship.yaw)
	w.p = p
	w.swim = false
	lopen.op_stuurplek()


func in_box() -> bool:
	return _bij_ligplaats()


## Terug naar de box (R vasthouden of het menu): motor uit, alle landvasten vast op zijn eigen plek. Jij blijft aan boord.
func naar_box() -> void:
	ship.stop_engine()
	contact = false
	ship.lever = 0.0
	ship.rudder_cmd = 0.0
	ship.rpm = 0.0
	ship.speed = 0.0
	ship.lijn_kracht = Vector3.ZERO
	ship.reset_state(_thuis.x, _thuis.z, _thuis.y)
	lijnen.zet_bits(15)
	moored = true
	if driving and main.cam_mode != 2:
		main.cam_yaw = _thuis.y + PI
	if net != null:
		net.vraag_reset()        # zo'n sprong neemt de server anders niet van ons aan
	_flash("De Avontuur ligt weer op zijn ligplaats, met alle landvasten vast")


## Een plek om op te stappen (steiger of wal) naast de stuurhut, of INF.
func _naast_kant() -> Vector2:
	var w = main.walker
	if w == null:
		return Vector2.INF
	var f := ship.forward()
	var s := ship.starboard()
	for lx: float in [-6.5, -4.0, -9.0, -1.0, 2.0]:
		for zij: float in [-1.0, 1.0]:
			for uit: float in [0.6, 1.2, 2.0, 2.8]:
				var p := ship.pos + f * lx + s * zij * (WachtschipPhysics.BEAM * 0.5 + uit)
				var su: Dictionary = w.surface_at(p.x, p.z)
				if not bool(su["water"]) and float(su["h"]) > 0.02:
					return Vector2(p.x, p.z)
	return Vector2.INF


# ------------------------------------------------------------------ elke physics-stap (60 Hz)
func physics(dt: float) -> void:
	_t += dt
	if driving:
		var lv := 0.0
		if Toetsen.ingedrukt("schip_vooruit"):
			lv += 1.0
		if Toetsen.ingedrukt("schip_achteruit"):
			lv -= 1.0
		lv += Pad.gas - Pad.rem
		var old := ship.lever
		ship.lever = clampf(ship.lever + lv * LEVER_RATE * dt, -1.0, 1.0)
		# de handel klikt in neutraal: even blijven hangen bij het doorschakelen
		if signf(old) != signf(ship.lever) and old != 0.0:
			ship.lever = 0.0
		var st := 0.0
		if Toetsen.ingedrukt("schip_bb"):
			st -= 1.0
		if Toetsen.ingedrukt("schip_sb"):
			st += 1.0
		st = clampf(st + Pad.stuur, -1.0, 1.0)
		ship.rudder_cmd = clampf(ship.rudder_cmd + st * WHEEL_RATE * dt, -1.0, 1.0)
		_hoorn = Toetsen.ingedrukt("schip_hoorn")
	else:
		_hoorn = false
	if net == null or driving:
		hut_f = move_toward(hut_f, hut_doel, dt / HUT_TIJD)
	ship.hut_f = hut_f
	lopen.update(dt)
	lopen.plank_uit = moored and _bij_ligplaats()
	_motor_meters(dt)
	var ph = main.phys
	if net != null and not driving:
		if _obst_i >= 0 and _obst_i < ph.static_obstacles.size():
			ph.static_obstacles[_obst_i] = ship.capsule()
		return
	if moored:
		# vast aan de trossen: motor mag draaien, het schip blijft liggen (een beetje deinen)
		ship.u = 0.0; ship.v = 0.0; ship.r = 0.0
		var lv := ship.lever
		ship.lever = 0.0 if absf(lv) > WachtschipPhysics.NEUTRAL else lv
		var p := ship.pos
		var y := ship.yaw
		ship.lijn_kracht = Vector3.ZERO
		ship.step(main.env, null, dt)
		ship.pos = p
		ship.yaw = y
		ship.lever = lv
	else:
		var f: Vector3 = ph.get_forward_xz()
		var c := Vector2(ph.pos.x, ph.pos.z)
		var fv := Vector2(f.x, f.z)
		var obs: Array = []
		for i in ph.static_obstacles.size():
			if i != _obst_i:
				obs.append(ph.static_obstacles[i])
		obs.append({"a": c - fv * 2.2, "b": c + fv * 2.2, "r": 0.9})
		if net != null:
			obs += ph.obstacles
		ship.obstacles = obs + ph.havens.bij(ship.pos.x, ship.pos.z)
		var n0 := ship.impact_count
		ship.lijn_kracht = lijnen.kracht(dt) if lijnen.aantal_vast() > 0 else Vector3.ZERO
		ship.step(main.env, main.lake, dt)
		# alle lijnen vast en ingehaald: hij ligt weer stil op zijn plek
		if lijnen.alles_vast() and _dichtbij_thuis(0.25) and absf(wrapf(ship.yaw - _thuis.y, -PI, PI)) < 0.03 and ship.speed < 0.1:
			moored = true
			ship.pos = Vector3(_thuis.x, ship.pos.y, _thuis.z)
			ship.yaw = _thuis.y
			ship.u = 0.0; ship.v = 0.0; ship.r = 0.0
		if ship.impact_count > n0 and driving and (lijnen.aantal_vast() == 0 or ship.last_impact > 0.6):   # tegen de stootkussens
			Pad.tril(0.6, 0.9, 0.35)
			_flash("Bonk! %.1f km/u" % (ship.last_impact * 3.6))
	# de vlet (en de RIB) botsen met de Avontuur waar hij nu ligt
	if _obst_i >= 0 and _obst_i < ph.static_obstacles.size():
		ph.static_obstacles[_obst_i] = ship.capsule()


## Olie, temperatuur, ampère en de urenteller, zoals de meters in de stuurhut.
func _motor_meters(dt: float) -> void:
	var rpm := ship.rpm
	if ship.running:
		uren += dt / 3600.0
		_laad += dt
		olie = clampf(1.7 + 2.6 * clampf((rpm - 450.0) / 1700.0, 0.0, 1.0) - 0.5 * clampf((temp - 40.0) / 40.0, 0.0, 1.0), 0.0, 5.0)
		var last := clampf(ship.engine_q / maxf(WachtschipPhysics.net_torque_nm(rpm), 1.0), 0.0, 1.0)
		var doel := 78.0 + 8.0 * last * clampf((rpm - 1800.0) / 800.0, 0.0, 1.0)
		temp += (doel - temp) * dt / (60.0 if temp < doel else 120.0)
		amp = lerpf(amp, 3.0 + 22.0 * exp(-_laad / 40.0), minf(1.0, dt * 2.0))
	else:
		olie = move_toward(olie, 0.0, dt * 2.0)
		temp += (14.0 - temp) * dt / 900.0
		amp = lerpf(amp, -4.0 if contact else 0.0, minf(1.0, dt * 3.0))


func meters() -> Dictionary:
	return {"olie": olie, "toeren": ship.rpm, "amp": amp, "temp": temp, "uren": uren, "olielamp": contact and olie < 0.5}


# ------------------------------------------------------------------ elke frame
func update_visual(dt: float) -> void:
	if net != null:
		_net_beeld()
	node.transform = ship.get_transform()
	if bouw.roer != null:
		bouw.roer.rotation.y = ship.rudder      # achterlijk naar stuurboord bij roer stuurboord
	if bouw.schroef != null:
		var n_prop := ship.rpm / 60.0 / WachtschipPhysics.GEAR * float(ship.gear)
		_schroef_hoek = fmod(_schroef_hoek + n_prop * TAU * dt * WachtschipPhysics.PROP_HAND, TAU)
		bouw.schroef.rotation.x = _schroef_hoek
	var hut := bouw.hut
	if hut != null:
		if absf(hut.stand - hut_f) > 1e-4:
			hut.zet_stand(hut_f)
		for k in 2:
			hut.zet_deur(k, lopen.deur_f[k])
		hut.toon(ship.rudder / WachtschipPhysics.RUDDER_MAX * WIEL_OMW * TAU, ship.lever, meters())
	lopen.plank.visible = lopen.plank_uit
	var wb = main.get("world_builder")
	var sb = wb.site_builder if wb != null else null
	if sb != null and sb.details != null and sb.details.wacht_lijnen != null:
		sb.details.wacht_lijnen.visible = (moored or lijnen.aantal_vast() > 0) and _dichtbij_thuis(0.8)
	lijnen.toon()
	if driving or _wie != 0:
		_pose_driver()
	if driving:
		_update_hud()
	_feed_sound()


## Samen zeilen: de Avontuur zoals de server hem doorgeeft, en wisselen van stuurman.
func _net_beeld() -> void:
	var s := net.kijk_avontuur()
	if s.is_empty():
		return
	var wie := int(net.avontuur_nu()["stuurman"])
	if wie != _wie:
		_wie = wie
		if wie == net.mijn_id:
			_neem_wiel()
		elif driving:
			_los_wiel()
		driver.visible = wie != 0
		if net.spelers.has(wie):
			driver.set_look(Sailor.clean_look(net.spelers[wie].get("look", {})))
		main.net_spel._ververs_lijst()
	if driving:
		return
	NetProtocol.zet_avontuur(ship, s)
	moored = s["vast"]
	lijnen.zet_bits(s["lijnen"])
	hut_f = ship.hut_f
	hut_doel = roundf(hut_f)
	contact = ship.running


## Ligt hij nog op zijn eigen plek aan de onderste steiger? (dan horen de stootkussens en trossen erbij)
func _bij_ligplaats() -> bool:
	return Vector2(ship.pos.x - _thuis.x, ship.pos.z - _thuis.z).length() < 0.5 and absf(ship.yaw - _thuis.y) < 0.05


func first_person() -> bool:
	return driving and main.cam_mode == 2


func _pose_driver() -> void:
	driver.visible = not first_person()
	driver.pose({"mode": "stand", "t": _t})
	driver.position = Vector3(AvontuurStuurhut.OOG.x, AvontuurStuurhut.VLOER, 0.0)
	driver.rotation = Vector3(0.0, 0.0, 0.0)
	var hut := bouw.hut
	if hut != null:
		var wiel_g := node.global_transform * AvontuurStuurhut.WIEL
		var sb := node.global_transform.basis.z
		var up := node.global_transform.basis.y
		var a := ship.rudder / WachtschipPhysics.RUDDER_MAX * WIEL_OMW * TAU
		driver.reach(0, wiel_g + (up * cos(a + 0.9) + sb * sin(a + 0.9)) * 0.42)
		driver.reach(1, wiel_g + (up * cos(a - 0.9) + sb * sin(a - 0.9)) * 0.42)


## Camera: vanuit de stuurhut (ogen van de stuurman) of erachter.
func cam_eye() -> Vector3:
	return node.global_transform * AvontuurStuurhut.OOG


func cam_target() -> Vector3:
	return ship.pos + Vector3(0.0, 2.6, 0.0)


func yaw() -> float:
	return ship.yaw


# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	_hud.visible = false
	add_child(_hud)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5; box.anchor_right = 0.5
	box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.offset_left = -330; box.offset_right = 330
	box.offset_top = -120; box.offset_bottom = -24
	box.alignment = BoxContainer.ALIGNMENT_END
	_hud.add_child(box)
	_info = _lbl(box, 20, Color(0.95, 0.97, 1.0))
	_hint = _lbl(box, 14, Color(1, 1, 1, 0.65))


func _lbl(parent: Control, size: int, col: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	parent.add_child(l)
	return l


func handel_tekst() -> String:
	if absf(ship.lever) < WachtschipPhysics.NEUTRAL:
		return "neutraal"
	return "%s %d%%" % ["vooruit" if ship.lever > 0.0 else "achteruit", int(round((absf(ship.lever) - WachtschipPhysics.NEUTRAL) / (1.0 - WachtschipPhysics.NEUTRAL) * 100.0))]


func _update_hud() -> void:
	var roer := rad_to_deg(ship.rudder)
	var roer_s := "midden" if absf(roer) < 1.0 else "%d° %s" % [int(absf(roer)), "SB" if roer > 0.0 else "BB"]
	var motor := "%d tpm" % int(round(ship.rpm / 10.0) * 10.0) if ship.running else "motor uit"
	_info.text = "%s  ·  handel %s  ·  roer %s  ·  %.1f km/u  ·  koers %03d°%s" % [motor, handel_tekst(), roer_s, ship.speed * 3.6, int(ship.compass_deg()), _lijn_tekst()]
	if Pad.actief:
		_hint.text = "%s/%s handel · linkerstick stuurwiel · %s vasthouden: motor, landvasten, stuurhut, hoorn · %s stuurwiel loslaten" % [Pad.TRIGGER_R, Pad.TRIGGER_L, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_X].map(Pad.naam)
		return
	_hint.text = "%s/%s handel · %s neutraal · %s/%s stuurwiel · %s motor · %s koplijn · %s voorspring · %s achterspring · %s achterlandvast · %s alle lijnen · %s stuurhut · %s hoorn · %s camera · %s wiel loslaten" % ["schip_vooruit", "schip_achteruit", "schip_neutraal", "schip_bb", "schip_sb", "schip_motor", "schip_koplijn", "schip_voorspring", "schip_achterspring", "schip_achterlandvast", "schip_trossen", "schip_stuurhut", "schip_hoorn", "camera", "instappen"].map(Toetsen.naam)


func _lijn_tekst() -> String:
	if lijnen.aantal_vast() == 0:
		return "  ·  VAST" if moored else ""
	var uit: Array = []
	for i in AvontuurLijnen.LIJNEN.size():
		if lijnen.vast[i]:
			uit.append(lijnen.naam(i) + (" (strak)" if lijnen.spanning[i] > 3000.0 else ""))
	return "\nvast: " + ", ".join(uit)


func _flash(txt: String) -> void:
	if main.hud != null and main.hud.has_method("flash_tip"):
		main.hud.flash_tip(txt)


# ------------------------------------------------------------------ geluid: Bedford-diesel (6 cilinders) en scheepshoorn
func _build_sound() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.15
	_snd = AudioStreamPlayer.new()
	_snd.stream = gen
	add_child(_snd)
	Voorkeuren.luister(_volume)


func _volume() -> void:
	_snd.volume_db = -9.0 + linear_to_db(maxf(float(Voorkeuren.wil("vol_motor")), 0.0001))


func _feed_sound() -> void:
	var want: bool = (ship.rpm > 50.0 or _hoorn) and main.audio_sys != null and main.audio_sys.enabled and DisplayServer.get_name() != "headless"
	if not want:
		if _snd.playing:
			_snd.stop()
			_gen = null
		return
	if not _snd.playing:
		_snd.play()
		_gen = _snd.get_stream_playback()
	if _gen == null:
		return
	var cam: Camera3D = main.camera
	var dist := cam.global_position.distance_to(ship.pos) if cam != null else 8.0
	var vol := clampf(6.0 / maxf(dist, 6.0), 0.04, 1.0)
	var fire := ship.rpm / 60.0 * 3.0          # viertakt zes cilinders: 3 ontstekingen per omwenteling
	var last := clampf(ship.fuel, 0.15, 1.0)
	var n := _gen.get_frames_available()
	for i in n:
		_ph = fmod(_ph + fire / 22050.0, 1.0)
		var klop := (exp(-_ph * 9.0) * 2.2 - 0.5) * (0.45 + 0.55 * last)
		var s := (klop * 0.45 + (randf() - 0.5) * 0.10 * last) * vol * 0.5 if ship.rpm > 50.0 else 0.0
		if _hoorn:
			_hph = fmod(_hph + 155.0 / 22050.0, 1.0)
			s += (sin(_hph * TAU) * 0.6 + sin(_hph * TAU * 2.0) * 0.3 + sin(_hph * TAU * 3.0) * 0.15) * 0.35
		_gen.push_frame(Vector2(s, s))
