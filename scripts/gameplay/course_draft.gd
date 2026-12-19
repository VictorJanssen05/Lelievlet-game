class_name CourseDraft
extends RefCounted
## Parkoers-editor (admin-modus) — het parkoers dat je aan het bouwen bent, als bewerkbare lijst punten.
## Puur data: geen nodes. De editor (CourseEditor) klikt punten erin; to_raw() geeft precies het JSON-formaat
## van data/courses/README.md, zodat CourseLoader het kan controleren, testvaren en opslaan.
## Posities staan in wereld-XZ (Vector2(x, z)); in de JSON worden ze relatief aan het anker (startpunt) bewaard.

## Hoe snel we rekenen dat een lelievlet gemiddeld vaart voor de automatische sterrentijden (m/s, 3 Bft halve wind ~1,7).
const EST_SPEED := 1.6
const USER_DIR := "user://courses"
const RES_DIR := "res://data/courses"

var id: String = "EIGEN-01"
var name: String = "Mijn parkoers"
var description: String = ""
var tier: int = 9
var order: int = 0
var wind_from_deg: float = 225.0
var bft: int = 3
var anchor: Vector2 = Vector2.ZERO          # wereldpositie van het anker ("start" = steiger Maasgroep 18)
var start_pos: Vector2 = Vector2.ZERO        # bootpositie (wereld)
var start_heading_deg: float = 125.0
## Punten in volgorde: {"type": "start"|"gate"|"mark"|"finish", "pos": Vector2, "width": m, "rounding": "port"|"starboard",
## "heading_deg": optioneel (anders richting vanaf het vorige punt), "label": optioneel}
var points: Array = []
var buoy_hit_s: float = 5.0
var auto_stars: bool = true
var stars: Dictionary = {"3": 0.0, "2": 0.0, "1": 0.0}
var time_limit_s: float = 600.0


func _init(anchor_pos: Vector2 = Vector2.ZERO) -> void:
	anchor = anchor_pos
	start_pos = anchor_pos


## Zet een nieuw punt neer. Startlijn komt altijd vooraan (vervangt een bestaande), finish altijd achteraan;
## andere punten komen ná `after` (index) of vóór de finish. Geeft de index van het nieuwe punt terug.
func add_point(kind: String, pos: Vector2, after: int = -1) -> int:
	var p := {"type": kind, "pos": pos, "width": default_width(kind)}
	if kind == "mark":
		p["rounding"] = "port"
	if kind == "start":
		if not points.is_empty() and points[0]["type"] == "start":
			points[0]["pos"] = pos
			return 0
		points.insert(0, p)
		return 0
	if kind == "finish":
		if not points.is_empty() and points[-1]["type"] == "finish":
			points[-1]["pos"] = pos
			return points.size() - 1
		points.append(p)
		return points.size() - 1
	var idx := points.size()
	if after >= 0 and after < points.size():
		idx = after + 1
	if idx < points.size() and points[idx - 1]["type"] == "finish":
		idx -= 1
	if not points.is_empty() and points[-1]["type"] == "finish":
		idx = mini(idx, points.size() - 1)
	if idx == 0 and not points.is_empty() and points[0]["type"] == "start":
		idx = 1
	points.insert(idx, p)
	return idx


func remove_point(i: int) -> void:
	if i >= 0 and i < points.size():
		points.remove_at(i)


func move_point(i: int, pos: Vector2) -> void:
	if i >= 0 and i < points.size():
		points[i]["pos"] = pos


## Dichtstbijzijnde punt binnen `max_dist` meter (boeien van een poortje tellen ook), of -1.
func pick(pos: Vector2, max_dist: float = 10.0) -> int:
	var best := -1
	var best_d := max_dist
	var course := _geom()
	var gates: Array = course["gates"]
	for i in range(points.size()):
		var cands: Array = [points[i]["pos"]]
		if i < gates.size() and gates[i].has("left"):
			cands.append(gates[i]["left"])
			cands.append(gates[i]["right"])
		for c: Vector2 in cands:
			var d := pos.distance_to(c)
			if d < best_d:
				best_d = d
				best = i
	return best


func set_width(i: int, w: float) -> void:
	if i >= 0 and i < points.size():
		points[i]["width"] = clampf(w, 6.0, 60.0)


## Draai een poortje (graden, + = met de klok mee). Zet een vaste richting i.p.v. "vanaf het vorige punt".
func rotate_point(i: int, delta_deg: float) -> void:
	if i < 0 or i >= points.size() or points[i]["type"] == "mark":
		return
	var cur: float
	if points[i].has("heading_deg"):
		cur = float(points[i]["heading_deg"])
	else:
		var course := _geom()
		cur = rad_to_deg(CourseLoader.dir_to_compass(course["gates"][i]["dir"]))
	points[i]["heading_deg"] = fposmod(round(cur + delta_deg), 360.0)


## Terug naar automatische richting (vanaf het vorige punt).
func clear_heading(i: int) -> void:
	if i >= 0 and i < points.size():
		points[i].erase("heading_deg")


func toggle_rounding(i: int) -> void:
	if i >= 0 and i < points.size() and points[i]["type"] == "mark":
		points[i]["rounding"] = "starboard" if points[i]["rounding"] == "port" else "port"


## Sterrentijden uit de lengte van de ideale lijn (startlijn → finish) + 8 s per boeironding.
func estimate_stars() -> Dictionary:
	var course := _geom()
	var length := CourseLoader.route_length(course)
	var gates: Array = course["gates"]
	if not gates.is_empty() and gates[0]["type"] == "start":
		length -= start_pos.distance_to(gates[0]["center"])
	var marks := 0
	for p in points:
		if p["type"] == "mark":
			marks += 1
	var base := length / EST_SPEED + 8.0 * marks
	var s3 := ceilf(maxf(base, 20.0) / 5.0) * 5.0
	return {"3": s3, "2": ceilf(s3 * 1.3 / 5.0) * 5.0, "1": ceilf(s3 * 2.2 / 5.0) * 5.0}


## Het parkoers in het JSON-formaat van data/courses/README.md (posities x/z relatief aan het anker, 0,1 m).
func to_raw() -> Dictionary:
	var st := auto_star_values()
	var gates: Array = []
	for p in points:
		var rel: Vector2 = p["pos"] - anchor
		var g := {"type": p["type"], "x": snappedf(rel.x, 0.1), "z": snappedf(rel.y, 0.1)}
		if p["type"] == "mark":
			g["rounding"] = p.get("rounding", "port")
		else:
			g["width"] = snappedf(float(p["width"]), 0.5)
		if p.has("heading_deg"):
			g["heading_deg"] = float(p["heading_deg"])
		if str(p.get("label", "")) != "":
			g["label"] = p["label"]
		gates.append(g)
	var sp := start_pos - anchor
	return {
		"id": id,
		"name": name,
		"tier": tier,
		"order": order,
		"description": description,
		"anchor": {"x": snappedf(anchor.x, 0.1), "z": snappedf(anchor.y, 0.1)},
		"wind": {"from_deg": fposmod(round(wind_from_deg), 360.0), "bft": bft, "seed": 1337},
		"start": {"x": snappedf(sp.x, 0.1), "z": snappedf(sp.y, 0.1), "heading_deg": fposmod(round(start_heading_deg), 360.0)},
		"gates": gates,
		"penalties": {"buoy_hit_s": buoy_hit_s},
		"stars": {"3": st["3"], "2": st["2"], "1": st["1"]},
		"time_limit_s": maxf(time_limit_s, float(st["1"])),
		"made_with": "editor",
	}


func auto_star_values() -> Dictionary:
	return estimate_stars() if auto_stars else stars


## Genormaliseerd parkoers (zoals CourseLoader het geeft), met controle tegen het meer als `lake` gegeven is.
func to_course(lake: LakeData = null) -> Dictionary:
	return CourseLoader.parse(to_raw(), lake)


## Alleen de geometrie (zonder sterren te schatten), voor pick/draaien/sterren-schatting.
func _geom() -> Dictionary:
	return CourseLoader.parse(to_raw_no_stars(), null)


func to_raw_no_stars() -> Dictionary:
	var a := auto_stars
	auto_stars = false
	var saved := stars
	stars = {"3": 1.0, "2": 2.0, "1": 3.0}
	var raw := to_raw()
	stars = saved
	auto_stars = a
	return raw


## Laadt een bestaand (genormaliseerd) parkoers in de editor, zodat je het kunt aanpassen.
func load_course(c: Dictionary) -> void:
	id = str(c["id"])
	name = str(c["name"])
	description = str(c["description"])
	tier = int(c["tier"])
	order = int(c["order"])
	anchor = c["anchor"]
	wind_from_deg = rad_to_deg(float(c["wind"]["from"]))
	bft = _bft_for(float(c["wind"]["speed"]))
	start_pos = c["start"]["pos"]
	start_heading_deg = rad_to_deg(float(c["start"]["heading"]))
	buoy_hit_s = float(c["penalties"]["buoy_hit_s"])
	stars = (c["stars"] as Dictionary).duplicate()
	auto_stars = false
	time_limit_s = float(c["time_limit_s"])
	points.clear()
	var prev: Vector2 = start_pos
	for g: Dictionary in c["gates"]:
		var p := {"type": g["type"], "pos": g["center"], "width": float(g["width"])}
		if g["type"] == "mark":
			p["rounding"] = g["rounding"]
		else:
			# Alleen een vaste richting bewaren als die afwijkt van "vanaf het vorige punt".
			var auto_dir := (g["center"] - prev).normalized() as Vector2
			if auto_dir.dot(g["dir"]) < 0.9995:
				p["heading_deg"] = snappedf(rad_to_deg(CourseLoader.dir_to_compass(g["dir"])), 0.5)
		var default_label := ""
		match g["type"]:
			"start": default_label = "Startlijn"
			"finish": default_label = "Finish"
			"mark": default_label = "Boei"
		if not str(g["label"]).begins_with("Poortje ") and str(g["label"]) != default_label:
			p["label"] = g["label"]
		points.append(p)
		prev = g["center"]


## Bestandsnaam bij de id: "EIGEN-01" → "eigen_01.json".
func file_name() -> String:
	var s := id.to_lower()
	var out := ""
	for ch in s:
		out += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else "_"
	return out + ".json"


## Slaat op in `dir_path` (maakt de map aan). Geeft het volledige pad terug, of "" bij een fout.
func save(dir_path: String) -> String:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir_path) if dir_path.begins_with("user://") or dir_path.begins_with("res://") else dir_path)
	var path := dir_path.path_join(file_name())
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(to_raw(), "\t", false))
	f.close()
	return path


static func default_width(kind: String) -> float:
	match kind:
		"start": return CourseLoader.DEFAULT_START_WIDTH
		"finish": return 24.0
		"mark": return 0.0
	return CourseLoader.DEFAULT_GATE_WIDTH


static func _bft_for(speed: float) -> int:
	var best := 3
	for b in CourseLoader.BFT_TO_MS:
		if absf(float(CourseLoader.BFT_TO_MS[b]) - speed) < absf(float(CourseLoader.BFT_TO_MS[best]) - speed):
			best = int(b)
	return best
