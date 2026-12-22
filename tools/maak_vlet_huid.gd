extends SceneTree
## Maakt data/vlet_huid.json: punten en normalen op de buitenkant van de vlet, per onderdeel en per 10 cm. Het schadesysteem
## legt schrammen en deuken hierop, zodat speler en server zonder 3D-model op precies dezelfde plek uitkomen.
## Run na een wijziging van data/lelievlet.json: godot --headless --path . --script res://tools/maak_vlet_huid.gd

const HOOGTES := {"vhull": 5, "Berghout": 1, "Dolboord": 1}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var g: Node3D = BoatBuilder.new(BootType.model("vlet"), Vector3.UP).build_lelievlet({"crew": false, "opgedoekt": true})["group"]
	var uit := {"stap": 0.1, "van": -2.6}
	for naam: String in HOOGTES:
		var mi := g.find_child(naam, true, false) as MeshInstance3D
		var a := RompVorm.lees(mi.mesh, 0)
		var net := TriangleMesh.new()
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var f := PackedVector3Array()
		for i: int in a[Mesh.ARRAY_INDEX]:
			f.append(v[i])
		net.create_from_faces(f)
		var rijen := []
		for i in 53:
			var x: float = uit["van"] + i * uit["stap"]
			var y0 := INF
			var y1 := -INF
			for q in v:
				if absf(q.x - x) < 0.13 and q.z > 0.0:
					y0 = minf(y0, q.y)
					y1 = maxf(y1, q.y)
			if naam == "vhull":      # vanaf net onder de waterlijn tot vlak onder het dolboord
				y0 = 0.02
				y1 -= 0.05
			var rij := []
			for k: int in HOOGTES[naam]:
				var y: float = (y0 + y1) * 0.5 if HOOGTES[naam] == 1 else lerpf(y0 + 0.03, y1 - 0.05, k / float(HOOGTES[naam] - 1))
				var h := net.intersect_ray(Vector3(x, y, 2.0), Vector3(0, 0, -1))
				if h.is_empty() or (h["position"] as Vector3).z < 0.03:
					continue
				var p: Vector3 = h["position"]
				var n: Vector3 = h["normal"]
				if n.z < 0.0:
					n = -n
				rij.append([snappedf(p.y, 0.001), snappedf(p.z, 0.001), snappedf(n.x, 0.001), snappedf(n.y, 0.001), snappedf(n.z, 0.001)])
			rijen.append(rij)
		uit[BootSchade.ZONES[naam]] = rijen
		print(naam, ": ", rijen.filter(func(r: Array) -> bool: return r.is_empty()).size(), " lege rijen, midden ", rijen[26])
	g.free()
	FileAccess.open("res://data/vlet_huid.json", FileAccess.WRITE).store_string(JSON.stringify(uit))
	quit()
