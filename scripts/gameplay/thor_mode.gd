class_name ThorMode
extends Node
## Sleepboot Thor (Vrij rondzeilen): loop van de steiger over het zwemplateau aan boord, door de deur de kajuit in en
## neem het stuurwiel. Je loopt met het bewegende schip mee. Model: ThorBuilder. Fysica: ThorPhysics.
##
## Te voet aan boord: E = deur open/dicht · Enter bij het stuurwiel = sturen.
## Aan het stuurwiel: W/S handel · Q neutraal · A/D stuurwiel · E motor · L trossen · Spatie hoorn · C camera
## ("Aan boord" = door de ogen van de stuurman) · Enter = stuurwiel loslaten en rondlopen.
##
## Slepen (Sleep, SleepBeeld): een vlet dicht bij de beting, of bij de achterste vlet van de sleep, haakt aan met 9.
## Samen zeilen: de server rekent de Thor en de sleep uit. Je loopt aan boord en pakt het stuurwiel net als alleen, als er
## niet al een ander stuurt. Rijdt een ander, dan zie je hem hier varen en kun je meelopen op het dek.

const LEVER_RATE := 0.6
const WHEEL_RATE := 0.75           # per s: in 1,3 s van midden naar hard over
const WHEEL_TERUG := 1.5          # laat je los, dan loopt het roer vanzelf terug naar het midden
const DEUR_R := 1.3
const WIEL_R := 0.9
const LIJF := 0.17                # m, halve breedte van je lijf: zo ver blijf je van een wand
const KAJUIT_VOOR := 2.6

var main: Node
var ship := ThorPhysics.new()
var bouw: ThorBuilder
var node: Node3D
var driver: Sailor
var driving := false
var moored := true
var deur_open := false
var deur_f := 0.0
var aan_boord := false            # je staat (te voet) op de Thor
var _lok := Vector3.ZERO          # plek van je voeten, boot-lokaal
var _yaw0 := 0.0
var _draai := 0.0                 # hoek van de schroefas
var _obst_i := -1
var _hoorn := false
var _t := 0.0
var _vaart := 0.0                 # m/s, hoogste vaart van de laatste seconden
var _thuis := Vector3.ZERO
var _lijnen := Node3D.new()

var net: NetClient = null         # samen zeilen; null = alleen
var sleep := Sleep.new()          # alleen varen: je eigen vlet kan erachter
var beeld := SleepBeeld.new()
var _wie := -1                    # samen zeilen: wie de Thor nu stuurt
var _naam: Label3D

var _hud: CanvasLayer
var _info: Label
var _hint: Label
var _snd: AudioStreamPlayer
var _gen: AudioStreamGeneratorPlayback
var _ph := 0.0
var _hph := 0.0


func setup(m: Node) -> bool:
	main = m
	var wb = main.get("world_builder")
	var sb = wb.site_builder if wb != null else null
	if sb == null or sb.thor == null:
		return false
	bouw = sb.thor
	node = bouw.g
	ship.reset_state(node.position.x, node.position.z, node.rotation.y)
	_thuis = Vector3(ship.pos.x, ship.yaw, ship.pos.z)
	var c := Vector2(node.position.x, node.position.z)
	var obs: Array = main.phys.static_obstacles
	for i in obs.size():
		if ((obs[i]["a"] + obs[i]["b"]) * 0.5 as Vector2).distance_to(c) < 0.5:
			_obst_i = i
	var look: Dictionary = {}
	var crew: Array = main.player_boat["parts"]["crew"]
	if crew.size() > 0:
		look = (crew[0]["node"] as Sailor).look
	driver = Sailor.new(look)
	driver.word_mens()
	driver.visible = false
	node.add_child(driver)
	_build_lijnen(sb)
	add_child(beeld)
	beeld.setup()
	net = main.net
	if net != null:
		verberg_rand()
		net.gemeld.connect(_flash)
		_naam = Label3D.new()
		_naam.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_naam.font_size = 40
		_naam.outline_size = 12
		_naam.pixel_size = 0.0009
		_naam.fixed_size = true
		_naam.position = Vector3(0.0, 4.2, 0.0)
		_naam.layers = Sailor.LAYER      # niet in de weerspiegeling van het water
		node.add_child(_naam)
	_build_hud()
	_build_sound()
	return true


## Samen zeilen: NetClient geeft de Thor als bewegende rand door, dus de vaste rand op zijn ligplaats telt niet mee.
func verberg_rand() -> void:
	if _obst_i >= 0 and _obst_i < main.phys.static_obstacles.size():
		main.phys.static_obstacles[_obst_i] = {"a": Vector2(1e5, 1e5), "b": Vector2(1e5, 1e5), "r": 0.1}


## Twee lijnen van de bolders achter naar de steiger.
func _build_lijnen(sb: Node3D) -> void:
	sb.add_child(_lijnen)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.80, 0.62)
	mat.roughness = 0.9
	var b := TerreinBouwer.new()
	for z: float in [-1.0, 1.0]:
		var p := ship.get_transform() * Vector3(-3.05, 0.86, z)
		var q := ship.get_transform() * Vector3(-4.35, 0.0, z * 1.35)
		q.y = MaasgroepSite.JETTY_H + 0.03
		var mid := (p + q) * 0.5 - Vector3(0, 0.07, 0)
		b.buis(p, mid, 0.013, 0.013, mat, 8)
		b.buis(mid, q, 0.013, 0.013, mat, 8)
	b.klaar(_lijnen)


# ------------------------------------------------------------------ lopen aan boord
func _naar_lokaal(p: Vector3) -> Vector3:
	return ship.get_transform().affine_inverse() * p


static func _in_kajuit(x: float, z: float, h: float) -> bool:
	return x > ThorBuilder.WAND_X and x < KAJUIT_VOOR and absf(z) < 1.3 and h < 0.62


func binnen() -> bool:
	return aan_boord and _in_kajuit(_lok.x, _lok.z, _lok.y)


## Vloer van de Thor op wereldplek (x, z) voor iemand met zijn voeten op hoogte y: wereldhoogte, of NAN als daar geen
## Thor is.
func dek_op(x: float, z: float, y: float, zwemt: bool) -> float:
	if Vector2(x - ship.pos.x, z - ship.pos.z).length_squared() > 25.0:
		return NAN
	var l := _naar_lokaal(Vector3(x, y, z))
	var h := ThorData.vloer(l.x, l.z, l.y, 0.75 if zwemt else 0.55)
	return NAN if is_nan(h) else (ship.get_transform() * Vector3(l.x, h, l.z)).y


## Mag je van p naar (x, z) lopen? Houdt je binnen de wanden; naar binnen en buiten kan alleen door de open deur.
func mag(p: Vector3, x: float, z: float, zwemt: bool) -> bool:
	if Vector2(x - ship.pos.x, z - ship.pos.z).length_squared() > 25.0:
		return true
	var van := _naar_lokaal(p)
	var naar := _naar_lokaal(Vector3(x, p.y, z))
	var stap := 0.75 if zwemt else 0.55
	if not ThorData.kan(naar.x, naar.z, van.y, stap):
		return false
	var h := ThorData.dek(naar.x, naar.z, van.y, stap)
	var in0 := _in_kajuit(van.x, van.z, van.y)
	var in1 := _in_kajuit(naar.x, naar.z, van.y if is_nan(h) else h)
	var deurgat := naar.z > float(ThorBuilder.DEUR_Z[0]) + LIJF and naar.z < float(ThorBuilder.DEUR_Z[1]) - LIJF
	if in0 != in1:
		return deur_open and deurgat and absf(naar.x - van.x) < 0.5 and absf(van.x - ThorBuilder.WAND_X) < 0.5
	# niet met je lijf door de achterwand (binnen en in de kuip)
	var tot := naar.x - ThorBuilder.WAND_X
	if absf(tot) < LIJF and van.y < 0.9 and absf(tot) < absf(van.x - ThorBuilder.WAND_X) and absf(naar.z) < 1.25:
		return deur_open and deurgat
	return true


## Tegen een wand: schuif erlangs, in de richtingen van het schip (dat ligt bijna nooit recht op de kaart).
func schuif(p: Vector3, x: float, z: float, zwemt: bool) -> Vector2:
	var d := Vector2(x - p.x, z - p.z)
	for as3: Vector3 in [ship.forward(), ship.starboard()]:
		var a := Vector2(as3.x, as3.z)
		var q := Vector2(p.x, p.z) + a * d.dot(a)
		if absf(d.dot(a)) > 1e-5 and mag(p, q.x, q.y, zwemt):
			return q
	return Vector2(p.x, p.z)


## Vóór het lopen: neem de zeiler mee met het schip.
func draag(w: Walker) -> void:
	if aan_boord:
		w.p = ship.get_transform() * _lok
		w.hdg -= ship.yaw - _yaw0
		main.cam_yaw += ship.yaw - _yaw0
	_yaw0 = ship.yaw


## Na het lopen: onthoud waar hij op het schip staat.
func onthoud(w: Walker) -> void:
	aan_boord = false
	if w.swim or not w.on_foot:
		return
	var l := _naar_lokaal(w.p)
	var h := ThorData.vloer(l.x, l.z, l.y, 0.55)
	if not is_nan(h) and l.y - h < 1.0:
		aan_boord = true
		_lok = l


func bij_wiel() -> bool:
	return binnen() and Vector2(_lok.x - ThorBuilder.STUURPLEK.x, _lok.z - ThorBuilder.STUURPLEK.z).length() < WIEL_R


func bij_deur() -> bool:
	return aan_boord and _lok.y < 0.7 and Vector2(_lok.x - ThorBuilder.WAND_X, _lok.z + 0.68).length() < DEUR_R


func deur_wissel() -> void:
	deur_open = not deur_open


## Aanwijzing voor InteractPrompts ({} = niets).
func aanwijzing() -> Dictionary:
	if driving:
		return {}
	if not aan_boord:
		var hek := node.global_transform * Vector3(-ThorPhysics.LOA * 0.5 + 0.3, 0.3, 0.0)
		if moored and Vector2(main.walker.p.x - hek.x, main.walker.p.z - hek.z).length() < 1.9:
			return {"key": Toetsen.naam("loop_voor"), "text": "Loop aan boord van de Thor", "pos": hek + Vector3(0, 1.5, 0), "act": Callable()}
		return {}
	if bij_wiel():
		return {"key": "Enter", "text": "Stuurwiel pakken", "pos": node.global_transform * (ThorBuilder.WIEL + Vector3(0.1, 0.45, 0)), "act": Callable()}
	if bij_deur():
		return {"key": "E", "text": "Deur sluiten" if deur_open else "Deur openen",
			"pos": node.global_transform * Vector3(ThorBuilder.WAND_X, 1.45, -0.68), "act": deur_wissel}
	return {}


# ------------------------------------------------------------------ invoer
func handle_key(ev: InputEventKey) -> bool:
	var code := Toetsen.code(ev)
	if net != null and code == KEY_9 and not driving:      # vanuit je vlet aanhaken of losgooien
		if not main.in_vlet() or main.walker.moor != null or not (aangehaakt() or kan_aanhaken()):
			return false
		_haak_wissel()
		return true
	if not driving:
		if code != KEY_ENTER or not aan_boord:
			return false
		if bij_wiel() and net != null:
			net.vraag_thor(true)      # zie _net_beeld
		elif bij_wiel():
			_neem_wiel()
		else:
			_flash("Loop door de deur naar het stuurwiel (bakboord, voorin) en druk op Enter")
		return true
	match code:
		KEY_ENTER:
			if net != null:
				net.vraag_thor(false)
			else:
				_los_wiel()
		KEY_Q:
			ship.lever = 0.0
			_flash("Handel in neutraal")
		KEY_E:
			if ship.running:
				ship.stop_engine()
				_flash("Motor uit")
			else:
				_flash("De diesel loopt" if ship.start_engine() else "Eerst de handel in neutraal (Q), dan starten")
		KEY_L:
			if net != null:
				_flash("De trossen gaan vanzelf los en vast")
			else:
				_trossen()
		KEY_9:
			_haak_wissel()
		_:
			return code in [KEY_F, KEY_Z, KEY_7, KEY_8, KEY_K, KEY_SPACE, KEY_P, KEY_O, KEY_G, KEY_B, KEY_T, KEY_U]
	return true


func _neem_wiel() -> void:
	var w: Walker = main.walker
	w.on_foot = false
	w.away = true
	w.sailor.visible = false
	aan_boord = false
	driving = true
	_hud.visible = true
	main.hud.visible = false
	if main.cam_mode != 2:
		main.cam_dist = 13.0
		main.cam_pitch = 0.32
		main.cam_yaw = ship.yaw + PI
	_flash("E = motor starten, L = trossen los, W = vooruit. Enter = stuurwiel loslaten")


func _los_wiel() -> void:
	driving = false
	ship.lever = 0.0
	ship.rudder_cmd = 0.0
	driver.visible = false
	_hud.visible = false
	main.hud.visible = true
	var w: Walker = main.walker
	w.away = false
	w._to_foot(ship.get_transform() * ThorBuilder.STUURPLEK, PI * 0.5 - ship.yaw)
	w.p = ship.get_transform() * ThorBuilder.STUURPLEK
	w.swim = false
	_lok = ThorBuilder.STUURPLEK
	_yaw0 = ship.yaw
	aan_boord = true


func in_box() -> bool:
	return Vector2(ship.pos.x - _thuis.x, ship.pos.z - _thuis.z).length() < 0.5 and absf(angle_difference(ship.yaw, _thuis.y)) < 0.05


## Terug naar de box (R vasthouden of het menu): motor uit, afgemeerd op zijn eigen plek. Jij blijft aan boord.
func naar_box() -> void:
	ship.stop_engine()
	ship.lever = 0.0
	ship.rudder_cmd = 0.0
	_vaart = 0.0
	if driving and main.cam_mode != 2:
		main.cam_yaw = _thuis.y + PI
	if net != null:
		net.vraag_reset()        # de server legt hem terug en gooit de sleep los
		_flash("De Thor ligt weer in zijn box")
		return
	var sleepte := aangehaakt()
	if sleepte:
		sleep.los("vlet")
		main.phys.trek = []
	ship.reset_state(_thuis.x, _thuis.z, _thuis.y)
	ship.rpm = 0.0
	ship.speed = 0.0
	ship.trek = []
	moored = true
	_flash("De Thor ligt weer in zijn box. Je vlet is losgegooid en ligt nog op het water" if sleepte else "De Thor ligt weer in zijn box")


func _trossen() -> void:
	if moored:
		moored = false
		_flash("Trossen los: je vaart vrij")
	elif ship.speed > 0.4:
		_flash("Eerst stil liggen, dan vastmaken")
	elif not _naast_kant():
		_flash("Te ver van de steiger of de kant om vast te maken")
	else:
		moored = true
		ship.u = 0.0; ship.v = 0.0; ship.r = 0.0
		_flash("Trossen vast")


# ------------------------------------------------------------------ slepen
## Bediening zoals hij naar de server gaat.
func bediening() -> Dictionary:
	return {"rudder": ship.rudder_cmd, "lever": ship.lever, "motor": ship.running}


## [transform van de laatste boot in de sleep, is dat de Thor zelf?]
func _staart() -> Array:
	var l := net.lijnen() if net != null else sleep.links
	if l.is_empty():
		return [node.transform, true]
	return [_vlet_xf(l[-1]["id"]), false]


func _vlet_xf(id: Variant) -> Transform3D:
	if net != null and int(id) != net.mijn_id and main.net_spel.vloot.has(int(id)):
		return (main.net_spel.vloot[int(id)]["groep"] as Node3D).transform
	return main.phys.get_boat_transform()


func aangehaakt() -> bool:
	return net.in_sleep(net.mijn_id) >= 0 if net != null else sleep.plek("vlet") >= 0


## Ligt je vlet dicht genoeg bij het eind van de sleep? (De server controleert ook de snelheid.)
func kan_aanhaken() -> bool:
	if moored or aangehaakt() or (net != null and (net.thor_nu().is_empty() or net.droog)):
		return false
	var s := _staart()
	var punt: Vector3 = (s[0] as Transform3D) * (Sleep.BETING if s[1] else Sleep.HEK)
	var boeg: Vector3 = main.phys.get_boat_transform() * Sleep.BOEG
	return Sleep.kan(punt, boeg, Vector3.ZERO, Vector3.ZERO)


func _haak_wissel() -> void:
	if net != null:
		if aangehaakt() or (driving and not net.lijnen().is_empty()):
			net.vraag_haak(false)
		elif kan_aanhaken():
			net.vraag_haak(true)
		elif not driving:
			_flash("Vaar eerst tot vlak achter de Thor, of achter de laatste vlet van de sleep")
		else:
			_flash("Je vlet ligt te ver weg: leg de Thor er vlak voor")
		return
	if aangehaakt():
		sleep.los("vlet")
		main.phys.trek = []
		_flash("Sleep losgegooid")
	elif not kan_aanhaken():
		_flash("Je vlet ligt te ver weg: leg de Thor er vlak voor")
	elif not Sleep.kan(Vector3.ZERO, Vector3.ZERO, ship.forward() * ship.u + ship.starboard() * ship.v, main.phys.get_world_velocity() * Vector3(1, 0, 1)):
		_flash("Vaar even hard als de vlet, dan kan de lijn over")
	else:
		var punt := ship.get_transform() * Sleep.BETING
		sleep.haak("vlet", punt.distance_to(main.phys.get_boat_transform() * Sleep.BOEG))
		main.walker.moor = null
		main.input_state["main_hoist"] = 0.0
		main.input_state["jib_hoist"] = 0.0
		_flash("Je vlet hangt achter de Thor. 9 = losgooien")


## Alleen varen: je eigen, onbemande vlet achter de Thor. Het roer hangt los, dus hij kan gaan slingeren.
func _sleep_alleen(dt: float) -> void:
	ship.trek = []
	if not aangehaakt():
		return
	if main.walker.moor != null:
		sleep.los("vlet")
		main.phys.trek = []
		return
	var f := sleep.stap(ship.get_transform(), {"vlet": main.phys.get_boat_transform()}, dt)
	main.phys.trek = [[Sleep.BOEG, f["vlet"][0]]]
	if main.walker.on_foot or driving:
		main.input_state["free_helm"] = true
	if not moored:
		ship.trek = [[Sleep.BETING, f["thor"]]]


## Samen zeilen: de Thor zoals de server hem ziet, en wisselen van stuurman.
func _net_beeld(dt: float) -> void:
	var s := net.kijk_thor()
	if s.is_empty():
		return
	var wie := int(net.thor_nu()["stuurman"])
	moored = bool(net.thor_nu()["vast"])
	if wie != _wie:
		_wie = wie
		var ik := wie == net.mijn_id
		if ik and not driving:
			ship.stop_engine()
			ship.lever = 0.0
			ship.rudder_cmd = 0.0
			ship.rpm = 0.0
			_neem_wiel()
			_flash("Jij stuurt de Thor. E = motor starten, W = vooruit, A/D = sturen. Enter = stuurwiel loslaten")
		elif driving and not ik:
			_los_wiel()
		driver.visible = wie > 0
		if wie > 0 and net.spelers.has(wie):
			driver.set_look(Sailor.clean_look(net.spelers[wie].get("look", {})))
		main.net_spel._ververs_lijst()
	_naam.text = "Thor: " + str(net.spelers[wie]["naam"]) if wie > 0 and wie != net.mijn_id and net.spelers.has(wie) else ""
	if not driving:
		NetProtocol.zet_thor(ship, s)
		ship.pos.y = main.lake.peil(ship.pos.x, ship.pos.z, main.env.sim_time)
		ship.lever = s["lever"]
		ship.running = bool(s["motor"])
		ship.gear = 0 if absf(ship.lever) < ThorPhysics.NEUTRAL else int(signf(ship.lever))
		ship.prop_n = ship.rpm / 60.0 / ThorPhysics.GEAR * ship.gear
		_draai = fposmod(_draai + ship.prop_n * TAU * ThorPhysics.PROP_HAND * dt, TAU)


func _sleep_tekst() -> String:
	var l := net.lijnen() if net != null else sleep.links
	if l.is_empty():
		return ""
	var f := (l[0]["f"] as Vector3).length() if net != null else float(l[0]["f"])
	return "  ·  sleep: %d %s, %.1f kN" % [l.size(), "vlet" if l.size() == 1 else "vletten", f / 1000.0]


func _sleep_beeld() -> void:
	var uit := []
	var van := node.transform
	var thor_ := true
	for l: Dictionary in (net.lijnen() if net != null else sleep.links):
		var naar := _vlet_xf(l["id"])
		uit.append({"van": van, "thor": thor_, "naar": naar, "lang": l["lang"], "f": (l["f"] as Vector3).length() if net != null else l["f"]})
		van = naar
		thor_ = false
	beeld.teken(uit, main.env, main.lake.peil(ship.pos.x, ship.pos.z, main.env.sim_time))
	var toets := " (%s)" % Toetsen.naam("losgooien")
	var in_vlet: bool = main.in_vlet()
	if in_vlet and aangehaakt():
		var op := float(main.input_state["main_hoist"]) > 0.5 or float(main.input_state["jib_hoist"]) > 0.5
		beeld.bord("In de sleep. " + ("Strijk je zeilen." if op else "Stuur netjes achter je voorganger aan." if float(main.input_state["board"]) < 0.5 else "Zwaard omhoog sleept rustiger (%s)." % Toetsen.naam("zwaard")),
			[["Losgooien" + toets, _haak_wissel]] + ([["Zeilen strijken", _strijk]] if op else []))
	elif (in_vlet and net != null or driving) and kan_aanhaken():
		beeld.bord("", [["Aanhaken" + toets, _haak_wissel]])
	else:
		beeld.bord("", [])


func _strijk() -> void:
	main.input_state["main_hoist"] = 0.0
	main.input_state["jib_hoist"] = 0.0
	_flash("Zeilen strijken")


## Ligt er een steiger of kant binnen 1 m van de romp?
func _naast_kant() -> bool:
	for pt: Vector2 in ship._omtrek:
		for uit: float in [0.3, 0.7, 1.0]:
			var q := pt + pt.normalized() * uit
			var p := ship.pos + ship.forward() * q.x + ship.starboard() * q.y
			var su: Dictionary = main.walker.wal_op(p.x, p.z)
			if main.walker.droog(su, ship.pos):
				return true
	return false


# ------------------------------------------------------------------ elke physics-stap (60 Hz)
func physics(dt: float) -> void:
	_t += dt
	if net != null and not net.op_thor():
		return
	_hoorn = false
	if driving:
		var lv := Pad.gas - Pad.rem
		lv += 1.0 if Toetsen.ingedrukt("schip_vooruit") else 0.0
		lv -= 1.0 if Toetsen.ingedrukt("schip_achteruit") else 0.0
		var old := ship.lever
		ship.lever = clampf(ship.lever + lv * LEVER_RATE * dt, -1.0, 1.0)
		if signf(old) != signf(ship.lever) and old != 0.0:
			ship.lever = 0.0             # de handel klikt in neutraal
		var st := Pad.stuur
		st -= 1.0 if Toetsen.ingedrukt("schip_bb") else 0.0
		st += 1.0 if Toetsen.ingedrukt("schip_sb") else 0.0
		# het roer gaat naar de stand die je geeft; stick half = roer half, los = terug naar 0
		st = clampf(st, -1.0, 1.0)
		var terug: bool = absf(st) < absf(ship.rudder_cmd) or st * ship.rudder_cmd < 0.0
		ship.rudder_cmd = move_toward(ship.rudder_cmd, st, (WHEEL_TERUG if terug else WHEEL_RATE) * dt)
		_hoorn = Toetsen.ingedrukt("schip_hoorn")
	var ph = main.phys
	if net != null:                       # samen zeilen: vooruitrekenen, de server heeft het laatste woord
		NetWereld.stuur_thor(ship, NetProtocol.lees_invoer(NetProtocol.pak_invoer(bediening())))
		ship.step(main.env, main.lake, dt)
		_draai = fposmod(_draai + ship.prop_n * TAU * ThorPhysics.PROP_HAND * dt, TAU)
		return
	_sleep_alleen(dt)
	if moored:
		# vast aan de trossen: de motor mag draaien, het schip blijft liggen en deint een beetje
		var p := ship.pos
		var y := ship.yaw
		var hef := ship.lever
		ship.u = 0.0; ship.v = 0.0; ship.r = 0.0
		ship.lever = 0.0 if absf(hef) > ThorPhysics.NEUTRAL else hef
		ship.step(main.env, null, dt)
		ship.pos = Vector3(p.x, main.lake.peil(p.x, p.z, main.env.sim_time), p.z)
		ship.yaw = y
		ship.u = 0.0; ship.v = 0.0; ship.r = 0.0; ship.speed = 0.0
		ship.lever = hef
	else:
		var f: Vector3 = ph.get_forward_xz()
		var c := Vector2(ph.pos.x, ph.pos.z)
		var fv := Vector2(f.x, f.z)
		var obs: Array = []
		for i in ph.static_obstacles.size():
			if i != _obst_i:
				obs.append(ph.static_obstacles[i])
		obs.append({"a": c - fv * 2.2, "b": c + fv * 2.2, "r": 0.9})
		ship.obstacles = obs + ph.havens.bij(ship.pos.x, ship.pos.z)
		var n0 := ship.impact_count
		ship.step(main.env, main.lake, dt)
		if ship.impact_count > n0 and driving and ship.last_impact > 0.2:
			Pad.tril(0.5, 0.8, 0.3)
			_flash("Bonk! %.1f km/u" % (ship.last_impact * 3.6))
	_draai = fposmod(_draai + ship.prop_n * TAU * ThorPhysics.PROP_HAND * dt, TAU)
	if _obst_i >= 0 and _obst_i < ph.static_obstacles.size():
		ph.static_obstacles[_obst_i] = ship.capsule()


# ------------------------------------------------------------------ elke frame
func update_visual(dt: float) -> void:
	if net != null:
		_net_beeld(dt)
	deur_f = move_toward(deur_f, 1.0 if deur_open else 0.0, dt * 1.8)
	_vaart = maxf(ship.speed, lerpf(_vaart, ship.speed, 1.0 - exp(-dt / 3.0)))
	node.transform = ship.get_transform()
	bouw.toon(ship.rudder, ship.lever, ship.rpm, ship.yaw, deur_f, _draai)
	_lijnen.visible = moored and in_box()
	if driving or _wie > 0:
		_pose_driver()
	if driving:
		_update_hud()
	_sleep_beeld()
	_feed_sound()


func _pose_driver() -> void:
	driver.visible = main.cam_mode != 2 or not driving
	driver.pose({"mode": "stand", "t": _t})
	driver.position = ThorBuilder.STUURPLEK
	driver.rotation = Vector3.ZERO
	var x := node.global_transform
	driver.reach(0, x * (ThorBuilder.WIEL + Vector3(-0.04, 0.09, -ThorBuilder.WIEL_R * 0.9)))
	driver.reach(1, x * (ThorBuilder.HANDEL + Vector3(0, 0.15, 0)) if absf(ship.lever) > 0.01 else x * (ThorBuilder.WIEL + Vector3(-0.04, 0.09, ThorBuilder.WIEL_R * 0.9)))


## Diepste kuil in het water naast de romp: hoort bij de hoogste vaart van de laatste seconden.
func golf_kuil() -> float:
	return ship.golf_kuil(_vaart)


func cam_eye() -> Vector3:
	return node.global_transform * ThorBuilder.OOG


func cam_target() -> Vector3:
	return ship.pos + Vector3(0.0, 1.3, 0.0)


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
	if absf(ship.lever) < ThorPhysics.NEUTRAL:
		return "neutraal"
	return "%s %d%%" % ["vooruit" if ship.lever > 0.0 else "achteruit", int(round((absf(ship.lever) - ThorPhysics.NEUTRAL) / (1.0 - ThorPhysics.NEUTRAL) * 100.0))]


func _update_hud() -> void:
	var roer := rad_to_deg(ship.rudder)
	var roer_s := "midden" if absf(roer) < 1.0 else "%d° %s" % [int(absf(roer)), "SB" if roer > 0.0 else "BB"]
	var motor := "%d tpm" % int(round(ship.rpm / 10.0) * 10.0) if ship.running else "motor uit"
	_info.text = "%s  ·  handel %s  ·  roer %s  ·  %.1f km/u  ·  koers %03d°%s" % [motor, handel_tekst(), roer_s, ship.speed * 3.6, int(ship.compass_deg()), "  ·  VAST" if moored else _sleep_tekst()]
	if Pad.actief:
		_hint.text = "%s/%s handel · linkerstick stuurwiel · %s vasthouden: motor, trossen, hoorn, slepen · %s stuurwiel loslaten" % [Pad.TRIGGER_R, Pad.TRIGGER_L, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_X].map(Pad.naam)
		return
	_hint.text = "%s/%s handel · %s neutraal · %s/%s stuurwiel · %s motor · %s trossen · %s hoorn · %s camera · %s stuurwiel loslaten" % ["schip_vooruit", "schip_achteruit", "schip_neutraal", "schip_bb", "schip_sb", "schip_motor", "schip_trossen", "schip_hoorn", "camera", "instappen"].map(Toetsen.naam)
	if _sleep_tekst() != "":
		_hint.text += " · %s sleep losgooien" % Toetsen.naam("losgooien")


func _flash(txt: String) -> void:
	if main.hud != null and main.hud.has_method("flash_tip"):
		main.hud.flash_tip(txt)


# ------------------------------------------------------------------ geluid: kleine viercilinder-diesel en hoorn
func _build_sound() -> void:
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.15
	_snd = AudioStreamPlayer.new()
	_snd.stream = gen
	add_child(_snd)
	Voorkeuren.luister(_volume)


func _volume() -> void:
	_snd.volume_db = -10.0 + linear_to_db(maxf(float(Voorkeuren.wil("vol_motor")), 0.0001))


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
	var vol := clampf(5.0 / maxf(cam.global_position.distance_to(ship.pos) if cam != null else 8.0, 5.0), 0.04, 1.0)
	var fire := ship.rpm / 60.0 * 2.0          # viertakt, vier cilinders: 2 ontstekingen per omwenteling
	var last := clampf(ship.fuel, 0.15, 1.0)
	for i in _gen.get_frames_available():
		_ph = fmod(_ph + fire / 22050.0, 1.0)
		var klop := (exp(-_ph * 7.0) * 2.0 - 0.5) * (0.45 + 0.55 * last)
		var s := (klop * 0.42 + (randf() - 0.5) * 0.08 * last) * vol * 0.5 if ship.rpm > 50.0 else 0.0
		if _hoorn:
			_hph = fmod(_hph + 290.0 / 22050.0, 1.0)
			s += (sin(_hph * TAU) * 0.6 + sin(_hph * TAU * 2.0) * 0.3 + sin(_hph * TAU * 3.0) * 0.15) * 0.25
		_gen.push_frame(Vector2(s, s))
