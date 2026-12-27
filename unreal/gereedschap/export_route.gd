extends SceneTree
# godot --headless --path . --script res://unreal/gereedschap/export_route.gd
# De vaarroute naar de Coolhaven voor de zeilkern: oever, sluizen en bruggen, naar Bron/route.json en Bron/route.bin.
# Waar je tegenaan vaart (kades, steigers, pijlers) staat bij de obstakels in scene.json (delen=haven). De modellen langs de route haalt export.gd op (delen=route).
const UIT := "res://unreal/LelievletUnreal/Bron/"
const Meet = preload("meet_route.gd")

func _initialize():
	var lake := LakeData.new()
	lake.load_from_file()
	var r := {"x0": Vaarroute.kop["x0"], "z0": Vaarroute.kop["z0"], "cel": Vaarroute.kop["cel"], "nx": Vaarroute.kop["nx"], "nz": Vaarroute.kop["nz"], "golf": Vaarroute.kop["golf"],
		"cellen": Vaarroute.cellen.size() / 4, "sluizen": [], "bruggen": [], "geul": _geul(lake), "lijn": Vaarroute.route["lijn"]}
	for s: Dictionary in Vaarroute.sluizen:
		r["sluizen"].append({"naam": s["naam"], "a": _p(s["a"]), "b": _p(s["b"]), "half": s["half"]})
	for b: Dictionary in Vaarroute.bruggen:
		r["bruggen"].append({"onder": b["onder"], "boven": b["boven"], "vlak": Array(b["vlak"]).map(_p), "rand": (b["rand"] as Array).map(func(l): return _p(l[0]) + _p(l[1]))})
	var f := FileAccess.open(UIT + "route.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(r, "", true, true))
	f.close()
	f = FileAccess.open(UIT + "route.bin", FileAccess.WRITE)
	f.store_buffer(Vaarroute.sdf.to_byte_array())
	f.store_buffer(Vaarroute.cellen.to_byte_array())
	f.close()
	Meet.new().meet(lake)
	print("route: %d bruggen, %d vakjes van de plas uitgegraven" % [r["bruggen"].size(), r["geul"].size()])
	quit()

func _p(v: Vector2) -> Array: return [v.x, v.y]

## De vakjes van de plas die dieper zijn dan in plas.json: de kolk en de vaargeul ervoor.
func _geul(lake: LakeData) -> Array:
	var ruw := Marshalls.base64_to_raw(JSON.parse_string(FileAccess.get_file_as_string("res://data/plas.json"))["sdf"]).to_float32_array()
	var uit := []
	for i in ruw.size():
		if ruw[i] != lake.sdf_grid[i]: uit.append([i, lake.sdf_grid[i]])
	return uit
