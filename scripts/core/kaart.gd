class_name Kaart
extends RefCounted
## De vaargebieden van het spel. Alles waarin de kaarten verschillen (bestanden, naam, haven) staat hier; de rest van het
## spel vraagt het aan LakeData.kaart of aan Kaart. Een nieuw gebied: tools/omgeving/plek.py, een regel in LIJST en een
## eigen MaasgroepSite en bouwer in site() en bouwer().
##
## Starten met --kaart=harderhaven kiest een kaart zonder menu (proeven en schermfoto's).

const PLAS := "plas"
const HARDERHAVEN := "harderhaven"
const LIJST := {
	PLAS: {"naam": "Kralingse Plas", "server": "Kralingse Plas", "plaats": "Rotterdam", "bestand": "res://data/plas.json", "map": "res://data/omgeving/",
		"havens": "res://data/havens.json", "beeld": "res://assets/kaarten/plas.jpg", "start": "Haven van Maasgroep 18", "laadtitel": "Lelievlet op de Kralingse Plas"},
	HARDERHAVEN: {"naam": "Harderhaven", "server": "Scouting Zeilschool", "plaats": "Veluwemeer", "bestand": "res://data/harderhaven/kaart.json", "map": "res://data/harderhaven/",
		"havens": "", "beeld": "res://assets/kaarten/harderhaven.jpg", "start": "Steiger van de zeilschool", "laadtitel": "Lelievlet in Harderhaven"},
}


## Een naam van buiten (instelling, netwerk, startregel) naar een kaart die bestaat.
static func geldig(id: Variant) -> String:
	return id if id is String and LIJST.has(id) else PLAS


## De kaart uit de startregel, of leeg.
static func uit_startregel() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kaart="):
			return geldig(a.substr(8))
	return ""


static func bestand(id: String) -> String:
	return LIJST[geldig(id)]["bestand"]


static func map(id: String) -> String:
	return LIJST[geldig(id)]["map"]


static func van_bestand(pad: String) -> String:
	for id: String in LIJST:
		if LIJST[id]["bestand"] == pad:
			return id
	return PLAS


static func titel(id: String) -> String:
	var k: Dictionary = LIJST[geldig(id)]
	return "%s – %s" % [k["naam"], k["plaats"]]


## Indeling van de haven waar je begint: steigers, ligplaatsen, gebouwen en hun botsing.
static func site(lake: LakeData) -> MaasgroepSite:
	if lake != null and lake.kaart == HARDERHAVEN:
		return HarderhavenSite.new(lake)
	return MaasgroepSite.new(lake)


static func bouwer(lake: LakeData, env: EnvState) -> MaasgroepBuilder:
	if lake.kaart == HARDERHAVEN:
		var b := HarderhavenBuilder.new()
		b.lake_env = env
		return b
	return MaasgroepBuilder.new()


## Rondjes van de boten van de computer: [x, z, halve maten, richting], zie WorldBuilder.
static func ai_banen(kaart: String) -> Array:
	if kaart == HARDERHAVEN:
		return [[60.0, -120.0, 230.0, 170.0, 0.010], [250.0, -420.0, 190.0, 130.0, -0.013], [30.0, -330.0, 100.0, 100.0, 0.015], [230.0, 90.0, 110.0, 90.0, -0.011]]
	return []
