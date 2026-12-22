class_name MeshLod
extends RefCounted
## Versimpelde versies (LOD's) voor meshes die het spel zelf bouwt. Godot maakt die alleen vanzelf bij
## geïmporteerde modellen; zonder LOD tekent een vlet op 300 m nog steeds al zijn 170.000 driehoeken.
## Dichtbij verandert er niets: Godot kiest pas een lichtere versie als het verschil kleiner is dan een pixel.

const MIN_DRIEHOEKEN := 400


## Zelfde mesh (oppervlakken in dezelfde volgorde, zelfde materialen) met LOD's erin.
static func maak(bron: ArrayMesh) -> ArrayMesh:
	if bron == null or DisplayServer.get_name() == "headless":
		return bron      # tests en de server tekenen niets
	return bouw(bron)


static func bouw(bron: ArrayMesh) -> ArrayMesh:
	var tel := 0
	for s in range(bron.get_surface_count()):
		if bron.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			return bron
		tel += maxi(bron.surface_get_array_index_len(s), bron.surface_get_array_len(s)) / 3
	if tel < MIN_DRIEHOEKEN:
		return bron
	var im := ImporterMesh.new()
	for s in range(bron.get_surface_count()):
		var arr := bron.surface_get_arrays(s)
		if arr[Mesh.ARRAY_INDEX] == null or (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			var st := SurfaceTool.new()
			st.create_from_arrays(arr)
			st.index()
			arr = st.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, bron.surface_get_material(s), bron.surface_get_name(s))
	im.generate_lods(60.0, 25.0, [])
	var uit := im.get_mesh()
	uit.resource_name = bron.resource_name
	return uit
