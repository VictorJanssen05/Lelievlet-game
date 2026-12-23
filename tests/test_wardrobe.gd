extends SceneTree
## Headless test voor "Jouw zeiler" (scripts/ui/wardrobe.gd + SailorStore): knop in het hoofdmenu, keuzes veranderen
## de zeiler, Terug, opslaan en weer inlezen, kapot bestand -> standaarduiterlijk.
## Run: godot --headless --path . --script res://tests/test_wardrobe.gd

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


func _find(n: Node, name: String) -> Node:
	if n.name == name:
		return n
	for c in n.get_children():
		var r := _find(c, name)
		if r != null:
			return r
	return null


func _run() -> void:
	print("=== Jouw zeiler ===")
	var backup := FileAccess.get_file_as_string(SailorStore.PATH) if SailorStore.has_saved() else ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SailorStore.PATH))
	change_scene_to_file("res://scenes/menus/main_menu.tscn")
	await _wait(3)
	var found := false
	for b in current_scene.find_children("*", "Button", true, false):
		found = found or (b as Button).text == "Jouw zeiler"
	_assert(found, "hoofdmenu heeft de knop 'Jouw zeiler'")
	change_scene_to_file("res://scenes/menus/wardrobe.tscn")
	await _wait(4)
	var w: Node = current_scene
	_assert(w.sailor is Sailor, "scherm met 3D-zeiler laadt")
	(_find(w, "tab_haar") as Button).pressed.emit()
	await _wait(2)
	(_find(w, "hairCol_4") as Button).pressed.emit()
	await _wait(2)
	_assert(w.sailor.look["hairCol"] == 4, "haarkleur kiezen verandert de zeiler")
	(_find(w, "tab_kleding") as Button).pressed.emit()
	await _wait(2)
	(_find(w, "jacket_2") as Button).pressed.emit()
	await _wait(2)
	_assert(w.sailor.look["jacket"] == 2, "ander shirt")
	_assert(_find(w, "tab_hoofd") == null and _find(w, "tab_scouting") == null and _find(w, "hair_0") == null, "geen keuzes die op het model niets doen")
	(_find(w, "undo") as Button).pressed.emit()
	await _wait(2)
	_assert(w.sailor.look["jacket"] == 0 and w.sailor.look["hairCol"] == 4, "Terug zet één stap terug")
	_assert(SailorStore.has_saved() and SailorStore.load_look()["hairCol"] == 4, "keuze is bewaard en weer in te lezen")
	var f := FileAccess.open(SailorStore.PATH, FileAccess.WRITE)
	f.store_string("{kapot")
	f = null
	_assert(SailorStore.load_look() == Sailor.clean_look({}), "kapot bestand -> standaarduiterlijk")
	if backup != "":
		var g := FileAccess.open(SailorStore.PATH, FileAccess.WRITE)
		g.store_string(backup)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SailorStore.PATH))
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
