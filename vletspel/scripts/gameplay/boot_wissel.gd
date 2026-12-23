class_name BootWissel
extends RefCounted
## Van vlet naar schouw en terug (VlootHaven.wissel): dezelfde fysica rekent verder met het model en de config van het
## andere type, en je ziet het model van dat type. De code is voor allebei gelijk; alleen de gegevens verschillen.

static var _maskers := {}      # BootType -> HullInterior


## Vorm van de romp van dit type, voor het water: daarbinnen tekent WaterSystem het meer niet.
static func masker(soort: String) -> HullInterior:
	if not _maskers.has(soort):
		var vol := HullVolume.new()
		vol.build(BootType.model(soort))
		var h := HullInterior.new()
		h.build(vol)
		_maskers[soort] = h
	return _maskers[soort]


## Jouw boot wordt er een van dit type. bouwers = BootType -> BoatBuilder.
static func zet(main: Node, soort: String, bouwers: Dictionary) -> void:
	var ph: BoatPhysics = main.phys
	if ph.soort == soort:
		return
	if main.get("rekendraad") != null:      # de fysica rekent op een andere kern: eerst afmaken
		main.rekendraad.wacht()
	var kast: Dictionary = main.get_meta("boottypen", {})      # de boot en het water erin van het type dat je nu niet hebt
	kast[ph.soort] = {"boot": main.player_boat, "hull_in": main.hull_in}
	main.set_meta("boottypen", kast)
	(main.player_boat["group"] as Node3D).visible = false
	if main.hull_in != null:
		main.hull_in.bilge_mi.visible = false

	var model := BootType.model(soort)
	ph.load_config(BootType.van(soort)["config"])
	ph.init_geometry(model)
	main.model = model
	main.boat_builder = bouwers[soort]
	main.boat_builder.set_sun_direction(main.sun_dir)
	if not kast.has(soort):
		var crew: Array = main.player_boat["parts"]["crew"]
		var opts := {"logo": true, "crew": true, "low_detail": false, "fsi": true}
		if main.net != null:
			opts.merge(NetSpel.eigen_opties(main.net))
		if not crew.is_empty():
			opts["helm_look"] = (crew[0]["node"] as Sailor).look
		var boot: Dictionary = main.boat_builder.build_lelievlet(opts)
		(boot["group"] as Node3D).name = "PlayerLelie" + soort
		main.add_child(boot["group"])
		main._boot_spiegel(boot["group"])
		var hull := HullInterior.new()
		if hull.build(ph.hydro.vol):
			main.add_child(hull.make_bilge_node())
		else:
			hull = null
		kast[soort] = {"boot": boot, "hull_in": hull}
	main.player_boat = kast[soort]["boot"]
	main.hull_in = kast[soort]["hull_in"]
	(main.player_boat["group"] as Node3D).visible = true
	if main.hud != null and main.hud.compass != null:
		main.hud.compass.model = model
