extends SceneTree
## Samen zeilen is een gewoon spel: het echte spelscherm op een echte server, met een tweede speler die meekijkt. Je begint op
## de steiger, loopt, stapt in, gooit los, legt aan, neemt een andere boot, en vaart de Thor, de Avontuur en de RIB.
## Run: godot --headless --path . --script res://tests/test_net_voet.gd     (in echte tijd, ongeveer een minuut)

const PP := 48980
const Laadscherm := preload("res://scripts/ui/laadscherm.gd")
var _fouten := 0
var m: Node
var c: NetClient          # wij, in het spelscherm
var kijker: Kijker        # de ander


func _assert(goed: bool, t: String) -> void:
	print("  [PASS] " if goed else "  [FAIL] ", t)
	if not goed:
		_fouten += 1


## De ander: ligt stil en kijkt.
class Kijker extends Node:
	var net := NetClient.new()
	var env := EnvState.new()
	var lake := LakeData.new()
	var phys := BoatPhysics.new()
	var st := {"rudder": 0.0, "sheet": 1.0, "jib_sheet": 1.0, "board": 0.0, "auto_hike": true, "main_hoist": 0.0, "jib_hoist": 0.0}
	var acc := 0.0

	func _init(kaart := Kaart.PLAS) -> void:
		var model := ModelData.new()
		model.load_from_file("res://data/lelievlet.json")
		lake.load_from_file(Kaart.bestand(kaart))
		phys.load_config()
		phys.init_geometry(model)
		add_child(net)

	func _process(dt: float) -> void:
		if net.staat != NetClient.Staat.BINNEN:
			return
		net.werk_bij(phys)
		if not net.gestart:
			return
		acc += minf(dt, 0.1) * net.tempo
		while acc >= NetProtocol.TIK:
			phys.step(net.voor_stap(st, env, lake, phys), env, lake, NetProtocol.TIK)
			net.na_stap(phys)
			acc -= NetProtocol.TIK


func _initialize() -> void:
	_run.call_deferred()


func _wacht(sec: float, tot := Callable()) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0 and not (tot.is_valid() and tot.call()):
		await process_frame


func _toets(code: Key, sec := 0.0) -> void:
	for neer: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = neer
		Input.parse_input_event(e)
		await process_frame
		if neer and sec > 0.0:
			await _wacht(sec)
	await process_frame


## Ergens gaan staan (de weg erheen lopen kost alleen tijd).
func _sta(p: Vector3) -> void:
	if m.thor != null:
		m.thor.aan_boord = false      # anders neemt het dek je mee terug
	if m.wachtschip != null:
		m.wachtschip.lopen.aan_boord = false
	m.walker.p = p
	m.walker.speed = 0.0
	await _wacht(0.3)


func _boot_bij_ander() -> Dictionary:
	return kijker.net.kijk(c.mijn_id)


## Eigen server, wij in het spelscherm en Bas die meekijkt. Geeft het proces van de server terug.
func _begin(poort: int, kaart: String) -> int:
	var gs: Node = root.get_node("GameState")
	Engine.max_fps = 60
	Laadscherm.actief = true      # laden in stukken, zoals in het echt: berichten van de server komen dan halverwege binnen
	var pid := NetServer.start_proces("Spel", poort, "abc", 4, kaart)
	c = NetClient.maak(self)
	c.verbind("127.0.0.1", poort, "Anna", {}, "abc")
	c.eigen_server = pid
	await _wacht(20.0, func() -> bool: return c.staat == NetClient.Staat.BINNEN)
	gs.start(gs.Mode.SAMEN)
	await _wacht(60.0, func() -> bool: return c.gestart and current_scene != null and current_scene.get("net_spel") != null and current_scene.is_processing())
	Laadscherm.actief = false
	m = current_scene
	kijker = Kijker.new(kaart)
	root.add_child(kijker)
	kijker.net.verbind("127.0.0.1", poort, "Bas", {})
	await _wacht(10.0, func() -> bool: return kijker.net.gestart and m.walker.moor != null and not _boot_bij_ander().is_empty())
	await _wacht(1.5)
	return pid


func _run() -> void:
	print("=== Samen zeilen te voet ===")
	var pid := await _begin(PP, Kaart.PLAS)
	var w: Walker = m.walker
	var ik := c.mijn_id

	_naambordjes()
	await _steiger(w, ik)
	await _varen(w)
	await _zwemmen(w)
	await _andere_boot(w)
	await _schepen(w, ik)
	await _rib(w, ik)
	await _baldur(w, ik)
	await _kar(w)
	await _einde(pid)


func _einde(pid: int) -> void:
	var gs: Node = root.get_node("GameState")
	_assert(m.phys.pos.is_finite() and c.staat == NetClient.Staat.BINNEN, "nog steeds verbonden")
	gs.back_to_menu()
	await _wacht(8.0, func() -> bool: return not OS.is_process_running(pid))
	_assert(not OS.is_process_running(pid), "terug naar het menu stopt de server")
	if OS.is_process_running(pid):
		OS.kill(pid)
	kijker.free()
	print("DONE: %d failures" % _fouten)
	quit(1 if _fouten > 0 else 0)


## Je eigen naam staat nergens in beeld, die van de ander wel, en de spiegelcamera van het water ziet geen namen.
func _naambordjes() -> void:
	var lijst: RichTextLabel = m.net_spel._lijst
	var bord := lijst.get_parent() as Control
	_assert(not m.net_spel.vloot.has(c.mijn_id) and not lijst.text.contains("Anna") and not lijst.text.contains("(jij)"), "geen bordje met je eigen naam")
	_assert(bord.visible and lijst.text.contains("Bas"), "wie er nog meer is staat er wel")
	var bas: Dictionary = c.spelers[kijker.net.mijn_id]
	c.spelers.erase(kijker.net.mijn_id)
	m.net_spel._ververs_lijst()
	_assert(not bord.visible, "alleen op het water: geen leeg bordje")
	c.spelers[kijker.net.mijn_id] = bas
	m.net_spel._ververs_lijst()
	var naam: Label3D = m.net_spel.vloot[kijker.net.mijn_id]["label"]
	var spiegel: int = m.water_sys.refl_cam.cull_mask
	_assert(naam.layers & spiegel == 0 and (m.thor == null or m.thor._naam.layers & spiegel == 0) and naam.layers & m.camera.cull_mask != 0,
		"namen boven boten: wel in beeld, niet in de weerspiegeling")


func _steiger(w: Walker, ik: int) -> void:
	_assert(w.on_foot and w.moor != null and w.on_pier(w.p.x, w.p.z), "je begint te voet op de steiger, je vlet ligt vast")
	_assert(float(m.phys.main_hoist) == 0.0 and float(m.phys.jib_hoist) == 0.0 and w._boat_dist() < 4.0, "naast je, met de zeilen gestreken")
	var s := _boot_bij_ander()
	_assert(bool(s.get("onbemand", false)) and Vector2(s["x"] - m.phys.pos.x, s["z"] - m.phys.pos.z).length() < 0.5, "Bas ziet je lege vlet op dezelfde plek liggen")
	_assert(m.haven.liggers.size() == Vloot.BOTEN.size() - 2 and m.haven.mijn == c.boot_van(ik) and kijker.net.boot_van(kijker.net.mijn_id) != m.haven.mijn, "ieder een eigen boot, de rest ligt in de haven")
	var p0 := w.p
	await _toets(KEY_W, 1.2)
	await _wacht(0.5)
	_assert(w.p.distance_to(p0) > 0.7 and w.on_foot, "je loopt (%.1f m)" % w.p.distance_to(p0))
	var l := kijker.net.kijk_loper(ik)
	_assert(not l.is_empty() and Vector3(l["x"], l["y"], l["z"]).distance_to(w.p) < 0.5, "Bas ziet je lopen")
	await _sta(p0)
	await _toets(KEY_ENTER)
	await _wacht(0.8)
	_assert(m.in_vlet() and (m.thor == null or not m.thor.driving) and kijker.net.kijk_loper(ik).is_empty(), "Enter: je zit in je vlet, niet op de Thor")
	await _toets(KEY_ENTER)
	await _wacht(0.8)
	_assert(w.on_foot and (m.thor == null or not m.thor.driving), "nog eens Enter: je staat weer op de steiger")


func _varen(w: Walker) -> void:
	await _toets(KEY_ENTER)
	await _wacht(0.4)
	await _toets(KEY_9)
	await _wacht(0.5)
	_assert(m.in_vlet() and w.moor == null, "losgegooid")
	var p0: Vector3 = m.phys.pos
	await _toets(KEY_W, 4.0)
	await _wacht(0.5)
	var s := _boot_bij_ander()
	_assert(m.phys.pos.distance_to(p0) > 0.3 and Vector2(s["x"] - m.phys.pos.x, s["z"] - m.phys.pos.z).length() < 1.0, "wegwrikken gaat ook bij de ander (%.1f m)" % m.phys.pos.distance_to(p0))
	m._reset_boat()
	await _wacht(2.0)
	_assert(m.in_vlet() and w.moor == null and float(m.phys.main_hoist) > 0.0, "Opnieuw beginnen: op open water, zeilen gaan omhoog")
	var st := Vector2(float(m.lake.start_point["x"]), float(m.lake.start_point["z"]))
	s = _boot_bij_ander()
	_assert(not c.wacht_op_wissel() and Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(st) < 40.0 and Vector2(s["x"] - m.phys.pos.x, s["z"] - m.phys.pos.z).length() < 1.5,
		"en je ziet hem daar zelf ook, op dezelfde plek als Bas (%.1f m van de start)" % Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(st))
	w.start_on_jetty()
	await _wacht(4.0, func() -> bool: return w.on_foot and w.moor != null)
	await _wacht(1.5)
	_assert(w.on_foot and w.moor != null and w.on_pier(w.p.x, w.p.z) and m.world_builder.site != null and w._boat_dist() < 4.0, "terug naar de steiger: je boot ligt weer naast je")


## In het water gevallen terwijl je boot los ligt: je klimt er zo weer in.
func _zwemmen(w: Walker) -> void:
	w.toggle_board()
	w.losgooien()
	w.toggle_board()
	await _wacht(0.3)
	_assert(w.on_foot and w.moor == null, "uitgestapt, de boot ligt los")
	var q := Vector2.INF
	for h in 16:
		q = Vector2(m.phys.pos.x, m.phys.pos.z) + Vector2.from_angle(h * TAU / 16.0) * 2.5
		if bool(w.surface_at(q.x, q.y)["water"]):
			break
	w._to_foot(Vector3(q.x, 0.0, q.y), 0.0)
	await _wacht(0.3)
	_assert(w.swim, "je zwemt naast je boot")
	await _toets(KEY_ENTER)
	await _wacht(0.5)
	_assert(m.in_vlet() and not w.on_foot, "Enter in het water: je zit in je eigen boot")
	w.start_on_jetty()
	await _wacht(4.0, func() -> bool: return w.on_foot and w.moor != null)
	await _wacht(0.5)


func _andere_boot(w: Walker) -> void:
	var haven: VlootHaven = m.haven
	var was := haven.mijn
	for soort: String in [BootType.VLET, BootType.SCHOUW]:
		var k := haven.liggers.find_custom(func(l: Dictionary) -> bool: return not VlootHaven.in_loods(l) and Vloot.soort(l["i"]) == soort)
		var l: Dictionary = haven.liggers[k]
		var i := int(l["i"])
		var lag := Vector2(l["x"], l["z"])
		await _sta(Vector3(lag.x, w.p.y, lag.y))
		haven.wissel(k, w.moor)
		await _wacht(2.0)
		_assert(haven.mijn == i and c.boot_van(c.mijn_id) == i and kijker.net.boot_van(c.mijn_id) == i, "overgestapt in %s, ook voor Bas" % Vloot.BOTEN[i]["naam"])
		_assert(m.phys.soort == soort and Vector2(m.phys.pos.x, m.phys.pos.z).distance_to(lag) < 1.0, "die ligt nog waar hij lag")
		_assert(c.harde_sprongen < 5, "en de server rekent dezelfde boot (%d keer teruggezet)" % c.harde_sprongen)
	_assert(haven.liggers.any(func(l: Dictionary) -> bool: return int(l["i"]) == was), "je oude vlet ligt in de haven")
	w.start_on_jetty()
	await _wacht(2.5)


func _schepen(w: Walker, ik: int) -> void:
	for naam: String in ["Thor", "Avontuur"]:
		var schip: Node = m.thor if naam == "Thor" else m.wachtschip
		if naam == "Thor":
			await _sta(m.thor.node.transform * ThorBuilder.STUURPLEK)
		else:
			await _sta(schip.node.transform * AvontuurLopen.STUURPLEK)
		await _toets(KEY_ENTER)
		await _wacht(3.0, func() -> bool: return schip.driving)
		await _wacht(0.5)
		_assert(schip.driving and m.player_boat["group"].visible and not _boot_bij_ander().is_empty(), "aan het stuurwiel van de %s, je vlet blijft liggen" % naam)
		var wie: Dictionary = kijker.net.thor_nu() if naam == "Thor" else kijker.net.avontuur_nu()
		_assert(int(wie.get("stuurman", 0)) == ik, "Bas ziet dat jij stuurt")
		if naam == "Avontuur":
			schip.ship.pos.x += 0.3
			await _wacht(0.6)
			_assert(absf(float(kijker.net.kijk_avontuur()["x"]) - schip.ship.pos.x) < 0.1, "Bas ziet hem waar hij is")
			schip.lijn_wissel(1)
			await _wacht(0.6)
			_assert(m.wachtschip.lijnen.bits() == 13 and int(kijker.net.avontuur_nu()["lijnen"]) == 13, "voorspring los, ook voor Bas")
			schip.lijn_wissel(1)
			await _wacht(0.4)
		var thuis: Vector3 = schip.ship.pos
		if naam == "Avontuur":
			thuis.x -= 0.3
			schip._trossen()
			schip.ship.pos.x += 4.0
		else:
			m.thor.ship.start_engine()
			schip.ship.lever = 0.8
		await _wacht(12.0 if naam == "Thor" else 3.0, func() -> bool: return naam == "Thor" and schip.ship.pos.distance_to(thuis) > 2.0)
		_assert(not schip.in_box(), "weg uit de box (%.1f m)" % schip.ship.pos.distance_to(thuis))
		m.terug_naar_start()
		await _wacht(2.0)
		var bij_bas: Dictionary = kijker.net.kijk_thor() if naam == "Thor" else kijker.net.kijk_avontuur()
		_assert(schip.driving and schip.ship.pos.distance_to(thuis) < 0.6 and Vector2(float(bij_bas["x"]) - thuis.x, float(bij_bas["z"]) - thuis.z).length() < 0.6,
			"terug naar de box: de %s ligt er weer, ook voor Bas (%.2f m)" % [naam, schip.ship.pos.distance_to(thuis)])
		await _toets(KEY_ENTER)
		await _wacht(3.0, func() -> bool: return not schip.driving)
		await _wacht(0.5)
		_assert(not schip.driving and w.on_foot, "stuurwiel los: je staat aan boord")
	w.start_on_jetty()
	await _wacht(2.5)


func _baldur(w: Walker, ik: int) -> void:
	await _motorboot(w, ik, m.baldur)


## Instappen, wegvaren, terug naar de box en uitstappen, met Bas die meekijkt.
func _motorboot(w: Walker, ik: int, b: BaldurMode) -> void:
	if m.tender.driving:
		m.tender._leave()
		await _wacht(2.0, func() -> bool: return not m.tender.driving)
	var plek := b._wal()
	await _sta(Vector3(plek.x, w.surface_at(plek.x, plek.y)["h"], plek.y))
	var thuis := b.ship.pos
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return b.driving)
	await _wacht(0.5)
	_assert(b.driving and int(kijker.net.motorboot_nu(b.soort).get("stuurman", 0)) == ik, "in de %s; Bas ziet dat jij stuurt" % b.naam)
	b.ship.lever = 0.6
	await _wacht(8.0, func() -> bool: return b.ship.pos.distance_to(thuis) > 6.0)
	b.ship.lever = 0.0
	await _wacht(2.0)
	var bij_bas := kijker.net.kijk_motorboot(b.soort)
	_assert(b.ship.pos.distance_to(thuis) > 6.0 and Vector2(float(bij_bas["x"]) - b.ship.pos.x, float(bij_bas["z"]) - b.ship.pos.z).length() < 1.0, "hij vaart, en Bas ziet hem waar hij is")
	_assert(kijker.net.golven.sporen.has(b.soort), "Bas voelt zijn golven")
	m.terug_naar_start()
	await _wacht(1.5)
	bij_bas = kijker.net.kijk_motorboot(b.soort)
	_assert(b.driving and b.in_box() and Vector2(float(bij_bas["x"]) - thuis.x, float(bij_bas["z"]) - thuis.z).length() < 0.6, "terug naar de box, ook voor Bas")
	await _toets(KEY_ENTER)
	await _wacht(3.0, func() -> bool: return not b.driving)
	await _wacht(0.5)
	_assert(not b.driving and w.on_foot and int(kijker.net.motorboot_nu(b.soort)["stuurman"]) == 0 and bool(kijker.net.motorboot_nu(b.soort)["vast"]), "uitgestapt: hij ligt vast en is weer vrij voor een ander")


func _rib(w: Walker, ik: int) -> void:
	m.tender.launch_from_shed()
	await _wacht(2.0)
	_assert(m.tender.active and not m.tender.driving and kijker.net.rib_standen.has(ik), "de RIB ligt in het haventje")
	var r: Vector3 = m.tender.rib.pos
	await _sta(Vector3(r.x, w.p.y, r.z))
	m.tender._board()
	await _wacht(3.0, func() -> bool: return m.tender.driving)
	_assert(m.tender.driving and kijker.net.kijk(ik).get("onbemand", false), "ingestapt; je vlet ligt er nog")
	_toets(KEY_W, 2.5)
	await _wacht(3.0)
	_assert(m.tender.rib.pos.distance_to(r) > 3.0, "de RIB vaart weg (%.1f m)" % m.tender.rib.pos.distance_to(r))
	m.terug_naar_start()
	await _wacht(1.5)
	_assert(m.tender.driving and m.tender.rib.pos.distance_to(r) < 1.0, "terug naar de box: de RIB ligt weer in het haventje (%.1f m)" % m.tender.rib.pos.distance_to(r))
	m.tender._leave()
	await _wacht(3.0, func() -> bool: return not m.tender.driving)
	await _wacht(0.5)
	_assert(not m.tender.driving and w.on_foot and m.tender.active and m.tender.node.visible, "uitgestapt: je staat aan wal en de RIB blijft liggen")
	m.tender.retrieve()
	await _wacht(1.0)
	_assert(not m.tender.active and not kijker.net.rib_standen.has(ik), "en weer opgehaald")


## De reservevlet uit de loods halen: die staat daarna op de botenkar, en niemand anders kan die dan pakken.
func _kar(w: Walker) -> void:
	var h: HellingMode = m.helling
	var plek := m.world_builder.site.to_world(MaasgroepSite.LOODS_PLEKKEN[0]["a"], MaasgroepSite.LOODS_PLEKKEN[0]["d"]) as Vector2
	await _sta(Vector3(plek.x, w.p.y, plek.y))
	h.loods.haal(0)
	await _wacht(2.0)
	_assert(m.haven.mijn == Vloot.IN_LOODS and h.droog and c.boot_van(c.mijn_id) == Vloot.IN_LOODS, "de reservevlet staat op de kar")
	var s := _boot_bij_ander()
	_assert(bool(s["droog"]) and Vector3(s["x"], s["y"], s["z"]).distance_to(m.phys.pos) < 0.5, "Bas ziet hem daar ook staan")
	_assert(int(kijker.net.kar["wie"]) == c.mijn_id, "de kar is nu van jou")
	w.start_on_jetty()
	await _wacht(3.0)
	_assert(w.on_foot and w.moor != null and not h.droog and int(kijker.net.kar["wie"]) == 0 and not bool(_boot_bij_ander()["droog"]), "terug naar de steiger: vlet in het water, kar weer vrij")
