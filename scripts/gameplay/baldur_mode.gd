class_name BaldurMode
extends Node
## Een open motorboot varen (Vrij rondzeilen): stap in vanaf de kant en geef gas. `soort` zegt welke (Bijboot): in de Baldur sta je
## achter het stuurwiel; in de Whaly en de Animal van de zeilschool zit je achterin met je hand aan de helmstok.
## Model: Bijboot.bouwer. Fysica: Bijboot.fysica.
##
## W/S gashendel (blijft staan) · Q neutraal · A/D stuurwiel · E motor · L lijnen · 9 vlet slepen · C camera · Enter uitstappen
## bij de kant. De motor start bij het instappen; geef je gas terwijl hij vastligt, dan gaan de lijnen los.
##
## Slepen (Sleep, SleepBeeld): je eigen vlet, met de lijn om de beting. Samen zeilen: anderen kunnen vanuit hun vlet ook aanhaken.
## Samen zeilen: wie stuurt rekent de boot uit, net als bij de Avontuur; de server geeft hem door aan de anderen. De server rekent
## de vletten in de sleep uit; wat de lijn aan de boot trekt, rekent wie stuurt (_sleep_net).

const LEVER_RATE := 0.8
const LEVER_TERUG := 2.5          # gas eraf gaat sneller dan gas erop
const WHEEL_RATE := 1.8
const WHEEL_TERUG := 2.4          # laat je los, dan loopt het wiel terug naar het midden
const INSTAP_R := 1.9              # m vanaf de romp
const AFDUW_F := 450.0             # N: zo hard zet je de boeg af van de kant
const AFDUW_T := 1.6               # s
const RECHTOP_NA := 2.0            # s omgeslagen, dan weer rechtop

var main: Node
var net: NetClient = null
var soort := Bijboot.BALDUR
var naam := "Baldur"
var ship: BaldurPhysics
var bouw: BaldurBuilder
var node: Node3D
var driver: Sailor
var driving := false
var moored := true
var sleep := Sleep.new()
var beeld := SleepBeeld.new()
var _thuis := Vector3.ZERO         # x, koers, z
var _vast := Vector3.ZERO          # waar hij nu vastligt: x, yaw, z
var _obst_i := -1
var _wie := 0                      # samen zeilen: wie hem stuurt
var _uit: Variant = null           # samen zeilen: hier sta je straks aan wal
var _om_t := 0.0
var _afduw := 0.0                  # s dat we de boeg nog afduwen
var _wal_zij := 0.0                # -1 = de kant ligt aan bakboord, 1 = stuurboord
var _t := 0.0
var _feel := RibFeel.new()
var _lijnen := Node3D.new()
var _hud: CanvasLayer
var _snel: Label
var _info: Label
var _hint: Label
var _klank: MotorKlank


func _init(soort_ := Bijboot.BALDUR) -> void:
	soort = soort_
	naam = Bijboot.naam(soort)
	ship = Bijboot.fysica(soort)


func setup(m: Node) -> bool:
	main = m
	var wb = main.get("world_builder")
	var sb = wb.site_builder if wb != null else null
	if sb == null or not sb.motorboten.has(soort):
		return false
	net = main.net
	bouw = sb.motorboten[soort]
	node = bouw.g
	var site: MaasgroepSite = wb.site
	ship.water_override = func(x: float, z: float) -> bool: return site.near_inlet(x, z, 0.4) or site.langs_kade(x, z)
	var p := node.position
	var obs: Array = main.phys.static_obstacles
	for i in obs.size():
		if ((obs[i]["a"] + obs[i]["b"]) * 0.5 as Vector2).distance_to(Vector2(p.x, p.z)) < 0.5:
			_obst_i = i
	_thuis = Vector3(p.x, PI * 0.5 - node.rotation.y, p.z)
	_leg(_thuis)
	sleep = Bijboot.sleep(soort, net != null)
	var crew: Array = main.player_boat["parts"]["crew"]
	driver = Sailor.new((crew[0]["node"] as Sailor).look if crew.size() > 0 else {})
	driver.word_mens()
	driver.visible = false
	node.add_child(driver)
	add_child(beeld)
	beeld.setup()
	_bouw_lijnen(sb)
	_bouw_hud()
	_klank = MotorKlank.new()
	add_child(_klank)
	_klank.setup("rib_laag", 900.0, "rib_hoog", 4500.0, 0.55 if soort != Bijboot.WHALY else 0.42)
	return true


## Stil in het water leggen, vast: plek is x, kompaskoers, z.
func _leg(plek: Vector3) -> void:
	ship.reset_state(plek.x, plek.z, plek.y)
	ship.pos.y = main.lake.peil(plek.x, plek.z, main.env.sim_time)
	_leg_vast()


func _leg_vast() -> void:
	moored = true
	_vast = Vector3(ship.pos.x, ship.yaw_hoek(), ship.pos.z)


## Twee lijnen van de hoeken van de spiegel naar de kade, op zijn eigen ligplaats.
func _bouw_lijnen(sb: Node3D) -> void:
	sb.add_child(_lijnen)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = BaldurBuilder.TOUW
	mat.roughness = 0.9
	var b := TerreinBouwer.new()
	for kant: float in [-1.0, 1.0]:
		var p := bouw.spiegel_hoek(kant)
		var p0 := p
		p = ship.get_transform() * p
		var q := ship.get_transform() * Vector3(p0.x - 1.75, 0.0, 1.25 * kant)
		q.y = (MaasgroepSite.QUAY_H if sb.site.heeft_loods else MaasgroepSite.JETTY_H) + 0.03
		var mid := (p + q) * 0.5 - Vector3(0, 0.08, 0)
		b.buis(p, mid, 0.008, 0.008, mat, 8)
		b.buis(mid, q, 0.008, 0.008, mat, 8)
	b.klaar(_lijnen)


## Aan welke kant van de boot ligt de wal of een steiger: 1 = stuurboord, -1 = bakboord, 0 = geen van beide (of allebei).
func _wal_kant() -> float:
	var uit := 0.0
	for zij: float in [-1.0, 1.0]:
		for ver: float in [0.5, 1.0, 1.5]:
			var p := ship.pos + ship.starboard() * zij * (ship.breed * 0.5 + ver)
			if main.walker.droog(main.walker.wal_op(p.x, p.z), ship.pos):
				uit += zij
				break
	return uit


## Lijnen los: je zet de boeg af, zodat je niet langs de kant blijft schuren.
func _gooi_los() -> void:
	moored = false
	_wal_zij = _wal_kant()
	_afduw = AFDUW_T if _wal_zij != 0.0 else 0.0


func yaw() -> float:
	return ship.yaw_hoek()


func in_box() -> bool:
	return Vector2(ship.pos.x - _thuis.x, ship.pos.z - _thuis.z).length() < 0.5 and absf(angle_difference(yaw(), PI * 0.5 - _thuis.y)) < 0.06


# ------------------------------------------------------------------ in- en uitstappen
## m van je voeten tot het boord.
func _loop_afstand() -> float:
	var c := ship.capsule()
	var p := Vector2(main.walker.p.x, main.walker.p.z)
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, c["a"], c["b"])) - float(c["r"])


func _kan_instappen() -> bool:
	var w: Walker = main.walker
	return not driving and _wie == 0 and w.on_foot and ship.speed < 1.0 and _loop_afstand() < INSTAP_R \
		and not (main.thor != null and main.thor.aan_boord) and not (main.wachtschip != null and main.wachtschip.lopen.aan_boord) \
		and not (main.helling != null and main.helling.bezig())


## Aanwijzing voor InteractPrompts ({} = niets).
func aanwijzing() -> Dictionary:
	if not _kan_instappen():
		return {}
	return {"key": "Enter", "text": "In de %s stappen" % naam, "pos": ship.pos + Vector3(0, 1.5, 0), "act": Callable(), "afstand": _loop_afstand()}


func _stap_in() -> void:
	var w: Walker = main.walker
	w.on_foot = false
	w.away = true
	w.sailor.visible = false
	driving = true
	if net != null:      # tot nu toe hield de server hem bij; vanaf hier rekenen wij
		_leg_vast()
	ship.lever = 0.0
	ship.rudder_cmd = 0.0
	ship.start_engine()
	_hud.visible = true
	main.hud.visible = false
	if main.cam_mode != 2:
		main.cam_dist = 8.5
		main.cam_pitch = 0.22
		main.cam_yaw = yaw() + PI
	var top: String = {Bijboot.BALDUR: "dan komt de Baldur omhoog op zijn vinnen", Bijboot.WHALY: "de Whaly haalt ruim 30 km/u"}.get(soort, "de Animal haalt 60 km/u, stuur dan rustig")
	_flash("%s = gas geven, %s/%s = sturen. Vol gas: %s" % (["schip_vooruit", "schip_bb", "schip_sb"].map(Toetsen.naam) + [top]))


func _stap_uit() -> void:
	if ship.speed > 1.0:
		_flash("Eerst gas eraf (%s) en bijna stil liggen" % Toetsen.naam("schip_neutraal"))
		return
	var plek := _wal()
	if plek == Vector2.INF:
		_flash("Te ver van de steiger of de kant: vaar er vlak naast")
		return
	if net != null:
		_uit = plek
		_leg_vast()
		net.stuur_motorboot(NetProtocol.baldur_stand_van(ship, true), soort)
		net.vraag_motorboot(false, soort)
		return
	_aan_wal(plek)


func _aan_wal(plek: Vector2) -> void:
	laat_stuur()
	_leg_vast()
	main.walker._to_foot(Vector3(plek.x, 0.0, plek.y), atan2(plek.x - ship.pos.x, -(plek.y - ship.pos.z)))
	_flash("De %s ligt vast. Enter = weer instappen" % naam)


func laat_stuur() -> void:
	driving = false
	ship.stop_engine()
	ship.lever = 0.0
	ship.rudder_cmd = 0.0
	driver.visible = false
	_feel.reset(main.camera)
	_hud.visible = false
	main.hud.visible = true
	main.walker.away = false


## De dichtstbijzijnde droge plek naast de boot, of INF.
func _wal() -> Vector2:
	for uit: float in [0.4, 0.8, 1.2, 1.7]:
		for lx: float in [0.3, -0.5, 1.0, -1.2, 1.6]:
			for zij: float in [-1.0, 1.0]:
				var p := ship.pos + ship.forward() * lx + ship.starboard() * zij * (ship.breed * 0.5 + uit)
				if main.walker.droog(main.walker.surface_at(p.x, p.z), ship.pos):
					return Vector2(p.x, p.z)
	var spiegel := Vector3(bouw.spiegel_hoek(1.0).x, 0.0, 0.0)      # of over de spiegel, naast de motor langs
	for uit: float in [0.8, 1.2, 1.6, 2.0]:
		for z: float in [0.45, -0.45]:
			var p := ship.get_transform() * (spiegel + Vector3(-uit, 0.0, z))
			if main.walker.droog(main.walker.surface_at(p.x, p.z), ship.pos):
				return Vector2(p.x, p.z)
	return Vector2.INF


## Terug naar de box (R vasthouden of het menu): vast op zijn eigen plek, met jou erin.
func naar_box() -> void:
	if net == null and aangehaakt():
		_haak_los()
	var liep := ship.running
	_leg(_thuis)
	ship.running = liep
	_om_t = 0.0
	if driving:
		_feel.reset(main.camera)
		if main.cam_mode != 2:
			main.cam_yaw = yaw() + PI
	if net != null:
		net.vraag_reset()      # zo'n sprong neemt de server anders niet van ons aan
	_flash("De %s ligt weer op zijn plek" % naam)


# ------------------------------------------------------------------ invoer
func handle_key(ev: InputEventKey) -> bool:
	var code := Toetsen.code(ev)
	if not driving:
		if code == KEY_9 and (aangehaakt() or net != null and main.in_vlet() and main.walker.moor == null and kan_aanhaken()):      # vanuit de vlet of vanaf de kant
			_haak_wissel()
			return true
		if code != KEY_ENTER or not _kan_instappen():
			return false
		if net != null:
			net.vraag_motorboot(true, soort)      # zie _net_beeld
		else:
			_stap_in()
		return true
	match code:
		KEY_ENTER:
			_stap_uit()
		KEY_Q:
			ship.lever = 0.0
			_flash("Gashendel in neutraal")
		KEY_E:
			if ship.running:
				ship.stop_engine()
				_flash("Motor uit")
			else:
				_flash("De motor loopt" if ship.start_engine() else "Eerst de gashendel in neutraal (%s), dan starten" % Toetsen.naam("schip_neutraal"))
		KEY_L:
			_lijn_wissel()
		KEY_9:
			_haak_wissel()
		_:
			return code in [KEY_F, KEY_Z, KEY_7, KEY_8, KEY_K, KEY_SPACE, KEY_P, KEY_O, KEY_G, KEY_B, KEY_T, KEY_U]
	return true


func _lijn_wissel() -> void:
	if moored:
		_gooi_los()
		_flash("Lijnen los: je vaart vrij")
	elif ship.speed > 0.5:
		_flash("Eerst stil liggen, dan vastmaken")
	elif _wal() == Vector2.INF:
		_flash("Te ver van de steiger of de kant om vast te maken")
	else:
		ship.lever = 0.0
		_leg_vast()
		_flash("De %s ligt vast" % naam)


func _stuur(dt: float) -> void:
	var lv := Pad.gas - Pad.rem
	lv += 1.0 if Toetsen.ingedrukt("schip_vooruit") else 0.0
	lv -= 1.0 if Toetsen.ingedrukt("schip_achteruit") else 0.0
	var oud := ship.lever
	ship.lever = clampf(ship.lever + lv * (LEVER_TERUG if ship.lever * lv < 0.0 else LEVER_RATE) * dt, -1.0, 1.0)
	if signf(oud) != signf(ship.lever) and oud != 0.0:
		ship.lever = 0.0             # de hendel klikt in neutraal
	if moored and ship.running and absf(ship.lever) > BaldurPhysics.NEUTRAL + 0.04:
		_gooi_los()
		_flash("Lijnen los, boeg afgeduwd")
	var st := Pad.stuur
	st -= 1.0 if Toetsen.ingedrukt("schip_bb") else 0.0
	st += 1.0 if Toetsen.ingedrukt("schip_sb") else 0.0
	st = clampf(st, -1.0, 1.0)
	var terug := absf(st) < absf(ship.rudder_cmd) or st * ship.rudder_cmd < 0.0
	ship.rudder_cmd = move_toward(ship.rudder_cmd, st, (WHEEL_TERUG if terug else WHEEL_RATE) * dt)


# ------------------------------------------------------------------ slepen
## De lijnen achter de boot, van voor naar achter: [{id, lang, f}]
func lijnen() -> Array:
	return net.lijnen_motorboot(soort) if net != null else sleep.links


## Hangt je eigen vlet achter deze boot?
func aangehaakt() -> bool:
	return net.motorboot_voor(net.mijn_id) == soort if net != null else sleep.plek("vlet") >= 0


func _vlet_xf(id: Variant) -> Transform3D:
	if net != null and int(id) != net.mijn_id and main.net_spel.vloot.has(int(id)):
		return (main.net_spel.vloot[int(id)]["groep"] as Node3D).transform
	return main.phys.get_boat_transform()


## Ligt je vlet dicht genoeg bij de beting, of bij de achterste vlet? (Samen zeilen: de server controleert ook de vaart.)
func kan_aanhaken() -> bool:
	var l := lijnen()
	if moored or main.in_sleep() or (main.thor != null and main.thor.aangehaakt()) or (main.helling != null and main.helling.droog) \
			or l.size() >= sleep.hoogstens or (net != null and _wie == 0):
		return false
	var punt := ship.get_transform() * sleep.beting if l.is_empty() else _vlet_xf(l[-1]["id"]) * Sleep.HEK
	return Sleep.kan(punt, main.phys.get_boat_transform() * Sleep.BOEG, Vector3.ZERO, Vector3.ZERO)


func _haak_los() -> void:
	sleep.los("vlet")
	main.phys.trek = []
	ship.trek = []


func _haak_wissel() -> void:
	if net != null:
		if aangehaakt() or (driving and not lijnen().is_empty()):
			net.vraag_haak(false)
			_flash("Sleep losgegooid")
		elif kan_aanhaken():
			main.walker.moor = null
			_zeilen_neer()
			net.vraag_haak(true)
		else:
			_flash("Je vlet ligt te ver weg: leg de %s er vlak voor" % naam)
	elif aangehaakt():
		_haak_los()
		_flash("Sleep losgegooid")
	elif not kan_aanhaken():
		_flash("Je vlet ligt te ver weg: leg de %s er vlak voor" % naam)
	elif not Sleep.kan(Vector3.ZERO, Vector3.ZERO, ship.vel * Vector3(1, 0, 1), main.phys.get_world_velocity() * Vector3(1, 0, 1)):
		_flash("Vaar even hard als de vlet, dan kan de lijn over")
	else:
		sleep.haak("vlet", (ship.get_transform() * sleep.beting).distance_to(main.phys.get_boat_transform() * Sleep.BOEG))
		main.walker.moor = null
		_zeilen_neer()
		_flash("Je vlet hangt aan de beting. Geef rustig gas. %s = losgooien" % Toetsen.naam("losgooien"))


func _zeilen_neer() -> void:
	main.input_state["main_hoist"] = 0.0
	main.input_state["jib_hoist"] = 0.0


## Samen zeilen, aan het stuur: wat de eerste lijn aan de beting trekt.
func _sleep_net(dt: float) -> void:
	var l := lijnen()
	if l.is_empty() or moored:
		sleep.rest = 0.0
		return
	if aangehaakt():
		main.input_state["free_helm"] = true
	var id := int(l[0]["id"])
	var wie: Array = [main.phys.get_boat_transform(), main.phys.get_world_velocity()] if id == net.mijn_id else net.vlet_nu(id)
	if wie.is_empty():
		return
	var r: Vector3 = (wie[0] as Transform3D) * Sleep.BOEG - ship.get_transform() * sleep.beting
	ship.trek.append([sleep.beting, sleep.trek_mee(r, (wie[1] as Vector3) - ship.vel, float(l[0]["lang"]), _kracht_lijn(l[0]), dt)])


func _sleep_stap(dt: float) -> void:
	if not aangehaakt():
		return
	if main.walker.moor != null:      # de vlet is aan de kant vastgemaakt
		_haak_los()
		return
	var f := sleep.stap(ship.get_transform(), {"vlet": main.phys.get_boat_transform()}, dt)
	if not aangehaakt():
		main.phys.trek = []
		return
	main.phys.trek = [[Sleep.BOEG, f["vlet"][0]]]
	if main.walker.on_foot or driving:
		main.input_state["free_helm"] = true
	if not moored:
		ship.trek.append([sleep.beting, f["thor"]])


func _kracht_lijn(l: Dictionary) -> float:
	return (l["f"] as Vector3).length() if net != null else float(l["f"])


func _sleep_beeld() -> void:
	var uit := []
	var van := node.transform
	for l: Dictionary in lijnen():
		var naar := _vlet_xf(l["id"])
		uit.append({"van": van, "thor": uit.is_empty(), "beting": sleep.beting, "naar": naar, "lang": l["lang"], "f": _kracht_lijn(l)})
		van = naar
	beeld.teken(uit, main.env, main.lake.peil(ship.pos.x, ship.pos.z, main.env.sim_time))
	var toets := " (%s)" % Toetsen.naam("losgooien")
	var in_vlet: bool = main.in_vlet()
	if (driving or net != null and in_vlet and main.walker.moor == null) and kan_aanhaken():
		beeld.bord("", [["Vlet aanhaken" + toets, _haak_wissel]])
	elif in_vlet and aangehaakt():
		beeld.bord("Je hangt achter de %s." % naam, [["Losgooien" + toets, _haak_wissel]])
	else:
		beeld.bord("", [])


# ------------------------------------------------------------------ elke physics-stap (60 Hz)
func physics(dt: float) -> void:
	_t += dt
	var ph = main.phys
	ship.trek = []
	if net == null:
		_sleep_stap(dt)
	elif driving:
		_sleep_net(dt)
	ship.sleept = not moored and not lijnen().is_empty()
	if driving:
		_stuur(dt)
	elif moored or net != null:      # niemand aan boord: hij ligt vast, het schommelen doet BootDeining
		if _obst_i >= 0 and _obst_i < ph.static_obstacles.size():
			ph.static_obstacles[_obst_i] = ship.capsule()
		return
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
	ship.obstacles = [] if moored else obs + ph.havens.bij(ship.pos.x, ship.pos.z)
	if _afduw > 0.0 and not moored:
		_afduw -= dt
		ship.trek.append([Vector3(1.5, 0.0, 0.0), ship.starboard() * -_wal_zij * AFDUW_F])
	var n0 := ship.impact_count
	var vloog := ship.airborne and ship.air_time > 0.15
	ship.step(main.env, main.lake, dt)
	if moored:      # de lijnen houden hem op zijn plek; hij deint wel mee op de golven
		ship.pos.x = _vast.x
		ship.pos.z = _vast.z
		ship.basis = Basis(Vector3.UP, angle_difference(yaw(), _vast.y)) * ship.basis
		ship.vel = Vector3(0.0, ship.vel.y, 0.0)
		ship.omega.y = 0.0
		ship.speed = 0.0
		ship.u = 0.0
	if driving and ship.impact_count > n0 and ship.last_impact > 0.2:
		Pad.tril(0.5, 0.8, 0.3)
		if main.audio_sys != null:
			main.audio_sys.botsing(ship.last_impact * 1.5, 0.9)
		_flash("Bonk! %.1f km/u" % (ship.last_impact * 3.6))
	if driving and vloog and not ship.airborne:
		Pad.tril(0.5, 0.9, 0.22)
	_rechtop(dt)
	if _obst_i >= 0 and _obst_i < ph.static_obstacles.size():
		ph.static_obstacles[_obst_i] = ship.capsule()


func _rechtop(dt: float) -> void:
	var kwijt := not ship.pos.is_finite()
	_om_t = _om_t + dt if kwijt or ship.basis.y.y < 0.1 or ship.pos.y < main.lake.peil(ship.pos.x, ship.pos.z, main.env.sim_time) - 1.5 else 0.0
	if _om_t < RECHTOP_NA:
		return
	_om_t = 0.0
	if kwijt:
		naar_box()
		return
	var p := ship.pos
	ship.reset_state(p.x, p.z, ship.get_compass_heading())
	ship.pos.y = main.lake.peil(p.x, p.z, main.env.sim_time)
	_flash("Omgeslagen! De %s is weer rechtop gezet" % naam)


# ------------------------------------------------------------------ samen zeilen
func _net_beeld() -> void:
	var s := net.kijk_motorboot(soort)
	if s.is_empty():
		return
	var wie := int(net.motorboot_nu(soort)["stuurman"])
	if wie != _wie:
		_wie = wie
		if wie == net.mijn_id:
			_stap_in()
		elif driving:
			if _uit != null:
				_aan_wal(_uit)
			else:      # de server haalde ons eraf (races, beheerder)
				laat_stuur()
				main.walker.start_on_jetty()
			_uit = null
		if net.spelers.has(wie):
			driver.set_look(Sailor.clean_look(net.spelers[wie].get("look", {})))
		main.net_spel._ververs_lijst()
	if driving:
		return
	NetProtocol.zet_baldur(ship, s)
	if moored != bool(s["vast"]):
		_leg_vast()
	moored = s["vast"]
	driver.visible = wie != 0
	ship.pos.y += main.lake.water_y(main.env, ship.pos.x, ship.pos.z, main.env.sim_time) - main.lake.water_y(main.env, ship.pos.x, ship.pos.z, net.kijk_tik * NetProtocol.TIK)


# ------------------------------------------------------------------ elke frame
func update_visual(dt: float) -> void:
	if net != null:
		_net_beeld()
	var stil := moored and not driving and _wie == 0
	if stil:
		ship.pos.y = main.lake.peil(ship.pos.x, ship.pos.z, main.env.sim_time)
	node.transform = ship.get_transform()
	bouw.toon(ship.rudder, ship.lever, ship.rpm if ship.running else 0.0, dt)
	_lijnen.visible = moored and in_box()
	if driving:
		_feel.update(dt, ship, main.camera, ship.throttle)
		_toon_hud()
	if driving or _wie != 0:
		_houding()
	_sleep_beeld()
	var cam: Camera3D = main.camera
	var ver := cam.global_position.distance_to(ship.pos) if cam != null else 5.0
	_klank.update(ship.running and (driving or _wie != 0) and main.audio_sys != null and main.audio_sys.enabled, ship.rpm,
		clampf(1.6 / maxf(ver * 0.25, 1.0), 0.05, 1.0) * (0.45 + 0.55 * absf(ship.throttle)))


## Onbemand en vast: meedeinen op de golven van wie er langsvaart.
func meld_deining(d: BootDeining) -> void:
	if moored and not driving and _wie == 0:
		d.meld(soort, ship.get_transform(), Vector2.ZERO, ship.lang, ship.breed, BootDeining.op_node(node, ship.get_transform()))


func _houding() -> void:
	driver.visible = main.cam_mode != 2 or not driving
	bouw.zet_stuurman(driver, ship.rudder, ship.hang, _t)


func cam_eye() -> Vector3:
	return node.global_transform * (bouw.oog())


func cam_target() -> Vector3:
	return ship.pos + Vector3(0.0, 1.0, 0.0)


# ------------------------------------------------------------------ HUD
func _bouw_hud() -> void:
	_hud = CanvasLayer.new()
	_hud.layer = 6
	_hud.visible = false
	add_child(_hud)
	var box := VBoxContainer.new()
	box.anchor_left = 0.5; box.anchor_right = 0.5
	box.anchor_top = 1.0; box.anchor_bottom = 1.0
	box.offset_left = -420; box.offset_right = 420
	box.offset_top = -170; box.offset_bottom = -24
	box.alignment = BoxContainer.ALIGNMENT_END
	_hud.add_child(box)
	_snel = _label(box, 44, Color.WHITE)
	_info = _label(box, 17, Color(0.92, 0.95, 1.0))
	_hint = _label(box, 14, Color(1, 1, 1, 0.65))


func _label(ouder: Control, maat: int, kleur: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", maat)
	l.add_theme_color_override("font_color", kleur)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("outline_size", 6)
	ouder.add_child(l)
	return l


func _toon_hud() -> void:
	_snel.text = "%d km/u" % roundi(ship.speed * 3.6)
	var gas := "neutraal" if absf(ship.lever) < BaldurPhysics.NEUTRAL else "%s %d%%" % ["vooruit" if ship.lever > 0.0 else "achteruit", roundi(absf(ship.lever) * 100.0)]
	var stand := "ligt vast" if moored else "los van het water" if ship.airborne else ("op de vinnen" if ship.vinnen else "planeert") if ship.planing else "vaart" if ship.speed > 0.5 else "ligt stil"
	_info.text = "%s  ·  gas %s  ·  %s" % ["%d tpm" % (roundi(ship.rpm / 10.0) * 10) if ship.running else "motor uit", gas, stand]
	var l := lijnen()
	if not l.is_empty():
		_info.text += "  ·  sleept %s, %.1f kN" % ["%d vletten" % l.size() if l.size() > 1 else "je vlet" if aangehaakt() else "een vlet", _kracht_lijn(l[0]) / 1000.0]
	if Pad.actief:
		_hint.text = "%s/%s gas · linkerstick sturen · %s vasthouden: motor, lijnen, slepen · %s uitstappen bij de kant" % [Pad.TRIGGER_R, Pad.TRIGGER_L, JOY_BUTTON_LEFT_STICK, JOY_BUTTON_X].map(Pad.naam)
	else:
		_hint.text = "%s/%s gas · %s neutraal · %s/%s sturen · %s motor · %s lijnen · %s slepen · %s camera · %s uitstappen bij de kant" % ["schip_vooruit", "schip_achteruit", "schip_neutraal", "schip_bb", "schip_sb", "schip_motor", "schip_trossen", "losgooien", "camera", "instappen"].map(Toetsen.naam)


func _flash(tekst: String) -> void:
	if main.hud != null and main.hud.has_method("flash_tip"):
		main.hud.flash_tip(tekst)
