class_name DemoAutopilot
extends RefCounted
## WP-2.1 — Bestuurt de demo-boot natuurgetrouw op de echte 6-DOF BoatPhysics
## volgens een datagedreven manoeuvre-definitie (GAMEPLAN.md §3.3).
##
## Pure logica: geen nodes, geen UI, direct headless te testen.
## Leest JSON uit `res://data/manoeuvres/*.json` (WP-2.3 / WP-2.4) of gebruikt de
## ingebouwde voorbeeldmanoeuvre M06 ("Overstag gaan").

const MANOEUVRE_DIR := "res://data/manoeuvres"

var definition: Dictionary = {}
var _err_i: float = 0.0
var _bak_done: bool = false
var _tack_phase: int = 0
var _tack_bak_t: float = 0.0
var _tack_aanspring_t: float = 0.0
var _target_pos: Vector2 = Vector2.ZERO
var _has_target_pos: bool = false
var _active_experiment: String = ""


func _init(manoeuvre_def: Dictionary = {}) -> void:
	if manoeuvre_def.is_empty():
		definition = builtin_m06()
	else:
		definition = manoeuvre_def


static func list_manoeuvre_ids() -> Array[String]:
	var ids: Dictionary = {"M06": true}
	var dir := DirAccess.open(MANOEUVRE_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fn := dir.get_next()
		while fn != "":
			if not dir.current_is_dir() and fn.ends_with(".json"):
				var parts := fn.split("_")
				if parts.size() > 0:
					ids[parts[0].to_upper()] = true
			fn = dir.get_next()
		dir.list_dir_end()
	var out: Array[String] = []
	for k in ids.keys():
		out.append(str(k))
	out.sort()
	return out


## Geeft true als er een Manoeuvre-Lab definitie bestaat (JSON of ingebouwd).
static func has_manoeuvre(id: String) -> bool:
	if id == "M06":
		return true
	return _find_json_path(id) != ""


## Laadt een manoeuvre-definitie op basis van id (bv. "M06").
static func load_manoeuvre(id: String) -> Dictionary:
	var path := _find_json_path(id)
	if path != "" and FileAccess.file_exists(path):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if parsed is Dictionary:
			return parsed
	if id == "M06" or id == "":
		return builtin_m06()
	return {}


static func _find_json_path(id: String) -> String:
	var dir := DirAccess.open(MANOEUVRE_DIR)
	if dir == null:
		return ""
	var prefix := id.to_lower()
	dir.list_dir_begin()
	var fn := dir.get_next()
	while fn != "":
		if not dir.current_is_dir() and fn.ends_with(".json"):
			if fn.to_lower().begins_with(prefix + "_") or fn.to_lower() == prefix + ".json":
				dir.list_dir_end()
				return MANOEUVRE_DIR + "/" + fn
		fn = dir.get_next()
	dir.list_dir_end()
	return ""


## Ingebouwde voorbeeldmanoeuvre voor WP-2.1: M06 — Overstag gaan (4 stappen).
static func builtin_m06() -> Dictionary:
	return {
		"id": "M06",
		"titel": "Overstag gaan",
		"categorie": "Wenden",
		"moeilijkheid": 2,
		"korte_uitleg": "Met de boeg door de wind draaien naar de andere boeg, zonder stil te vallen.",
		"start_setup": {
			"wind_speed": 6.2,
			"wind_from_deg": 225.0,
			"boat_pos": [0.0, 0.0],
			"twa_deg": 60.0,
			"boat_speed": 1.6,
			"sheet": 0.25,
			"jib_sheet": 0.25,
			"board": 1.0,
			"gusts": false,
		},
		"stappen": [
			{
				"t_start": 0.0,
				"t_end": 6.0,
				"titel": "1. Situatie & Wind",
				"tekst": "We zeilen aan de wind over stuurboordboeg (wind van stuurboord). Zorg eerst voor voldoende vaart en zet grootzeil en fok strak aan.",
				"camera_preset": "tactiekbord",
				"controls_hint": "Koers houden aan de wind · Schoten strak (25%) · Zwaard omlaag",
				"demo_actions": [
					{"type": "hold_twa", "twa_deg": 60.0, "sheet": 0.25, "jib_sheet": 0.25, "jib_mode": "normal", "board": 1.0},
				],
			},
			{
				"t_start": 6.0,
				"t_end": 10.0,
				"titel": "2. Voorbereiding & Commando's",
				"tekst": "Kijk om je heen of het water vrij is. De stuurman roept: \"Klaar om te wenden?\" De fokkenist houdt de fokkeschoot vast en antwoordt: \"Klaar!\"",
				"camera_preset": "vrije_3d",
				"controls_hint": "Vrij water checken · \"Klaar om te wenden?\" · Bemanning klaar",
				"demo_actions": [
					{"type": "hold_twa", "twa_deg": 60.0, "sheet": 0.25, "jib_sheet": 0.25, "jib_mode": "normal", "board": 1.0},
				],
			},
			{
				"t_start": 10.0,
				"t_end": 20.0,
				"titel": "3. Uitvoering (\"Ree!\")",
				"tekst": "Roep \"Ree!\" en duw de helmstok rustig naar lij. De boeg draait door de wind. Houd de fok heel even bak zodat de boeg vlot door de wind wordt geduwd. De giek zwaait rustig over en de bemanning verzit naar de nieuwe loefzijde.",
				"camera_preset": "tactiekbord",
				"controls_hint": "Helmstok naar lij · Door de wind · Fok even bak → overzetten",
				"demo_actions": [
					{"type": "tack", "dir": 1.0, "target_twa_deg": -55.0, "sheet": 0.25, "jib_sheet": 0.25, "bak_until_twa": -40.0},
				],
			},
			{
				"t_start": 20.0,
				"t_end": 29.0,
				"titel": "4. Afronding & Koers opvangen",
				"tekst": "Zet het roer weer recht zodra je aan de wind ligt op de nieuwe boeg (wind van bakboord). Haal de fok strak aan op de nieuwe kant en bouw weer vaart op. Veelgemaakte fout: te ver doordraaien of te vroeg stoppen met sturen.",
				"camera_preset": "stuurman",
				"controls_hint": "Roer rechtzetten · Fok normaal aanhalen · Nieuwe koers opvangen",
				"demo_actions": [
					{"type": "hold_twa", "twa_deg": -55.0, "sheet": 0.25, "jib_sheet": 0.25, "jib_mode": "normal", "board": 1.0},
				],
			},
		],
		"experimenten": [
			{
				"id": "zwaard_omhoog",
				"label": "Zwaard omhoog",
				"uitleg": "Zonder midzwaard drift de vlet zijwaarts weg (verlijeren) en kom je veel moeilijker door de wind.",
				"overrides": {"board": 0.0},
			},
			{
				"id": "schoot_los",
				"label": "Schoten te los",
				"uitleg": "Met losse schoten klapperen de zeilen, verlies je vaart en blijf je in de wind hangen.",
				"overrides": {"sheet": 0.85, "jib_sheet": 0.85},
			},
		],
	}


func reset() -> void:
	_err_i = 0.0
	_bak_done = false
	_tack_phase = 0
	_tack_bak_t = 0.0
	_tack_aanspring_t = 0.0


func set_experiment(exp_id: String) -> void:
	_active_experiment = exp_id


func clear_experiment() -> void:
	_active_experiment = ""


func get_active_experiment() -> Dictionary:
	if _active_experiment == "":
		return {}
	for e in definition.get("experimenten", []):
		if str(e.get("id", "")) == _active_experiment:
			return e
	return {}


func step_count() -> int:
	return (definition.get("stappen", []) as Array).size()


func get_step(idx: int) -> Dictionary:
	var stappen: Array = definition.get("stappen", [])
	if stappen.is_empty():
		return {}
	return stappen[clampi(idx, 0, stappen.size() - 1)]


func total_duration() -> float:
	var stappen: Array = definition.get("stappen", [])
	if stappen.is_empty():
		return 10.0
	return float(stappen[stappen.size() - 1].get("t_end", 10.0))


func current_step_index(demo_t: float) -> int:
	var stappen: Array = definition.get("stappen", [])
	for i in range(stappen.size()):
		if demo_t < float(stappen[i].get("t_end", 0.0)) or i == stappen.size() - 1:
			return i
	return 0


## Zet EnvState en BoatPhysics exact in de beginpositie van deze manoeuvre.
func apply_start_setup(phys: BoatPhysics, env: EnvState, lake: LakeData = null) -> Dictionary:
	reset()
	var setup: Dictionary = definition.get("start_setup", {})
	var wind_speed := float(setup.get("wind_speed", 6.2))
	var wind_from_deg := float(setup.get("wind_from_deg", 225.0))
	var wind_from := deg_to_rad(wind_from_deg)
	var twa_deg := float(setup.get("twa_deg", 60.0))
	var boat_speed := float(setup.get("boat_speed", 1.5))
	var pos_arr: Array = setup.get("boat_pos", [0.0, 0.0])

	env.wind_speed = wind_speed
	env.wind_base_from = wind_from
	env.wind_from = wind_from
	env.gust_enabled = bool(setup.get("gusts", false))
	env.sim_time = 0.0
	env.rebuild_waves()
	if lake != null:
		lake.rebuild_fetch(env.wind_base_from)

	# Positie op open water: als [0,0] gevraagd is en lake bestaat, gebruik de oefenplek midden op de plas
	# (volle wind, geen luwte van de oever; daarop zijn de manoeuvres afgesteld)
	var bx := float(pos_arr[0])
	var bz := float(pos_arr[1])
	if lake != null and absf(bx) < 0.01 and absf(bz) < 0.01 and not lake.start_point.is_empty():
		bx = lake.oefen_punt.x
		bz = lake.oefen_punt.y

	# Reset resttoestand van een vorige manoeuvre (crew-trim, zeilkant) voor exact herhaalbare start.
	phys.crew_trim_x = 0.0
	phys.crew_hike_z = 0.0
	phys.zeilkant_main = 1
	phys.zeilkant_jib = 1
	# Compass heading waarbij TWA = wind_from - heading = twa_deg
	var heading := fposmod(wind_from - deg_to_rad(twa_deg), TAU)
	phys.reset_state(bx, bz, heading)
	phys.u = boat_speed
	_has_target_pos = false
	var dp: Dictionary = definition.get("doel_prop", {})
	if not dp.is_empty():
		var off_arr: Array = dp.get("offset_from_start", [0.0, 0.0])
		_target_pos = Vector2(bx + float(off_arr[0]), bz + float(off_arr[1]))
		_has_target_pos = true

	var inp := default_input()
	inp["sheet"] = float(setup.get("sheet", 0.25))
	inp["jib_sheet"] = float(setup.get("jib_sheet", 0.25))
	inp["board"] = float(setup.get("board", 1.0))
	return inp


static func default_input() -> Dictionary:
	return {
		"rudder": 0.0,
		"player": 0.0,
		"sheet": 0.35,
		"jib_sheet": 0.35,
		"jib_mode": "normal",
		"board": 1.0,
		"piekeval": 0.55,
		"main_hoist": 1.0,
		"jib_hoist": 1.0,
		"main_roll": 0.0,
		"jib_roll": 0.0,
		"outhaul": 0.50,
		"jib_lead": 0.45,
		"crew_trim_x": 0.0,
		"crew_hike_z": 0.0,
		"crew_count": 2,
		"auto_hike": true,
		"bailing": false,
		"touch_rudder": false,
		"touch_rudder_val": 0.0,
	}


## Berekent de realistische stuur- en trim-inputs voor BoatPhysics op tijdstip demo_t.
func compute_input(phys: BoatPhysics, env: EnvState, demo_t: float, dt: float) -> Dictionary:
	var inp := default_input()
	var step_idx := current_step_index(demo_t)
	var step := get_step(step_idx)
	var actions: Array = step.get("demo_actions", [])

	var step_t0 := float(step.get("t_start", 0.0))
	var step_t1 := float(step.get("t_end", step_t0 + 1.0))
	var step_frac := clampf((demo_t - step_t0) / maxf(0.01, step_t1 - step_t0), 0.0, 1.0)

	for act in actions:
		if not (act is Dictionary):
			continue
		if act.has("t_from") and demo_t < float(act["t_from"]):
			continue
		if act.has("t_to") and demo_t >= float(act["t_to"]):
			continue
		var act_frac := step_frac
		if act.has("t_from") and act.has("t_to"):
			var af0 := float(act["t_from"])
			var af1 := float(act["t_to"])
			act_frac = clampf((demo_t - af0) / maxf(0.01, af1 - af0), 0.0, 1.0)
		var atype := str(act.get("type", ""))
		match atype:
			"hold_twa":
				_apply_hold_twa(inp, phys, env, act, dt, act_frac)
			"tack":
				_apply_tack(inp, phys, env, act, dt)
			"gybe":
				_apply_gybe(inp, phys, env, act, dt)
			"set_trim":
				for k in ["sheet", "jib_sheet", "jib_mode", "board", "auto_hike", "crew_hike_z", "crew_trim_x", "bailing", "main_hoist", "jib_hoist", "main_roll", "jib_roll"]:
					if act.has(k):
						inp[k] = act[k]
				if act.has("main_hoist_start") and act.has("main_hoist_end"):
					inp["main_hoist"] = lerpf(float(act["main_hoist_start"]), float(act["main_hoist_end"]), act_frac)
				if act.has("main_roll_start") and act.has("main_roll_end"):
					inp["main_roll"] = lerpf(float(act["main_roll_start"]), float(act["main_roll_end"]), act_frac)
				if act.has("jib_roll_start") and act.has("jib_roll_end"):
					inp["jib_roll"] = lerpf(float(act["jib_roll_start"]), float(act["jib_roll_end"]), act_frac)
			"rudder":
				inp["rudder"] = clampf(float(act.get("value", 0.0)), -1.0, 1.0)
				inp["player"] = inp["rudder"]
			"bear_away_bak":
				_apply_bear_away_bak(inp, phys, env, act, dt)
			"steer_to_target":
				_apply_steer_to_target(inp, phys, env, act, dt)

	# Pas eventueel actief "Wat gebeurt er als...?" experiment toe
	var exp := get_active_experiment()
	if not exp.is_empty():
		var ov: Dictionary = exp.get("overrides", {})
		for k in ov.keys():
			inp[k] = ov[k]

	return inp


func _apply_steer_to_target(inp: Dictionary, phys: BoatPhysics, env: EnvState, act: Dictionary, _dt: float) -> void:
	# Stuurt rustig en zonder slingeren in een rechte aan-de-windse lijn op het doel (bv. MOB-drenkeling) af,
	# met een kleine verschuiving naar lij zodat de drenkeling aan loefzijde naast de zijstag uitkomt,
	# terwijl de schoten killend worden gevierd om gecontroleerd snelheid terug te nemen.
	inp["board"] = float(act.get("board", 1.0))
	inp["jib_mode"] = "normal"
	var target := _target_pos
	if not _has_target_pos:
		_apply_hold_twa(inp, phys, env, {"twa_deg": float(act.get("fallback_twa_deg", -50.0)), "sheet": 0.4, "jib_sheet": 0.4}, _dt)
		return
	var pos2 := Vector2(phys.pos.x, phys.pos.z)
	var to_t := target - pos2
	var dist := to_t.length()
	var windward_side_m := float(act.get("windward_side_m", 0.90))
	var cur_twa := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
	var dir_to_t := to_t.normalized() if dist > 0.1 else Vector2(phys.get_forward_xz().x, phys.get_forward_xz().z).normalized()
	# Als de wind van bakboord komt (cur_twa < 0), is bakboord loef -> mik recht op doel (of iets naar lij).
	var stbd_t := Vector2(-dir_to_t.y, dir_to_t.x)
	var lee_sign := 1.0 if cur_twa < 0.0 else -1.0
	var aim_pos := target + stbd_t * (lee_sign * windward_side_m)
	# Zachte, sterk gedempte stuuractie (geen heen-en-weer slingeren!).
	var to_aim := aim_pos - pos2
	var desired_dir := to_aim.normalized() if to_aim.length() > 0.25 else dir_to_t
	var desired_hdg := CourseLoader.dir_to_compass(desired_dir)
	var err := wrapf(desired_hdg - phys.get_compass_heading(), -PI, PI)
	var rud := 0.0
	if dist > 1.0:
		rud = phys.pilot_helm(clampf(err * 2.2 + phys.r * 1.9, -0.50, 0.50))
	inp["rudder"] = rud
	inp["player"] = rud
	# Killende snelheidsregeling op afstand tot het doel.
	var brake_start := float(act.get("brake_start_m", 16.0))
	var brake_end := float(act.get("brake_end_m", 2.0))
	var frac := clampf((brake_start - dist) / maxf(1.0, brake_start - brake_end), 0.0, 1.0)
	var sh_fast := float(act.get("sheet_fast", 0.24))
	var sh_slow := float(act.get("sheet_slow", 0.92))
	var target_spd := float(act.get("target_speed_ms", 0.40))
	var cur_spd := sqrt(phys.u * phys.u + phys.v * phys.v)
	var sh := lerpf(sh_fast, sh_slow, frac)
	if dist < brake_start and cur_spd > target_spd + 0.15:
		sh = maxf(sh, clampf(0.45 + (cur_spd - target_spd) * 0.55, 0.0, 1.0))
	elif dist < brake_start and cur_spd < target_spd - 0.12:
		sh = minf(sh, 0.35)
	inp["sheet"] = sh
	inp["jib_sheet"] = clampf(sh + 0.02, 0.0, 1.0)


func _apply_hold_twa(inp: Dictionary, phys: BoatPhysics, env: EnvState, act: Dictionary, dt: float, step_frac: float = 0.0) -> void:
	var twa_val := float(act.get("twa_deg", 60.0))
	if act.has("twa_start_deg") and act.has("twa_end_deg"):
		twa_val = lerpf(float(act["twa_start_deg"]), float(act["twa_end_deg"]), step_frac)
	var target_twa := deg_to_rad(twa_val)
	var target_hdg := fposmod(env.wind_from - target_twa, TAU)
	var err := wrapf(target_hdg - phys.get_compass_heading(), -PI, PI)
	_err_i = clampf(_err_i + err * dt, -0.5, 0.5)
	var rud := phys.pilot_helm(clampf(err * 2.4 + _err_i * 0.9 + phys.r * 1.4, -0.85, 0.85))
	inp["rudder"] = rud
	inp["player"] = rud
	if act.has("sheet_start") and act.has("sheet_end"):
		inp["sheet"] = lerpf(float(act["sheet_start"]), float(act["sheet_end"]), step_frac)
	elif act.has("sheet"):
		inp["sheet"] = float(act["sheet"])
	if act.has("jib_sheet_start") and act.has("jib_sheet_end"):
		inp["jib_sheet"] = lerpf(float(act["jib_sheet_start"]), float(act["jib_sheet_end"]), step_frac)
	elif act.has("jib_sheet"):
		inp["jib_sheet"] = float(act["jib_sheet"])
	if act.has("jib_mode"):
		inp["jib_mode"] = str(act["jib_mode"])
	if act.has("board"):
		inp["board"] = float(act["board"])
	if act.has("auto_hike"):
		inp["auto_hike"] = bool(act["auto_hike"])
	if act.has("crew_hike_z"):
		inp["crew_hike_z"] = float(act["crew_hike_z"])
	if act.has("crew_trim_x"):
		inp["crew_trim_x"] = float(act["crew_trim_x"])
	if act.has("bailing"):
		inp["bailing"] = bool(act["bailing"])
	if act.has("main_hoist_start") and act.has("main_hoist_end"):
		inp["main_hoist"] = lerpf(float(act["main_hoist_start"]), float(act["main_hoist_end"]), step_frac)
	elif act.has("main_hoist"):
		inp["main_hoist"] = float(act["main_hoist"])
	if act.has("main_roll_start") and act.has("main_roll_end"):
		inp["main_roll"] = lerpf(float(act["main_roll_start"]), float(act["main_roll_end"]), step_frac)
	elif act.has("main_roll"):
		inp["main_roll"] = float(act["main_roll"])
	if act.has("jib_roll_start") and act.has("jib_roll_end"):
		inp["jib_roll"] = lerpf(float(act["jib_roll_start"]), float(act["jib_roll_end"]), step_frac)
	elif act.has("jib_roll"):
		inp["jib_roll"] = float(act["jib_roll"])
	if act.has("jib_hoist"):
		inp["jib_hoist"] = float(act["jib_hoist"])


func _apply_bear_away_bak(inp: Dictionary, phys: BoatPhysics, env: EnvState, act: Dictionary, dt: float) -> void:
	# Afvallen naar voor de wind met fok bak en roer helemaal plat; zodra perfect voor de wind,
	# vergrendelen (_bak_done) en roer rustig recht houden richting het aanlegpunt!
	var target_deg := float(act.get("target_twa_deg", 180.0))
	var cur_twa_deg := absf(rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI)))
	for k in ["sheet", "board", "main_hoist", "jib_hoist", "main_roll", "jib_roll"]:
		if act.has(k):
			inp[k] = act[k]
	var stop_deg := float(act.get("release_twa_deg", target_deg - 4.0))
	if not _bak_done and cur_twa_deg >= stop_deg:
		_bak_done = true
		_err_i = 0.0
	if not _bak_done:
		inp["jib_mode"] = "bak"
		inp["jib_sheet"] = float(act.get("bak_jib_sheet", 0.16))
		var rdir := float(act.get("dir", -1.0))
		inp["rudder"] = clampf(rdir, -1.0, 1.0)
		inp["player"] = inp["rudder"]
	else:
		# Vergrendeld voor de wind: fok normaal en roer rustig recht houden (geen heen-en-weer klapperen!)
		inp["jib_mode"] = "normal"
		inp["jib_sheet"] = float(act.get("run_jib_sheet", 0.50))
		var target_hdg := fposmod(env.wind_from - deg_to_rad(target_deg), TAU)
		var err := wrapf(target_hdg - phys.get_compass_heading(), -PI, PI)
		var rud := phys.pilot_helm(clampf(err * 1.2 + phys.r * 1.8, -0.35, 0.35))
		inp["rudder"] = rud
		inp["player"] = rud


func _apply_gybe(inp: Dictionary, phys: BoatPhysics, env: EnvState, act: Dictionary, dt: float) -> void:
	# Gecontroleerd gijpen: draai rustig via 180° (voor de wind) naar target_twa_deg.
	# Houd de grootschoot eerst strak binnen (sheet_in) en vier daarna pas uit (sheet_out).
	var target_twa_deg := float(act.get("target_twa_deg", -135.0))
	var cur_twa_deg := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
	var sheet_in := float(act.get("sheet_in", 0.25))
	var sheet_out := float(act.get("sheet_out", 0.75))
	inp["board"] = float(act.get("board", 1.0))
	inp["jib_mode"] = "normal"

	var crossed := (cur_twa_deg < 0.0) if target_twa_deg < 0.0 else (cur_twa_deg > 0.0)
	var dist_to_target := absf(wrapf(deg_to_rad(target_twa_deg - cur_twa_deg), -PI, PI))
	if crossed and dist_to_target < deg_to_rad(25.0):
		_apply_hold_twa(inp, phys, env, {"twa_deg": target_twa_deg, "sheet": sheet_out, "jib_sheet": sheet_out}, dt)
		return

	# Stuur richting ±180° langs de achterzijde
	var dir := signf(float(act.get("dir", -1.0)))
	if dir == 0.0:
		dir = -1.0
	var rud_rate := clampf(float(act.get("rudder", 0.45)), 0.15, 0.9)
	inp["rudder"] = phys.pilot_helm(dir * rud_rate)
	inp["player"] = inp["rudder"]
	# Tijdens het passeren van 180° grootschoot inhalen om klapgijp te voorkomen
	var near_dead_downwind := absf(cur_twa_deg) > 152.0
	var s := sheet_in if (near_dead_downwind or not crossed) else sheet_out
	inp["sheet"] = s
	inp["jib_sheet"] = float(act.get("jib_sheet", s))


func _apply_tack(inp: Dictionary, phys: BoatPhysics, env: EnvState, act: Dictionary, dt: float) -> void:
	var dir := signf(float(act.get("dir", 1.0)))
	if dir == 0.0:
		dir = 1.0
	var target_twa_deg := float(act.get("target_twa_deg", -55.0))
	var bak_until_deg := float(act.get("bak_until_twa", -24.0))
	var target_sheet := float(act.get("sheet", 0.25))
	var target_jib := float(act.get("jib_sheet", 0.25))
	var main_bak_val := float(act.get("main_bak", 0.90))
	var rud_p0_val := float(act.get("rud_p0", 0.56))
	var rud_p1_val := float(act.get("rud_p1", 0.72))
	var bak_min_t_val := float(act.get("bak_min_t", 0.8))
	var main_dur_val := float(act.get("main_dur", 3.5))
	var jib_delay_val := float(act.get("jib_delay", 2.0))
	var jib_dur_val := float(act.get("jib_dur", 2.5))
	var jib_start_val := float(act.get("jib_start", 0.58))
	var has_hike_p0 := act.has("hike_p0")
	var hike_p0_val := float(act.get("hike_p0", -0.30))
	var has_hike_p2 := act.has("hike_p2")
	var hike_p2_val := float(act.get("hike_p2", 0.35))
	var cur_twa_deg := rad_to_deg(wrapf(env.wind_from - phys.get_compass_heading(), -PI, PI))
	inp["board"] = float(act.get("board", 1.0))

	# Check of de boeg al door de wind is (op de nieuwe boeg).
	var past_zero := (cur_twa_deg < 0.0) if target_twa_deg < 0.0 else (cur_twa_deg > 0.0)
	var past_bak := (cur_twa_deg <= bak_until_deg) if target_twa_deg < 0.0 else (cur_twa_deg >= bak_until_deg)

	# Fase 0: rustig naar de wind toe — grootzeil langzaam aantrekken voor constante druk,
	# fok klein beetje killend bij (steeds iets verder aantrekken), klein beetje roer en licht aan lij.
	if _tack_phase == 0:
		if past_zero:
			_tack_phase = 1
			_tack_bak_t = 0.0
		else:
			var frac := clampf(1.0 - absf(cur_twa_deg) / 60.0, 0.0, 1.0)
			inp["sheet"] = lerpf(target_sheet, 0.16, frac)
			inp["jib_sheet"] = lerpf(0.46, 0.28, frac)
			inp["jib_mode"] = "normal"
			inp["auto_hike"] = false
			var loef_s0 := 1.0 if cur_twa_deg > 0.0 else -1.0
			inp["crew_hike_z"] = loef_s0 * hike_p0_val if has_hike_p0 else (-loef_s0 * 0.30)
			inp["rudder"] = phys.pilot_helm(dir * rud_p0_val)
			inp["player"] = inp["rudder"]
			return

	# Fase 1: wind van voren → fok bak (even strakker om wind te vangen!), grootzeil op ingestelde druk.
	if _tack_phase == 1:
		_tack_bak_t += dt
		inp["sheet"] = main_bak_val
		inp["jib_sheet"] = 0.15
		inp["jib_mode"] = "bak"
		inp["rudder"] = phys.pilot_helm(dir * rud_p1_val)
		inp["player"] = inp["rudder"]
		if past_bak and _tack_bak_t >= bak_min_t_val:
			_tack_phase = 2
			_tack_aanspring_t = 0.0
		return

	# Fase 2: roer PERFECT recht, fok over (eerst killend bij!), grootzeil aanspringen,
	# en na jib_delay begint de fok met aanspringen.
	if _tack_phase == 2:
		_tack_aanspring_t += dt
		inp["rudder"] = 0.0
		inp["player"] = 0.0
		inp["jib_mode"] = "normal"
		var main_frac := clampf(_tack_aanspring_t / maxf(0.2, main_dur_val), 0.0, 1.0)
		var jib_frac := clampf((_tack_aanspring_t - jib_delay_val) / maxf(0.2, jib_dur_val), 0.0, 1.0)
		inp["sheet"] = lerpf(main_bak_val, target_sheet, main_frac)
		inp["jib_sheet"] = lerpf(jib_start_val, target_jib, jib_frac)
		if has_hike_p2:
			inp["auto_hike"] = false
			inp["crew_hike_z"] = (1.0 if cur_twa_deg > 0.0 else -1.0) * hike_p2_val
		if _tack_aanspring_t >= maxf(main_dur_val, jib_delay_val + jib_dur_val):
			_tack_phase = 3
		return

	# Fase 3: aanspringen klaar → pas nu zo nodig bijsturen naar de nieuwe koers.
	inp["jib_mode"] = "normal"
	_apply_hold_twa(inp, phys, env, {"twa_deg": target_twa_deg, "sheet": target_sheet, "jib_sheet": target_jib}, dt)


## Maakt een compacte momentopname van boot + wind zodat Stap terug / Stap vooruit direct werkt.
static func capture_snapshot(phys: BoatPhysics, env: EnvState, demo_t: float) -> Dictionary:
	return {
		"demo_t": demo_t,
		"sim_time": env.sim_time,
		"wind_from": env.wind_from,
		"pos": phys.pos,
		"yaw": phys.yaw,
		"pitch": phys.pitch,
		"phi": phys.phi,
		"u": phys.u,
		"v": phys.v,
		"r": phys.r,
		"p_roll": phys.p_roll,
		"vy": phys.vy,
		"q_pitch": phys.q_pitch,
		"boom": phys.boom,
		"jib": phys.jib,
		"zeilkant_main": phys.zeilkant_main,
		"zeilkant_jib": phys.zeilkant_jib,
		"rudder": phys.rudder,
		"sheet": phys.sheet,
		"jib_sheet": phys.jib_sheet,
		"board": phys.board,
	}


## Herstelt een eerder opgeslagen momentopname op boot en omgeving.
static func restore_snapshot(phys: BoatPhysics, env: EnvState, snap: Dictionary) -> float:
	env.sim_time = float(snap["sim_time"])
	env.wind_from = float(snap["wind_from"])
	phys.pos = snap["pos"]
	phys.yaw = float(snap["yaw"])
	phys.pitch = float(snap["pitch"])
	phys.phi = float(snap["phi"])
	phys.u = float(snap["u"])
	phys.v = float(snap["v"])
	phys.r = float(snap["r"])
	phys.p_roll = float(snap["p_roll"])
	phys.vy = float(snap["vy"])
	phys.q_pitch = float(snap["q_pitch"])
	phys.boom = float(snap["boom"])
	phys.jib = float(snap["jib"])
	phys.zeilkant_main = int(snap["zeilkant_main"])
	phys.zeilkant_jib = int(snap["zeilkant_jib"])
	phys.rudder = float(snap["rudder"])
	phys.sheet = float(snap["sheet"])
	phys.jib_sheet = float(snap["jib_sheet"])
	phys.board = float(snap["board"])
	return float(snap["demo_t"])
