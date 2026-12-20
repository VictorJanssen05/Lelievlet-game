extends SceneTree
## Writes the boat materials (BoatMaterials.build) to res://materials/<naam>.tres.
## Existing files are kept (they may have been tweaked in the editor); --force overwrites them.
##   godot --headless --path . --script res://tools/make_materials.gd [-- --force]

func _init() -> void:
	var force := OS.get_cmdline_user_args().has("--force")
	DirAccess.make_dir_recursive_absolute("res://materials/textures")
	for naam: String in BoatMaterials.alle_namen():
		var pad := "res://materials/%s.tres" % naam
		if ResourceLoader.exists(pad) and not force:
			print("blijft: ", pad)
			continue
		var m := BoatMaterials.build(naam)
		var err := ResourceSaver.save(m, pad)
		print("geschreven: ", pad, " (", error_string(err), ")")
	quit()
