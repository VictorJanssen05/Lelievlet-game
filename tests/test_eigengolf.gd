extends SceneTree
## Eigen golf van de boot (scripts/core/eigen_golf.gd, naar froude.m, golfgetal_stil.m, kelvinhoek.m, kochin.m en
## golfweerstand.m): kielzoghoek op diep en ondiep water, rompsnelheid, en de golfweerstand van Michell (dunne romp)
## naast de DSYHS-tabel die de fysica gebruikt.

var fails := 0

func _ok(c: bool, msg: String) -> void:
	print("  [%s] %s" % ["PASS" if c else "FAIL", msg])
	if not c:
		fails += 1

func _initialize() -> void:
	var a0 := EigenGolf.kelvinhoek(0.0)
	_ok(absf(a0 - 19.47) < 0.05, "kielzoghoek diep water %.2f graden (asin 1/3 = 19,47)" % a0)
	var a5 := EigenGolf.kelvinhoek(0.5)
	var a8 := EigenGolf.kelvinhoek(0.8)
	var a95 := EigenGolf.kelvinhoek(0.95)
	_ok(absf(a5 - a0) < 0.3 and a8 > a5 + 2.0 and a95 > a8 + 10.0,
		"ondiep water opent het kielzog: Fh 0,5 %.1f / 0,8 %.1f / 0,95 %.1f graden" % [a5, a8, a95])
	# Plas 2,6 m diep: een lelievlet haalt hooguit ~3 m/s, Fh ~0,6, dus het kielzog blijft ~19,5 graden.
	var fh_max := EigenGolf.froude(3.0, 4.08, 2.6).y
	_ok(absf(EigenGolf.kelvinhoek(fh_max) - a0) < 0.5, "plas bij 3 m/s: Fh %.2f, kielzog %.1f graden" % [fh_max, EigenGolf.kelvinhoek(fh_max)])
	var vr := EigenGolf.froude(1.0, 4.08).z
	_ok(absf(vr - 2.53) < 0.02, "rompsnelheid lelievlet (Lwl 4,08 m) %.2f m/s = %.1f kn" % [vr, vr / 0.5144])
	var k := EigenGolf.golfgetal_stil(2.0)
	_ok(absf(k - 9.81 / 4.0) < 1e-6, "stilstaande dwarsgolf bij 2 m/s: k = g/V^2")
	_ok(is_nan(EigenGolf.golfgetal_stil(6.0, 2.6)), "geen dwarsgolf als V^2 > g h")
	# Michell tegen DSYHS: dunne-romptheorie overschat bij een brede vlet (B/L 0,38), dus Michell > DSYHS.
	var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/vlet_physics.json"))
	var w: Dictionary = _find(cfg, "golf_froude")
	for v: float in [2.0, 2.5]:
		var fn := v / sqrt(9.81 * 4.08)
		var dsyhs := 910.0 * 9.81 * _interp(fn, w["golf_froude"], w["golf_per_gewicht"])
		var mich := EigenGolf.golfweerstand(v, 4.08, 1.55, 0.25)
		_ok(mich > dsyhs and mich < 4.0 * dsyhs, "v %.1f m/s: Michell %.0f N, DSYHS %.0f N" % [v, mich, dsyhs])
	print("DONE %s" % ("FAIL" if fails > 0 else "OK"))
	quit(1 if fails > 0 else 0)

func _find(d: Variant, key: String) -> Variant:
	if d is Dictionary:
		if d.has(key):
			return d
		for v in d.values():
			var r: Variant = _find(v, key)
			if r != null:
				return r
	return null

func _interp(x: float, xs: Array, ys: Array) -> float:
	if x <= float(xs[0]):
		return float(ys[0])
	for i in range(1, xs.size()):
		if x <= float(xs[i]):
			var t := (x - float(xs[i - 1])) / (float(xs[i]) - float(xs[i - 1]))
			return lerpf(float(ys[i - 1]), float(ys[i]), t)
	return float(ys[ys.size() - 1])
