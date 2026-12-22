extends SceneTree
## Headless test: schade en klussen (KlusPlek, BootSchade, KlusMode). Eerst de losse spelregels, daarna in het echte spel:
## botsen, de vlet binnen zetten, spullen pakken in de verfhoek en een plek helemaal repareren.
## Run: godot --headless --path . --script res://tests/test_klussen.gd

const DT := 1.0 / 60.0

var _fails := 0
var m: Node
var kl: KlusMode


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


## Ga met gereedschap id heen en weer over de plek tot werk() iets meldt. Geeft [melding, seconden].
func _poets(k: KlusPlek, id: String, tot: Array, max_s := 60.0) -> Array:
	var t := 0.0
	while t < max_s:
		var x := 0.5 + 0.42 * sin(t * 2.6)
		var y := 0.5 + 0.24 * sin(t * 0.9)
		var u := k.werk(id, Vector2(x, y), DT)
		t += DT
		if u in tot:
			return [u, t]
	return ["", t]


func _regels() -> void:
	print("=== Spelregels van een plek ===")
	var k := KlusPlek.maak("rood", Vector3.ZERO, Vector3.BACK, 0.2, 7)
	k.vul()
	_check(k.grootte() > 400, "schram van %d vakjes" % k.grootte())
	_check("p80" in k.nodig(), "begint met korrel 80")
	for id: String in ["ammonia", "water", "rood"]:
		_check(k.bezwaar(id) != "" and k.werk(id, Vector2(0.5, 0.5), DT) == "niets", "%s mag nog niet: %s" % [id, k.bezwaar(id)])
	var fijn := KlusPlek.maak("rood", Vector3.ZERO, Vector3.BACK, 0.2, 7)
	fijn.vul()
	_check(_poets(fijn, "p240", ["stap", "korrel"], 40.0)[0] == "", "meteen met korrel 240 beginnen schiet niet op")
	var a := _poets(k, "p80", ["korrel"])
	_check(a[0] == "korrel" and k.stap == KlusPlek.Stap.SCHUREN, "korrel 80 klaar in %.1f s" % a[1])
	_check("p120" in k.nodig(), "daarna 120 of 150")
	var b := _poets(k, "p120", ["korrel"])
	var c := _poets(k, "p240", ["stap"])
	_check(b[0] == "korrel" and c[0] == "stap" and k.stap == KlusPlek.Stap.WASSEN, "120 (%.1f s) en 240 (%.1f s): glad" % [b[1], c[1]])
	_check(k.bezwaar("rood").contains("schoonmaken") and k.bezwaar("water").contains("ammonia"), "verven op stof en spoelen zonder ammonia mag niet")
	var w := _poets(k, "ammonia", ["stap"])
	var s := _poets(k, "water", ["stap"])
	_check(k.stap == KlusPlek.Stap.DROGEN, "ontvet (%.1f s) en gespoeld (%.1f s)" % [w[1], s[1]])
	_check(k.bezwaar("rood").begins_with("Nog nat"), "verven op een natte romp mag niet")
	var t := 0.0
	while not k.wacht(DT) and t < 60.0:
		t += DT
	_check(absf(t - KlusPlek.DROOG_T) < 0.1 and k.stap == KlusPlek.Stap.VERVEN, "droog na %.0f s" % t)
	_check(k.bezwaar("geel").contains("kleur"), "gele verf op een rode romp mag niet")
	var v := _poets(k, "rood", ["stap"])
	_check(k.stap == KlusPlek.Stap.KLAAR, "geverfd in %.1f s" % v[1])
	var totaal: float = a[1] + b[1] + c[1] + w[1] + s[1] + t + v[1]
	_check(totaal > 20.0 and totaal < 75.0, "hele plek kost %.0f s" % totaal)
	# grover papier na fijn maakt weer krassen
	var g := KlusPlek.maak("beige", Vector3.ZERO, Vector3.BACK, 0.2, 3)
	g.vul()
	_poets(g, "p80", ["korrel"])
	_poets(g, "p120", ["korrel"])
	_poets(g, "p80", ["korrel"], 6.0)
	_check(g.gemiddeld(g.fijn) < 0.45, "met korrel 80 terug: weer krassen")
	# bewaren
	var d: Variant = JSON.parse_string(JSON.stringify(k.bewaar()))
	_check(KlusPlek.laad(d) != null and KlusPlek.laad({"zone": "paars"}) == null and KlusPlek.laad({}) == null, "opslaan en laden, onzin wordt geweigerd")


func _speel(sec: float, klaar := Callable()) -> float:
	var t := 0.0
	while t < sec:
		m._process(DT)
		t += DT
		if klaar.is_valid() and klaar.call():
			break
	return t


func _toets(key: Key) -> void:
	for neer: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = key
		ev.physical_keycode = key
		ev.pressed = neer
		Input.parse_input_event(ev)
		Input.flush_buffered_events()
		await process_frame


func _kijk_naar(p: Vector3) -> void:
	var d: Vector3 = (p - (m.walker.p + Vector3(0, KlusMode.OOG, 0))).normalized()
	m.cam_yaw = atan2(d.z, -d.x)
	kl.kijk_p = asin(d.y)


func _sta(p: Vector3) -> void:
	m.walker.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.z)
	m.walker.speed = 0.0


func _run() -> void:
	_regels()
	print("=== In het spel ===")
	var gs: Node = root.get_node_or_null("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	m = current_scene
	m.set_process(false)
	kl = m.klus
	_check(kl != null and kl.hoek.spullen.size() == KlusSpullen.LIJST.size(), "verfhoek met alle spullen")
	_check(not kl.schade.bewaren, "een test raakt je eigen boot niet aan")
	var w: Walker = m.walker

	var zaad := randi() % 100000
	for a in OS.get_cmdline_user_args():      # -- --zaad=123 om een rode test na te spelen
		if a.begins_with("--zaad="):
			zaad = int(a.get_slice("=", 1))
	kl.schade._rng.seed = zaad
	print("zaad ", zaad)

	# --- schade
	w.on_foot = false
	m.phys.impact.emit(0.3, "steiger", Vector2(m.phys.pos.x, m.phys.pos.z + 1.0))
	_check(kl.schade.plekken.is_empty(), "zacht aanleggen geeft geen schade")
	m.phys.impact.emit(1.5, "steiger", Vector2(m.phys.pos.x, m.phys.pos.z + 1.0))
	_check(kl.schade.plekken.size() == 1, "een harde klap geeft een schram")
	for z in kl.schade.plekken.duplicate():
		kl.schade._weg(z)
	kl.schade.plekken.clear()
	for q: Array in [["rood", 0.6, 1.0], ["geel", -0.6, 1.0], ["beige", 1.4, 1.0], ["rood", 2.3, -1.0], ["geel", -2.2, -1.0]]:
		var k := kl.schade.maak_schade(q[1], q[2], 1.6, q[0])
		_check(k != null and k.zone == q[0] and signf(k.p.z) == q[2] and k.n.z * q[2] > 0.3, "schram op %s bij x %.1f: %s" % [q[0], q[1], "geen" if k == null else "%s, %d vakjes" % [k.p, k.grootte()]])
	_check(kl.schade.maak_schade(0.6, 1.0, 1.6, "rood") == null or kl.schade.plekken.size() <= BootSchade.MAX_PLEKKEN, "niet eindeloos veel schrammen")
	var goed := kl.schade.plekken.duplicate()
	kl.schade.plekken.clear()
	var mis := 0
	for i in 60:      # een harde klap geeft altijd een schram, waar en in welke kleur ook
		var k := kl.schade.maak_schade(-2.4 + 4.8 * (i % 20) / 19.0, -1.0 if i % 2 == 0 else 1.0, 1.6, ["rood", "geel", "beige"][i / 20])
		if k == null:
			mis += 1
			continue
		kl.schade._weg(k)
		kl.schade.plekken.erase(k)
	_check(mis == 0, "60 klappen rondom, %d zonder schram" % mis)
	kl.schade.plekken.assign(goed)
	while kl.schade.plekken.size() > 3:
		var z: KlusPlek = kl.schade.plekken.pop_back()
		kl.schade._weg(z)

	# --- de verfhoek
	w.start_on_jetty()
	var voor := kl.hoek.to_global(Vector3(-1.35, 0, 0.0))
	_sta(voor)
	_speel(0.1)
	m.tender.prompts.update(0.0)
	_check(m.tender.prompts.current_text() == "E: Klussen: spullen pakken", "aanwijzing: '%s'" % m.tender.prompts.current_text())
	await _toets(KEY_E)
	_check(kl.actief and m.pad_situatie() == "klussen", "klussen begonnen, first person")
	_speel(0.2)
	_check(m.camera.global_position.distance_to(w.p + Vector3(0, KlusMode.OOG, 0)) < 0.01 and not w.sailor.visible, "camera op ooghoogte")
	for id in KlusSpullen.LIJST:
		var p := kl.hoek.plek_van(id)
		_sta(kl.hoek.to_global(Vector3(-1.35, 0, Verfhoek.PLEK[id].z)))
		_kijk_naar(p)
		_speel(DT)
		_check(kl._spul == id, "je kijkt naar %s" % KlusSpullen.naam(id))
		await _toets(KEY_E)
	_check(kl.heb.size() == KlusSpullen.LIJST.size(), "alles gepakt")
	kl.stop()
	_check(kl.heb.size() == KlusSpullen.LIJST.size() and not Pad.muis_vast, "stoppen laat de muis los en je houdt je spullen")

	await _reserve()
	await _binnen()
	m.world_builder.site.loods_open = true
	_sta(m.phys.pos + _naast_boot())
	kl.begin()
	_speel(0.1)
	_check(kl.boot == m.haven.mijn and kl.boot_klaar() == "", "de vlet staat binnen")
	var zichtbaar := kl.schade.plekken.all(func(k: KlusPlek) -> bool: return (kl.schade._beeld[k]["node"] as Node3D).is_visible_in_tree())
	_check(zichtbaar and (m.player_boat["group"].find_child("Berghout", true, false) as Node3D).is_visible_in_tree(), "schrammen en berghout zijn binnen te zien")
	var b: Transform3D = m.player_boat["group"].global_transform
	for k: KlusPlek in kl.schade.plekken.duplicate():
		var doel := b * k.p
		var uit := (b.basis * k.n) * Vector3(1, 0, 1)
		var sta := doel + uit.normalized() * 0.85
		_check(not m.world_builder.site.blocked(sta.x, sta.z), "je kunt erbij")
		_sta(sta)
		var t := 0.0
		var hand := 0.0
		while t < 120.0 and k.stap != KlusPlek.Stap.KLAAR:
			if k.stap != KlusPlek.Stap.DROGEN:
				kl.kies(k.nodig()[0])
			var op := k.p + k.t * k.r * 0.84 * sin(t * 2.6) + k.b() * k.r * 0.5 * sin(t * 0.9)
			_kijk_naar(b * op)
			kl.werkt = true
			m._process(DT)
			t += DT
			if t > 1.0 and kl.handen.doop_t <= 0.0 and k.stap == KlusPlek.Stap.SCHUREN:
				hand = maxf(hand, kl.handen.hand_plek().distance_to(b * op))
		kl.werkt = false
		_check(k.stap == KlusPlek.Stap.KLAAR, "%s plek gerepareerd in %.0f s (stap %d, %s, %d vakjes)" % [k.zone, t, k.stap, k.p, k.grootte()])
		_check(hand < 0.35, "je hand volgt de plek waar je werkt (hoogstens %.2f m ernaast)" % hand)
	_speel(BootSchade.VERS + 0.5)
	_check(kl.schade.plekken.is_empty() and kl.schade.open_plekken() == 0, "de vlet is weer gaaf")
	_gaaf()
	await _toets(KEY_ENTER)
	_check(not kl.actief and w.on_foot, "Enter stopt het klussen")

	var koers: float = m.phys.yaw
	kl.begin()
	kl.draai_om()
	_speel(0.5)
	_check(absf(absf(angle_difference(koers, m.phys.yaw)) - PI) < 0.02 and m.helling.binnen_geparkeerd(), "F draait de vlet om op zijn plek")
	kl.stop()
	await _klussers()

	# --- bewaren per boot
	kl.schade.pad = "user://test_bootschade.json"
	kl.schade.bewaren = true
	kl.schade.maak_schade(0.5, 1.0, 1.2, "geel")
	kl.schade.plekken[0]._naar_stap(KlusPlek.Stap.DROGEN)
	kl.schade.bewaar()
	var oud := kl.schade.plekken[0].p
	kl.schade._wissel((m.haven.mijn + 1) % 6)
	_check(kl.schade.plekken.is_empty(), "een andere vlet heeft zijn eigen schade")
	kl.schade._laad()
	kl.schade._wissel(m.haven.mijn)
	_check(kl.schade.plekken.size() == 1 and kl.schade.plekken[0].p.distance_to(oud) < 0.001 and kl.schade.plekken[0].stap == KlusPlek.Stap.DROGEN, "na opnieuw starten zit de schram er nog, even ver")
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_bootschade.json"))
	kl.schade.bewaren = false

	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)


## Een stap naast je eigen vlet.
func _naast_boot() -> Vector3:
	return (m.player_boat["group"] as Node3D).global_basis.z * 1.8


## Zet de vlet binnen op plek 3 (naast de deuren), zonder het hele stuk te duwen.
func _binnen() -> void:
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
	_speel(0.3)
	await process_frame


## De reservevlet staat al binnen met kapotte plekken: je kunt er aan werken zonder dat het jouw boot is.
func _reserve() -> void:
	print("=== Reservevlet in de loods ===")
	var r := Vloot.IN_LOODS
	var lijst: Array = kl.schade._per_boot[r]
	_check(m.haven.mijn != r and lijst.size() == BootSchade.OUD.size(), "%d kapotte plekken" % lijst.size())
	_check(lijst.all(func(k: KlusPlek) -> bool: return (kl.schade._beeld[k]["node"] as Node3D).is_visible_in_tree() and (m.haven.groep(r) as Node3D).is_ancestor_of(kl.schade._beeld[k]["node"])), "ze zitten zichtbaar op de reservevlet")
	var g: Node3D = m.haven.groep(r)
	var eigen: Array = kl.schade._per_boot[m.haven.mijn].duplicate()
	for k: KlusPlek in lijst.duplicate():
		for poging in 2:
			var b := g.global_transform
			var sta := b * k.p + ((b.basis * k.n) * Vector3(1, 0, 1)).normalized() * 0.85
			if m.world_builder.site.blocked(sta.x, sta.z) and poging == 0:
				kl.begin()
				_sta(kl.hoek.to_global(Vector3(-1.35, 0, 0)))
				_speel(0.1)
				kl.draai_om()
				_speel(0.1)
				continue
			_sta(sta)
			kl.begin()
			_kijk_naar(b * k.p)
			_speel(0.2)
			_check(kl.boot == r and kl._raak.get("plek") == k, "je kunt bij de plek op %s%s" % [k.zone, "" if poging == 0 else " na omdraaien"])
			break
	kl.stop()
	_check(kl.schade.plekken == eigen or kl.schade.plekken.size() == eigen.size(), "klaar met klussen: je eigen vlet heeft zijn eigen schrammen")


func _knop(neer: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = neer
	kl.handle_input(ev)


## Een vlet zonder schrammen: de knop doet altijd iets, en opschuren en verven kan overal.
func _gaaf() -> void:
	print("=== Klussen op een gave vlet ===")
	var b: Transform3D = m.player_boat["group"].global_transform
	for wat: Array in [["rood", Vector3(0.2, 0.45, 2.0), Vector3(0.2, 0.42, 0.0)], ["spiegel", Vector3(-3.6, 0.45, 0.35), Vector3(-2.0, 0.42, 0.35)]]:
		var van: Vector3 = wat[1]
		var h := kl.schade.op_romp(van, (wat[2] - van).normalized(), 3.0)
		_check(not h.is_empty() and h["zone"] == "rood", "vizier vindt de verf (%s): %s" % [wat[0], h])
		if h.is_empty():
			continue
		var doel: Vector3 = b * (h["punt"] as Vector3)
		_sta(doel + ((b.basis * (h["normaal"] as Vector3)) * Vector3(1, 0, 1)).normalized() * 0.85)
		_kijk_naar(doel)
		kl.kies("ammonia")
		_speel(0.2)
		_knop(true)
		_check(kl.hud.tip_tekst().contains("Eerst schuren") and kl.schade.plekken.is_empty(), "wassen op goede verf: '%s'" % kl.hud.tip_tekst())
		var f: float = kl.handen._fase
		_speel(0.3)
		_check(kl.handen._fase > f, "maar je hand beweegt wel")
		_knop(false)
		_speel(1.5)
		kl.kies("p80")
		_speel(0.2)
		_knop(true)
		_speel(0.8)
		_check(kl.schade.plekken.size() == 1 and kl.schade.plekken[0].gaaf, "linkermuisknop met schuurpapier opent een plek")
		if kl.schade.plekken.is_empty():
			continue
		var k: KlusPlek = kl.schade.plekken[0]
		var midden := KlusPlek.N / 2 * (KlusPlek.N + 1)
		_check(k.zichtbaar(midden) > 0.3 and k.zichtbaar(midden + 20) < 0.1, "alleen waar je schuurt gaat de glans eraf (%.2f, %.2f)" % [k.zichtbaar(midden), k.zichtbaar(midden + 20)])
		var t := 0.0
		while t < 100.0 and k.stap != KlusPlek.Stap.KLAAR:
			if k.stap != KlusPlek.Stap.DROGEN:
				kl.kies(k.nodig()[0])
			_kijk_naar(b * (k.p + k.t * k.r * 0.84 * sin(t * 2.6) + k.b() * k.r * 0.5 * sin(t * 0.9)))
			m._process(DT)
			t += DT
		_knop(false)
		_check(k.stap == KlusPlek.Stap.KLAAR and kl.schade.plekken.size() == 1, "en die kun je helemaal afmaken (%.0f s)" % t)
		_speel(BootSchade.VERS + 0.5)
	# de knop in de lucht
	kl.kijk_p = 1.1
	_speel(0.1)
	_knop(true)
	_check(kl.hud.tip_tekst().contains("Kijk naar de romp"), "in de lucht schuren: '%s'" % kl.hud.tip_tekst())
	_knop(false)


## Drie scouts die blijven klussen, van karwei wisselen en opzij gaan voor de kar.
func _klussers() -> void:
	print("=== Scouts in de loods ===")
	var lk := kl.klussers
	var site: MaasgroepSite = m.world_builder.site
	_check(lk.werkers.size() == 3 and lk.visible, "drie scouts aan het werk")
	var bezig := 1000000
	var muur := 0
	var wissels := {}
	var bij_boot := 0
	var hand := 0.0
	for i in int(150.0 / DT):
		lk.update(DT)
		var n := 0
		for w: Dictionary in lk.werkers:
			var q: Vector2 = w["p"]
			var p := site.to_world(q.x, q.y)
			if site.blocked(p.x, p.y, 0.05) or not site.in_loods(p.x, p.y):
				muur += 1
			if (w["pad"] as Array).is_empty():
				n += 1
				if w.has("doel") and i % 60 == 0 and fmod(lk._t + float(w["maat"]), 13.0) > 3.0:
					for h in 2:
						hand = maxf(hand, (w["s"] as Sailor).hand_position(h).distance_to(w["doel"][h]))
			wissels["%s%s" % [lk.werkers.find(w), w["werk"][0]]] = true
			if not w["werk"] in LoodsKlussers.VAST:
				bij_boot += 1
		bezig = mini(bezig, n)
	_check(muur == 0, "niemand loopt door een muur of vlet (%d)" % muur)
	_check(wissels.size() >= 6 and bij_boot > 0, "ze wisselen van karwei (%d) en werken ook aan de vlet" % wissels.size())
	_check(hand < 0.20, "hun handen zijn bij het werk (%.2f m)" % hand)
	var l: LoodsMode = m.helling.loods
	l.vrij = true
	l.a = 12.0
	for i in int(20.0 / DT):
		lk.update(DT)
	_check(lk.werkers.all(func(w: Dictionary) -> bool: return (w["p"] as Vector2).y < -19.0), "komt de kar binnen, dan staan ze achterin")
	l.vrij = false
