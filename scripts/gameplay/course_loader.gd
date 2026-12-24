class_name CourseLoader
extends RefCounted
## WP-3.1 — Laadt parkoertjes uit data/courses/*.json en zet ze om naar één genormaliseerde
## Dictionary waar CourseRunner, CourseProps en de UI mee werken. Puur data: geen nodes, geen physics.
##
## JSON-formaat (zie data/courses/README.md voor de volledige uitleg):
##   {
##     "id": "T0-01", "name": "...", "tier": 0, "order": 1, "description": "...",
##     "anchor": "start",                       # "start" = lake.start_point (Maasgroep 18), "world" = (0,0) of {"x":..,"z":..}
##     "wind": {"from_deg": 225, "bft": 3, "seed": 1337},   # of "speed_ms" i.p.v. "bft"
##     "start": {"brg": 0, "dist": 0, "heading_deg": 125},  # bootpositie; brg/dist (kompas, m) of x/z (m) vanaf anker
##     "gates": [
##       {"type": "start",  "brg": 125, "dist": 35,  "width": 26},
##       {"type": "gate",   "brg": 118, "dist": 150, "width": 16, "label": "Poortje 1"},
##       {"type": "mark",   "brg": 110, "dist": 200, "rounding": "port"},       # "port" = bakboord = boei links van je
##       {"type": "finish", "x": 380, "z": 120, "width": 24, "heading_deg": 300}
##     ],
##     "penalties": {"buoy_hit_s": 5},
##     "stars": {"3": 150, "2": 200, "1": 600},   # max. nettotijd (s) voor 3/2/1 sterren
##     "time_limit_s": 900
##   }
## Een poortje zonder "heading_deg" krijgt automatisch de richting vanaf het vorige punt.
##
## WP-3.3 — Aanleggen & MOB (beoordeeld door DockChecker):
##   {"type": "dock", "x": .., "z": .., "heading_deg": 225, "side": "port", "length": 8, "depth": 3}
##      Aanlegvak langs een steiger. Positie = midden van de steigerkant waar je langs komt te liggen,
##      heading_deg = kant waar je boeg naar moet wijzen, side = steiger aan bakboord ("port") of stuurboord.
##      Optioneel: "jetty": false (geen steiger bouwen), "jetty_length", "max_angle_deg" (25),
##      "bow_either_way" (false), "hold_s" (3), "wal": "hoger"/"lager" (anders uit de wind berekend).
##   {"type": "mob", "x": .., "z": .., "radius": 2.0}   Drenkeling (MOB-pop) die je stil naast je boot oppikt.
##   "jetties": [{"x": .., "z": .., "heading_deg": 90, "length": 30, "width": 1.8}]  Losse steigers (bv. afvaren).

const COURSE_DIR := "res://data/courses"
## Parkoersen die met de editor in het spel gemaakt zijn (geëxporteerd spel: res:// is alleen-lezen).
const USER_COURSE_DIR := "user://courses"

## Beaufort → main.gd WIND_LEVELS-index (2.5 / 4.5 / 6.2 / 10.5 / 12.3 m/s).
const BFT_TO_MS := {1: 1.5, 2: 2.5, 3: 4.5, 4: 6.2, 5: 10.5, 6: 12.3}

const DEFAULT_GATE_WIDTH := 18.0
const DEFAULT_START_WIDTH := 28.0
const BUOY_RADIUS := 0.45
## Hoe dicht een boei/poortje minimaal bij de kant mag liggen (land_sdf < -MIN_WATER_CLEARANCE).
const MIN_WATER_CLEARANCE := 6.0
## WP-3.3 — Steiger- en aanlegvak-standaarden (m).
const JETTY_WIDTH := 1.8
const DOCK_LENGTH := 8.0
const DOCK_DEPTH := 3.0
const MOB_RADIUS := 2.0
## Alle doeltypes; "dock" en "mob" worden beoordeeld door DockChecker.
const GATE_TYPES := ["start", "gate", "mark", "finish", "dock", "mob"]


## Kompaskoers (rad, 0 = Noord, PI/2 = Oost) → eenheidsvector in wereld-XZ (x = Oost, y = Zuid).
static func compass_to_dir(compass_rad: float) -> Vector2:
	return Vector2(sin(compass_rad), -cos(compass_rad))


## Eenheidsvector in wereld-XZ → kompaskoers in rad (0 = Noord, PI/2 = Oost).
static func dir_to_compass(d: Vector2) -> float:
	return fposmod(atan2(d.x, -d.y), TAU)


## Alle parkoersbestanden in data/courses/, gesorteerd op (tier, order, id).
static func list_course_files(dir_path: String = COURSE_DIR) -> PackedStringArray:
	var out := PackedStringArray()
	var files := DirAccess.get_files_at(dir_path)
	for f in files:
		if f.ends_with(".json"):
			out.append(dir_path.path_join(f))
	out.sort()
	return out


## Laadt alle parkoersen (ook ongeldige, met "errors" gevuld) en sorteert ze voor het keuzescherm.
## Ook de eigen parkoersen uit user://courses; heeft er een dezelfde id, dan wint de eigen versie.
static func load_all(lake: LakeData = null, dir_path: String = COURSE_DIR, user_dir: String = USER_COURSE_DIR) -> Array:
	var by_id: Dictionary = {}
	var list: Array = []
	var paths := list_course_files(dir_path)
	if user_dir != "" and DirAccess.dir_exists_absolute(user_dir):
		paths.append_array(list_course_files(user_dir))
	for p in paths:
		var c := load_file(p, lake)
		c["user_made"] = p.begins_with("user://")
		if by_id.has(c["id"]):
			list[by_id[c["id"]]] = c
		else:
			by_id[c["id"]] = list.size()
			list.append(c)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["tier"]) != int(b["tier"]):
			return int(a["tier"]) < int(b["tier"])
		if int(a["order"]) != int(b["order"]):
			return int(a["order"]) < int(b["order"])
		return str(a["id"]) < str(b["id"])
	)
	return list


static func load_file(path: String, lake: LakeData = null) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _empty_course(path, ["Bestand niet gevonden: %s" % path])
	var txt := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(txt) != OK:
		return _empty_course(path, ["JSON-fout in %s (regel %d): %s" % [path, json.get_error_line(), json.get_error_message()]])
	if typeof(json.data) != TYPE_DICTIONARY:
		return _empty_course(path, ["%s bevat geen JSON-object" % path])
	return parse(json.data, lake, path)


## Zet een ruwe JSON-Dictionary om naar een genormaliseerd parkoers. Fouten → course["errors"] (niet speelbaar),
## twijfelgevallen (bv. boei vlak bij de kant) → course["warnings"].
static func parse(raw: Dictionary, lake: LakeData = null, path: String = "") -> Dictionary:
	var errors: Array[String] = []
	var warnings: Array[String] = []
	var c := _empty_course(path, [])
	c["id"] = str(raw.get("id", path.get_file().get_basename()))
	c["name"] = str(raw.get("name", c["id"]))
	c["tier"] = int(raw.get("tier", 0))
	c["order"] = int(raw.get("order", 0))
	c["description"] = str(raw.get("description", ""))
	c["time_limit_s"] = float(raw.get("time_limit_s", 900.0))

	# Anker: alle brg/dist- en x/z-waarden zijn relatief hieraan.
	var anchor := Vector2.ZERO
	var a: Variant = raw.get("anchor", "start")
	if typeof(a) == TYPE_DICTIONARY:
		anchor = Vector2(float(a.get("x", 0.0)), float(a.get("z", 0.0)))
	elif str(a) == "start":
		if lake != null and not lake.start_point.is_empty():
			anchor = Vector2(float(lake.start_point["x"]), float(lake.start_point["z"]))
		elif lake != null:
			warnings.append("Anker 'start' maar het meer heeft geen startpunt; (0,0) gebruikt.")
	elif str(a) != "world":
		errors.append("Onbekend anker '%s' (gebruik \"start\", \"world\" of {\"x\":..,\"z\":..})." % str(a))
	c["anchor"] = anchor

	# Wind
	var w: Dictionary = raw.get("wind", {})
	var wind_from := deg_to_rad(float(w.get("from_deg", 225.0)))
	var speed := 4.5
	if w.has("speed_ms"):
		speed = float(w["speed_ms"])
	elif w.has("bft"):
		var b := clampi(int(w["bft"]), 1, 6)
		speed = float(BFT_TO_MS[b])
	c["wind"] = {"from": wind_from, "speed": speed, "seed": int(w.get("seed", 1337)), "gusts": bool(w.get("gusts", true))}

	# Startpositie van de boot
	var st: Dictionary = raw.get("start", {})
	var st_pos := _read_point(st, anchor)
	var st_heading := deg_to_rad(float(st.get("heading_deg", rad_to_deg(wind_from) + 90.0)))
	c["start"] = {"pos": st_pos, "heading": st_heading}

	# Poortjes & boeien
	var gates_raw: Array = raw.get("gates", [])
	if gates_raw.is_empty():
		errors.append("Parkoers heeft geen \"gates\".")
	var gates: Array = []
	var prev := st_pos
	var n_gate := 0
	for i in range(gates_raw.size()):
		var g: Dictionary = gates_raw[i]
		var kind := str(g.get("type", "gate"))
		if not kind in GATE_TYPES:
			errors.append("Punt %d: onbekend type '%s'." % [i + 1, kind])
			kind = "gate"
		if kind == "start" and i != 0:
			errors.append("Punt %d: een startlijn kan alleen het eerste punt zijn." % (i + 1))
		if kind == "finish" and i != gates_raw.size() - 1:
			errors.append("Punt %d: de finish moet het laatste punt zijn." % (i + 1))
		if not (g.has("x") or g.has("brg")):
			errors.append("Punt %d: geef \"brg\"+\"dist\" of \"x\"+\"z\" op." % (i + 1))
		var center := _read_point(g, anchor)
		var dir: Vector2
		if g.has("heading_deg"):
			dir = compass_to_dir(deg_to_rad(float(g["heading_deg"])))
		else:
			dir = (center - prev)
			if dir.length() < 0.5:
				dir = compass_to_dir(st_heading)
			dir = dir.normalized()
		var width := float(g.get("width", DEFAULT_START_WIDTH if kind == "start" else DEFAULT_GATE_WIDTH))
		var label := str(g.get("label", ""))
		if label == "":
			match kind:
				"start": label = "Startlijn"
				"finish": label = "Finish"
				"mark": label = "Boei"
				"dock": label = "Aanlegplek"
				"mob": label = "Drenkeling"
				_:
					n_gate += 1
					label = "Poortje %d" % n_gate
		var entry := {
			"type": kind,
			"label": label,
			"center": center,
			"dir": dir,
			"width": width,
		}
		if kind == "dock" or kind == "mob":
			_parse_dock(entry, g, c["wind"], i, errors)
		elif kind == "mark":
			var rnd := str(g.get("rounding", "port"))
			if not rnd in ["port", "starboard"]:
				errors.append("Punt %d: rounding moet \"port\" (bakboord) of \"starboard\" (stuurboord) zijn." % (i + 1))
				rnd = "port"
			entry["rounding"] = rnd
			entry["radius"] = float(g.get("radius", 45.0))
			entry["sweep_deg"] = float(g.get("sweep_deg", 200.0))
		else:
			var right := Vector2(-dir.y, dir.x)   # stuurboord-kant (rechts) bij doorvaren
			entry["left"] = center - right * width * 0.5    # rode boei (bakboord)
			entry["right"] = center + right * width * 0.5   # groene boei (stuurboord)
		if width < 4.0 and kind in ["start", "gate", "finish"]:
			errors.append("Punt %d (%s): poortje is smaller dan 4 m." % [i + 1, label])
		gates.append(entry)
		prev = center
	c["gates"] = gates

	# WP-3.3 — Steigers als botsbare obstakels (capsules) voor BoatPhysics.obstacles.
	var obstacles: Array = []
	for g in gates:
		if g.has("jetty") and not (g["jetty"] as Dictionary).is_empty():
			obstacles.append(g["jetty"])
	var jet_raw: Array = raw.get("jetties", [])
	for j in range(jet_raw.size()):
		var jr: Dictionary = jet_raw[j]
		if not (jr.has("x") or jr.has("brg")):
			errors.append("Steiger %d: geef \"brg\"+\"dist\" of \"x\"+\"z\" op." % (j + 1))
		var jc := _read_point(jr, anchor)
		var jd := compass_to_dir(deg_to_rad(float(jr.get("heading_deg", 0.0))))
		var jl := float(jr.get("length", 20.0))
		obstacles.append({"a": jc - jd * jl * 0.5, "b": jc + jd * jl * 0.5, "r": float(jr.get("width", JETTY_WIDTH)) * 0.5})
	c["obstacles"] = obstacles

	# Strafregels & sterren
	var pen: Dictionary = raw.get("penalties", {})
	c["penalties"] = {"buoy_hit_s": float(pen.get("buoy_hit_s", 5.0))}
	var stars: Dictionary = raw.get("stars", {})
	var s3 := float(stars.get("3", 0.0))
	var s2 := float(stars.get("2", 0.0))
	var s1 := float(stars.get("1", c["time_limit_s"]))
	if s3 <= 0.0 or s2 <= 0.0:
		errors.append("\"stars\" mist een tijd voor 3 en/of 2 sterren.")
	elif not (s3 <= s2 and s2 <= s1):
		errors.append("\"stars\" moet oplopen: 3 ≤ 2 ≤ 1 (nu %s / %s / %s s)." % [s3, s2, s1])
	c["stars"] = {"3": s3, "2": s2, "1": s1}

	if lake != null:
		_check_water(c, lake, warnings, errors)

	c["errors"] = errors
	c["warnings"] = warnings
	c["valid"] = errors.is_empty()
	return c


## WP-3.3 — Vult een "dock"- of "mob"-punt aan met aanlegvak, steiger en beoordelingsinstellingen.
static func _parse_dock(entry: Dictionary, g: Dictionary, wind: Dictionary, i: int, errors: Array[String]) -> void:
	var center: Vector2 = entry["center"]
	var dir: Vector2 = entry["dir"]
	var right := Vector2(-dir.y, dir.x)
	if entry["type"] == "mob":
		var rad := float(g.get("radius", MOB_RADIUS))
		entry["radius"] = rad
		entry["width"] = rad * 2.0
		entry["left"] = center - right * rad
		entry["right"] = center + right * rad
		entry["jetty"] = {}
		return
	var side := str(g.get("side", "port"))
	if not side in ["port", "starboard"]:
		errors.append("Punt %d: side moet \"port\" (steiger aan bakboord) of \"starboard\" zijn." % (i + 1))
		side = "port"
	# Normaal van de steigerkant het water in: steiger aan bakboord → de boot ligt aan de stuurboordkant ervan.
	var normal := right if side == "port" else -right
	var length := float(g.get("length", DOCK_LENGTH))
	var depth := float(g.get("depth", DOCK_DEPTH))
	if length < 5.5:
		errors.append("Punt %d (%s): aanlegvak korter dan 5,5 m (de vlet is ~5 m)." % [i + 1, entry["label"]])
	if depth < 1.5:
		errors.append("Punt %d (%s): aanlegvak smaller dan 1,5 m." % [i + 1, entry["label"]])
	entry["side"] = side
	entry["normal"] = normal
	entry["length"] = length
	entry["depth"] = depth
	entry["width"] = length
	entry["left"] = center - dir * length * 0.5
	entry["right"] = center + dir * length * 0.5
	entry["max_angle_deg"] = float(g.get("max_angle_deg", 25.0))
	entry["bow_either_way"] = bool(g.get("bow_either_way", false))
	entry["hold_s"] = float(g.get("hold_s", 3.0))
	var wal := str(g.get("wal", ""))
	if wal == "":
		var wind_to := -compass_to_dir(float(wind["from"]))
		var k := wind_to.dot(normal)
		wal = "hoger" if k > 0.35 else ("lager" if k < -0.35 else "langs")
	entry["wal"] = wal
	if bool(g.get("jetty", true)):
		var jl := float(g.get("jetty_length", length + 10.0))
		var jc := center - normal * JETTY_WIDTH * 0.5
		entry["jetty"] = {"a": jc - dir * jl * 0.5, "b": jc + dir * jl * 0.5, "r": JETTY_WIDTH * 0.5}
	else:
		entry["jetty"] = {}


## Totale lengte van de ideale lijn (start → alle punten), handig voor de UI en sterren-schattingen.
static func route_length(course: Dictionary) -> float:
	var total := 0.0
	var p: Vector2 = course["start"]["pos"]
	for g in course["gates"]:
		total += p.distance_to(g["center"])
		p = g["center"]
	return total


static func _read_point(d: Dictionary, anchor: Vector2) -> Vector2:
	if d.has("brg"):
		return anchor + compass_to_dir(deg_to_rad(float(d["brg"]))) * float(d.get("dist", 0.0))
	return anchor + Vector2(float(d.get("x", 0.0)), float(d.get("z", 0.0)))


static func _check_water(c: Dictionary, lake: LakeData, warnings: Array[String], errors: Array[String]) -> void:
	var sp: Vector2 = c["start"]["pos"]
	if lake.land_sdf(sp.x, sp.y) > -MIN_WATER_CLEARANCE:
		errors.append("Startpositie (%.0f, %.0f) ligt op of vlak bij het land." % [sp.x, sp.y])
	for g in c["gates"]:
		if g["type"] == "dock":
			var n: Vector2 = g["normal"]
			for p: Vector2 in [g["left"], g["right"], g["left"] + n * float(g["depth"]), g["right"] + n * float(g["depth"])]:
				if lake.land_sdf(p.x, p.y) > -0.5:
					errors.append("%s: aanlegvak (%.0f, %.0f) ligt op het land." % [g["label"], p.x, p.y])
			continue
		var pts: Array = [g["center"]] if g["type"] in ["mark", "mob"] else [g["left"], g["right"]]
		for p: Vector2 in pts:
			var s := lake.land_sdf(p.x, p.y)
			if s > 0.0:
				errors.append("%s: boei op (%.0f, %.0f) ligt op het land." % [g["label"], p.x, p.y])
			elif s > -MIN_WATER_CLEARANCE:
				warnings.append("%s: boei op (%.0f, %.0f) ligt erg dicht bij de kant." % [g["label"], p.x, p.y])


static func _empty_course(path: String, errors: Array) -> Dictionary:
	var errs: Array[String] = []
	for e in errors:
		errs.append(str(e))
	return {
		"path": path,
		"id": path.get_file().get_basename(),
		"name": path.get_file().get_basename(),
		"tier": 99,
		"order": 0,
		"description": "",
		"anchor": Vector2.ZERO,
		"wind": {"from": deg_to_rad(225.0), "speed": 4.5, "seed": 1337, "gusts": true},
		"start": {"pos": Vector2.ZERO, "heading": 0.0},
		"gates": [],
		"obstacles": [],
		"penalties": {"buoy_hit_s": 5.0},
		"stars": {"3": 0.0, "2": 0.0, "1": 0.0},
		"time_limit_s": 900.0,
		"errors": errs,
		"warnings": [] as Array[String],
		"valid": false,
	}
