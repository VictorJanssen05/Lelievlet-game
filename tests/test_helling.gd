extends SceneTree
## Headless test: de botenhelling (HellingMode). Vlet met het zwaard omhoog de kar op varen, uitstappen, aan het touw
## de kant op trekken (alleen en met geroepen scouts), weer te water laten en loskomen.
## Run: godot --headless --path . --script res://tests/test_helling.gd

const DT := 1.0 / 60.0

var _fails := 0
var m: Node
var h: HellingMode
var w: Walker
var site: MaasgroepSite


func _check(ok: bool, wat: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", wat)
	if not ok:
		_fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _toets(key: Key, neer: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = key
	ev.physical_keycode = key
	ev.pressed = neer
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


func _tik(key: Key) -> void:
	_toets(key, true)
	await process_frame
	_toets(key, false)
	await process_frame


## Laat het spel in vaste stappen lopen (headless is een frame veel korter dan 1/60 s) tot klaar() of max seconden.
func _speel(sec: float, klaar := Callable()) -> float:
	var t := 0.0
	while t < sec:
		m._process(DT)
		t += DT
		if klaar.is_valid() and klaar.call():
			break
	return t


func _vaar_naar(a: float, d: float, naar_land: bool) -> void:
	var p := site.to_world(a, d)
	var r := -site.u if naar_land else site.u
	m.phys.reset_state(p.x, p.y, atan2(r.x, -r.y))
	m.phys.main_hoist = 0.0
	m.phys.jib_hoist = 0.0
	w.on_foot = false
	w.moor = null
	m.input_state["main_hoist"] = 0.0
	m.input_state["jib_hoist"] = 0.0


func _run() -> void:
	print("=== Botenhelling ===")
	var gs: Node = root.get_node_or_null("GameState")
	gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	for i in 10:
		await process_frame
	m = current_scene
	m.set_process(false)
	h = m.helling
	w = m.walker
	site = m.world_builder.site
	_check(h != null and h.kar != null and h.kar._wielen.size() == 4, "kar met vier wielen staat klaar")

	# --- hitbox
	var s := Vector2(MaasgroepSite.SLIP_A, -2.0)
	_check(HellingMode.in_hitbox(s, 1.0, 0.5) and HellingMode.in_hitbox(s, -1.0, 0.5), "recht boven de kar telt, boeg of spiegel naar de kant")
	_check(not HellingMode.in_hitbox(s, 0.2, 0.5) and not HellingMode.in_hitbox(s, 1.0, 2.0) and not HellingMode.in_hitbox(s + Vector2(0, 5), 1.0, 0.5), "dwars, te hard of ervoor telt niet")
	_check(MaasgroepSite.slip_h(-14.0) > 0.69 and MaasgroepSite.slip_h(-2.0) < -1.1, "helling loopt van de kade tot ruim onder water")

	# --- naar binnen wrikken, eerst met het zwaard neer
	_vaar_naar(MaasgroepSite.SLIP_A, 7.0, true)
	m.input_state["board"] = 1.0
	_speel(1.0)
	_check(h._aanwijzing().contains("zwaard"), "tip: zwaard ophalen")
	_toets(KEY_W, true)
	_speel(25.0, func(): return h._boot_l().y < -1.5)
	_check(h._boot_l().y < 0.0 and not h.vast, "de vlet vaart het haventje in, maar met het zwaard neer pakt de kar hem niet (d %.1f)" % h._boot_l().y)
	_toets(KEY_W, false)
	_vaar_naar(MaasgroepSite.SLIP_A + 0.2, 7.0, true)
	m.input_state["board"] = 0.0
	m.phys.board = 0.0
	_toets(KEY_W, true)
	var t := _speel(40.0, func(): return h.vast)
	_toets(KEY_W, false)
	_check(h.vast and h.boeg_land, "zwaard op en naar binnen gewrikt: de vlet ligt op de kar (%.0f s)" % t)
	_speel(4.0)
	_check(h._boot_l().distance_to(Vector2(MaasgroepSite.SLIP_A, h.kar_d)) < 0.3 and not h.droog, "hij ligt stil recht boven de kar en drijft")

	# --- uitstappen en het touw pakken
	w.toggle_board()
	_check(w.on_foot, "uitgestapt op de kant")
	var q := h.plek(0)
	var p := site.to_world(q.x + 0.4, q.y)
	w.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.y)
	_speel(0.1)
	m.tender.prompts.update(0.0)
	_check(m.tender.prompts.current_text() == "E: Touw van de kar pakken", "aanwijzing bij het touw: '%s'" % m.tender.prompts.current_text())
	await _tik(KEY_E)
	_check(h.trekt, "touw vast")

	# --- alleen trekken
	_toets(KEY_W, true)
	_speel(12.0)
	var alleen := h.kar_v
	_speel(8.0)
	_check(h.droog and h.kar_d < -4.0, "alleen trekken lukt: de boeg komt omhoog (d %.1f, %.2f m/s)" % [h.kar_d, alleen])
	_check(m.player_boat["parts"]["crew"].all(func(c): return not c["node"].visible), "niemand aan boord op de helling")
	_check(m.phys.pitch > 0.03, "boeg wijst omhoog (%.1f graden)" % rad_to_deg(m.phys.pitch))
	var d0 := h.kar_d
	_speel(5.0)
	var v1 := (d0 - h.kar_d) / 5.0
	_toets(KEY_W, false)
	_speel(3.0)
	d0 = h.kar_d
	_speel(3.0)
	_check(is_equal_approx(d0, h.kar_d), "stoppen met trekken: de kar rolt niet terug")

	# --- om hulp roepen
	await _tik(KEY_SPACE)
	var n: int = h.hulp.onderweg()
	_check(n >= 4, "%d scouts horen je en komen" % n)
	var door_muur := 0      # (wie aan de picknicktafel zit, begint in het vak van de tafel)
	t = 0.0
	while t < 40.0 and h.hulp.onderweg() > 0:
		m._process(DT)
		t += DT
		for q2: Dictionary in h.hulp.helpers:
			var wp := site.to_world(q2["p"].x, q2["p"].y)
			if q2["fase"] == "heen" and q2["p"].distance_to(q2["start"]) > 1.5 and (site.blocked(wp.x, wp.y, 0.05) or is_nan(site.deck_h(wp.x, wp.y))):
				door_muur += 1
	_check(h.hulp.aan_touw() == n, "allemaal aan het touw na %.0f s" % t)
	_check(door_muur == 0, "niemand liep door een gebouw of het water (%d)" % door_muur)
	d0 = h.kar_d
	_toets(KEY_W, true)
	_speel(3.0)
	var v2 := (d0 - h.kar_d) / 3.0
	_check(v2 > 2.0 * v1, "samen gaat het veel sneller (%.2f tegen %.2f m/s)" % [v2, v1])
	t = _speel(90.0, func(): return not h.trekt)
	_toets(KEY_W, false)
	_check(is_equal_approx(h.kar_d, HellingKar.D_BOVEN), "de vlet staat op de kant")
	_speel(1.0)
	var kiel: float = m.phys.pos.y + HellingMode.KIEL
	_check(absf(kiel - MaasgroepSite.QUAY_H - HellingKar.HOOG) < 0.03 and absf(m.phys.pitch) < 0.02, "recht op de balken, kiel %.2f m boven de tegels" % (kiel - MaasgroepSite.QUAY_H))

	# --- op de kant: niet instappen, scouts gaan terug
	w.p = m.phys.pos + Vector3(1.2, -0.6, 0.0)
	w.toggle_board()
	_check(w.on_foot, "instappen op de kant kan niet")
	_speel(60.0, func(): return h.hulp.helpers.is_empty())
	_check(h.hulp.helpers.is_empty() and m.world_builder.site_builder.scouts.scouts.all(func(sc): return sc["mode"] != "hulp"), "de scouts zijn terug waar ze waren")

	# --- weer te water
	h.pak_touw()
	_toets(KEY_S, true)
	t = _speel(60.0, func(): return not h.trekt)
	_toets(KEY_S, false)
	_speel(2.0)
	_check(t < 40.0 and not h.trekt, "onderaan laat je het touw vanzelf los")
	_check(not h.droog and is_equal_approx(h.kar_d, HellingKar.D_ONDER) and absf(m.phys.pos.y) < 0.15, "de vlet drijft weer (%.0f s, y %.2f)" % [t, m.phys.pos.y])
	p = site.to_world(MaasgroepSite.INLET[1] + 0.4, -2.0)
	w.p = Vector3(p.x, MaasgroepSite.QUAY_H, p.y)
	w.toggle_board()
	_check(not w.on_foot, "ingestapt")
	w.losgooien()
	t = _speel(30.0, func(): return h._boot_l().y > 3.5)
	_check(not h.vast and h._boot_l().y > 3.0, "losgegooid en achteruit de helling uit gegleden (d %.1f na %.0f s)" % [h._boot_l().y, t])

	# --- terug naar de steiger terwijl de vlet op de kar ligt
	_vaar_naar(MaasgroepSite.SLIP_A, -1.5, true)
	m.input_state["board"] = 0.0
	m.phys.board = 0.0
	h._mag_vast = true
	_speel(1.0)
	_check(h.vast, "weer op de kar")
	w.toggle_board()
	h.pak_touw()
	_toets(KEY_W, true)
	_speel(20.0)
	_toets(KEY_W, false)
	w.start_on_jetty()
	_speel(0.5)
	_check(not h.vast and not h.droog and not h.trekt and w.on_foot, "'Terug naar de steiger' haalt de vlet van de kar")

	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
