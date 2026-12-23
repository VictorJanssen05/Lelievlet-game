class_name SailorStore
extends RefCounted
## Your own sailor's look and name, kept on this computer (user://jouw_zeiler.json). Broken or old files are repaired
## by Sailor.clean_look(). Used by the "Jouw zeiler" screen, the helmsman of your boat and the walking sailor.

const PATH := "user://jouw_zeiler.json"


static func has_saved() -> bool:
	return FileAccess.file_exists(PATH)


static func _read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return d if d is Dictionary else {}


static func load_look() -> Dictionary:
	var d := _read()
	return Sailor.clean_look(d.get("look", {}))


static func load_name() -> String:
	return str(_read().get("name", ""))


static func save(look: Dictionary, name: String = "") -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"look": Sailor.clean_look(look), "name": name.strip_edges().left(14)}))
