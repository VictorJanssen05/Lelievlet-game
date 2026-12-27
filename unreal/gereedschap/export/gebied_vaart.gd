extends "res://scripts/ui/menu_vaart.gd"
# Het menubeeld van het spel met een ander vaargebied erin (Kaart.LIJST): zo haalt export.gd ook Harderhaven op.

var gebied := Kaart.PLAS

func _init(id := Kaart.PLAS) -> void:
	gebied = id
	if id == Kaart.PLAS: return
	var poi: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Kaart.bestand(id)))["poi"]
	_vaart = VAART.duplicate(true)
	_vaart["start"] = Vector3(poi["vertrek"][0], 0.0, poi["vertrek"][1])
	OmgevingData.kaart = id

func _laad_plas() -> void:
	if gebied == Kaart.PLAS:
		super()
		return
	lake.load_from_file(Kaart.bestand(gebied))
	env.wind_base_from = _wind()
	env.wind_from = env.wind_base_from
	env.amp_scale_cb = lake.amp_scale
	env.shelter_cb = lake.shelter_at
	env.fetch_cb = lake.fetch_at
	env.golf_map_cb = lake.update_golfgroei
	env.golf_at_cb = lake.golf_at
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
