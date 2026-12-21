class_name LakeData
extends RefCounted
## Kralingse Plas SDF, land-use map, POIs, fetch/shelter textures, and shore/terrain helpers.

const SDF_SIZE := 2400.0
const AMP_N := 128

var sdf_n: int = 384
var sdf_cell: float = 2400.0 / 384.0
var sdf_min: float = -1200.0 + (2400.0 / 384.0) * 0.5
var sdf_grid: PackedFloat32Array = PackedFloat32Array()
var lu_grid: PackedByteArray = PackedByteArray()
var has_lu: bool = false
var poi: Dictionary = {}
var lake_shore: Array[Vector2] = []

var amp_cell: float = SDF_SIZE / float(AMP_N)
var amp_min: float = -1200.0 + (SDF_SIZE / float(AMP_N)) * 0.5
var amp_grid: PackedFloat32Array = PackedFloat32Array()   # 2 floats per cell: [amp, shelter]
var fetch_grid: PackedFloat32Array = PackedFloat32Array() # fetch distance in metres (0..480) for JONSWAP

var sdf_tex: ImageTexture = null
var amp_tex: ImageTexture = null
var sdf_xf: Vector4 = Vector4.ZERO

var start_point: Dictionary = {}
## Oefenplek op open water voor het Manoeuvre-Lab (poi "oefenwater"), anders het vertrekpunt.
var oefen_punt := Vector2.ZERO


func load_from_file(path: String = "res://data/plas.json") -> bool:
	var ok := false
	if FileAccess.file_exists(path):
		var text := FileAccess.get_file_as_string(path)
		var d: Variant = JSON.parse_string(text)
		if d is Dictionary and d.has("sdf") and d.has("n"):
			sdf_n = int(d["n"])
			sdf_cell = SDF_SIZE / float(sdf_n)
			sdf_min = -1200.0 + sdf_cell * 0.5
			var raw_sdf := Marshalls.base64_to_raw(d["sdf"])
			if str(d.get("fmt", "")) == "f32":
				# tools/kaart/maak_plas.py (OpenStreetMap): float32 in meter, direct bruikbaar
				sdf_grid = raw_sdf.to_float32_array()
			else:
				sdf_grid.resize(sdf_n * sdf_n)
				for i in range(sdf_n * sdf_n):
					sdf_grid[i] = float(raw_sdf.decode_s16(i * 2)) / 10.0
			lu_grid = Marshalls.base64_to_raw(d["lu"])
			has_lu = lu_grid.size() >= sdf_n * sdf_n
			poi = d.get("poi", {})
			ok = true

	if not ok:
		sdf_n = 384
		sdf_cell = SDF_SIZE / float(sdf_n)
		sdf_min = -1200.0 + sdf_cell * 0.5
		sdf_grid.resize(sdf_n * sdf_n)
		for j in range(sdf_n):
			for i in range(sdf_n):
				var x := sdf_min + float(i) * sdf_cell
				var z := sdf_min + float(j) * sdf_cell
				sdf_grid[j * sdf_n + i] = Vector2(x / 560.0, z / 620.0).length() * 600.0 - 600.0
		poi = {
			"scout": [-450.0, -100.0],
			"marina": [-450.0, 0.0],
			"pannenkoek": [500.0, -300.0],
			"mills": [[300.0, 650.0], [380.0, 670.0]],
		}

	# Collect shoreline cells
	lake_shore.clear()
	for j in range(1, sdf_n - 1):
		for i in range(1, sdf_n - 1):
			var v := sdf_grid[j * sdf_n + i]
			if v < 0.0 and v > -sdf_cell:
				lake_shore.append(Vector2(sdf_min + float(i) * sdf_cell, sdf_min + float(j) * sdf_cell))

	sdf_xf = Vector4(sdf_min - sdf_cell * 0.5, sdf_min - sdf_cell * 0.5, float(sdf_n) * sdf_cell, 0.0)
	amp_grid.resize(AMP_N * AMP_N * 2)
	fetch_grid.resize(AMP_N * AMP_N)

	# Build SDF GPU texture (RF float32)
	var sdf_img := Image.create_from_data(sdf_n, sdf_n, false, Image.FORMAT_RF, sdf_grid.to_byte_array())
	sdf_tex = ImageTexture.create_from_image(sdf_img)

	# Compute START point (Maasgroep 18 marina on west shore)
	var sx: float
	var sz: float
	if poi.has("kade"):
		# de kaderand voor het gebouw van Maasgroep 18 (Langepad 43), uit OpenStreetMap
		sx = float(poi["kade"][0])
		sz = float(poi["kade"][1])
	else:
		var scout: Array = poi.get("scout", [-450.0, -100.0])
		sx = float(scout[0])
		sz = float(scout[1]) + 60.0
		for _i in range(400):
			if land_sdf(sx, sz) <= 0.0:
				break
			sx += 2.0
	var g := land_grad(sx, sz)
	# vertrekpunt op open water (poi "vertrek", zie tools/kaart/zoek_vertrekpunt.py), anders 46 m uit de kade
	var vx := sx - g.x * 46.0
	var vz := sz - g.y * 46.0
	if poi.has("vertrek"):
		vx = float(poi["vertrek"][0])
		vz = float(poi["vertrek"][1])
	start_point = {
		"x": vx,
		"z": vz,
		"sx": sx,
		"sz": sz,
		"gx": g.x,
		"gz": g.y,
	}
	oefen_punt = Vector2(vx, vz)
	if poi.has("oefenwater"):
		oefen_punt = Vector2(float(poi["oefenwater"][0]), float(poi["oefenwater"][1]))

	return ok


func lu_at(x: float, z: float) -> int:
	if not has_lu:
		return 1
	var i := clampi(roundi((x - sdf_min) / sdf_cell), 0, sdf_n - 1)
	var j := clampi(roundi((z - sdf_min) / sdf_cell), 0, sdf_n - 1)
	return int(lu_grid[j * sdf_n + i])


func land_sdf(x: float, z: float) -> float:
	var fx := (x - sdf_min) / sdf_cell
	var fz := (z - sdf_min) / sdf_cell
	if fx < 0.0 or fz < 0.0 or fx >= float(sdf_n - 1) or fz >= float(sdf_n - 1):
		return 600.0
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := j * sdf_n + i
	var a := lerpf(sdf_grid[k], sdf_grid[k + 1], u)
	var b := lerpf(sdf_grid[k + sdf_n], sdf_grid[k + sdf_n + 1], u)
	return lerpf(a, b, v)


func land_grad(x: float, z: float) -> Vector2:
	const E := 2.0
	var gx := land_sdf(x + E, z) - land_sdf(x - E, z)
	var gz := land_sdf(x, z + E) - land_sdf(x, z - E)
	var l := sqrt(gx * gx + gz * gz)
	if l < 1e-6:
		return Vector2(1.0, 0.0)
	return Vector2(gx / l, gz / l)


func rebuild_fetch(wind_base_from: float) -> void:
	var fx := sin(wind_base_from)
	var fz := -cos(wind_base_from)
	var img := Image.create_empty(AMP_N, AMP_N, false, Image.FORMAT_RGF)
	for j in range(AMP_N):
		for i in range(AMP_N):
			var x := amp_min + float(i) * amp_cell
			var z := amp_min + float(j) * amp_cell
			var f := 0.0
			if land_sdf(x, z) < 5.0:
				while f < 480.0 and land_sdf(x + fx * f, z + fz * f) < 0.0:
					f += 12.0
			var k := (j * AMP_N + i) * 2
			var a := 0.22 + 0.78 * EnvState.smooth_step(0.0, 380.0, f)
			var sh := 0.42 + 0.58 * EnvState.smooth_step(10.0, 170.0, f)
			amp_grid[k] = a
			amp_grid[k + 1] = sh
			fetch_grid[j * AMP_N + i] = maxf(f, 12.0)
			img.set_pixel(i, j, Color(a, sh, 0.0, 1.0))
	if amp_tex == null:
		amp_tex = ImageTexture.create_from_image(img)
	else:
		amp_tex.update(img)


func amp_at(x: float, z: float, channel: int) -> float:
	var fx := clampf((x - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var fz := clampf((z - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := (j * AMP_N + i) * 2 + channel
	var a := lerpf(amp_grid[k], amp_grid[k + 2], u)
	var b := lerpf(amp_grid[k + AMP_N * 2], amp_grid[k + AMP_N * 2 + 2], u)
	return lerpf(a, b, v)


func fetch_at(x: float, z: float) -> float:
	var fx := clampf((x - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var fz := clampf((z - amp_min) / amp_cell, 0.0, float(AMP_N) - 1.001)
	var i := int(floorf(fx))
	var j := int(floorf(fz))
	var u := fx - float(i)
	var v := fz - float(j)
	var k := j * AMP_N + i
	var a := lerpf(fetch_grid[k], fetch_grid[k + 1], u)
	var b := lerpf(fetch_grid[k + AMP_N], fetch_grid[k + AMP_N + 1], u)
	return lerpf(a, b, v)


func amp_scale(x: float, z: float) -> float:
	return clampf(-land_sdf(x, z) / 14.0, 0.15, 1.0) * amp_at(x, z, 0)


func shelter_at(x: float, z: float) -> float:
	return amp_at(x, z, 1)


func ground_h(x: float, z: float, s: float) -> float:
	if s < 0.0:
		return maxf(-2.6, 0.12 + s * 0.11)
	var extra := 0.0
	if s > 14.0:
		extra = (EnvState.fbm2(x / 90.0, z / 90.0) - 0.5) * 1.1 * EnvState.smooth_step(14.0, 60.0, s)
	return 0.12 + minf(s, 14.0) * 0.045 + extra


func is_beach(x: float, z: float, s: float) -> bool:
	return s < 60.0 and lu_at(x, z) == 5


func is_city(x: float, z: float, s: float) -> bool:
	return lu_at(x, z) == 3 and s > 15.0


func is_villa(x: float, z: float, s: float) -> bool:
	return is_city(x, z, s) and s < 220.0


func forest_dens(x: float, z: float) -> float:
	var l := lu_at(x, z)
	if l == 1:
		return 0.75 + 0.25 * EnvState.vnoise(x / 40.0, z / 40.0)
	if l == 2:
		return 0.05
	if l == 4:
		return 0.0
	return 0.04


func place_on_land(x: float, z: float, min_s: float) -> Vector2:
	var px := x
	var pz := z
	for _i in range(60):
		if land_sdf(px, pz) >= min_s:
			break
		var g := land_grad(px, pz)
		px += g.x * 3.0
		pz += g.y * 3.0
	return Vector2(px, pz)
