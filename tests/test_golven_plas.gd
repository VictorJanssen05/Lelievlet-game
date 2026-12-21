extends SceneTree
## Windgolven op de Kralingse Plas (scripts/core/golf_veld.gd, naar de MATLAB-bestanden golfgroei.m,
## strijklengte.m en golfveld_init.m): groeikrommen tegen de controlewaarden, strijklengte en Hs over de plas
## (hogerwal vlak, lagerwal hoogst), en het golfveld: 4 sqrt(variantie) van de hoogte = de Hs van dat punt.

var fails := 0

func _ok(c: bool, msg: String) -> void:
	print("  [%s] %s" % ["PASS" if c else "FAIL", msg])
	if not c:
		fails += 1

func _initialize() -> void:
	var a := GolfVeld.golfgroei(GolfVeld.beaufort(5), INF, INF, INF)
	_ok(absf(a.x - 2.15) < 0.02 and absf(a.y - 7.2) < 0.06, "Bft 5 open zee: Hs %.2f m, Tp %.1f s (2,15 / 7,2)" % [a.x, a.y])
	var b := GolfVeld.golfgroei(GolfVeld.beaufort(6), 3000.0, INF, 4.0)
	_ok(absf(b.x - 0.3) < 0.04 and absf(b.y - 2.4) < 0.1, "Bft 6, 3 km, 4 m diep: Hs %.2f m, Tp %.1f s (~0,3 / ~2,4)" % [b.x, b.y])
	var ondiep := GolfVeld.golfgroei(10.0, 3000.0, INF, 1.0)
	var diep := GolfVeld.golfgroei(10.0, 3000.0, INF, INF)
	_ok(ondiep.x < 0.9 * diep.x, "ondiep water remt de groei (%.2f m tegen %.2f m)" % [ondiep.x, diep.x])

	var lake := LakeData.new()
	lake.load_from_file("res://data/plas.json")
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = 6.2
	env.golf_map_cb = Callable(lake, "update_golfgroei")
	env.golf_at_cb = Callable(lake, "golf_at")
	lake.rebuild_fetch(env.wind_base_from)
	var t0 := Time.get_ticks_msec()
	env.rebuild_waves()
	print("    golfveld van de plas: %d ms" % (Time.get_ticks_msec() - t0))
	_ok(env.spec_on, "golfveld aan")
	# Hs over de plas: grootste en kleinste op open water
	var hs_max := 0.0
	var p_max := Vector2.ZERO
	var f_max := 0.0
	for j in range(LakeData.AMP_N):
		for i in range(LakeData.AMP_N):
			var c := j * LakeData.AMP_N + i
			if lake.hs_grid[c] > hs_max:
				hs_max = lake.hs_grid[c]
				p_max = Vector2(lake.amp_min + i * lake.amp_cell, lake.amp_min + j * lake.amp_cell)
				f_max = lake.strijk_grid[c]
	print("    4 Bft uit ZW: hoogste Hs %.3f m bij strijklengte %.0f m, Tp %.2f..%.2f s" % [hs_max, f_max, lake.golf_tp_bereik.x, lake.golf_tp_bereik.y])
	_ok(hs_max > 0.04 and hs_max < 0.2, "Hs op de plas bij 4 Bft tussen 4 en 20 cm")
	# vlak onder de hogerwal: loop vanaf het hoogste punt bovenwinds tot net voor de wal
	var up := Vector2(sin(env.wind_base_from), -cos(env.wind_base_from))
	var q := p_max
	while lake.land_sdf(q.x + up.x * 8.0, q.y + up.y * 8.0) < 0.0:
		q += up * 4.0
	var hs_hoger := lake.golf_at(q.x, q.y).x
	_ok(hs_hoger < 0.35 * hs_max, "onder de hogerwal bijna vlak (%.3f m tegen %.3f m aan lagerwal)" % [hs_hoger, hs_max])
	# het golfveld: variantie van de hoogte (gedeeld door de lokale Hs) over plekken en tijden rond dat punt.
	# Op een vaste plek tellen de richtingen van één band samen op (zelfde frequentie), dus over de ruimte.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var n := 0
	var s2 := 0.0
	for k in range(4000):
		var p := p_max + Vector2(rng.randf_range(-40.0, 40.0), rng.randf_range(-40.0, 40.0))
		var hs_p := lake.golf_at(p.x, p.y).x
		if hs_p < 0.5 * hs_max:
			continue
		var h := env.water_height(p.x, p.y, rng.randf_range(0.0, 600.0))
		s2 += (h / hs_p) * (h / hs_p)
		n += 1
	var verh := 4.0 * sqrt(s2 / maxf(n, 1))
	print("    golfveld rond dat punt: 4 sqrt(variantie) / Hs = %.3f (%d monsters)" % [verh, n])
	_ok(n > 1000 and absf(verh - 1.0) < 0.1, "4 sqrt(variantie) van het golfveld = Hs (binnen 10 %)")
	print("=== DONE: %d failure(s) ===" % fails)
	quit(1 if fails > 0 else 0)
