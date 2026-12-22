extends SceneTree
## Maakt data/vlet_dek.json en data/schouw_dek.json: hoe hoog je staat op elke plek in de boot, gemeten aan het 3D-model (romp en beslag).
## Opnieuw draaien als het model verandert: godot --headless --path . --script res://tools/maak_vlet_dek.gd

const TOP := 0.80      # m: alles daarboven (stag, vallen) is geen vloer
const DIEP := -13      # cm: de smalle sleuf van de zwaardkast en de hoeken bij de kiel tellen als gewone vloer


func _initialize() -> void:
	_maak(BootType.VLET, BoatBuilder.vis_model())
	_maak(BootType.SCHOUW, BootType.model(BootType.SCHOUW))
	quit()


func _maak(soort: String, vm: ModelData) -> void:
	var ruw := {}
	for deel: String in ["vhull", "vfit", "vrand"]:
		if not vm.parts_by_name.has(deel):      # het losse boord van de schouw
			continue
		var sf := vm.get_part_surfaces(deel, Vector3.ZERO, BoatBuilder.VIS_NERF.get(deel, {}))
		_meet(ruw, (sf["mesh"] as ArrayMesh).get_faces())
		for k: String in sf["trim"]:
			_meet(ruw, (sf["trim"][k] as ArrayMesh).get_faces())
	# mediaan van de buren: katrollen, ogen en andere kleine dingen zijn geen vloer
	var h := []
	for ix in VletDek.NX:
		for iz in VletDek.NZ:
			if not ruw.has(Vector2i(ix, iz)):
				# een gaatje midden in de boot (de zwaardkast) is ook vloer
				var dicht := ruw.has(Vector2i(ix, iz - 1)) and ruw.has(Vector2i(ix, iz + 1))
				h.append(DIEP if dicht else VletDek.LEEG)
				continue
			var buren := []
			for dx in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					if ruw.has(Vector2i(ix + dx, iz + dz)):
						buren.append(ruw[Vector2i(ix + dx, iz + dz)])
			buren.sort()
			h.append(maxi(DIEP, roundi(float(buren[buren.size() / 2]) * 100.0)))
	var f := FileAccess.open(BootType.van(soort)["dek"], FileAccess.WRITE)
	f.store_string(JSON.stringify({"h": h}))
	print(soort, " klaar: ", ruw.size(), " vakjes")


func _meet(ruw: Dictionary, t: PackedVector3Array) -> void:
	for i in range(0, t.size(), 3):
		var a := t[i]; var b := t[i + 1]; var c := t[i + 2]
		var d := (b.x - a.x) * (c.z - a.z) - (b.z - a.z) * (c.x - a.x)
		if absf(d) < 1e-9:
			continue
		for ix in range(maxi(0, ceili((minf(a.x, minf(b.x, c.x)) - VletDek.X0) / VletDek.CEL)), mini(VletDek.NX, floori((maxf(a.x, maxf(b.x, c.x)) - VletDek.X0) / VletDek.CEL) + 1)):
			for iz in range(maxi(0, ceili((minf(a.z, minf(b.z, c.z)) - VletDek.Z0) / VletDek.CEL)), mini(VletDek.NZ, floori((maxf(a.z, maxf(b.z, c.z)) - VletDek.Z0) / VletDek.CEL) + 1)):
				var px := VletDek.X0 + ix * VletDek.CEL - a.x
				var pz := VletDek.Z0 + iz * VletDek.CEL - a.z
				var u := (px * (c.z - a.z) - pz * (c.x - a.x)) / d
				var v := ((b.x - a.x) * pz - (b.z - a.z) * px) / d
				if u < 0.0 or v < 0.0 or u + v > 1.0:
					continue
				var y := a.y + u * (b.y - a.y) + v * (c.y - a.y)
				var k := Vector2i(ix, iz)
				if y < TOP and y > float(ruw.get(k, -INF)):
					ruw[k] = y
