extends SceneTree
## Schrijft de rusthouding van Joe (plek van elk bot) naar <werkmap>/joe.json, voor 2_maak.py.
## Run: godot --headless --path . --script res://tools/personen/bewegingen/rust.gd -- <werkmap>


func _initialize() -> void:
	var joe: Node = load("res://assets/personen/joe/joe.gltf").instantiate()
	var skelet: Skeleton3D = joe.find_children("*", "Skeleton3D", true, false)[0]
	var plekken := {}
	for i in skelet.get_bone_count():
		var o := skelet.get_bone_global_rest(i).origin
		plekken[skelet.get_bone_name(i)] = [o.x, o.y, o.z]
	FileAccess.open(OS.get_cmdline_user_args()[0] + "/joe.json", FileAccess.WRITE).store_string(JSON.stringify(plekken))
	joe.free()
	quit()
