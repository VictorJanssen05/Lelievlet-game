extends SceneTree
## WP-3.1 — Headless tests voor de parkoers-engine (CourseLoader, CourseRunner, Scoring, CourseRecords).
## Draaien: godot --headless --path . --script res://tests/test_course.gd
##  1. Alle data/courses/*.json laden zonder fouten en liggen op het water
##  2. Foutmeldingen van de loader (verkeerde volgorde, sterren, boei op het land)
##  3. Runner met een getekend vaarspoor: start, poortjes in volgorde, verkeerd om, boei raken, finish
##  4. Boeironding: bakboord goed, rechtdoor langs telt niet, verkeerd om telt niet
##  5. Scoring + records (sterren, nettotijd, persoonlijk record)
##  6. Echte BoatPhysics (VLM) vaart T0-01 met een simpele stuurautomaat binnen de 3-sterrentijd

var _failures: int = 0
var _count: int = 0


func _assert(cond: bool, msg: String) -> void:
	_count += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _init() -> void:
	print("=== WP-3.1 Parkoers-engine tests ===")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")

	# ---- 1. Alle parkoersen ----
	print("\n1. Parkoersbestanden in data/courses/:")
	var all := CourseLoader.load_all(lake)
	_assert(all.size() >= 2, "%d parkoersen gevonden" % all.size())
	for c in all:
		_assert(bool(c["valid"]) and (c["warnings"] as Array).is_empty(),
			"%s '%s' geldig, %d punten, ideale lijn %.0f m %s%s" % [c["id"], c["name"], (c["gates"] as Array).size(),
			CourseLoader.route_length(c), str(c["errors"]) if not c["errors"].is_empty() else "", str(c["warnings"]) if not c["warnings"].is_empty() else ""])
	var t01 := CourseLoader.load_file("res://data/courses/t0_01_drie_poortjes.json", lake)
	var t02 := CourseLoader.load_file("res://data/courses/t0_02_rondje_boei.json", lake)
	_assert(t01["gates"].size() == 4 and t01["gates"][0]["type"] == "start" and t01["gates"][3]["type"] == "finish",
		"T0-01: startlijn + 2 poortjes + finish")
	var sp: Vector2 = t01["start"]["pos"]
	_assert(sp.distance_to(Vector2(float(lake.start_point["x"]), float(lake.start_point["z"]))) < 0.01,
		"Anker 'start' = startpunt bij Maasgroep 18 (%.0f, %.0f)" % [sp.x, sp.y])
	var g1: Dictionary = t01["gates"][1]
	var right := Vector2(-g1["dir"].y, g1["dir"].x)
	_assert((g1["right"] - g1["left"]).normalized().dot(right) > 0.999 and is_equal_approx(g1["left"].distance_to(g1["right"]), 18.0),
		"Poortje: rode boei links, groene rechts, 18 m breed")
	_assert(absf(rad_to_deg(CourseLoader.dir_to_compass(CourseLoader.compass_to_dir(deg_to_rad(125.0)))) - 125.0) < 1e-3
		and CourseLoader.compass_to_dir(PI * 0.5).distance_to(Vector2(1, 0)) < 1e-6,
		"Kompas ↔ wereldrichting: 90° = Oost (+X), 0° = Noord (-Z)")

	# ---- 2. Foutmeldingen ----
	print("\n2. Loader-foutmeldingen:")
	var bad1 := CourseLoader.parse({"gates": [{"type": "finish", "x": 0, "z": 10}, {"type": "gate", "x": 0, "z": 20}], "stars": {"3": 50, "2": 40}}, null)
	_assert(not bad1["valid"] and (bad1["errors"] as Array).size() >= 2, "Finish niet laatst + sterren niet oplopend → %d fouten" % (bad1["errors"] as Array).size())
	var bad2 := CourseLoader.parse({"anchor": "world", "gates": [{"type": "gate", "x": -900, "z": 0}], "stars": {"3": 50, "2": 60}}, lake)
	_assert(not bad2["valid"], "Boei op het land wordt geweigerd: %s" % str(bad2["errors"]))
	var bad3 := CourseLoader.load_file("res://data/courses/bestaat_niet.json")
	_assert(not bad3["valid"], "Ontbrekend bestand geeft nette fout")

	# ---- 3. Runner met getekend vaarspoor ----
	print("\n3. CourseRunner met een getekend vaarspoor:")
	var log: Array[String] = []
	var r := CourseRunner.new(t01)
	r.event.connect(func(kind: String, text: String): log.append(kind))
	var t := 0.0
	var pos := sp
	# Klaar bij de start: niets telt, klok staat stil.
	r.update(pos, Vector2.RIGHT, t)
	_assert(r.state == CourseRunner.State.READY and r.elapsed() == 0.0, "Voor de startlijn: klaar, klok op 0")
	var path: Array[Vector2] = []
	for g in t01["gates"]:
		path.append(g["center"])
	var t_start := -1.0
	var splits_ok := true
	var p_prev := pos
	for target in path:
		while p_prev.distance_to(target) > 0.01:
			var step := (target - p_prev).limit_length(2.5 / 60.0)  # 2,5 m/s
			var fwd := step.normalized()
			p_prev += step
			t += 1.0 / 60.0
			r.update(p_prev, fwd, t)
			if t_start < 0.0 and r.state == CourseRunner.State.RUNNING:
				t_start = r.start_time
		# Doorvaren tot net voorbij het punt
		for k in range(30):
			var d: Vector2 = (target - sp).normalized()
			p_prev += d * 2.5 / 60.0
			t += 1.0 / 60.0
			r.update(p_prev, d, t)
	var res := r.result()
	_assert(r.state == CourseRunner.State.FINISHED, "Finish bereikt (events: %s)" % ",".join(log))
	_assert(log.count("gate") == 2 and log.has("start") and log.has("finish"), "Start, 2 poortjes en finish gemeld")
	_assert(r.splits.size() == 3 and r.splits[0] < r.splits[1] and r.splits[1] < r.splits[2], "3 tussentijden oplopend: %s" % str(r.splits))
	var ideal: float = (CourseLoader.route_length(t01) - sp.distance_to(t01["gates"][0]["center"])) / 2.5
	_assert(absf(float(res["elapsed"]) - ideal) < 1.5, "Gevaren tijd %.2f s ≈ ideale lijn %.2f s (start/finish op de lijn geïnterpoleerd)" % [res["elapsed"], ideal])
	_assert(float(res["penalty"]) == 0.0, "Midden door de poortjes: geen straf")

	# Verkeerd om door een poortje telt niet; poortje overslaan telt niet.
	var r2 := CourseRunner.new(t01)
	var k2: Array[String] = []
	r2.event.connect(func(kind: String, _t: String): k2.append(kind))
	var sl: Dictionary = t01["gates"][0]
	_drive(r2, sl["center"] - sl["dir"] * 10.0, sl["center"] + sl["dir"] * 10.0, 0.0)
	_assert(r2.state == CourseRunner.State.RUNNING and r2.next_index == 1, "Startlijn in pijlrichting → klok loopt")
	var gg: Dictionary = t01["gates"][1]
	_drive(r2, gg["center"] + gg["dir"] * 10.0, gg["center"] - gg["dir"] * 10.0, 30.0)
	_assert(r2.next_index == 1 and k2.has("wrong_way"), "Verkeerd om door Poortje 1 telt niet + melding")
	var g3: Dictionary = t01["gates"][2]
	_drive(r2, g3["center"] - g3["dir"] * 10.0, g3["center"] + g3["dir"] * 10.0, 60.0)
	_assert(r2.next_index == 1, "Poortje 2 vóór Poortje 1 telt niet (volgorde)")
	var off: Vector2 = gg["center"] + Vector2(-gg["dir"].y, gg["dir"].x) * 14.0
	_drive(r2, off - gg["dir"] * 10.0, off + gg["dir"] * 10.0, 90.0)
	_assert(r2.next_index == 1, "Naast het poortje langs telt niet")

	# Boei raken = straf, maar maar één keer per keer raken.
	var r3 := CourseRunner.new(t01)
	_drive(r3, sl["center"] - sl["dir"] * 10.0, sl["center"] + sl["dir"] * 10.0, 0.0)
	var lb: Vector2 = gg["left"]
	_drive(r3, lb - gg["dir"] * 12.0, lb + gg["dir"] * 12.0, 20.0)
	_assert(r3.buoy_hits == 1 and is_equal_approx(r3.penalty_s, 5.0), "Over de rode boei: 1× geraakt, +5 s (%d, %.0f s)" % [r3.buoy_hits, r3.penalty_s])
	_drive(r3, lb + gg["dir"] * 12.0, lb + gg["dir"] * 30.0, 40.0)
	_assert(r3.buoy_hits == 1, "Wegvaren telt niet nog eens")

	# Tijdslimiet
	var r4 := CourseRunner.new(t01)
	_drive(r4, sl["center"] - sl["dir"] * 10.0, sl["center"] + sl["dir"] * 10.0, 0.0)
	r4.update(sl["center"] + sl["dir"] * 10.1, sl["dir"], float(t01["time_limit_s"]) + 5.0)
	_assert(r4.state == CourseRunner.State.FAILED and r4.fail_reason.begins_with("Tijd voorbij"), "Tijdslimiet → mislukt: %s" % r4.fail_reason)

	# ---- 4. Boeironding ----
	print("\n4. Boeironding (T0-02, gele boei over bakboord):")
	var mk: Dictionary = t02["gates"][1]
	var mc: Vector2 = mk["center"]
	var sl2: Dictionary = t02["gates"][0]
	var rp := CourseRunner.new(t02)
	_drive(rp, sl2["center"] - sl2["dir"] * 10.0, sl2["center"] + sl2["dir"] * 10.0, 0.0)
	# Rechtdoor langs de boei (boei links op 8 m) telt niet.
	_drive(rp, mc + Vector2(-60, 8), mc + Vector2(60, 8), 10.0)   # boei 8 m links (noord) van de boot
	_assert(rp.next_index == 1, "Rechtdoor langs de boei: niet gerond")
	# Echte ronding over bakboord: van het zuiden naar het noorden ten oosten van de boei, dan naar het westen.
	var rp2 := CourseRunner.new(t02)
	_drive(rp2, sl2["center"] - sl2["dir"] * 10.0, sl2["center"] + sl2["dir"] * 10.0, 0.0)
	var tt := 10.0
	tt = _drive(rp2, mc + Vector2(-40, 15), mc + Vector2(12, 12), tt)   # naderen, boei links
	tt = _arc(rp2, mc, 12.0 * sqrt(2.0), -PI * 0.25, PI * 1.0, tt)     # CCW (noord-boven) om de boei
	_assert(rp2.next_index == 2, "Over bakboord gerond (boei links) → gehaald")
	var rp3 := CourseRunner.new(t02)
	var k3: Array[String] = []
	rp3.event.connect(func(kind: String, _t: String): k3.append(kind))
	_drive(rp3, sl2["center"] - sl2["dir"] * 10.0, sl2["center"] + sl2["dir"] * 10.0, 0.0)
	_arc(rp3, mc, 15.0, PI * 0.25, -PI * 1.0, 10.0)                       # met de klok mee = stuurboord
	_assert(rp3.next_index == 1 and k3.has("wrong_way"), "Over stuurboord gerond → telt niet + melding")

	# ---- 5. Scoring & records ----
	print("\n5. Scoring & records:")
	_assert(Scoring.stars_for(200.0, t01["stars"]) == 3 and Scoring.stars_for(225.0, t01["stars"]) == 3
		and Scoring.stars_for(225.1, t01["stars"]) == 2 and Scoring.stars_for(300.0, t01["stars"]) == 1
		and Scoring.stars_for(999.0, t01["stars"]) == 0, "Sterren-drempels 225 / 290 / 480 s")
	_assert(Scoring.format_time(67.44) == "1:07,4" and Scoring.format_time(5.0) == "0:05,0", "Tijdnotatie 1:07,4")
	var sc := Scoring.evaluate(t01, {"finished": true, "elapsed": 222.0, "penalty": 5.0, "buoy_hits": 1})
	_assert(is_equal_approx(float(sc["net"]), 227.0) and int(sc["stars"]) == 2 and (sc["tips"] as Array).size() == 2,
		"222 s + 5 s straf = 227 s → 2 sterren + tips")
	var rec_path := "user://test_course_records.json"
	if FileAccess.file_exists(rec_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(rec_path))
	var recs := CourseRecords.new(rec_path)
	var first := recs.submit(sc)
	var worse := recs.submit(Scoring.evaluate(t01, {"finished": true, "elapsed": 260.0, "penalty": 0.0}))
	var better := recs.submit(Scoring.evaluate(t01, {"finished": true, "elapsed": 120.0, "penalty": 0.0}))
	var recs2 := CourseRecords.new(rec_path)
	var rr := recs2.get_record("T0-01")
	_assert(first and not worse and better and is_equal_approx(float(rr["best_net"]), 120.0) and int(rr["stars"]) == 3 and int(rr["runs"]) == 3,
		"Records: eerste + beter = record, slechter niet; opgeslagen en herladen (%s)" % str(rr))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(rec_path))

	# ---- 6. Echte fysica vaart T0-01 ----
	print("\n6. Echte BoatPhysics vaart T0-01 met stuurautomaat:")
	for crs: Dictionary in [t01, t02]:
		var ph := _sail_course(crs, lake)
		var lim3 := float(crs["stars"]["3"])
		_assert(bool(ph["finished"]), "%s uitgevaren met de echte VLM-fysica (%s)" % [crs["id"], ",".join(ph["log"])])
		_assert(int(ph["stars"]) == 3, "%s: stuurautomaat haalt 3 sterren: nettotijd %s (grens %s)" % [crs["id"], Scoring.format_time(float(ph["net"])), Scoring.format_time(lim3)])
		_assert(float(ph["net"]) > lim3 * 0.85, "%s: 3-sterrentijd is geen weggevertje (%.0f s > 85%% van %.0f s)" % [crs["id"], ph["net"], lim3])

	print("\n=== DONE: %d failure(s) out of %d assertions ===" % [_failures, _count])
	quit(1 if _failures > 0 else 0)


## Vaart in een rechte lijn van a naar b met 2,5 m/s; geeft de eindtijd terug.
func _drive(r: CourseRunner, a: Vector2, b: Vector2, t0: float) -> float:
	var t := t0
	var d := (b - a).normalized()
	var n := int(ceil(a.distance_to(b) / (2.5 / 60.0)))
	r.update(a, d, t)
	for i in range(1, n + 1):
		t += 1.0 / 60.0
		r.update(a.lerp(b, float(i) / float(n)), d, t)
	return t


## Cirkelboog om c (noord-boven-hoeken: 0 = Oost, +PI/2 = Noord) van a0 naar a1.
func _arc(r: CourseRunner, c: Vector2, rad: float, a0: float, a1: float, t0: float) -> float:
	var t := t0
	var n := int(ceil(absf(a1 - a0) * rad / (2.5 / 60.0)))
	for i in range(n + 1):
		var a := lerpf(a0, a1, float(i) / float(n))
		var p := c + Vector2(cos(a), -sin(a)) * rad
		var tang := Vector2(-sin(a), -cos(a)) * signf(a1 - a0)
		r.update(p, tang, t)
		t += 1.0 / 60.0
	return t


## Simpele stuurautomaat op de echte BoatPhysics: stuurt op het volgende poortje en trimt de schoot op de ware windhoek.
func _sail_course(course: Dictionary, lake: LakeData) -> Dictionary:
	var env := EnvState.new()
	var w: Dictionary = course["wind"]
	env.wind_base_from = float(w["from"])
	env.wind_from = env.wind_base_from
	env.wind_speed = float(w["speed"])
	env.gust_enabled = bool(w["gusts"])
	env.reset_rng(int(w["seed"]))
	env.sim_time = 0.0
	env.amp_scale_cb = Callable(lake, "amp_scale")
	env.shelter_cb = Callable(lake, "shelter_at")
	env.fetch_cb = Callable(lake, "fetch_at")
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var sp: Vector2 = course["start"]["pos"]
	phys.reset_state(sp.x, sp.y, float(course["start"]["heading"]))
	var runner := CourseRunner.new(course)
	var log: Array[String] = []
	runner.event.connect(func(kind: String, _t: String): log.append(kind))
	var dt := 1.0 / 60.0
	var t := 0.0
	var err_i := 0.0
	var max_steps := int(float(course["time_limit_s"]) / dt)
	var t_wall := Time.get_ticks_msec()
	for i in range(max_steps):
		var p2 := Vector2(phys.pos.x, phys.pos.z)
		var g := runner.next_gate()
		if g.is_empty():
			break
		var want := CourseLoader.dir_to_compass(_autopilot_dir(g, p2))
		var hdg := phys.get_compass_heading()
		var err := wrapf(want - hdg, -PI, PI)
		err_i = clampf(err_i + err * dt, -0.5, 0.5)
		var twa := absf(rad_to_deg(wrapf(hdg - env.wind_from, -PI, PI)))
		var sheet := CourseAutopilot.sheet_for(twa)
		var jib_sheet := CourseAutopilot.jib_sheet_for(twa)
		env.wind_from = env.wind_base_from + 0.07 * sin(env.sim_time / 47.0) + 0.04 * sin(env.sim_time / 13.7 + 1.0)
		phys.step({
			"rudder": clampf(err * 2.2 + err_i * 0.8 - phys.r * 1.4, -1.0, 1.0) * BoatPhysics.HELM_HARD_OVER,
			"sheet": sheet, "jib_sheet": jib_sheet, "jib_mode": "normal", "board": 1.0,
			"piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45,
			"crew_trim_x": 0.0, "crew_hike_z": 0.0, "crew_count": 2, "auto_hike": true, "bailing": false,
		}, env, lake, dt)
		env.sim_time += dt
		t += dt
		var f3 := phys.get_forward_xz()
		runner.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z), t)
		if runner.is_done():
			break
	var sc := Scoring.evaluate(course, runner.result())
	print("    (gesimuleerd %.0f s in %.1f s rekentijd; tussentijden %s)" % [t, (Time.get_ticks_msec() - t_wall) / 1000.0, str(runner.splits)])
	return {"finished": sc["finished"], "net": sc["net"], "stars": sc["stars"], "log": log}


## Gewenste vaarrichting: poortje recht van voren doorvaren; boei ronden op ~12 m in de goede draairichting.
func _autopilot_dir(g: Dictionary, p: Vector2) -> Vector2:
	var c: Vector2 = g["center"]
	if g["type"] == "mark":
		var r := p - c
		var d := r.length()
		var sgn := 1.0 if g["rounding"] == "port" else -1.0
		if d > 30.0:
			var to := (c - p).normalized()
			return (c + Vector2(-to.y, to.x) * 12.0 * sgn) - p
		var tang := Vector2(r.y, -r.x).normalized() * sgn   # CCW (noord-boven) = bakboord
		return tang - r.normalized() * clampf((d - 12.0) * 0.1, -0.7, 0.7)
	var gd: Vector2 = g["dir"]
	var along := (p - c).dot(gd)
	var aim := c - gd * clampf(-along * 0.35, 0.0, 12.0) if along < -1.0 else c + gd * 25.0
	return aim - p


func _sheet_for(twa: float) -> float:
	var pts := [[40.0, 0.12], [55.0, 0.16], [90.0, 0.56], [135.0, 0.85], [160.0, 0.96], [180.0, 0.98]]
	if twa <= pts[0][0]:
		return pts[0][1]
	for i in range(1, pts.size()):
		if twa <= pts[i][0]:
			var f: float = (twa - pts[i - 1][0]) / (pts[i][0] - pts[i - 1][0])
			return lerpf(pts[i - 1][1], pts[i][1], f)
	return 0.98
