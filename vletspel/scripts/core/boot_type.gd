class_name BootType
extends RefCounted
## De soorten zeilboten van Maasgroep 18: de lelievlet en de lelieschouw. De natuurkunde, het bouwen en het lopen zijn
## voor allebei dezelfde code; alles wat verschilt staat in het model en in de config die je hier vindt.

const VLET := "vlet"
const SCHOUW := "schouw"

## half_len/half_breed = botsen (m); dek = hoogtes om op te staan; mast = (x, z) in de boot; kiel = onderkant (m, in de
## boot); kg = leeg gewicht; drijf/hart = hoogte van de leeg drijvende boot boven het water; reik = m van het midden tot
## waar je nog op de steiger kunt stappen.
const GEGEVENS := {
	VLET: {"naam": "lelievlet", "model": "res://data/lelievlet.json", "config": "res://data/vlet_physics.json",
		"half_len": 2.75, "half_breed": 0.90, "dek": "res://data/vlet_dek.json", "mast": Vector2(0.895, 0.0),
		"kiel": -0.336, "kg": 750.0, "drijf": 0.02, "hart": 0.04, "reik": 3.2},
	SCHOUW: {"naam": "lelieschouw", "model": "res://data/lelieschouw.json", "config": "res://data/schouw_physics.json",
		"half_len": 2.98, "half_breed": 1.10, "dek": "res://data/schouw_dek.json", "mast": Vector2(1.116, 0.0),
		"kiel": -0.298, "kg": 800.0, "drijf": 0.10, "hart": 0.10, "reik": 3.6},
}

static var _modellen := {}


static func van(soort: String) -> Dictionary:
	return GEGEVENS.get(soort, GEGEVENS[VLET])


## Het model van dit type, één keer ingelezen.
static func model(soort: String) -> ModelData:
	if not _modellen.has(soort):
		var m := ModelData.new()
		m.load_from_file(van(soort)["model"])
		_modellen[soort] = m
	return _modellen[soort]


## De bouwer voor dit type (tekent dezelfde onderdelen onder dezelfde namen).
static func bouwer(soort: String, zon: Vector3) -> BoatBuilder:
	return SchouwBuilder.new(model(SCHOUW), zon) if soort == SCHOUW else BoatBuilder.new(model(VLET), zon)
