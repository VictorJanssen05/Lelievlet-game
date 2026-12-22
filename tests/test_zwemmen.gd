extends "res://tests/test_helling.gd"
## Headless test: zwemmen bij de kade. Voor de kade is het water diep (niet staan), door boten zwem je niet heen,
## en vanuit het water kun je wel instappen en de kant op klimmen.
## Run: godot --headless --path . --script res://tests/test_zwemmen.gd


func _in_water(q: Vector2) -> void:
	w.on_foot = true
	w._to_foot(Vector3(q.x, 0.0, q.y), 0.0)
	w.speed = 0.0


## Zwem met W van de ene naar de andere plek; geeft de kleinste afstand tot de romp c.
func _zwem(van: Vector2, naar: Vector2, c: Callable, sec := 8.0) -> float:
	_in_water(van)
	var dichtst := INF
	var t := 0.0
	_toets(KEY_W, true)
	while t < sec:
		var r := naar - Vector2(w.p.x, w.p.z)
		m.cam_yaw = atan2(r.y, -r.x)      # W = van de camera af
		m._process(DT)
		t += DT
		var cap: Dictionary = c.call()
		var q := Vector2(w.p.x, w.p.z)
		dichtst = minf(dichtst, Geometry2D.get_closest_point_to_segment(q, cap["a"], cap["b"]).distance_to(q) - float(cap["r"]))
	_toets(KEY_W, false)
	return dichtst


func _run() -> void:
	print("=== Zwemmen ===")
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

	# --- nergens langs onze kade op het water staan
	var staan := []
	for a in range(-29, 44):
		for d: float in [0.3, 1.5, 3.0, 5.0, 7.0, 10.0]:
			var q := site.to_world(a, d)
			if is_nan(site.deck_h(q.x, q.y)) and not bool(w.wal_op(q.x, q.y)["water"]):
				staan.append(Vector2(a, d))
	_check(staan.is_empty(), "overal voor de kade zwem je %s" % [staan.slice(0, 5)])
	staan = []
	for a in range(44, 130):
		for d in range(-2, 40):
			var q := site.to_world(a, d)
			var s := w.wal_op(q.x, q.y)
			if is_nan(site.deck_h(q.x, q.y)) and not bool(s["water"]) and float(s["h"]) < -0.05:
				staan.append(Vector2(a, d))
	_check(staan.is_empty(), "ook in de jachthaven ernaast sta je niet in het water %s" % [staan.slice(0, 5)])
	var q := site.to_world(24.0, 1.5)      # de plek van Caspers schermafbeelding
	_in_water(q)
	_speel(1.0)
	_check(w.swim and w.p.y < 0.0, "naast de kop van de helling zwem je")
	q = site.to_world(24.0, -0.5)
	_check(not bool(w.wal_op(q.x, q.y)["water"]), "op de kade sta je")

	# --- niet door je eigen vlet, los in open water
	var mid := site.to_world(24.0, 45.0)
	m.phys.reset_state(mid.x, mid.y, 0.0)
	w.moor = {"x": mid.x, "z": mid.y, "hdg": 0.0}
	var eigen := func() -> Dictionary: return MaasgroepSite.vlet_cap(m.phys.pos.x, m.phys.pos.z, m.phys.get_compass_heading())
	var af := _zwem(mid + Vector2(4.0, 0.3), mid + Vector2(-6.0, 0.3), eigen)
	_check(w.swim and af > 0.15, "niet door je eigen vlet heen (dichtst %.2f m van de romp)" % af)
	_check(w.instap().get("k", -9) == -1, "vanuit het water kun je instappen")
	w.toggle_board()
	_check(not w.on_foot, "ingestapt")

	# --- een boot die naar je toe komt, duwt je opzij
	_in_water(mid + Vector2(1.4, 0.0))
	for i in 60:
		w.moor["x"] = mid.x + i * 0.02
		m.phys.pos.x = w.moor["x"]
		m._process(DT)
	var cap: Dictionary = eigen.call()
	var p := Vector2(w.p.x, w.p.z)
	_check(Geometry2D.get_closest_point_to_segment(p, cap["a"], cap["b"]).distance_to(p) > float(cap["r"]) + 0.1, "een boot duwt je opzij")

	# --- afgemeerde boten: een vlet uit de vloot, de Avontuur en een boot in de jachthaven
	var l: Dictionary = m.haven.liggers[0]
	var lc := MaasgroepSite.vlet_cap(l["x"], l["z"], l["hdg"])
	var lm: Vector2 = (lc["a"] + lc["b"]) * 0.5
	var langs: Vector2 = (lc["b"] - lc["a"]).normalized()
	var weg := langs if is_nan(site.deck_h(lm.x + langs.x * 5.0, lm.y + langs.y * 5.0)) else -langs
	af = _zwem(lm + weg * 5.0, lm, func(): return lc, 6.0)
	_check(af > 0.15, "niet door een andere vlet heen (%.2f m)" % af)
	_check(not w.instap().is_empty(), "en bij die vlet kun je instappen")
	var av: Dictionary = m.schip.ship.capsule() if m.get("schip") != null else m.wachtschip.ship.capsule()
	var am: Vector2 = (av["a"] + av["b"]) * 0.5
	var dw: Vector2 = (av["b"] - av["a"]).normalized().orthogonal()
	if site.to_local(am.x + dw.x, am.y + dw.y).x < site.to_local(am.x, am.y).x:
		dw = -dw
	af = _zwem(am + dw * 5.0, am, func(): return av, 6.0)
	_check(af > 0.15, "niet door de Avontuur heen (%.2f m)" % af)
	var hb: Dictionary = site.havens.boten.filter(func(b): return b["wal"] == 0)[0]
	var hc := Havens.capsule(hb)
	var hm: Vector2 = hb["p"]
	_in_water(hm)
	_speel(0.5)
	p = Vector2(w.p.x, w.p.z)
	_check(not w.swim or Geometry2D.get_closest_point_to_segment(p, hc["a"], hc["b"]).distance_to(p) > float(hc["r"]) + 0.1, "niet in een boot in de jachthaven")

	# --- de RIB
	m.tender.rib.reset_state(mid.x, mid.y + 12.0, 0.0, 0.0)
	m.tender.active = true
	var rc := func() -> Dictionary:
		var rp := Vector2(m.tender.rib.pos.x, m.tender.rib.pos.z)
		return {"a": rp, "b": rp, "r": 0.7}
	af = _zwem(mid + Vector2(4.0, 12.0), mid + Vector2(-6.0, 12.0), rc, 5.0)
	_check(af > 0.15, "niet door de RIB heen (%.2f m)" % af)

	# --- uit het water klimmen kan nog
	var kade := site.to_world(26.0, 2.0)
	_zwem(kade, site.to_world(26.0, -3.0), func(): return lc, 4.0)
	_check(not w.swim and w.p.y > 0.6, "de kade op klimmen kan (y %.2f)" % w.p.y)

	print("DONE %s" % ("FAIL (%d)" % _fails if _fails > 0 else "OK"))
	quit(1 if _fails > 0 else 0)
