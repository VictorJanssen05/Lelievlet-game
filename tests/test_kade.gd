extends SceneTree
## Headless test: terrein Maasgroep 18 (MaasgroepSite + MaasgroepBuilder) en de botsing met
## kade, steigers en afgemeerde boten (BoatPhysics.static_obstacles) in "Vrij rondzeilen".
## Run: godot --headless --path . --script res://tests/test_kade.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


## Zet de boot op (a, d) met kompaskoers richting (da, dd) en vaart `v0` m/s; geeft de kleinste
## afstand tot `ref` terug die het rompmidden in `frames` frames bereikte, gemeten langs `axis`.
func _ram(m: Node, a: float, d: float, dir: Vector2, v0: float, frames: int) -> Array:
	var site: MaasgroepSite = m.world_builder.site
	var p := site.to_world(a, d)
	var wd := site.v * dir.x + site.u * dir.y
	m.phys.reset_state(p.x, p.y, atan2(wd.x, -wd.y))
	m.phys.u = v0
	var min_l := Vector2(a, d)
	var hits: int = m.phys.impact_count
	var lows := [a, d]
	for i in frames:
		await process_frame
		var l := site.to_local(m.phys.pos.x, m.phys.pos.z)
		lows[0] = minf(lows[0], l.x) if dir.x < 0.0 else maxf(lows[0], l.x)
		lows[1] = minf(lows[1], l.y) if dir.y < 0.0 else maxf(lows[1], l.y)
		min_l = l
	return [lows, m.phys.impact_count - hits, min_l]


func _run() -> void:
	print("=== Kade, steigers en terrein van Maasgroep 18 ===")
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		gs.mode = gs.Mode.VRIJ_VAREN
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(8)
	var m: Node = current_scene
	var site: MaasgroepSite = m.world_builder.site
	_assert(site != null and m.world_builder.site_builder != null, "terrein gebouwd")
	_assert(m.phys.static_obstacles.size() >= 20, "kade, steigers en boten zijn botsbaar (%d obstakels)" % m.phys.static_obstacles.size())
	# vijf blauwe vletten bij Stella Maris (MaasgroepBuilder) en onze vloot zonder je eigen boot (VlootHaven)
	_assert(m.world_builder.moored.size() == 5 and m.haven.liggers.size() == Vloot.BOTEN.size() - 1, "%d blauwe vletten en %d vletten en schouwen van de vloot afgemeerd" % [m.world_builder.moored.size(), m.haven.liggers.size()])
	var droog := int(m.water_sys.mat_inner.get_shader_parameter("u_hull_n"))
	_assert(bool(m.water_sys.mat_inner.get_shader_parameter("u_hull_on")) and droog > m.world_builder.moored.size(), "geen meerwater in de haven-vletten en je eigen vlet (%d rompen)" % droog)
	var in_groep := true
	for a: Dictionary in m.world_builder.ai_boats:
		in_groep = in_groep and a["b"]["group"].is_in_group(BoatBuilder.GROEP)
	_assert(in_groep, "ook de varende AI-vletten houden het meerwater buiten")
	_assert(m.world_builder.site_builder.find_child("MSBink", true, false) != null, "MS Bink staat op de kant")
	_assert(m.world_builder.site_builder.find_child("Avontuur", true, false) != null, "wachtschip Avontuur ligt aan de steiger")

	# Omrekenen heen en terug
	var w := site.to_world(-12.5, 7.25)
	_assert(site.to_local(w.x, w.y).distance_to(Vector2(-12.5, 7.25)) < 1e-4, "site-lokaal <-> wereld klopt")
	# Lopen: kade, steiger en water
	var q := site.to_world(-10.0, -20.0)
	_assert(absf(site.deck_h(q.x, q.y) - MaasgroepSite.QUAY_H) < 1e-4, "op het terrein sta je op kadehoogte")
	var j := site.to_world(12.0, 30.0)
	_assert(absf(site.deck_h(j.x, j.y) - MaasgroepSite.JETTY_H) < 1e-4, "op de onderste steiger sta je op het dek")
	# Dwarse tak aan het eind van de onderste steiger: erop lopen, ernaast water, en vrij van de vletten
	var heel := true
	for i in 60:
		var pt := Vector2(12.0, 30.0 + 0.25 * i) if i < 31 else Vector2(12.0 - 0.22 * (i - 30), 37.5)
		var g := site.to_world(pt.x, pt.y)
		heel = heel and absf(site.deck_h(g.x, g.y) - MaasgroepSite.JETTY_H) < 1e-4 and site.on_jetty(g.x, g.y)
	_assert(heel, "je loopt van de onderste steiger zo de dwarse tak op")
	for pt: Vector2 in [Vector2(5.2, 37.5), Vector2(8.0, 38.7), Vector2(8.0, 36.3)]:
		var g := site.to_world(pt.x, pt.y)
		_assert(is_nan(site.deck_h(g.x, g.y)), "naast de tak is water (a %.1f, d %.1f)" % [pt.x, pt.y])
	var ruimte := INF
	for b: Dictionary in site.berths:
		if b.has("boot"):      # de twee schouwen binnen de tak, de derde erbuiten
			var half := MaasgroepSite.SCHOUW_BREED if b["kind"] == "schouw" else MaasgroepSite.VLET_HALF_BEAM
			ruimte = minf(ruimte, absf(37.5 - float(b["d"])) - 0.9 - half)
	_assert(ruimte > 0.2, "de schouwen liggen vrij van de tak (%.1f m)" % ruimte)
	var per_plek: Array = site.berths.filter(func(b: Dictionary) -> bool: return b["kind"] in ["vlet", "schouw", "thor"] and not b.has("langszij"))
	per_plek.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return float(p["d"]) < float(q["d"]))
	_assert(per_plek.slice(-2).all(func(b: Dictionary) -> bool: return b["kind"] == "schouw"), "op de laatste twee plekken voor de tak liggen schouwen")
	_assert(site.berths.any(func(b: Dictionary) -> bool: return b["kind"] == "schouw" and float(b["d"]) > 38.4), "en eentje op de kopse kant, buiten de tak")
	var tussen := INF
	for k in per_plek.size() - 1:
		var breed := 0.0
		for b: Dictionary in [per_plek[k], per_plek[k + 1]]:
			breed += {"vlet": MaasgroepSite.VLET_HALF_BEAM, "schouw": MaasgroepSite.SCHOUW_BREED, "thor": 1.495}[b["kind"]]
		tussen = minf(tussen, float(per_plek[k + 1]["d"]) - float(per_plek[k]["d"]) - breed)
	_assert(tussen > 0.3, "overal water tussen de boten aan de steiger (minstens %.1f m)" % tussen)
	var vertrek := site.to_local(float(m.lake.start_point["x"]), float(m.lake.start_point["z"]))
	_assert(vertrek.distance_to(Vector2(8.0, 37.5)) > 10.0, "vertrekpunt ligt vrij van de tak (%.0f m)" % vertrek.distance_to(Vector2(8.0, 37.5)))
	var wt := site.to_world(4.0, 20.0)
	_assert(is_nan(site.deck_h(wt.x, wt.y)), "tussen de steigers is water")
	var inl := site.to_world(21.0, -4.0)
	_assert(is_nan(site.deck_h(inl.x, inl.y)) and site.near_inlet(inl.x, inl.y, 0.0), "in het insteekhaventje is water")
	# Gebouwen, hekken en de loods (lopen)
	# het hoofdgebouw is hol (de botenloods): je komt er alleen in door de schuifdeuren (zie test_botenloods)
	for pt: Vector2 in [Vector2(2.3, -15.0), Vector2(13.3, -12.5), Vector2(13.3, -19.0), Vector2(13.3, -15.7), Vector2(7.0, -11.0), Vector2(7.0, -20.7)]:
		var hall := site.to_world(pt.x, pt.y)
		_assert(site.blocked(hall.x, hall.y), "door de muur van het hoofdgebouw loop je niet heen (a %.1f, d %.1f)" % [pt.x, pt.y])
	for pt: Vector2 in [Vector2(3.0, -22.0), Vector2(5.0, -35.0), Vector2(8.0, -43.0), Vector2(35.0, -25.0), MaasgroepSite.BINK]:
		var g := site.to_world(pt.x, pt.y)
		_assert(site.blocked(g.x, g.y), "gebouw op a %.0f, d %.0f is dicht" % [pt.x, pt.y])
	for pt: Vector2 in [Vector2(20.0, -40.0), Vector2(14.0, -28.0), Vector2(9.0, -24.0), Vector2(10.0, -3.0), Vector2(8.0, -8.3), Vector2(16.0, -12.0)]:
		var g := site.to_world(pt.x, pt.y)
		_assert(not site.blocked(g.x, g.y), "vrije loop op a %.0f, d %.0f (poort, erf, ingang, kade)" % [pt.x, pt.y])
	# Erf naar de foto's: onder de overkapping lopen, langs de paaltjes de helling op naar het welpenlokaal
	for pt: Vector2 in [Vector2(23.8, -32.0), Vector2(25.5, -34.8), Vector2(20.5, -39.9), Vector2(9.2, -37.6)]:
		var g := site.to_world(pt.x, pt.y)
		_assert(not site.blocked(g.x, g.y), "vrije loop op a %.1f, d %.1f (overkapping, loodsdeur, welpendeur)" % [pt.x, pt.y])
	for pt: Vector2 in [Vector2(25.5, -36.0), Vector2(26.0, -33.3), Vector2(20.55, -32.1), Vector2(22.2, -29.2), Vector2(13.0, -37.78)]:
		var g := site.to_world(pt.x, pt.y)
		_assert(site.blocked(g.x, g.y), "dicht op a %.1f, d %.1f (pionierpalen, aanhanger, welpenmast, 18, paaltjes)" % [pt.x, pt.y])
	var vorig := MaasgroepSite.QUAY_H
	var vloeiend := true
	for i in 60:      # van het erf de helling op tot voor de deur
		var g := site.to_world(16.5 - 7.4 * i / 59.0, -38.8)
		var h := site.deck_h(g.x, g.y)
		vloeiend = vloeiend and h >= vorig - 1e-4 and h - vorig < 0.02 and not site.blocked(g.x, g.y)
		vorig = h
	_assert(vloeiend and absf(vorig - MaasgroepSite.QUAY_H - MaasgroepSite.HELLING_H) < 1e-4, "helling naar het welpenlokaal loopt geleidelijk op (%.2f m)" % (vorig - MaasgroepSite.QUAY_H))
	var pad := site.to_world(20.0, -47.0)
	_assert(not site.blocked(pad.x, pad.y), "je kunt door de poort")
	var hek := site.to_world(MaasgroepSite.B_SM, -5.0)
	_assert(site.blocked(hek.x, hek.y), "hek tussen Maasgroep 18 en Stella Maris")
	var deur := site.to_world(float(MaasgroepSite.SHED["a0"]), float(MaasgroepSite.SHED["door_d"]))
	site.shed_door_open = false
	var dicht := site.blocked(deur.x, deur.y)
	site.shed_door_open = true
	_assert(dicht and not site.blocked(deur.x, deur.y), "loodsdeur dicht = muur, open = doorgang")
	site.shed_door_open = false
	var binnen := site.to_world(25.5, -39.0)
	_assert(site.in_shed(binnen.x, binnen.y) and not site.blocked(binnen.x, binnen.y), "binnen in de loods kun je lopen")
	# Geen bomen of villa's van de rest van de wereld op het terrein (startplek, kade)
	_assert(not site.contains(float(m.lake.start_point["x"]), float(m.lake.start_point["z"])), "startplek ligt op het water, niet op de kade")

	# Je eigen vlet ligt vrij van alle obstakels aan zijn ligplaats
	var w_: Walker = m.walker
	_assert(w_ != null and w_.on_foot and w_.on_pier(w_.p.x, w_.p.z), "je begint op de steiger")
	await _wait(30)
	_assert(m.phys.impact_count == 0, "eigen vlet raakt niets aan zijn ligplaats")

	# Varen: walker uit, dan vol op de kade, op de steiger en op het wachtschip af
	w_.enabled = false
	w_.on_foot = false
	w_.moor = null
	var r1: Array = await _ram(m, -3.0, 7.0, Vector2(0, -1), 3.5, 360)
	_assert(float(r1[0][1]) > 0.5, "met 3,5 m/s recht op de kade: rompmidden blijft vóór de kade (d min = %.2f m)" % float(r1[0][1]))
	_assert(int(r1[1]) > 0, "botsing met de kade geregistreerd")
	var r2: Array = await _ram(m, 20.0, 32.0, Vector2(-1, 0), 3.0, 240)
	_assert(float(r2[0][0]) > 12.0 + 1.2, "dwars op de onderste steiger: niet erdoorheen (a min = %.2f)" % float(r2[0][0]))
	var r3: Array = await _ram(m, 26.0, 14.0, Vector2(-1, 0), 3.0, 240)
	_assert(float(r3[0][0]) > 12.0 + 1.2 + MaasgroepSite.WACHT_BEAM, "op het wachtschip af: niet erdoorheen (a min = %.2f)" % float(r3[0][0]))
	var r4: Array = await _ram(m, -2.0, 20.0, Vector2(-1, 0), 3.0, 240)
	_assert(float(r4[0][0]) > -8.0, "dwars op de steiger van Stella Maris: niet erdoorheen (a min = %.2f)" % float(r4[0][0]))
	var r5: Array = await _ram(m, 7.5, 46.0, Vector2(0, -1), 3.0, 240)
	_assert(float(r5[0][1]) > 38.4 + 0.5 and int(r5[1]) > 0, "recht op de dwarse tak: niet erdoorheen (d min = %.2f)" % float(r5[0][1]))
	_assert(not is_nan(m.phys.pos.x), "fysica blijft stabiel (geen NaN)")

	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
