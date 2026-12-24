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
static var COL_SAIL := Color.html("#7d1f24")
## Extra kleuren voor het nieuwe 3D-model (data/lelievlet_3d.json): beslag, touw, antifouling, staaldraad, blokken
static var COL_METAL := Color(0.58, 0.59, 0.61)
## vallen: geslagen polypropyleen, licht bruin; schoten: gevlochten, wit (met blauwe vakjes in de shader)
static var COL_ROPE := Color(0.72, 0.56, 0.36)
static var COL_SHEET := Color(0.93, 0.93, 0.91)
static var COL_BLACK := Color(0.03, 0.03, 0.035)
static var COL_WIRE := Color(0.70, 0.71, 0.73)
static var COL_BLOCK := Color(0.42, 0.24, 0.11)
static var COL_THWART := Color(0.34, 0.17, 0.08)
static var COL_FLOOR := Color(0.30, 0.16, 0.08)
## stalen beslag op mast en giek: de kleur van de bak (per boot instelbaar in build_lelievlet "bak_kleur")
static var COL_SPARFIT := Color.html("#c8102e")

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
	hl = float(meta.get("hl", 5.65))
	xs = float(meta.get("xs", -2.8))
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

	var pal: Array[Color] = [COL_HULL, COL_STRIPE, COL_BEIGE, COL_WOOD, COL_DARK, COL_BROWN,
		COL_RAIL, COL_METAL, COL_ROPE, COL_BLACK, COL_WIRE, COL_BLOCK, COL_THWART, COL_FLOOR, COL_SPARFIT, COL_SHEET]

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


## Same part, split into one surface per palette index (so every colour gets its own material),
## with UVs in metres: u runs along the grain axis (0 = x, 1 = y, 2 = z; per palette index in
## `grain`, default x), v across it on the face (box projection on the other axis that lies most
## in the face). The meshes have no UVs of their own; wood maps and the hull's orange peel need them.
## Returns {"mesh": ArrayMesh, "keys": Array[int]} with keys[i] = palette index of surface i.
func get_part_surfaces(part_name: String, pivot_offset: Vector3 = Vector3.ZERO, grain: Dictionary = {}) -> Dictionary:
	var cache_key := "S_%s_%s_%s" % [part_name, str(pivot_offset), str(grain)]
	if _mesh_cache.has(cache_key):
		return _mesh_cache[cache_key]
	var whole := get_part_mesh(part_name, pivot_offset)
	if whole == null:
		return {}
	var arr := whole.surface_get_arrays(0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	# palette index per vertex, read back from the raw colour byte
	var p: Dictionary = parts_by_name[part_name]
	var col_off := data_base + int(p["off"][2])
	# Object boundaries in the Rhino export 279802a6. No clipping, no
	# re-tessellation. These are entire source objects, including both sides.
	var full := part_name == "vfit" and verts.size() == 143454 and idx.size() == 188968*3
	var lite := part_name == "vhull_lo" and verts.size() == 142855 and idx.size() == 170130*3
	var by_key := {}
	for t in range(idx.size() / 3):
		var first := idx[t*3]
		var k: int = raw_buf[col_off + first]
		if full:
			if first >= 90518 and first < 97265:
				# Old mid-eye shackle, chain and upper fitting. Keep the
				# original forward shackle and forestay on their own pin.
				continue
			if first >= 79863 and first < 80289:
				k = 16
			elif (first >= 7694 and first < 24074) or (first >= 35626 and first < 38341):
				k = 17
			elif first >= 89594 and first < 90518:
				k = 18
			else:
				k = _zwaarddeel(k, verts[first], verts[idx[t*3+1]], verts[idx[t*3+2]])
		elif lite and first >= 100925 and first < 120020:
			k = 17
		if not by_key.has(k):
			by_key[k] = PackedInt32Array()
		var lst: PackedInt32Array = by_key[k]
		lst.append(idx[t * 3]); lst.append(idx[t * 3 + 1]); lst.append(idx[t * 3 + 2])
		by_key[k] = lst
	var mesh := ArrayMesh.new()
	var keys: Array[int] = []
	var trim := {}
	var ks: Array = by_key.keys()
	ks.sort()
	for k: int in ks:
		var tri: PackedInt32Array = by_key[k]
		var g: int = int(grain.get(k, 0))
		var remap := {}
		var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var c2 := PackedColorArray()
		var uv := PackedVector2Array(); var i2 := PackedInt32Array()
		i2.resize(tri.size())
		for j in range(tri.size()):
			var o: int = tri[j]
			if not remap.has(o):
				remap[o] = v2.size()
				var pv: Vector3 = verts[o]
				if k == 19 and full:
					pv.y = maxf(pv.y, LOPER_ONDER)
				var nv: Vector3 = norms[o]
				v2.append(pv); n2.append(nv); c2.append(cols[o])
				var a1 := (g + 1) % 3
				var a2 := (g + 2) % 3
				# across-grain axis: the one of the other two that lies most in the face
				var cross_ax := a1 if absf(nv[a1]) < absf(nv[a2]) else a2
				uv.append(Vector2(pv[g], pv[cross_ax]))
			i2[j] = remap[o]
		var sa := []
		sa.resize(Mesh.ARRAY_MAX)
		sa[Mesh.ARRAY_VERTEX] = v2
		sa[Mesh.ARRAY_NORMAL] = n2
		sa[Mesh.ARRAY_COLOR] = c2
		sa[Mesh.ARRAY_TEX_UV] = uv
		sa[Mesh.ARRAY_INDEX] = i2
		if (full or lite) and k in [1,16,17,18,19,20,21,22]:
			var separate := ArrayMesh.new()
			separate.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
			separate.resource_name = {1:"Berghout",16:"Hanenkam",17:"Dolboord",18:"HarpSluiting",
				19:"ZwaardloperBoven",20:"ZwaardloperOnder",21:"Zwaardhendel",22:"Zwaardplaatje"}[k]
			trim[separate.resource_name] = MeshLod.maak(separate)
			continue
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sa)
		keys.append(k)
	var res := {"mesh": MeshLod.maak(mesh), "keys": keys, "trim": trim}
	_mesh_cache[cache_key] = res
	return res


## Het bovenste deel van de zwaardloper loopt in het bronmodel tussen de onderste strippen door tot aan het zwaard. Hier begint het bij
## de bovenste pen, zodat het daar kan scharnieren.
const LOPER_ONDER := 0.045

## De onderdelen van het zwaard zitten in het bronmodel tussen het vaste beslag. Hier krijgen ze elk een eigen nummer, zodat ze een eigen
## kleur hebben en kunnen bewegen. Namen als bij scoutingvlet.nl en onlinezeilschool.nl:
## - zwaardloper: de stang van het zwaard naar de hendel, met onder twee strippen (20) en boven een strip met gaten (19)
## - zwaardhendel: de handgreep met zijn voetplaat (21)
## - zwaardplaatje: de afdekplaat die bovenop de zwaardkast geschroefd zit, voor de zwaardloper (22)
static func _zwaarddeel(k: int, a: Vector3, b: Vector3, c: Vector3) -> int:
	if k != 2 and k != 7:
		return k
	var laag := a.min(b).min(c)
	var hoog := a.max(b).max(c)
	if k == 2 and laag.x > 0.186 and hoog.x < 0.843 and laag.y > 0.2088 and hoog.y < 0.2126 and laag.z > -0.051 and hoog.z < 0.051:
		return 22
	if laag.x < -0.107 or hoog.x > 0.028 or laag.z < -0.026 or hoog.z > 0.026 or laag.y < -0.26 or hoog.y > 0.51:
		return k
	if k == 7:
		return 21 if laag.y > 0.41 else 7
	if laag.x < -0.09 or hoog.x > -0.002:
		return k
	if laag.y > 0.40:      # de voetplaat onder de handgreep
		return 21
	return 20 if hoog.y < 0.085 and minf(absf(a.z), minf(absf(b.z), absf(c.z))) > 0.0028 else 19


# Centres fitted to the three bores of the Rhino hanenkam. The server,
# clients and renderer all use these local coordinates, even without meshes.
const EYES: Array[Vector2] = [Vector2(2.62918,0.73778),Vector2(2.70916,0.73665),Vector2(2.78917,0.73555)]
const EYE_R := 0.006
const FRONT_EYE := Vector3(2.78917,0.73555,0.0)


# Both the solver and all visual boats rotate the same measured triangle.
# The last cloth row is sampled at 98.5% to avoid degenerate panels. Rotate
# around this actual top corner, preserving all three lengths and sail area.
const JIB_TOP := 0.985
const SHACKLE := 0.033

## vast = de hoekpunten kloppen al met het voorstag (lelieschouw); anders draait het doek naar het voorste oog van de vlet.
static func jib_geometry(hp: Array, vast := false) -> Array[Vector3]:
	var corners: Array[Vector3] = []
	if hp.size() != 3:
		return corners
	for point in hp:
		corners.append(Vector3(float(point[0]) - 2.85, float(point[1]) - 0.291, 0.0))
	if vast:
		return corners
	var top := corners[0].lerp(corners[1], JIB_TOP)
	var original := corners[0] - top
	var target := FRONT_EYE - top
	var turn := original.signed_angle_to(target, Vector3.BACK)
	for i in 3:
		corners[i] = top + (corners[i] - top).rotated(Vector3.BACK, turn)
	return corners
