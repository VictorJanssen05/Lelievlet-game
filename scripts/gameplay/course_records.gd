class_name CourseRecords
extends RefCounted
## WP-3.1 — Bewaart per parkoers de beste nettotijd en het hoogste aantal sterren (lokaal, user://).
## Tijdelijk en bewust simpel: Fase 6 (profielen & scorebord) vervangt dit door per-speler opslag.

const DEFAULT_PATH := "user://course_records.json"

var path: String
var data: Dictionary = {}   # id -> {"best_net": s, "stars": n, "runs": n}


func _init(file_path: String = DEFAULT_PATH) -> void:
	path = file_path
	load_records()


func load_records() -> void:
	data = {}
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) == TYPE_DICTIONARY:
		data = parsed


func get_record(course_id: String) -> Dictionary:
	return data.get(course_id, {})


## Verwerkt een eindscore (Scoring.evaluate). Geeft true terug als het een nieuw persoonlijk record is.
func submit(score: Dictionary) -> bool:
	var id := str(score["course_id"])
	var rec: Dictionary = data.get(id, {"best_net": -1.0, "stars": 0, "runs": 0})
	rec["runs"] = int(rec.get("runs", 0)) + 1
	var is_record := false
	if bool(score["finished"]):
		var best := float(rec.get("best_net", -1.0))
		if best < 0.0 or float(score["net"]) < best:
			rec["best_net"] = float(score["net"])
			is_record = true
		rec["stars"] = maxi(int(rec.get("stars", 0)), int(score["stars"]))
	data[id] = rec
	save_records()
	return is_record


func save_records() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("CourseRecords: kan %s niet schrijven" % path)
		return
	f.store_string(JSON.stringify(data, "\t"))
