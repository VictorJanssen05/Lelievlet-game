extends "res://tests/test_botenloods.gd"
## Headless test: een lelieschouw de helling op, de botenloods in en weer te water, en onderweg van schouw naar vlet.
## Run: godot --headless --path . --script res://tests/test_schouw_haven.gd


func _zichtbaar(naam: String) -> bool:
	var n: Node3D = m.player_boat["group"].get_node_or_null(naam)
	return n != null and n.is_visible_in_tree()


func _run() -> void:
	print("=== Lelieschouw op de helling en in de loods ===")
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
	var poseidon := Vloot.KEUS + 3
	var k := -1
	for i in m.haven.liggers.size():
		if int(m.haven.liggers[i]["i"]) == poseidon:
			k = i
	var vlet: int = m.haven.mijn
	m.haven.wissel(k, w.moor)
	_speel(2.0)      # de hand heeft ~1,5 s nodig om het brede roer dwars te leggen
	_check(m.haven.mijn == poseidon and m.phys.soort == "schouw" and _zichtbaar("ZijzwaardSB") and _zichtbaar("vspriet"), "overgestapt in de Poseidon")
	_check(m.phys.pos.y > 0.02 and m.phys.pos.y < 0.2 and absf(m.phys.phi) < 0.1, "hij drijft rechtop (y %.2f)" % m.phys.pos.y)
	_check(m.phys.rudder > 0.9, "afgemeerd ligt het roer dwars")

	_op_de_kant()
	_check(h.vast and h.droog and is_equal_approx(h.kar_d, HellingKar.D_BOVEN), "de schouw staat op de kar op de kant")
	_check(absf(m.phys.pos.y - 0.298 - MaasgroepSite.QUAY_H - HellingKar.HOOG) < 0.03, "met de vlakke bodem op de balken")
	l.pak_kar()
	_speel(0.2)
	_check(not _zichtbaar("vmast") and not _zichtbaar("vspriet") and not _zichtbaar("ZijzwaardBB"), "mast, boegspriet en zijzwaarden eraf")
	_check(_duw_naar(Vector2(17.8, -15.7)) and _duw_naar(Vector2(10.4, -15.7)), "door de deur naar binnen (a %.1f, d %.1f)" % [l.a, l.d])
	l.parkeer(l.vrije_plek())
	var plek := l.vrije_plek()
	_speel(10.0, func(): return not l.duwt)
	_speel(0.3)
	_check(l.mijn_plek == plek, "geparkeerd op plek %d" % (plek + 1))

	var sch: BootSchade = m.klus.schade
	_speel(0.1)
	var rood := sch.maak_schade(0.5, 1.0, 1.5, "rood")
	var beige := sch.maak_schade(-1.0, -1.0, 1.5, "beige")
	_check(rood != null and beige != null and absf(rood.p.z) > 0.5 and rood.p.y > 0.05 and beige.p.y > 0.5, "schrammen op de rode romp en het beige boord van de schouw")
	_check(sch.maak_schade(1.0, 1.0, 1.0) != null, "een klap op een willekeurige plek geeft ook een schram")
	_check(not sch.op_romp(Vector3(0.0, 0.4, 3.0), Vector3(0, 0, -1), 4.0).is_empty(), "je kunt op de romp van de schouw mikken")

	for i in m.haven.liggers.size():
		if int(m.haven.liggers[i]["i"]) == vlet:
			k = i
	m.haven.wissel(k, w.moor)
	_speel(0.5)
	_check(m.phys.soort == "vlet" and l.bezet(plek) == poseidon and _zichtbaar("vmast"), "terug in de vlet, met mast; de schouw blijft in de loods")
	l.haal(plek)
	_speel(10.0, func(): return l._glij.is_empty())
	_check(m.phys.soort == "schouw" and l.vrij and l.bezet(plek) == -1 and not _zichtbaar("vmast"), "de schouw staat weer op de kar")
	_check(_duw_naar(Vector2(17.8, -15.7), true) and _duw_naar(Vector2(MaasgroepSite.SLIP_A - 0.6, -16.6), true), "achteruit naar buiten")
	l.op_rails()
	_speel(8.0, func(): return not l.vrij)
	_speel(0.3)
	_check(_zichtbaar("vmast") and _zichtbaar("ZijzwaardSB"), "op de rails, met mast en zwaarden")
	h.pak_touw()
	_toets(KEY_S, true)
	_speel(60.0, func(): return not h.trekt)
	_toets(KEY_S, false)
	_speel(1.0)
	_check(not h.droog and absf(m.phys.pos.y) < 0.25, "en hij drijft weer (y %.2f)" % m.phys.pos.y)
	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
