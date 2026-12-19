class_name ModelData
extends RefCounted
## Decodes data/lelievlet.json (base64 binary STL mesh pack + 58 hull stations).

var loaded: bool = false
var raw_buf: PackedByteArray = PackedByteArray()
var data_base: int = 0
var meta: Dictionary = {}
var parts_by_name: Dictionary = {}
var _mesh_cache: Dictionary = {}

## Rich AAA marine sRGB colors for Scouting Lelievlet nr. 95
static var COL_BROWN := Color(0.34, 0.17, 0.08)
static var COL_HULL := Color(0.36, 0.045, 0.075)
static var COL_STRIPE := Color(0.98, 0.72, 0.08)
static var COL_BEIGE := Color(0.74, 0.54, 0.30)
static var COL_RAIL := Color(0.56, 0.30, 0.12)
static var COL_WOOD := Color(0.64, 0.40, 0.18)
static var COL_DARK := Color(0.24, 0.06, 0.07)
static var COL_SAIL := Color.html("#882118")

var hl: float = 5.65
var xs: float = -2.8


func load_from_file(path: String = "res://data/lelievlet.json") -> bool:
	if not FileAccess.file_exists(path):
		push_warning("ModelData: file not found: %s" % path)
		return false
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary) or not parsed.has("b64"):
		push_warning("ModelData: invalid JSON format")
		return false
	raw_buf = Marshalls.base64_to_raw(parsed["b64"])
	if raw_buf.size() < 8:
		return false
	var header_len: int = raw_buf.decode_u32(0)
	data_base = 4 + header_len
	var meta_str := raw_buf.slice(4, data_base).get_string_from_utf8()
	var meta_parsed: Variant = JSON.parse_string(meta_str)
	if not (meta_parsed is Dictionary):
		return false
	meta = meta_parsed
	parts_by_name.clear()
	for p in meta.get("parts", []):
		parts_by_name[p["name"]] = p
	hl = 5.65
	xs = -2.8
	loaded = true
	return true


func st_at(x: float, k: int) -> float:
	if not loaded:
		return 0.0
	var a: Array = meta["stations"]
	if x <= a[0][0]:
		return float(a[0][k])
	var last_i := a.size() - 1
	if x >= a[last_i][0]:
		return float(a[last_i][k])
	var i := 0
	while i < last_i - 1 and float(a[i + 1][0]) < x:
		i += 1
	var u := (x - float(a[i][0])) / (float(a[i + 1][0]) - float(a[i][0]))
	return lerpf(float(a[i][k]), float(a[i + 1][k]), u)


func hull_hb(t: float) -> float:
	if loaded:
		return st_at(xs + t * hl, 1)
	return 0.86 * pow(sin(PI * (0.14 + 0.86 * t)), 0.75)


func hull_ys(t: float) -> float:
	if loaded:
		return st_at(xs + t * hl, 2)
	return 0.40 + 0.22 * pow(maxf(0.0, t - 0.55) / 0.45, 1.8) + 0.08 * pow(maxf(0.0, 0.3 - t) / 0.3, 2.0)


func hull_yb(t: float) -> float:
	if loaded:
		return st_at(xs + t * hl, 3)
	return -0.24 + 0.36 * pow(maxf(0.0, t - 0.62) / 0.38, 2.0) + 0.05 * pow(maxf(0.0, 0.2 - t) / 0.2, 2.0)


func get_hull_buoyancy_points() -> Array:
	var pts: Array = []
	if loaded and meta.has("stations"):
		for x in [-2.1, -1.15, -0.2, 0.75, 1.7]:
			var hb := st_at(x, 1)
			var yc := maxf(st_at(x, 3), -0.26)
			var ys := st_at(x, 4)
			for zf in [-1, 0, 1]:
				var y_pt := (ys + 0.02) if zf != 0 else yc
				var a_pt := (0.46 if zf != 0 else 0.6) * (0.6 if x > 1.5 else 1.0) * minf(1.0, hb / 0.85)
				pts.append({"p": Vector3(x, y_pt, float(zf) * hb * 0.7), "a": a_pt})
	else:
		for x in [-2.15, -1.1, 0.0, 1.1, 2.05]:
			for z in [-0.62, 0.0, 0.62]:
				var rocker := 0.14 * pow(x / 2.3, 2.0) + (0.06 if x > 1.5 else 0.0)
				var narrow := 0.6 if x > 1.5 else (0.85 if x < -1.9 else 1.0)
				var a_pt := (0.62 if z == 0.0 else 0.4) * (0.6 if x > 1.5 else 1.0)
				pts.append({"p": Vector3(x, -0.24 + rocker + absf(z) * 0.05, z * narrow), "a": a_pt})
	return pts


func get_part_mesh(part_name: String, pivot_offset: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var cache_key := "%s_%s" % [part_name, str(pivot_offset)]
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]
	if not parts_by_name.has(part_name):
		return null
	var p: Dictionary = parts_by_name[part_name]
	var n: int = int(p["n"])
	var f: int = int(p["f"])
	var lo: Array = p["lo"]
	var hi: Array = p["hi"]
	var off: Array = p["off"]
	var is_big: bool = bool(p.get("big", false))

	var pos_off := data_base + int(off[0])
	var nor_off := data_base + int(off[1])
	var col_off := data_base + int(off[2])
	var idx_off := data_base + int(off[3])

	var sx := (float(hi[0]) - float(lo[0])) / 65535.0
	var sy := (float(hi[1]) - float(lo[1])) / 65535.0
	var sz := (float(hi[2]) - float(lo[2])) / 65535.0
	var lx := float(lo[0]) - pivot_offset.x
	var ly := float(lo[1]) - pivot_offset.y
	var lz := float(lo[2]) - pivot_offset.z

	var pal: Array[Color] = [COL_HULL, COL_STRIPE, COL_BEIGE, COL_WOOD, COL_DARK, COL_BROWN]

	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n)
	norms.resize(n)
	cols.resize(n)

	for i in range(n):
		var po := pos_off + i * 6
		var vx := lx + float(raw_buf.decode_u16(po)) * sx
		var vy := ly + float(raw_buf.decode_u16(po + 2)) * sy
		var vz := lz + float(raw_buf.decode_u16(po + 4)) * sz
		verts[i] = Vector3(vx, vy, vz)

		var no := nor_off + i * 6
		var nx := float(raw_buf.decode_s16(no)) / 32767.0
		var ny := float(raw_buf.decode_s16(no + 2)) / 32767.0
		var nz := float(raw_buf.decode_s16(no + 4)) / 32767.0
		var nv := Vector3(nx, ny, nz)
		norms[i] = nv.normalized() if nv.length_squared() > 1e-8 else Vector3.UP

		var ci: int = raw_buf[col_off + i]
		cols[i] = pal[ci] if ci < pal.size() else COL_BEIGE

	var indices := PackedInt32Array()
	indices.resize(f * 3)
	if is_big:
		for t in range(f):
			var io := idx_off + t * 12
			# Flip winding (a, c, b) for Godot CW front-face convention
			indices[t * 3] = raw_buf.decode_u32(io)
			indices[t * 3 + 1] = raw_buf.decode_u32(io + 8)
			indices[t * 3 + 2] = raw_buf.decode_u32(io + 4)
	else:
		for t in range(f):
			var io := idx_off + t * 6
			indices[t * 3] = raw_buf.decode_u16(io)
			indices[t * 3 + 1] = raw_buf.decode_u16(io + 4)
			indices[t * 3 + 2] = raw_buf.decode_u16(io + 2)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache[cache_key] = mesh
	return mesh
