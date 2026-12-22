extends "res://tests/test_helling.gd"
## Headless test: de botenloods (LoodsMode). Schuifdeuren, de kar van de rails het erf over en naar binnen duwen,
## parkeren, een volgende vlet halen, en een vlet weer naar buiten en op de rails.
## Run: godot --headless --path . --script res://tests/test_botenloods.gd

var l: LoodsMode


func _ga(a: float, d: float) -> void:
	var p := site.to_world(a, d)
	w.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.y)
	w.on_foot = true
	_speel(0.1)
	m.tender.prompts.update(0.0)


func _tekst() -> String:
	return m.tender.prompts.current_text()


## Zet de vlet op de kar, bovenaan de helling.
func _op_de_kant() -> void:
	_vaar_naar(MaasgroepSite.SLIP_A, -1.8, true)
	m.input_state["board"] = 0.0
	m.phys.board = 0.0
	if h.vast:
		h._geef_vrij()
	h._mag_vast = true
	_speel(0.5)
	w.toggle_board()
	h.pak_touw()
	h.kar_d = HellingKar.D_BOVEN + 0.3
	h._meer()
	m.phys.pos = Vector3(w.moor["x"], 1.6, w.moor["z"])
	_toets(KEY_W, true)
	_speel(6.0, func(): return not h.trekt)
	_toets(KEY_W, false)
	_speel(0.5)


## Stuur de kar met de toetsen naar (a, d): draai tot de voorkant wijst waar hij heen moet, rijd dan.
func _duw_naar(doel: Vector2, achteruit := false) -> bool:
	var t := 0.0
	var ok := false
	while t < 60.0:
		var weg := doel - Vector2(l.a, l.d)
		if weg.length() < 0.25:
			ok = true
			break
		if achteruit:
			weg = -weg
		var fout := angle_difference(l.hoek, atan2(weg.x, -weg.y))
		_toets(KEY_A, fout > 0.03)
		_toets(KEY_D, fout < -0.03)
		_toets(KEY_S if achteruit else KEY_W, absf(fout) < 0.12)
		m._process(DT)
		t += DT
	for k in [KEY_A, KEY_D, KEY_W, KEY_S]:
		_toets(k, false)
	return ok


func _run() -> void:
	print("=== Botenloods ===")
	var gs: Node = root.get_node_or_null("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	m = current_scene
	m.set_process(false)
	h = m.helling
	l = h.loods
	w = m.walker
	site = m.world_builder.site

	# --- de reservevlet staat bij het begin binnen
	_speel(0.2)
	var rk: int = m.haven.liggers.find_custom(func(q: Dictionary) -> bool: return int(q["i"]) == Vloot.IN_LOODS)
	var res: Dictionary = m.haven.liggers[rk]
	_check(l.bezet(0) == Vloot.IN_LOODS and l.vrije_plek() == 1, "Reservevlet 3 staat op plek 1")
	_check(site.to_world(4.0, -16.1).distance_to(Vector2(res["group"].global_position.x, res["group"].global_position.z)) < 0.05, "op de goede plaats")
	# je kunt hem ophalen en ermee gaan varen
	l.haal(0)
	_speel(10.0, func(): return l._glij.is_empty())
	_check(m.haven.mijn == Vloot.IN_LOODS and l.vrij and l.bezet(0) == -1 and l.past(l.a, l.d, l.hoek), "de reservevlet kan op de kar")
	w.start_on_jetty()
	_speel(0.5)
	_check(not l.vrij and not h.droog and not l._kaal, "en naar het water")
	site.loods_open = false

	# --- helling vrij, vlaggenmast tussen de rails
	var mast: Dictionary = site.buildings.filter(func(b): return b["name"] == "vlaggenmast")[0]
	_check(is_equal_approx((mast["a0"] + mast["a1"]) * 0.5, MaasgroepSite.SLIP_A), "de vlaggenmast staat precies tussen de rails")
	_check(HellingKar.D_BOVEN - 2.9 > mast["d1"], "de boeg stopt voor de vlaggenmast")
	var vrij := true
	for i in 30:
		var q := site.to_world(18.9, -9.0 + i * 0.3)
		vrij = vrij and is_nan(site.deck_h(q.x, q.y))
	_check(vrij, "geen steiger of palen meer in de helling")
	vrij = true
	for i in 8:
		var q := h.plek(i)
		for d in range(-28, -12):
			var p := site.to_world(q.x, d)
			vrij = vrij and not site.blocked(p.x, p.y, 0.1)
	_check(vrij, "de trekkers kunnen langs de mast lopen")

	# --- schuifdeuren en binnen lopen
	_ga(14.0, -15.7)
	_check(_tekst() == "E: Schuifdeuren openen", "bij de deuren: '%s'" % _tekst())
	var deur := site.to_world(13.3, -15.7)
	_check(site.blocked(deur.x, deur.y), "dicht = muur")
	await _tik(KEY_E)
	_check(site.loods_open and not site.blocked(deur.x, deur.y), "E: de deuren schuiven open")
	var binnen := site.to_world(8.0, -15.7)
	_check(site.in_loods(binnen.x, binnen.y) and not site.blocked(binnen.x, binnen.y) and not is_nan(site.deck_h(binnen.x, binnen.y)), "binnen kun je lopen")
	var muur := site.to_world(13.2, -19.0)
	_check(site.blocked(muur.x, muur.y), "naast de deur zit een muur")

	# --- vlet op de kant, kar pakken
	var eerste: int = m.haven.mijn
	_op_de_kant()
	_check(h.vast and h.droog and is_equal_approx(h.kar_d, HellingKar.D_BOVEN), "vlet staat op de kar op de kant")
	_ga(22.6, -16.5)
	_check(_tekst() == "E: De kar duwen", "bij de kar: '%s'" % _tekst())
	await _tik(KEY_E)
	_check(l.duwt and l.vrij, "je duwt de kar")
	_speel(0.2)
	_check(not m.player_boat["group"].get_node_or_null("vmast") or not m.player_boat["group"].get_node("vmast").visible, "de mast is eraf")
	h.roep()
	_speel(15.0, func(): return h.hulp.onderweg() == 0)
	_check(h.hulp.aan_touw() >= 3 and h.hulp.aan_touw() <= LoodsMode.HELPERS, "%d scouts duwen mee" % h.hulp.aan_touw())

	# --- het gebouw houdt hem tegen, door de deur kan wel
	_check(not l.past(13.3, -18.6, -PI * 0.5) and not l.past(20.9, -19.0, 0.0), "door een muur of de vlaggenmast past hij niet")
	_check(_duw_naar(Vector2(17.8, -15.7)), "over het erf geduwd (a %.1f, d %.1f)" % [l.a, l.d])
	_check(_duw_naar(Vector2(10.2, -15.7)), "met de boeg vooruit door de deur (a %.1f, d %.1f)" % [l.a, l.d])
	_check(l._kan().get("tekst", "") == "Parkeren op plek 1", "binnen: parkeren op plek 1")
	await _tik(KEY_E)
	_speel(10.0, func(): return not l.duwt)
	_speel(0.5)
	var af: float = l._boot_af(MaasgroepSite.LOODS_PLEKKEN[0])
	_check(h.binnen_geparkeerd() and l.mijn_plek == 0 and not h.vast and af < 0.05, "de vlet staat op plek 1 (%.2f m ernaast)" % af)
	_check(absf(m.phys.pos.y + HellingMode.KIEL - MaasgroepSite.QUAY_H - HellingKar.HOOG) < 0.03, "op bokken")
	_check(is_equal_approx(h.kar_d, HellingKar.D_ONDER) and is_equal_approx(h.kar.d, HellingKar.D_ONDER), "de kar staat weer in de helling")
	var pw := site.to_world(4.0, -16.0)
	_check(site.blocked(pw.x, pw.y), "door de geparkeerde vlet loop je niet heen")
	var eigen := site.to_local(w.p.x, w.p.z)
	_check(not site.blocked(w.p.x, w.p.z), "je staat zelf vrij (a %.1f, d %.1f)" % [eigen.x, eigen.y])

	# --- volgende vlet: overstappen, en die op plek 2
	m.haven.wissel(0, w.moor)
	_speel(0.3)
	_check(m.haven.mijn != eerste and l.mijn_plek == -1 and l.bezet(0) == eerste, "andere vlet genomen, de eerste blijft in de loods")
	_check(not h.droog and not l._kaal, "de nieuwe vlet ligt met mast in het water")
	_op_de_kant()
	l.pak_kar()
	_check(_duw_naar(Vector2(17.8, -15.7)) and _duw_naar(Vector2(10.4, -15.7)), "tweede vlet naar binnen")
	_check(l.vrije_plek() == 1, "plek 2 is aan de beurt")
	l.parkeer(1)
	_speel(10.0, func(): return not l.duwt)
	_speel(0.3)
	_check(l.mijn_plek == 1, "tweede vlet op plek 2")

	# --- de eerste weer ophalen
	_ga(5.6, -15.0)
	_check(_tekst().contains("op de kar zetten"), "bij de vlet: '%s'" % _tekst())
	l.haal(0)
	_speel(10.0, func(): return l._glij.is_empty())
	_check(m.haven.mijn == eerste and l.vrij and l.duwt and l.bezet(0) == -1 and l.bezet(1) >= 0, "de eerste vlet staat weer op de kar, de tweede blijft staan")
	_check(l.past(l.a, l.d, l.hoek), "de kar staat vrij om weg te rijden")
	_check(_duw_naar(Vector2(17.8, -15.7), true) and _duw_naar(Vector2(MaasgroepSite.SLIP_A - 0.6, -16.6), true), "achteruit naar buiten (a %.1f, d %.1f)" % [l.a, l.d])
	_toets(KEY_A, true)
	_speel(8.0, func(): return absf(l.hoek) < 0.5)
	_toets(KEY_A, false)
	_check(l._kan().get("tekst", "") == "Op de rails zetten", "bij de rails: op de rails zetten")
	await _tik(KEY_E)
	_speel(8.0, func(): return not l.vrij)
	_speel(0.3)
	_check(h.vast and not l.vrij and is_equal_approx(h.kar_d, HellingKar.D_BOVEN) and not l._kaal, "op de rails, met mast")
	h.pak_touw()
	_toets(KEY_S, true)
	_speel(60.0, func(): return not h.trekt)
	_toets(KEY_S, false)
	_speel(1.0)
	_check(not h.droog and absf(m.phys.pos.y) < 0.15, "en hij drijft weer")

	# --- terug naar de steiger terwijl je duwt
	_op_de_kant()
	l.pak_kar()
	_speel(0.5)
	w.start_on_jetty()
	_speel(0.5)
	_check(not l.vrij and not l.duwt and not h.vast and not h.droog and not l._kaal and w.on_foot, "'Terug naar de steiger' maakt alles los")

	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
