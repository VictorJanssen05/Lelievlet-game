extends RefCounted
# Metingen van de vaarroute in Godot, voor zeilkern/route/test_route.cpp: oever, waterstand, golven, bruggen, sluisdeuren.

func meet(lake: LakeData) -> void:
	var env := EnvState.new()
	env.amp_scale_cb = lake.amp_scale
	var r := lake.route
	var wind := deg_to_rad(225.0)
	lake.rebuild_fetch(wind)
	var bereik := lake.update_golfgroei(7.5, wind)
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var plekken := []
	var lijn: Array = Vaarroute.route["lijn"]
	for i in 3000:
		var k := rng.randi_range(0, lijn.size() - 2)
		var t := rng.randf()
		var x: float = lerpf(lijn[k][0], lijn[k + 1][0], t) + rng.randf_range(-30.0, 30.0)
		var z: float = lerpf(lijn[k][1], lijn[k + 1][1], t) + rng.randf_range(-30.0, 30.0)
		if i % 4 == 0:      # vaak vlak bij de sluizen
			var s: Dictionary = Vaarroute.sluizen[i / 4 % 2]
			var p: Vector2 = (s["a"] as Vector2).lerp(s["b"], rng.randf_range(-0.3, 1.3)) + s["q"] * rng.randf_range(-5.0, 5.0)
			x = p.x
			z = p.y
		var m := Vaarroute.mast_kracht(Vector2(x, z), Vector2(1.0, 0.5))
		plekken.append([x, z, lake.land_sdf(x, z), Vaarroute.gebied(x, z), Vaarroute.peil_vast(x, z), lake.golf_at(x, z).x, lake.golf_at(x, z).y, lake.amp_at(x, z, 0), lake.amp_at(x, z, 1),
			0 if Vaarroute.brug_boven(Vector2(x, z)).is_empty() else 1, m.x, m.y, Vaarroute.knop_bij(Vector2(x, z))])
	# schutten: aan allebei de sluizen op de knop drukken, en dan kijken hoe het water en de deuren lopen
	var tijden := []
	for nr in 2:
		var s: Dictionary = Vaarroute.sluizen[nr]
		var mid: Vector2 = (s["a"] as Vector2).lerp(s["b"], 0.5)
		tijden.append([nr, r.schut(mid, 100.0, [mid])])
		for i in 24:
			var t := 100.0 + i * 2.0
			var d := []
			for kant in 2:
				for b: Array in r.deuren_bij((s["a"] if kant == 0 else s["b"]).x, (s["a"] if kant == 0 else s["b"]).y + 4.0, t).map(func(q): return [q["a"].x, q["a"].y, q["b"].x, q["b"].y]): d.append_array(b)
			tijden.append([t, r.kolk_peil(nr, t), r.deur_open(nr, 0, t), r.deur_open(nr, 1, t), r.bezig(nr, t), d])
	var f := FileAccess.open("res://unreal/zeilkern/route/route_meting.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"bereik": [bereik.x, bereik.y], "plekken": plekken, "tijden": tijden}, "", true, true))
	f.close()
