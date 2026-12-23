extends SceneTree
## Controle zonder beeld: godot --headless --path . -s tools/golfproef/controle.gd
const GolfNieuw := preload("golf_nieuw.gd")
const Meer := preload("meer.gd")
var fout := 0


func ok(goed: bool, wat: String) -> void:
	print("  [%s] %s" % ["PASS" if goed else "FAIL", wat])
	fout += int(not goed)


func _initialize() -> void:
	for geval: Array in [[2, 1000.0, 2.6], [4, 1000.0, 2.6], [6, 1000.0, 2.6], [8, 1000.0, 2.6], [6, 20000.0, 4.0]]:
		var env := GolfNieuw.new()
		env.golf_map_cb = func(_u: float, _w: float) -> Vector2: return Vector2(env.hs_tp.y, env.hs_tp.y)
		env.golf_at_cb = func(_x: float, _z: float) -> Vector2: return env.hs_tp
		env.wind_speed = GolfVeld.beaufort(geval[0])
		env.strijk = geval[1]
		env.diepte = geval[2]
		env.rebuild_waves()
		var naam := "%d Bft, %d m strijklengte" % [geval[0], geval[1]]
		var r := RandomNumberGenerator.new()
		r.seed = 3
		var som := 0.0; var kw := 0.0; var fout_h := 0.0; var jmin := 9.0; var kub := 0.0
		const M := 2500
		var hs := []
		for i in M:
			var x := r.randf() * 500.0; var z := r.randf() * 500.0; var t := r.randf() * 300.0
			var h := env.water_height(x, z, t)
			hs.append(h); som += h; kw += h * h
			var d := env.gerstner(x, z, t)
			fout_h = maxf(fout_h, absf(env.water_height(x + d.x, z + d.z, t) - d.y))
			jmin = minf(jmin, env._jacobiaan(x, z, t))
		var gem := som / M
		var sd := sqrt(kw / M - gem * gem)
		for h: float in hs:
			kub += pow((h - gem) / sd, 3.0) / M
		print("%s: Hs %.3f m, Tp %.2f s, scherpte %.2f, schuim onder J %.2f, scheefheid %.2f, gemiddelde %.4f m" % [naam, env.hs_tp.x, env.hs_tp.y, env.lam, env.j_schuim, kub, gem])
		ok(absf(4.0 * sd / env.hs_tp.x - 1.0) < 0.15, "gemeten golfhoogte %.3f m klopt met Hs" % (4.0 * sd))
		ok(absf(gem) < 0.05 * env.hs_tp.x, "water staat gemiddeld op 0")
		ok(jmin > 0.0, "geen top slaat door zichzelf heen (kleinste J %.2f)" % jmin)
		ok(fout_h < maxf(0.03 * env.hs_tp.x, 0.002), "hoogte voor de boot = hoogte in beeld, grootste verschil %.1f mm" % (fout_h * 1000.0))
	# varen: tijd per stap en geen gekke sprongen
	for nieuw: bool in [false, true]:
		var env := GolfNieuw.new()
		env.golf_map_cb = func(_u: float, _w: float) -> Vector2: return Vector2(env.hs_tp.y, env.hs_tp.y)
		env.golf_at_cb = func(_x: float, _z: float) -> Vector2: return env.hs_tp
		env.nieuw = nieuw
		env.wind_speed = GolfVeld.beaufort(4)
		env.rebuild_waves()
		var lake := Meer.new()
		var rib := RibPhysics.new()
		rib.reset_state(0, 0, 0.3, 0.05)
		rib.trim = 0.4
		rib.throttle = 0.6
		var t0 := Time.get_ticks_usec()
		for i in 1200:
			rib.steer = 0.3 if i % 600 > 400 else 0.0
			rib.step(env, lake, 1.0 / 60.0)
			env.sim_time += 1.0 / 60.0
		print("%s golven: %.2f ms per stap van 16,7 ms, %.0f km/u" % ["nieuwe" if nieuw else "huidige", (Time.get_ticks_usec() - t0) / 1.2e6, rib.speed * 3.6])
		ok(rib.speed > 5.0 and not rib.is_capsized() and is_finite(rib.pos.x), "de RIB vaart gewoon door")
	print("DONE %s" % ("FAIL" if fout > 0 else "OK"))
	quit(1 if fout > 0 else 0)
