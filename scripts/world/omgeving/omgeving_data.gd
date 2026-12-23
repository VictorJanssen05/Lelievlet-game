class_name OmgevingData
extends RefCounted
## De echte omgeving van de Kralingse Plas uit open gegevens (AHN, BGT, 3D BAG, luchtfoto), gemaakt met tools/omgeving/.
## Alleen uiterlijk en de hoogte van het land. De oever en de bodem van de plas blijven die van LakeData: golven, wind en
## vaargedrag veranderen dus niet. Met --oude-plas start het spel met de vorige omgeving.

const MAP := "res://data/omgeving/"
static var kaart := Kaart.PLAS      # het vaargebied dat nu in beeld is (LakeData.load_from_file)
static var _hoogtes := {}           # kaart -> [fijn, grof]; de server kan spellen op verschillende kaarten hebben
const FIJN_N := 1201          # hoogtepunten per rij, elke 2 m over 2400 m
const FIJN_STAP := 2.0
const FIJN_HALF := 1200.0
const GROF_N := 401           # elke 10 m over 4000 m
const GROF_STAP := 10.0
const GROF_HALF := 2000.0

## Eén keer gelezen bij het laden van de kaart (LakeData), daarna alleen nog gelezen: veilig voor de rekendraden.
static var fijn := PackedFloat32Array()
static var grof := PackedFloat32Array()


static var soort_beeld: Image = null      # soort ondergrond per 0,5 m (BGT), voor OeverGroen
static var oud := false      # vorige omgeving, voor de meting (tools/meting)


static func aan() -> bool:
	return not oud and FileAccess.file_exists(MAP + "hoogte.bin") and not "--oude-plas" in OS.get_cmdline_user_args()


## Zet de hoogtes van deze kaart klaar en geeft ze terug: [fijn, grof], leeg als ze er niet zijn.
static func laad_hoogte(id := Kaart.PLAS) -> Array:
	if not aan():
		return []
	_slot.lock()
	if kaart != id:
		kaart = id
		soort_beeld = null
	if not _hoogtes.has(id):
		var d := lees("hoogte.bin")
		_hoogtes[id] = [d["delen"][0]["fijn"], d["delen"][0]["grof"]] if not d.is_empty() else []
	var h: Array = _hoogtes[id]
	if not h.is_empty():
		fijn = h[0]
		grof = h[1]
	_slot.unlock()
	return h


static var _slot := Mutex.new()


static func hoogte_in(h: Array, x: float, z: float) -> float:
	if maxf(absf(x), absf(z)) < FIJN_HALF:
		return _lees(h[0], FIJN_N, (x + FIJN_HALF) / FIJN_STAP, (z + FIJN_HALF) / FIJN_STAP)
	return _lees(h[1], GROF_N, (x + GROF_HALF) / GROF_STAP, (z + GROF_HALF) / GROF_STAP)


static func klaar() -> bool:
	return not fijn.is_empty()


## Hoogte van het land boven het water (m).
static func hoogte(x: float, z: float) -> float:
	if x < -FIJN_HALF and kaart == Kaart.PLAS and not Vaarroute.hoogtes.is_empty():
		var h := Vaarroute.hoogte(x, z)
		if not is_nan(h):
			return h
	if maxf(absf(x), absf(z)) < FIJN_HALF:
		return _lees(fijn, FIJN_N, (x + FIJN_HALF) / FIJN_STAP, (z + FIJN_HALF) / FIJN_STAP)
	return _lees(grof, GROF_N, (x + GROF_HALF) / GROF_STAP, (z + GROF_HALF) / GROF_STAP)


static func _lees(a: PackedFloat32Array, n: int, fx: float, fz: float) -> float:
	fx = clampf(fx, 0.0, n - 1.001)
	fz = clampf(fz, 0.0, n - 1.001)
	var i := int(fx)
	var j := int(fz)
	var k := j * n + i
	return lerpf(lerpf(a[k], a[k + 1], fx - i), lerpf(a[k + n], a[k + n + 1], fx - i), fz - j)


## Leest een bestand van tools/omgeving/pak.py (een naam in de map van deze kaart of een heel pad): {"kop": Dictionary, "delen": [{naam: Packed*Array of getal}, ...]}
static func lees(naam: String) -> Dictionary:
	var b := FileAccess.get_file_as_bytes(naam if naam.begins_with("res://") else Kaart.map(kaart) + naam)
	if b.size() < 8 or b.slice(0, 4).get_string_from_ascii() != "LVO1":
		push_warning("Omgeving: %s niet te lezen" % naam)
		return {}
	var n := b.decode_u32(4)
	var kop: Dictionary = JSON.parse_string(b.slice(8, 8 + n).get_string_from_utf8())
	var ruw := b.slice(8 + n).decompress(int(kop["grootte"]), FileAccess.COMPRESSION_DEFLATE)
	var delen: Array = []
	for d: Dictionary in kop["delen"]:
		var uit := {}
		for k: String in d:
			if d[k] is Array:
				var stuk := ruw.slice(int(d[k][1]), int(d[k][1]) + int(d[k][2]))
				match str(d[k][0]):
					"f32": uit[k] = stuk.to_float32_array()
					"i32": uit[k] = stuk.to_int32_array()
					_: uit[k] = stuk
			else:
				uit[k] = d[k]
		delen.append(uit)
	return {"kop": kop, "delen": delen}


static func vec3(a: PackedFloat32Array) -> PackedVector3Array:
	return _variant(TYPE_PACKED_VECTOR3_ARRAY, a.size() / 3, a)


static func vec2(a: PackedFloat32Array) -> PackedVector2Array:
	return _variant(TYPE_PACKED_VECTOR2_ARRAY, a.size() / 2, a)


## In één keer omzetten in plaats van punt voor punt (honderd keer zo snel).
static func _variant(soort: int, n: int, a: PackedFloat32Array) -> Variant:
	var b := PackedByteArray()
	b.resize(8)
	b.encode_u32(0, soort)
	b.encode_u32(4, n)
	b.append_array(a.to_byte_array())
	return bytes_to_var(b)


## Texturen uit beeld.bin: {"kleur", "soort": ImageTexture, "lagen", "lagen_n": Texture2DArray}
static func beelden() -> Dictionary:
	var d := lees("beeld.bin")
	if d.is_empty():
		return {}
	var deel: Dictionary = d["delen"][0]
	var uit := {}
	for naam in ["kleur", "soort"]:
		var im := Image.new()
		if naam == "soort":
			im.load_png_from_buffer(deel[naam])
			soort_beeld = im
		else:
			im.load_webp_from_buffer(deel[naam])
			im.generate_mipmaps()
		uit[naam] = ImageTexture.create_from_image(im)
	for naam in ["lagen", "lagen_n"]:
		var im := Image.new()
		im.load_webp_from_buffer(deel[naam])
		im.convert(Image.FORMAT_RGB8)
		var stukken: Array[Image] = []
		for i in im.get_height() / im.get_width():
			var s := im.get_region(Rect2i(0, i * im.get_width(), im.get_width(), im.get_width()))
			s.generate_mipmaps()
			stukken.append(s)
		var t := Texture2DArray.new()
		t.create_from_images(stukken)
		uit[naam] = t
	return uit
