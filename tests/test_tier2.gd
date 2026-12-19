extends SceneTree
## WP-3.4 — Headless tests voor de Tier 2-parkoertjes (T2-01 t/m T2-04): aanleggen aan hoger en lager wal,
## afvaren vanaf lager wal en man-over-boord, gevaren met de CourseAutopilot op de echte fysica (met botsbare steigers).
## Draaien: godot --headless --path . --script res://tests/test_tier2.gd   (~2 min)
## AP_ONLY=T2-02 vaart er één, AP_DEBUG=1 drukt het vaarspoor af.
##  1. Alle vier T2-parkoersen bestaan, zijn geldig, liggen op het water, sterren oplopend
##  2. Inhoud past bij de les: steiger bij T2-01 aan hoger wal, T2-02 aan lager wal, T2-03 start tegen een
##     lager-wal-steiger, T2-04 heeft een drenkeling
##  3. Echte fysica: aangelegd / opgepikt / vrijgevaren, zonder harde klap, binnen de 3-sterrentijd

var _failures: int = 0
var _count: int = 0

const T2_IDS := ["T2-01", "T2-02", "T2-03", "T2-04"]


func _assert(cond: bool, msg: String) -> void:
	_count += 1
	if cond:
		print("  [PASS] ", msg)
	else:
		print("  [FAIL] ", msg)
		_failures += 1


func _init() -> void:
	print("=== WP-3.4 Tier 2-parkoertjes ===")
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")

	# ---- 1. Bestanden ----
	print("\n1. Tier 2 in data/courses/:")
	var by_id: Dictionary = {}
	for c in CourseLoader.load_all(lake, CourseLoader.COURSE_DIR, ""):
		if int(c["tier"]) == 2:
			by_id[c["id"]] = c
	_assert(by_id.size() == 4, "Precies 4 Tier 2-parkoersen: %s" % str(by_id.keys()))
	var ordered: Array = []
	for id in T2_IDS:
		_assert(by_id.has(id), "%s aanwezig" % id)
		if not by_id.has(id):
			continue
		var c: Dictionary = by_id[id]
		ordered.append(c)
		_assert(bool(c["valid"]) and (c["warnings"] as Array).is_empty(),
			"%s '%s' geldig en op het water %s%s" % [id, c["name"], str(c["errors"]), str(c["warnings"])])
		_assert(int(c["order"]) == T2_IDS.find(id) + 1 and str(c["description"]).length() > 80, "%s: plek %d en uitleg voor de speler" % [id, int(c["order"])])
		_assert(float(c["stars"]["3"]) < float(c["stars"]["2"]) and float(c["stars"]["2"]) < float(c["stars"]["1"])
			and float(c["stars"]["1"]) <= float(c["time_limit_s"]), "%s sterren oplopend %s" % [id, str(c["stars"])])
	if ordered.size() < 4:
		_finish()
		return

	# ---- 2. Inhoud ----
	print("\n2. Parkoers past bij de les:")
	var d1: Dictionary = _first(ordered[0], "dock")
	var d2: Dictionary = _first(ordered[1], "dock")
	_assert(not d1.is_empty() and d1["wal"] == "hoger", "T2-01: aanlegplek aan hoger wal (wind waait van de steiger af)")
	_assert(not d2.is_empty() and d2["wal"] == "lager", "T2-02: aanlegplek aan lager wal (wind waait je op de steiger)")
	_assert((ordered[0]["gates"] as Array).back()["type"] == "dock" and (ordered[1]["gates"] as Array).back()["type"] == "dock",
		"T2-01 en T2-02 eindigen met aanleggen")
	var c3: Dictionary = ordered[2]
	var obs: Array = c3["obstacles"]
	_assert(obs.size() == 1, "T2-03: één losse steiger")
	if obs.size() == 1:
		var jet: Dictionary = obs[0]
		var a: Vector2 = jet["a"]
		var b: Vector2 = jet["b"]
		var sp: Vector2 = c3["start"]["pos"]
		var closest := a + (b - a) * clampf((sp - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
		var to_boat := (sp - closest).normalized()
		var wind_to := -CourseLoader.compass_to_dir(float(c3["wind"]["from"]))
		_assert(sp.distance_to(closest) < 3.0 and wind_to.dot(-to_boat) > 0.9,
			"T2-03: boot start %.1f m naast de steiger, wind drukt hem erop (lager wal)" % sp.distance_to(closest))
		var fin: Vector2 = (c3["gates"] as Array).back()["center"]
		_assert((fin - closest).dot(to_boat) > 20.0, "T2-03: 'Vrij!' ligt ruim 20 m van de steiger af")
	_assert(not _first(ordered[3], "mob").is_empty() and absf(float(ordered[3]["wind"]["speed"]) - 6.2) < 0.01, "T2-04: drenkeling, 4 Bft")

	# ---- 3. Echte fysica ----
	print("\n3. Echte BoatPhysics vaart elk T2-parkoers met de stuurautomaat:")
	for crs: Dictionary in ordered:
		if OS.has_environment("AP_ONLY") and OS.get_environment("AP_ONLY") != crs["id"]:
			continue
		var ph := _sail_course(crs, lake)
		var sc: Dictionary = ph["score"]
		var lim3 := float(crs["stars"]["3"])
		_assert(bool(sc["finished"]) and not bool(ph["nan"]), "%s uitgevaren met de echte fysica (%s)" % [crs["id"], ",".join(ph["log"])])
		_assert(int(ph["hard"]) == 0, "%s: geen harde klap tegen steiger of wal (max. %.2f m/s)" % [crs["id"], ph["max_impact"]])
		for dk: Dictionary in sc.get("docks", []):
			_assert(bool(dk["done"]) and int(dk["stars"]) == 3, "%s: %s %s met %.2f m/s, %.0f° scheef → %d sterren" % [
				crs["id"], dk["label"], "aangelegd" if dk["type"] == "dock" else "opgepikt", dk["arrival_speed"], dk["angle_err_deg"], int(dk["stars"])])
		if crs["id"] == "T2-02":
			_assert(float(ph["min_main_hoist"]) == 0.0, "T2-02: grootzeil gestreken voor de steiger (CWO lager wal)")
		_assert(int(sc["stars"]) == 3, "%s: 3 sterren, nettotijd %s (grens %s)" % [crs["id"], Scoring.format_time(float(sc["net"])), Scoring.format_time(lim3)])
		_assert(float(sc["net"]) > lim3 * 0.8, "%s: 3-sterrentijd is geen weggevertje (%.0f s > 80%% van %.0f s)" % [crs["id"], sc["net"], lim3])
	_finish()


func _finish() -> void:
	print("\n=== DONE: %d failure(s) out of %d assertions ===" % [_failures, _count])
	quit(1 if _failures > 0 else 0)


func _first(c: Dictionary, kind: String) -> Dictionary:
	for g in c["gates"]:
		if g["type"] == kind:
			return g
	return {}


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
	phys.obstacles = course["obstacles"]
	var sp: Vector2 = course["start"]["pos"]
	phys.reset_state(sp.x, sp.y, float(course["start"]["heading"]))
	var runner := CourseRunner.new(course)
	var ap := CourseAutopilot.new()
	var log: Array[String] = []
	runner.event.connect(func(kind: String, _t: String): log.append(kind))
	var imp := [0.0, 0]
	phys.impact.connect(func(s: float, kind: String, p: Vector2):
		imp[0] = maxf(imp[0], s)
		if s >= DockChecker.SPEED_YELLOW:
			imp[1] += 1
		runner.report_impact(s, kind, p))
	var dt := 1.0 / 60.0
	var t := 0.0
	var nan := false
	var max_steps := int(float(course["time_limit_s"]) / dt)
	var t_wall := Time.get_ticks_msec()
	var min_main_hoist := 1.0
	for i in range(max_steps):
		var g := runner.next_gate()
		if g.is_empty():
			break
		env.wind_from = env.wind_base_from + 0.07 * sin(env.sim_time / 47.0) + 0.04 * sin(env.sim_time / 13.7 + 1.0)
		var ctl := ap.controls(g, Vector2(phys.pos.x, phys.pos.z), phys, env, dt)
		phys.step(ctl, env, lake, dt)
		min_main_hoist = minf(min_main_hoist, phys.main_hoist)
		env.sim_time += dt
		t += dt
		if is_nan(phys.pos.x) or is_nan(phys.u):
			nan = true
			break
		var f3 := phys.get_forward_xz()
		runner.update(Vector2(phys.pos.x, phys.pos.z), Vector2(f3.x, f3.z), t)
		if OS.has_environment("AP_DEBUG") and i % 120 == 0:
			var chk := runner.current_checker()
			print("      t=%.0f pos=(%.1f,%.1f) hdg=%.0f u=%.2f next=%d fase=%s %s" % [t, phys.pos.x - sp.x, phys.pos.z - sp.y,
				rad_to_deg(phys.get_compass_heading()), phys.u, runner.next_index, ap.dock_phase,
				"" if chk == null else "vak=%s v=%.2f hold=%.1f hoek=%.0f" % [chk.inside, chk.speed, chk.hold_t, chk.angle_err_deg]])
		if runner.is_done():
			break
	var sc := Scoring.evaluate(course, runner.result())
	print("    %s: gesimuleerd %.0f s in %.1f s rekentijd; tussentijden %s; max. klap %.2f m/s" % [
		course["id"], t, (Time.get_ticks_msec() - t_wall) / 1000.0, str(runner.splits.map(func(x): return snappedf(x, 0.1))), imp[0]])
	return {"score": sc, "log": log, "nan": nan, "hard": runner.hard_impacts, "max_impact": imp[0], "min_main_hoist": min_main_hoist}
