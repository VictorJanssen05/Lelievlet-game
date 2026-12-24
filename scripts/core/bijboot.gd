class_name Bijboot
extends RefCounted
## De open motorboten waar je achter het gas kunt: de Baldur, en op Harderhaven ook de Whaly en de Animal van de zeilschool.
## Alles waarin ze verschillen staat hier; BaldurMode, NetWereld, het water en de golven vragen het hieraan.
## Een nieuwe boot: een regel in SOORTEN, een 3D-model (tools/build_bijboten.py), en een ligplaats met deze "kind".

const BALDUR := "baldur"
const WHALY := "whaly"
const ANIMAL := "animal"
## Volgorde = het nummer op de lijn bij samen zeilen en de laag in de rompvormen van het water.
const SOORTEN := [BALDUR, WHALY, ANIMAL]

## De boten van de zeilschool. klem = bovenkant van de spiegel, achterkant, waar de motor hangt; beting = waar de sleeplijn
## trekt; zit = billen van de stuurman, kijk = hoe ver hij naar binnen gedraaid zit, voeten en knie: daar staan zijn voeten.
## Plekken in m zoals in tools/build_bijboten.py: voor vanaf de achterkant, omhoog vanaf de onderkant, stuurboord.
## grip, zij en poot: hoeveel hij in de bocht vasthoudt. De Animal heeft een vlakke bodem zonder kiel en glijdt dus opzij.
## Weerstand en motor: zie BijbootPhysics.
const MATEN := {
	WHALY: {"naam": "Whaly", "de": "de Whaly", "lang": 4.35, "breed": 1.73, "klem": Vector3(0.325, 0.525, 0.0), "motor_schaal": 1.0, "motor_langer": 0.19,
		"beting": Vector3(0.10, 0.50, 0.0), "zit": Vector3(1.02, 0.345, -0.50), "kijk": 0.85, "voeten": [Vector3(1.30, 0.147, 0.06), Vector3(1.05, 0.147, 0.0)],
		"pk": 15.0, "vermogen": 11000.0, "stuw": 900.0, "eta": 0.62, "kantel": -0.10, "lucht": 0.60,
		"traagheid": Vector3(75.0, 390.0, 370.0), "wl_lang": 3.7, "golf": 1.0, "zuig": 1.0, "wrijf": 0.0032, "staart": 0.0030, "dek": 0.50, "grip": 0.1, "zij": 1.0, "poot": 0.05},
	ANIMAL: {"naam": "Animal", "de": "de Animal", "lang": 5.0, "breed": 1.55, "klem": Vector3(-0.02, 0.455, 0.0), "motor_schaal": 1.1, "motor_langer": 0.07,
		"beting": Vector3(-0.02, 0.40, 0.0), "zit": Vector3(0.64, 0.335, -0.40), "kijk": 0.55, "voeten": [Vector3(1.10, 0.06, 0.02), Vector3(0.98, 0.06, -0.20)],
		"pk": 25.0, "vermogen": 18640.0, "stuw": 1350.0, "eta": 0.74, "kantel": -0.20, "lucht": 0.55,
		"traagheid": Vector3(55.0, 420.0, 405.0), "wl_lang": 4.0, "golf": 1.0, "zuig": 1.0, "wrijf": 0.0018, "staart": 0.0010, "dek": 0.42, "grip": 0.02, "zij": 0.2, "poot": 0.03},
}

static var _koppen := {}
static var _maskers := {}


static func naam(soort: String) -> String:
	return MATEN[soort]["naam"] if MATEN.has(soort) else "Baldur"


static func lang(soort: String) -> float:
	return MATEN[soort]["lang"] if MATEN.has(soort) else BaldurPhysics.LANG


static func breed(soort: String) -> float:
	return MATEN[soort]["breed"] if MATEN.has(soort) else BaldurPhysics.BREED


static func pad(soort: String) -> String:
	return "res://data/%s.bin" % soort


## Leest data/<soort>.bin, zelfde formaat als de Thor.
static func kop(soort: String) -> Dictionary:
	if not _koppen.has(soort):
		_koppen[soort] = ThorData.lees_kop(pad(soort))
	return _koppen[soort]


static func mesh(soort: String, deel := "vast") -> ArrayMesh:
	return ThorData.lees_mesh(pad(soort), kop(soort), deel)


## Van de maten hierboven naar de boot in het spel: nul = zwaartepunt op de waterlijn.
static func plek(soort: String, p: Vector3) -> Vector3:
	return p - Vector3(float(kop(soort)["y0"]), float(kop(soort)["wl"]), 0.0)


static func fysica(soort: String) -> BaldurPhysics:
	return BijbootPhysics.new(soort) if MATEN.has(soort) else BaldurPhysics.new()


static func bouwer(soort: String) -> BaldurBuilder:
	return BijbootBuilder.new(soort) if MATEN.has(soort) else BaldurBuilder.new()


## De sleeplijn achter deze boot (zie BaldurBuilder.sleep). De Whaly en de Animal zijn licht: hooguit twee vletten.
static func sleep(soort: String, samen: bool) -> Sleep:
	var s := BaldurBuilder.sleep(samen)
	if MATEN.has(soort):
		s.beting = plek(soort, MATEN[soort]["beting"])
		s.hek_x = plek(soort, MATEN[soort]["klem"]).x - 0.45
		s.slip = 500.0
		s.hoogstens = 2
	return s


## Rompvormen voor het water, een laag per soort: {"tex": Texture2DArray, "boxen": [Vector4]}.
static func maskers() -> Dictionary:
	if not _maskers.is_empty():
		return _maskers
	var nx := 0
	var ny := 0
	for s: String in SOORTEN:
		var b: Array = kop(s)["masker"]["b"]
		nx = maxi(nx, b.size())
		ny = maxi(ny, (b[0] as Array).size())
	var lagen: Array[Image] = []
	var boxen: Array[Vector4] = []
	for s: String in SOORTEN:
		var m: Dictionary = kop(s)["masker"]
		var rijen: Array = m["b"]
		var img := Image.create(nx, ny, false, Image.FORMAT_RF)
		for x in rijen.size():
			for y in (rijen[x] as Array).size():
				img.set_pixel(x, y, Color(rijen[x][y], 0, 0))
		lagen.append(img)
		var dx := float(m["dx"])
		var dy := float(m["dy"])
		boxen.append(Vector4(float(m["x0"]) - dx * 0.5, float(m["y0"]) - dy * 0.5, dx * nx, dy * ny))
	var tex := Texture2DArray.new()
	tex.create_from_images(lagen)
	_maskers = {"tex": tex, "boxen": boxen}
	return _maskers
