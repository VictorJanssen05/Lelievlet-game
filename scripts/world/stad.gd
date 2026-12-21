class_name Stad
extends Node3D
## De echte gebouwen rond de Kralingse Plas en de Rotterdamse skyline, als blokken.
## Gemaakt door tools/kaart/maak_stad.py uit 3D Rotterdam (LOD1, binnen 2 km) en 3D BAG LoD1.3
## (gebouwen hoger dan 25 m tot 7 km). Alleen uiterlijk: geen botsingen.

const BESTAND := "res://data/stad.json"
const LAAG_ZICHT := 2600.0     # tegels met alleen lage gebouwen verdwijnen verder weg in de nevel

var panden := 0
var tegels := 0


static func beschikbaar() -> bool:
	return FileAccess.file_exists(BESTAND)


func bouw() -> void:
	name = "Stad"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(BESTAND))
	if not d is Dictionary:
		push_warning("Stad: %s niet te lezen" % BESTAND)
		return
	panden = int(d.get("panden", 0))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/terrein/stad.gdshader")
	var vlag := Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	for t: Dictionary in d.get("tegels", []):
		var pos: PackedVector3Array = bytes_to_var(Marshalls.base64_to_raw(t["pos"]))
		var kleur: PackedByteArray = bytes_to_var(Marshalls.base64_to_raw(t["kleur"]))
		var idx: PackedInt32Array = bytes_to_var(Marshalls.base64_to_raw(t["idx"]))
		if pos.is_empty() or idx.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pos
		arr[Mesh.ARRAY_CUSTOM0] = kleur
		arr[Mesh.ARRAY_INDEX] = idx
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, vlag)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var midden := Vector2(float(t["x"]), float(t["z"]))
		if float(t.get("h", 0.0)) < 30.0 and midden.length() < 2200.0:
			mi.visibility_range_end = LAAG_ZICHT
			mi.visibility_range_end_margin = 150.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		add_child(mi)
		tegels += 1
