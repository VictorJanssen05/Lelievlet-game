class_name Vloot
extends RefCounted
## De zes lelievletten waaruit je kiest. Je herkent ze aan de kleur van het stalen beslag op mast en giek
## (de kleur van de bak die de boot heeft) en aan het zeilnummer. Je keuze staat in user://jouw_boot.json.

const PATH := "user://jouw_boot.json"
const STANDAARD := 3   # Draak, 95

const BOTEN := [
	{"naam": "Cassiopeia", "kleur": "groen", "beslag": "#1d7a3a", "nummer": "483"},
	{"naam": "Andromeda", "kleur": "zwart", "beslag": "#141414", "nummer": "1571"},
	{"naam": "Gemini", "kleur": "bruin", "beslag": "#6b3e1f", "nummer": "1572"},
	{"naam": "Draak", "kleur": "rood", "beslag": "#c8102e", "nummer": "95"},
	{"naam": "Hercules", "kleur": "geel", "beslag": "#f0be00", "nummer": "1528"},
	{"naam": "Orion", "kleur": "blauw", "beslag": "#1f4fa8", "nummer": "94"},
]


static func gekozen() -> int:
	if not FileAccess.file_exists(PATH):
		return STANDAARD
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d is Dictionary and d.get("boot") is float:
		var i := int(d["boot"])
		if i >= 0 and i < BOTEN.size():
			return i
	return STANDAARD


static func kies(i: int) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"boot": clampi(i, 0, BOTEN.size() - 1)}))


## Opties voor BoatBuilder.build_lelievlet: beslagkleur en zeilnummer van boot i.
static func opties(i: int) -> Dictionary:
	var b: Dictionary = BOTEN[clampi(i, 0, BOTEN.size() - 1)]
	return {"bak_kleur": b["beslag"], "nummer": b["nummer"]}


## De andere boten (alles behalve jouw keuze), voor de AI-vloot.
static func anderen() -> Array:
	var uit: Array = []
	var mijn := gekozen()
	for i in BOTEN.size():
		if i != mijn:
			uit.append(i)
	return uit
