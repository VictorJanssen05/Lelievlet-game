class_name ThorData
extends RefCounted
## Leest data/thor.bin (gemaakt door tools/build_thor.py uit het 3D-model van de sleepboot Thor).

const RAND := 0.03                 # m, zo ver mag je in het vakje van een wand staan
const PAD := "res://data/thor.bin"
static var _kop := {}


static func kop() -> Dictionary:
	if _kop.is_empty():
		_kop = lees_kop(PAD)
	return _kop


static func lees_kop(pad: String) -> Dictionary:
	var f := FileAccess.open(pad, FileAccess.READ)
	var n := f.get_32()
	var k: Dictionary = JSON.parse_string(f.get_buffer(n).get_string_from_utf8())
	k["basis"] = 4 + n
	return k


## Mesh van een onderdeel (vast, deur, schroef, roer): één oppervlak per materiaal; de naam van het oppervlak = materiaal.
static func mesh(deel: String) -> ArrayMesh:
	return lees_mesh(PAD, kop(), deel)


static func lees_mesh(pad: String, k: Dictionary, deel: String) -> ArrayMesh:
	var b := FileAccess.get_file_as_bytes(pad)
	var uit := ArrayMesh.new()
	for s: Dictionary in k["stukken"]:
		if s["deel"] != deel:
			continue
		var nv := int(s["nv"])
		var o := int(k["basis"]) + int(s["off"])
		var lo := Vector3(s["lo"][0], s["lo"][1], s["lo"][2])
		var st := (Vector3(s["hi"][0], s["hi"][1], s["hi"][2]) - lo) / 65535.0
		var pos := PackedVector3Array(); pos.resize(nv)
		var nor := PackedVector3Array(); nor.resize(nv)
		var uv := PackedVector2Array(); uv.resize(nv)
		var on := o + nv * 6
		var ou := o + (nv * 9 + 3) / 4 * 4
		for i in nv:
			pos[i] = lo + Vector3(b.decode_u16(o + i * 6), b.decode_u16(o + i * 6 + 2), b.decode_u16(o + i * 6 + 4)) * st
			nor[i] = Vector3(b.decode_s8(on + i * 3), b.decode_s8(on + i * 3 + 1), b.decode_s8(on + i * 3 + 2)).normalized()
			uv[i] = Vector2(b.decode_float(ou + i * 8), b.decode_float(ou + i * 8 + 4))
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = nor
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = b.slice(ou + nv * 8, ou + nv * 8 + int(s["nd"]) * 12).to_int32_array()
		uit.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		uit.surface_set_name(uit.get_surface_count() - 1, s["mat"])
	return uit


## Halve breedte van de romp per (lengte, hoogte) als plaatje, met zijn vak in de boot: {"tex", "box"}.
static func masker(m: Dictionary) -> Dictionary:
	var rijen: Array = m["b"]
	var ny: int = rijen[0].size()
	var img := Image.create(rijen.size(), ny, false, Image.FORMAT_RF)
	for x in rijen.size():
		for y in ny:
			img.set_pixel(x, y, Color(rijen[x][y], 0, 0))
	var dx := float(m["dx"])
	var dy := float(m["dy"])
	return {"tex": ImageTexture.create_from_image(img),
		"box": Vector4(float(m["x0"]) - dx * 0.5, float(m["y0"]) - dy * 0.5, dx * rijen.size(), dy * ny)}


## Afstand tot de rand van het dek (0 tot 255 mm) als plaatje, met zijn vak in de boot: {"tex", "vak"}.
static func antislip() -> Dictionary:
	var a: Dictionary = kop()["antislip"]
	var nx := int(a["nx"])
	var nz := int(a["nz"])
	var o := int(kop()["basis"]) + int(a["off"])
	var img := Image.create_from_data(nx, nz, false, Image.FORMAT_R8, FileAccess.get_file_as_bytes(PAD).slice(o, o + nx * nz))
	var cel := float(a["cel"])
	return {"tex": ImageTexture.create_from_image(img),
		"vak": Vector4(float(a["x0"]) - cel * 0.5, float(a["z0"]) - cel * 0.5, cel * nx, cel * nz)}


static func draaipunt(deel: String) -> Vector3:
	var p: Array = kop()["draai"][deel]
	return Vector3(p[0], p[1], p[2])


## Hoogte (boot-lokaal, m) waar je op (x, z) staat als je voeten op `voet` zijn; NAN = geen plek (muur of overboord).
static func dek(x: float, z: float, voet: float, stap := 0.55) -> float:
	for h: float in _cel(x, z):
		if h * 0.01 <= voet + stap:
			return h * 0.01
	return NAN


## Vloer onder iemand die hier al staat. Tegen een wand kan zijn plek door het deinen net in het vakje van die wand
## vallen; dan telt de vloer ernaast. Buiten het schip (leeg vakje) is er geen vloer.
static func vloer(x: float, z: float, voet: float, stap := 0.55) -> float:
	var h := dek(x, z, voet, stap)
	if not is_nan(h) or _cel(x, z).is_empty():
		return h
	for d: Vector2 in [Vector2(0, RAND), Vector2(0, -RAND), Vector2(RAND, 0), Vector2(-RAND, 0)]:
		h = dek(x + d.x, z + d.y, voet, stap)
		if not is_nan(h):
			return h
	return NAN


## Kun je hier komen? Nee als er wel iets van het schip is (dak, dashboard, wand), maar te hoog om op te stappen.
static func kan(x: float, z: float, voet: float, stap := 0.55) -> bool:
	return _cel(x, z).is_empty() or not is_nan(dek(x, z, voet, stap))


static func _cel(x: float, z: float) -> Array:
	var l: Dictionary = kop()["loop"]
	var ix := int(roundf((x - float(l["x0"])) / float(l["cel"])))
	var iz := int(roundf((z - float(l["z0"])) / float(l["cel"])))
	if ix < 0 or iz < 0 or ix >= int(l["nx"]) or iz >= int(l["nz"]):
		return []
	return l["h"][ix * int(l["nz"]) + iz]
