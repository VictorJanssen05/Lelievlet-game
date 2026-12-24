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

## Harderhaven: op dezelfde plekken liggen de vletten van de zeilschool. Elke boot heet naar zijn kleur, met een zwarte onderkant,
## een lichtgrijze rand, witte zeilen en beslag in de kleur van de boot (Victor, 24-12-2026). De zeilnummers staan op Scoutpedia;
## 1635 staat daar zonder naam en is als enige over voor Bootje Bruin.
const ZEILSCHOOL := [
	{"naam": "Bootje Groen", "romp": "#57a03f", "nummer": "1405"}, {"naam": "Bootje Zwart", "romp": "#1b1b1d", "nummer": "1395"}, {"naam": "Bootje Bruin", "romp": "#6a4226", "nummer": "1635"},
	{"naam": "Bootje Rood", "romp": "#b01e28", "nummer": "1444"}, {"naam": "Bootje Geel", "romp": "#dc9a14", "nummer": "1813"}, {"naam": "Bootje Blauw", "romp": "#2f9dc4", "nummer": "1460"},
	{"naam": "Bootje Roze", "romp": "#bb3f6c", "nummer": "1720"}, {"naam": "Bootje Paars", "romp": "#5b3788", "nummer": "1782"}, {"naam": "Bootje Oranje", "romp": "#dd6414", "nummer": "1533"},
]
const ZEILSCHOOL_RAND := "#c3c7c8"      # lichtgrijs: rand, dolboord en binnenkant
const ZEILSCHOOL_LETTER := "#f4f4f2"
const ZEILSCHOOL_ZEIL := "#f4f3ee"

const VAN_ANDER := "Dit is de persoonlijke vlet van een andere speler."

## Samen zeilen (gezet door NetSpel): plek -> pas van de persoonlijke vlet die daar hoort (NetClient.passen). Een plek zonder pas
## is van de club. samen = 0: je speelt alleen; anders jouw nummer op de server.
static var samen := 0
static var passen := {}


## Wat mag en kan deze boot? Alle spelvormen vragen het hier, dus geen losse regels per soort boot.
static func eigenschappen(i: int) -> Dictionary:
	var pas: Dictionary = passen.get(i, {})
	var persoonlijk := is_eigen(i) or not pas.is_empty()
	return {"boot_id": str(pas.get("id", SpelerProfiel.vlet().get("id", "") if is_eigen(i) else "club-%d" % i)), "eigenaar": int(pas.get("speler", 0)),
		"persoonlijk": persoonlijk, "instappen": not persoonlijk or is_eigen(i),      # later eventueel ook: uitgenodigd als bemanning
		"aan_te_passen": is_eigen(i), "blijvende_schade": persoonlijk, "deuken": persoonlijk, "lakschade": persoonlijk}


## Mag jij in deze boot stappen, hem verplaatsen en eraan klussen?
static func mag_in(i: int) -> bool:
	return i < 0 or bool(eigenschappen(i)["instappen"])


## De plek van jouw persoonlijke vlet, of -1. Die ligt bij Maasgroep 18: bij de zeilschool vaar je een van de negen Bootjes.
static func eigen_plek() -> int:
	if bij_zeilschool():
		return -1
	if samen == 0:
		return SpelerProfiel.plek()
	for i: int in passen:
		if int(passen[i]["speler"]) == samen:
			return i
	return -1


## Alle schade op boot i. Clubboten houden niets over.
static func staat(i: int) -> Dictionary:
	if is_eigen(i):
		return SpelerProfiel.vlet()
	return passen.get(i, {"plekken": [], "deuken": [], "vuil": 0.0, "versie": 0})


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


## Vaar je bij de zeilschool in Harderhaven?
static func bij_zeilschool() -> bool:
	return OmgevingData.kaart == Kaart.HARDERHAVEN


## Boot i als vlet van de zeilschool, of leeg: op de plas, voor een schouw en voor de vlet van een speler.
static func _zeilschool(i: int) -> Dictionary:
	return ZEILSCHOOL[i] if bij_zeilschool() and i >= 0 and i < ZEILSCHOOL.size() and not is_eigen(i) and not passen.has(i) else {}


## Opties voor BoatBuilder.build_lelievlet: beslagkleur en zeilnummer van boot i.
static func opties(i: int) -> Dictionary:
	var uit := _opties(i)
	if bij_zeilschool() and soort(i) == BootType.VLET:
		var z := _zeilschool(i)
		uit["romp_kleur"] = Color.html(z["romp"]) if not z.is_empty() else ModelData.COL_HULL
		uit["onder_zwart"] = not z.is_empty()
		uit["binnen_kleur"] = Color.html(ZEILSCHOOL_RAND)
		if not z.is_empty():
			uit.merge({"bak_kleur": z["romp"], "nummer": z["nummer"], "romp_naam": z["naam"]}, true)
		uit["sail_col"] = ZEILSCHOOL_ZEIL
	return uit


## De Bootjes van de zeilschool krijgen geen schade en hoef je niet te onderhouden (Victor, 24-12-2026).
static func zonder_schade(i: int) -> bool:
	return not _zeilschool(i).is_empty()


static func _opties(i: int) -> Dictionary:
	if is_eigen(i):
		return eigen_opties()
	if passen.has(i):
		return {"bak_kleur": passen[i]["beslag"], "nummer": passen[i]["nummer"], "romp_naam": passen[i]["naam"]}
	var b: Dictionary = BOTEN[clampi(i, 0, BOTEN.size() - 1)]
	return {"bak_kleur": b["beslag"], "nummer": b["nummer"], "romp_naam": b.get("romp_naam", b["naam"] if i < KEUS else "")}


static func eigen_opties() -> Dictionary:
	var v := SpelerProfiel.vlet()
	return {"bak_kleur": v["beslag"], "nummer": v["nummer"], "romp_naam": SpelerProfiel.toon_naam()}


## Is boot i jouw persoonlijke vlet?
static func is_eigen(i: int) -> bool:
	return i >= 0 and i == eigen_plek()


static func naam(i: int) -> String:
	var z := _zeilschool(i)
	if not z.is_empty():
		return z["naam"]
	return SpelerProfiel.toon_naam() if is_eigen(i) else str(passen[i]["naam"] if passen.has(i) else BOTEN[clampi(i, 0, BOTEN.size() - 1)]["naam"])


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
