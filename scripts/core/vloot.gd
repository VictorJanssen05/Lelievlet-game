class_name Vloot
extends RefCounted
## De lelievletten en lelieschouwen aan onze steiger. In allemaal kun je instappen; uit de eerste zes (KEUS) kies je in het menu je
## eigen boot. Je herkent ze aan de kleur van het stalen beslag op mast en giek
## (de kleur van de bak die de boot heeft) en aan het zeilnummer. Eén ervan is je eigen vlet (SpelerProfiel): die ligt op de
## plek van de boot die je vroeger koos (user://jouw_boot.json) en heeft jouw naam, zeilnummer en beslagkleur.

const PATH := "user://jouw_boot.json"
const STANDAARD := 3   # Draak, 95

const IN_LOODS := 8     # deze staat bij het begin binnen in de botenloods, met kapotte plekken om aan te klussen
const KEUS := 6        # zoveel boten staan er in het keuzescherm

const BOTEN := [
	{"naam": "Cassiopeia", "kleur": "groen", "beslag": "#1d7a3a", "nummer": "483"},
	{"naam": "Andromeda", "kleur": "zwart", "beslag": "#141414", "nummer": "1571"},
	{"naam": "Gemini", "kleur": "bruin", "beslag": "#6b3e1f", "nummer": "1572"},
	{"naam": "Draak", "kleur": "rood", "beslag": "#c8102e", "nummer": "95"},
	{"naam": "Hercules", "kleur": "geel", "beslag": "#f0be00", "nummer": "1528"},
	{"naam": "Orion", "kleur": "blauw", "beslag": "#1f4fa8", "nummer": "94"},
	# De drie vletten het dichtst bij de kade. Hun echte namen en zeilnummers weten we niet, dus geen nummer in het zeil.
	{"naam": "Reservevlet 1", "kleur": "wit", "beslag": "#e8e8e4", "nummer": ""},
	{"naam": "Reservevlet 2", "kleur": "grijs", "beslag": "#7d8286", "nummer": ""},
	{"naam": "Reservevlet 3", "kleur": "oranje", "beslag": "#e8700a", "nummer": ""},
	# De lelieschouwen, met de naam op het boeisel. Njord heeft hetzelfde zeilnummer als de vlet Draak.
	{"naam": "Poseidon", "kleur": "hout", "beslag": "#9aa0a6", "nummer": "72", "romp_naam": "Poseidon", "soort": BootType.SCHOUW},
	{"naam": "Neptunes", "kleur": "hout", "beslag": "#9aa0a6", "nummer": "71", "romp_naam": "Neptunes", "soort": BootType.SCHOUW},
	{"naam": "Njord", "kleur": "hout", "beslag": "#9aa0a6", "nummer": "95", "romp_naam": "Njord", "soort": BootType.SCHOUW},
]


static func gekozen() -> int:
	if SpelerProfiel.heeft_vlet():
		return SpelerProfiel.plek()
	if not FileAccess.file_exists(PATH):
		return STANDAARD
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if d is Dictionary and d.get("boot") is float:
		var i := int(d["boot"])
		if i >= 0 and i < KEUS:
			return i
	return STANDAARD


static func kies(i: int) -> void:
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"boot": clampi(i, 0, KEUS - 1)}))


## Opties voor BoatBuilder.build_lelievlet: beslagkleur en zeilnummer van boot i.
static func opties(i: int) -> Dictionary:
	if is_eigen(i):
		return eigen_opties()
	var b: Dictionary = BOTEN[clampi(i, 0, BOTEN.size() - 1)]
	return {"bak_kleur": b["beslag"], "nummer": b["nummer"], "romp_naam": b.get("romp_naam", b["naam"] if i < KEUS else "")}


static func eigen_opties() -> Dictionary:
	var v := SpelerProfiel.vlet()
	return {"bak_kleur": v["beslag"], "nummer": v["nummer"], "romp_naam": SpelerProfiel.toon_naam()}


## Is boot i jouw persoonlijke vlet?
static func is_eigen(i: int) -> bool:
	return i >= 0 and i == SpelerProfiel.plek()


static func naam(i: int) -> String:
	return SpelerProfiel.toon_naam() if is_eigen(i) else str(BOTEN[clampi(i, 0, BOTEN.size() - 1)]["naam"])


## Vlet of schouw (BootType)?
static func soort(i: int) -> String:
	return str(BOTEN[clampi(i, 0, BOTEN.size() - 1)].get("soort", BootType.VLET))


## De andere boten met een naam (alles behalve jouw keuze), voor de AI-vloot.
static func anderen() -> Array:
	var uit: Array = []
	var mijn := gekozen()
	for i in KEUS:
		if i != mijn:
			uit.append(i)
	return uit
