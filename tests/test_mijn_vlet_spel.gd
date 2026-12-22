extends SceneTree
## Je eigen vlet in het echte spel: een deuk uitstoken en uitkloppen, het paneel in de loods, en losraken van de steiger.
## Run: godot --headless --path . --script res://tests/test_mijn_vlet_spel.gd      (-- --foto=map maakt plaatjes, met beeld)

const DT := 1.0 / 60.0

var _fails := 0
var m: Node
var kl: KlusMode
var foto := ""


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _speel(sec: float) -> void:
	var t := 0.0
	while t < sec:
		m._process(DT)
		t += DT


func _knop(neer: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = neer
	kl.handle_input(ev)
	await process_frame


func _kiek(naam: String) -> void:
	if foto == "":
		return
	for i in 4:
		_speel(DT)
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(foto + "/" + naam + ".png")


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foto="):
			foto = a.get_slice("=", 1)
	SpelerProfiel.bewaren = false
	SpelerProfiel.vergeet()
	SpelerProfiel.ontvang("Zilvermeeuw", "0815", "#1f4fa8", 3)
	var v := SpelerProfiel.vlet()
	for x: float in [0.4, -0.9]:
		SchadeSysteem.verwerk(v, {"soort": "klap", "mat": "staal", "e": 1700.0, "imp": 1500.0, "v": 2.4, "vt": 0.2, "x": x, "z": 0.9, "nx": 0.0, "nz": -1.0}, 5)
	var gs: Node = root.get_node_or_null("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	m = current_scene
	while m.get("klus") == null or m.get("course_mode") == null:      # met beeld laadt het spel in stukken
		await process_frame
	for i in 3:
		await process_frame
	m.set_process(false)
	kl = m.klus
	kl.schade.bewaren = false
	_check(Vloot.is_eigen(m.haven.mijn) and Vloot.naam(m.haven.mijn) == "Zilvermeeuw" and v["deuken"].size() == 2, "je begint met je eigen vlet, met zijn deuken")
	_los()
	await _uitdeuken(v)
	await _paneel(v)
	SpelerProfiel.vergeet()
	print("DONE OK" if _fails == 0 else "FAILED: %d" % _fails)
	quit(1 if _fails > 0 else 0)


## Uitstappen zonder vast te leggen: hij drijft weg. Vastleggen kan ook vanaf de steiger.
func _los() -> void:
	var w: Walker = m.walker
	_check(w.on_foot and w.moor != null, "te voet, je vlet ligt vast")
	w.toggle_board()
	w.losgooien()
	_check(w.moor == null, "losgegooid")
	w.toggle_board()
	_check(w.on_foot and w.moor == null, "uitgestapt zonder vast te leggen: hij ligt los")
	_speel(0.5)
	_check(m.tender == null or m.tender.prompts == null or "vastleggen" in m.tender.prompts.current_text(), "er staat bij dat je hem kunt vastleggen")
	w.losgooien()
	_check(w.moor != null, "vanaf de steiger vastgelegd")
	w.moor = null
	var p0: Vector3 = m.phys.pos
	_speel(12.0)
	var weg := Vector2(m.phys.pos.x - p0.x, m.phys.pos.z - p0.z).length()
	_check(weg > 0.05 and m.phys.pos.is_finite() and (m.player_boat["group"] as Node3D).visible, "zonder lijnen drijft hij weg (%.2f m) en hij blijft bestaan" % weg)
	w.start_on_jetty()
	_speel(0.2)


func _uitdeuken(v: Dictionary) -> void:
	var h: HellingMode = m.helling
	var s: Dictionary = MaasgroepSite.LOODS_PLEKKEN[2]
	var p := (m.world_builder.site as MaasgroepSite).to_world(s["a"], s["d"])
	m.walker.moor = {"x": p.x, "z": p.y, "hdg": 0.0}
	m.phys.pos = Vector3(p.x, LoodsMode.BOOT_Y, p.y)
	h.boeg_land = true
	h.loods.a = s["a"]
	h.loods.d = s["d"]
	h.loods.hoek = s["hoek"]
	h._zet_droog(true)
	h.loods._geparkeerd(2)
	_speel(0.4)
	await process_frame
	var g: Node3D = m.player_boat["group"]
	var d: Dictionary = v["deuken"][0]
	var q := RompVorm.vec(d["p"])
	var n := RompVorm.vec(d["n"])
	kl.begin()
	for id: String in ["brander", "hamer"]:
		kl.heb.append(id)
	for poging in 2:
		var sta := g.global_transform * q + ((g.global_basis * n) * Vector3(1, 0, 1)).normalized() * 0.95
		if m.world_builder.site.blocked(sta.x, sta.z) and poging == 0:
			m.walker.p = kl.hoek.to_global(Vector3(-1.35, 0, 0)) * Vector3(1, 0, 1) + Vector3(0, MaasgroepSite.QUAY_H, 0)
			_speel(0.1)
			kl.draai_om()
			_speel(0.3)
			continue
		m.walker.p = Vector3(sta.x, MaasgroepSite.QUAY_H, sta.z)
		break
	kl.begin()
	_kijk(g.global_transform * q)
	kl.kies("hamer")
	_speel(0.3)
	var diep := float(d["diep"])
	await _knop(true)
	_speel(1.0)
	_check(is_equal_approx(float(d["diep"]), diep), "koud staal geeft niet mee onder de hamer")
	await _knop(false)
	_check("Stook" in kl.hud._titel.text or "deuk" in kl.hud._titel.text, "het scherm zegt wat je met de deuk moet doen")
	await _kiek("deuk_voor")
	kl.kies("brander")
	await _knop(true)
	_speel(5.6)      # hij koelt ook af terwijl je stookt
	_check(kl.schade.warm(d) > 0.9, "met de gasbrander gloeiend heet (%.2f)" % kl.schade.warm(d))
	_check(v["plekken"].any(func(k: Dictionary) -> bool: return float(k["ernst"]) >= 0.9 and k["zone"] == "rood" and RompVorm.vec(k["p"]).distance_to(q) < 0.3), "de verf is daar verbrand tot op het staal")
	await _kiek("deuk_heet")
	await _knop(false)
	kl.kies("hamer")
	await _knop(true)
	_speel(1.2)
	_check(float(d["diep"]) < diep, "heet staal geeft wel mee: %.1f -> %.1f mm" % [diep * 1000.0, float(d["diep"]) * 1000.0])
	await _kiek("deuk_hamer")
	for i in 6:
		if not d in v["deuken"]:
			break
		await _knop(false)
		kl.kies("brander")
		await _knop(true)
		_speel(3.0)
		await _knop(false)
		kl.kies("hamer")
		await _knop(true)
		_speel(6.0)
	await _knop(false)
	_check(v["deuken"].size() == 1 and not d in v["deuken"], "deuk eruit, de andere zit er nog")
	_check(not v["plekken"].is_empty(), "de kale plek moet je nog verven")
	await _kiek("deuk_na")
	kl.stop()


func _paneel(v: Dictionary) -> void:
	var g: Node3D = m.player_boat["group"]
	var p := g.global_transform * Vector3(2.0, 0.0, 1.0)
	m.walker.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.z)
	_speel(0.2)
	_check("onderhoud" in m.tender.prompts.current_text(), "bij de boeg: %s" % m.tender.prompts.current_text())
	var plekken: int = v["plekken"].size()
	m.tender.prompts._mijn_vlet()
	await process_frame
	var pan: LoodsVlet = m.get_child(m.get_child_count() - 1)
	_check(Toetsen.blok, "met het paneel open loop je niet weg terwijl je typt")
	await _kiek("paneel")
	pan.formulier.naam.text = "K.u.t.boot"
	pan._bewaar()
	_check(SpelerProfiel.toon_naam() == "Zilvermeeuw" and is_instance_valid(pan), "dezelfde naamcontrole als bij het begin")
	pan.formulier.naam.text = "Snoekbaars"
	pan.formulier.nummer.text = "007"
	pan._bewaar()
	_check(SpelerProfiel.toon_naam() == "Snoekbaars" and v["nummer"] == "007" and v["plekken"].size() == plekken and v["deuken"].size() == 1, "nieuwe naam en nummer; de schade blijft")
	await process_frame
	_check(not Toetsen.blok, "paneel dicht, toetsen doen het weer")
	pan = LoodsVlet.new(m)
	m.add_child(pan)
	pan._beurt()
	_speel(0.2)
	_check(v["plekken"].is_empty() and v["deuken"].is_empty() and v["naam"] == "Snoekbaars", "volledige onderhoudsbeurt: alles heel, naam blijft")
	await process_frame


func _kijk(p: Vector3) -> void:
	var d: Vector3 = (p - (m.walker.p + Vector3(0, KlusMode.OOG, 0))).normalized()
	m.cam_yaw = atan2(d.z, -d.x)
	kl.kijk_p = asin(d.y)
