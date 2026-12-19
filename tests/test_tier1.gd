extends SceneTree
## WP-3.2 — Headless tests voor de Tier 1-parkoertjes (T1-01 t/m T1-04) en de CourseAutopilot.
## Draaien: godot --headless --path . --script res://tests/test_tier1.gd   (~2 min: vaart 4 parkoersen met de echte fysica)
##  1. Alle vier T1-parkoersen bestaan, zijn geldig, liggen ruim op het water en hebben oplopende sterren
##  2. Inhoud past bij GAMEPLAN §4.2: halve wind, slalom, loefboei in de wind, lijboei met gijp
##  3. Stuurautomaat: opkruis-logica (wenden op tijd, kiest de goede boeg)
##  4. Echte BoatPhysics vaart elk parkoers met de stuurautomaat binnen de 3-sterrentijd (en die is geen weggevertje)

var _failures: int = 0
var _count: int = 0

const T1_IDS := ["T1-01", "T1-02", "T1-03", "T1-04"]


func _assert(cond: bool, msg: String) -> void:
	_count += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _init() -> void:
	print("=== WP-3.2 Tier 1-parkoertjes ===")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")

	# ---- 1. Bestanden ----
	print("\n1. Tier 1 in data/courses/:")
	var by_id: Dictionary = {}
	for c in CourseLoader.load_all(lake, CourseLoader.COURSE_DIR, ""):
		if int(c["tier"]) == 1:
			by_id[c["id"]] = c
	_assert(by_id.size() == 4, "Precies 4 Tier 1-parkoersen: %s" % str(by_id.keys()))
	var ordered: Array = []
	for id in T1_IDS:
		_assert(by_id.has(id), "%s aanwezig" % id)
		if not by_id.has(id):
			continue
		var c: Dictionary = by_id[id]
		ordered.append(c)
		_assert(bool(c["valid"]) and (c["warnings"] as Array).is_empty(),
			"%s '%s' geldig en alle boeien ruim op het water %s%s" % [id, c["name"], str(c["errors"]), str(c["warnings"])])
		_assert(int(c["order"]) == T1_IDS.find(id) + 1, "%s staat op plek %d in het keuzescherm" % [id, int(c["order"])])
		_assert(str(c["description"]).length() > 60, "%s heeft uitleg voor de speler" % id)
		_assert(float(c["stars"]["3"]) < float(c["stars"]["2"]) and float(c["stars"]["2"]) < float(c["stars"]["1"])
			and float(c["stars"]["1"]) <= float(c["time_limit_s"]), "%s sterren oplopend %s, limiet %.0f s" % [id, str(c["stars"]), c["time_limit_s"]])
		_assert(absf(float(c["wind"]["speed"]) - 4.5) < 0.01, "%s: 3 Bft (instapniveau)" % id)
	if ordered.size() < 4:
		_finish()
		return

	# ---- 2. Inhoud ----
	print("\n2. Parkoers past bij de les:")
	var t1: Dictionary = ordered[0]
	var t2: Dictionary = ordered[1]
	var t3: Dictionary = ordered[2]
	var t4: Dictionary = ordered[3]
	var ok_halfwind := true
	var p: Vector2 = t1["start"]["pos"]
	for g in t1["gates"]:
		var twa := _twa(t1, p, g["center"])
		ok_halfwind = ok_halfwind and twa > 70.0 and twa < 110.0
		p = g["center"]
	_assert(ok_halfwind, "T1-01: elk rak is halve wind (70–110°)")
	var twas: Array[float] = []
	p = t2["gates"][0]["center"]
	for i in range(1, (t2["gates"] as Array).size()):
		twas.append(_twa(t2, p, t2["gates"][i]["center"]))
		p = t2["gates"][i]["center"]
	var zigzag := true
	for i in range(1, twas.size()):
		zigzag = zigzag and absf(twas[i] - twas[i - 1]) > 30.0
	_assert(zigzag and twas.min() > 50.0, "T1-02: slalom wisselt steeds ruim ↔ scherp, nooit in de wind: %s" % str(twas.map(func(x): return snappedf(x, 1.0))))
	var mk3: Dictionary = t3["gates"][1]
	_assert(mk3["type"] == "mark" and _twa(t3, t3["gates"][0]["center"], mk3["center"]) < 30.0,
		"T1-03: loefboei ligt in de wind (%.0f° van de wind), dus opkruisen" % _twa(t3, t3["gates"][0]["center"], mk3["center"]))
	var mk4: Dictionary = t4["gates"][1]
	var in_twa := _twa(t4, t4["gates"][0]["center"], mk4["center"])
	var out_twa := _twa(t4, mk4["center"], t4["gates"][2]["center"])
	var in_side := signf(wrapf(CourseLoader.dir_to_compass(mk4["center"] - t4["gates"][0]["center"]) - float(t4["wind"]["from"]), -PI, PI))
	var out_side := signf(wrapf(CourseLoader.dir_to_compass(t4["gates"][2]["center"] - mk4["center"]) - float(t4["wind"]["from"]), -PI, PI))
	_assert(in_twa > 130.0 and out_twa > 130.0 and in_side != out_side,
		"T1-04: ruim naar de lijboei (%.0f°) en ruim weg aan de andere boeg (%.0f°), dus gijpen" % [in_twa, out_twa])

	# ---- 3. Opkruis-logica ----
	print("\n3. Stuurautomaat opkruisen:")
	var ap := CourseAutopilot.new()
	ap.speed = 1.5   # genoeg vaart om te mogen wenden
	var wind := deg_to_rad(90.0)   # wind uit het oosten
	var goal := {"type": "gate", "center": Vector2(300, 0), "dir": Vector2(1, 0), "width": 20.0}
	var h1 := ap.desired_heading(goal, Vector2(0, 0), deg_to_rad(40.0), wind, 0.1)
	_assert(absf(rad_to_deg(wrapf(h1 - wind, -PI, PI)) + CourseAutopilot.BEAT_DEG) < 0.1,
		"Doel recht in de wind, boot op bakboordboeg (koers 40°) → scherp aan de wind op %.0f°" % rad_to_deg(h1))
	var h2 := ap.desired_heading(goal, Vector2(100, 4), h1, wind, 0.1)
	_assert(is_equal_approx(h1, h2) and ap.tacks == 0, "Doel nog vlak voor de boeg: niet meteen wenden")
	var h3 := ap.desired_heading(goal, Vector2(150, -90), h2, wind, CourseAutopilot.MIN_LEG_S + 1.0)
	_assert(ap.tacks == 1 and absf(rad_to_deg(wrapf(h3 - wind, -PI, PI)) - CourseAutopilot.BEAT_DEG) < 0.1,
		"Doel ver aan de andere kant van de wind → overstag naar %.0f°" % rad_to_deg(h3))
	var h4 := ap.desired_heading(goal, Vector2(160, -80), h3, wind, 0.1)
	_assert(ap.tacks == 1 and is_equal_approx(h3, h4), "Niet meteen terugwenden (minimale slaglengte)")
	ap.reset()
	var h5 := ap.desired_heading({"type": "gate", "center": Vector2(0, 300), "dir": Vector2(0, 1), "width": 20.0}, Vector2.ZERO, 0.0, wind, 0.1)
	_assert(ap.tack_side == 0.0 and absf(rad_to_deg(h5) - 180.0) < 0.1, "Doel niet in de wind: gewoon rechtstreeks (180°)")

	# ---- 4. Echte fysica ----
	print("\n4. Echte BoatPhysics vaart elk T1-parkoers met de stuurautomaat:")
	for crs: Dictionary in ordered:
		if OS.has_environment("AP_ONLY") and OS.get_environment("AP_ONLY") != crs["id"]:
			continue
		var ph := _sail_course(crs, lake)
		var lim3 := float(crs["stars"]["3"])
		_assert(bool(ph["finished"]) and not bool(ph["nan"]), "%s uitgevaren met de echte VLM-fysica (%s)" % [crs["id"], ",".join(ph["log"])])
		_assert(int(ph["stars"]) == 3, "%s: stuurautomaat haalt 3 sterren: nettotijd %s (grens %s)" % [crs["id"], Scoring.format_time(float(ph["net"])), Scoring.format_time(lim3)])
		_assert(float(ph["net"]) > lim3 * 0.85, "%s: 3-sterrentijd is geen weggevertje (%.0f s > 85%% van %.0f s)" % [crs["id"], ph["net"], lim3])
		_assert(int(ph["hits"]) == 0, "%s: geen boei geraakt" % crs["id"])
		if crs["id"] == "T1-03":
			_assert(int(ph["tacks"]) >= 2, "T1-03: opgekruist met %d wendingen" % int(ph["tacks"]))
		if crs["id"] == "T1-04":
			_assert(int(ph["gybes"]) >= 1, "T1-04: %d keer gegijpt rond de lijboei" % int(ph["gybes"]))
	_finish()


func _finish() -> void:
	print("\n=== DONE: %d failure(s) out of %d assertions ===" % [_failures, _count])
	quit(1 if _failures > 0 else 0)


## Ware windhoek (graden, 0..180) van een rak a → b.
func _twa(c: Dictionary, a: Vector2, b: Vector2) -> float:
	return absf(rad_to_deg(wrapf(CourseLoader.dir_to_compass(b - a) - float(c["wind"]["from"]), -PI, PI)))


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
	var ap := CourseAutopilot.new()
	var log: Array[String] = []
	runner.event.connect(func(kind: String, _t: String): log.append(kind))
	var dt := 1.0 / 60.0
	var t := 0.0
	var nan := false
	var max_steps := int(float(course["time_limit_s"]) / dt)
	var t_wall := Time.get_ticks_msec()
	for i in range(max_steps):
		var g := runner.next_gate()
		if g.is_empty():
			break
		env.wind_from = env.wind_base_from + 0.07 * sin(env.sim_time / 47.0) + 0.04 * sin(env.sim_time / 13.7 + 1.0)
		var ctl := ap.controls(g, Vector2(phys.pos.x, phys.pos.z), phys, env, dt)
		phys.step(ctl, env, lake, dt)
		env.sim_time += dt
		t += dt
		if is_nan(phys.pos.x) or is_nan(phys.u):
			nan = true
			break
		var f3 := phys.get_forward_xz()
		runner.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z), t)
		if OS.has_environment("AP_DEBUG") and i % 300 == 0:
			print("      t=%.0f pos=(%.0f,%.0f) hdg=%.0f u=%.2f tack=%s next=%d" % [t, phys.pos.x - sp.x, phys.pos.z - sp.y, rad_to_deg(phys.get_compass_heading()), phys.u, ap.tack_side, runner.next_index])
		if runner.is_done():
			break
	var sc := Scoring.evaluate(course, runner.result())
	print("    %s: gesimuleerd %.0f s in %.1f s rekentijd; tussentijden %s; %d× overstag (%d mislukt), %d× gegijpt" % [
		course["id"], t, (Time.get_ticks_msec() - t_wall) / 1000.0, str(runner.splits.map(func(x): return snappedf(x, 0.1))), ap.tacks, ap.failed_tacks, ap.gybes])
	return {"finished": sc["finished"], "net": sc["net"], "stars": sc["stars"], "log": log, "nan": nan,
		"tacks": ap.tacks, "failed_tacks": ap.failed_tacks, "gybes": ap.gybes, "hits": runner.buoy_hits}
