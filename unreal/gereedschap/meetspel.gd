extends SceneTree
# godot --headless --path . --script res://unreal/gereedschap/meetspel.gd -- uit=<map> [soort=schouw]
# Waar elk onderdeel van de vlet staat na 13 s varen, volgens het spel. unreal/zeilkern/spel/test.sh legt er de C++-versie naast.
const STAP := 1.0 / 60.0

func _initialize() -> void:
	_go.call_deferred()

func t3(t: Transform3D) -> Array:
	var r := []
	for w: Vector3 in [t.basis.x, t.basis.y, t.basis.z, t.origin]: r.append_array([w.x, w.y, w.z])
	return r

func _go() -> void:
	var map := "/tmp/zeilkern"
	var soort := BootType.VLET
	for q in OS.get_cmdline_user_args():
		if q.begins_with("uit="): map = q.trim_prefix("uit=")
		if q.begins_with("soort="): soort = q.trim_prefix("soort=")
	var model := BootType.model(soort)
	var bouwer := BootType.bouwer(soort, Vector3(0, -1, 0))
	var boot := bouwer.build_lelievlet({"fsi": true, "crew": false})
	root.add_child(boot.group)
	# de plas zonder de vaarroute naar het westen: die zit nog niet in de C++-versie
	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	lake.route = null
	lake.sdf_grid = Marshalls.base64_to_raw(JSON.parse_string(FileAccess.get_file_as_string("res://data/plas.json"))["sdf"]).to_float32_array()
	var env := EnvState.new()
	env.wind_base_from = deg_to_rad(143.0)
	env.wind_from = env.wind_base_from
	env.wind_speed = GolfVeld.beaufort(4.0)
	env.amp_scale_cb = lake.amp_scale
	env.shelter_cb = lake.shelter_at
	env.fetch_cb = lake.fetch_at
	env.golf_map_cb = lake.update_golfgroei
	env.golf_at_cb = lake.golf_at
	lake.rebuild_fetch(env.wind_base_from)
	env.rebuild_waves()
	var phys := BoatPhysics.new()
	phys.load_config(BootType.van(BootType.VLET)["config"])
	phys.init_geometry(BootType.model(BootType.VLET))
	var inv := {"rudder": 0.0, "player": 0.0, "sheet": 0.25, "jib_sheet": 0.28, "jib_mode": "normal", "board": 1.0, "piekeval": 0.45, "main_hoist": 1.0,
		"jib_hoist": 1.0, "rif": 0.0, "stormfok": false, "outhaul": 0.3, "jib_lead": 0.35, "crew_trim_x": 0.0, "crew_hike_z": 0.0, "crew_count": 3,
		"auto_hike": true, "bailing": false, "wrik": 0.0, "wrikstand": false, "free_helm": false}
	# VletSpel begint in de vlet en stapt dan over, net als hier
	for boot_soort: String in [BootType.VLET] if soort == BootType.VLET else [BootType.VLET, soort]:
		if phys.soort != boot_soort:
			phys.load_config(BootType.van(boot_soort)["config"])
			phys.init_geometry(model)
		phys.crew_count = 3
		phys.reset_state(-283.0, -351.0, deg_to_rad(73.0))
		phys.zet_rif(0.0)
		phys.u = 1.5
		for i in 180:
			phys.step(inv, env, lake, STAP)
			env.sim_time += STAP
	var som := 0.0
	var uit := {"standen": []}
	for i in 600:
		# zelfde stuurautomaat als Invoer.automaat, koers 80; na 5 s het grootzeil en het zwaard half weg
		if i == 300:
			inv["main_hoist"] = 0.0
			inv["board"] = 0.0
		var fout := deg_to_rad(80.0) - phys.get_compass_heading()
		fout = atan2(sin(fout), cos(fout))
		som = clampf(som + fout * STAP, -0.6, 0.6)
		inv["player"] = phys.pilot_helm(fout * 2.6 + som * 1.1 + phys.r * 1.4)
		inv["rudder"] = inv["player"]
		phys.kies_fok_kant(inv)
		phys.step(inv, env, lake, STAP)
		env.sim_time += STAP
		if i in [299, 340, 599]:
			bouwer.pose_boat_fsi(boot.parts, phys, env.sim_time, false)
			var P: Dictionary = boot.parts
			var giek: Transform3D = P["boom"].transform
			var st := {"boot": t3(phys.get_boat_transform()), "giek": t3(giek), "gaffel": t3(giek * P["gaff_piv"].transform * P["gaff_mi"].transform),
				"rijglijn": t3(giek * P["rijglijn"].transform), "roer": t3(P["rud"].transform), "zwaard": t3(P["board"].transform)}
			if soort == BootType.VLET:
				st["loper"] = t3(P["zwaardstang"].transform)
				st["hendel"] = t3(P["zwaardstang"].transform * P["loperpen"].transform)
			else: st["loper"] = t3(P["zwaarden"][1].transform)      # zelfde plek in de lijst van VletSpel
			st["vaan"] = t3(Transform3D(P["vane"]["vane"].basis, P["vane"]["root"].position + P["vane"]["vane"].position))
			for k in 4:
				var x: Transform3D = P["ropes"][k]["mi"].transform
				var dik: float = (P["ropes"][k]["mi"].mesh as CylinderMesh).top_radius
				x.basis = Basis(x.basis.x * dik, x.basis.y, x.basis.z * dik)
				st["lijn%d" % k] = t3(x)
			for z in [["grootzeil", "main"], ["fok", "jib"]]:
				var a: Array = (P[z[1]]["front"].mesh as ArrayMesh).surface_get_arrays(0)
				var r := []
				for w: Vector3 in a[Mesh.ARRAY_VERTEX]: r.append_array([w.x, w.y, w.z])
				st[z[0]] = r
			var h := []
			for k in 20: h.append(env.water_height(-250.0 + k * 17.0, -300.0 + k * 11.0, env.sim_time))
			st["water"] = h
			uit["standen"].append(st)
	if soort != BootType.VLET: return _klaar(map + "/spel_godot_%s.json" % soort, uit)
	# hekgolf: een boot die een bocht maakt en daarna vaart mindert
	var bw := BoatWaves.new()
	bw.setup(0)
	var bp := Vector2.ZERO
	var bt := 0.0
	for i in 1200:
		var koers := 0.12 * bt
		var bv := Vector2(cos(koers), sin(koers)) * (2.4 if bt < 15.0 else 1.3)
		bw.update(bt, bp, [{"id": "self", "p": bp, "vel": bv}])
		bp += bv * STAP
		bt += STAP
	var hek := []
	for k in 400: hek.append(bw.height_at(bw._slots[0].p + Vector2(-24.0 + (k % 20) * 1.7, -16.0 + int(k / 20) * 1.7), bw._t))
	uit["hekgolf"] = hek
	bw.free()
	var klank := []
	for k in 20:
		var w := SailingAudio.sterktes(k * 0.8, k * 0.24)
		klank.append([w.x, w.y, SailingAudio.klap_sterkte(k * 0.12), SailingAudio.dreun_deel(k * 0.12)])
	uit["geluid"] = klank
	_klaar(map + "/spel_godot.json", uit)

func _klaar(pad: String, uit: Dictionary) -> void:
	var f := FileAccess.open(pad, FileAccess.WRITE)
	f.store_string(JSON.stringify(uit))
	f.close()
	print("gemeten")
	quit()
