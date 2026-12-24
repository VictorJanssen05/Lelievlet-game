extends SceneTree
## Drukt van elke motorboot en van de vlet af hoeveel kracht hij bij elke vaart aan golven kwijt is (N), uit zijn eigen natuurkunde.
## Die getallen staan in tools/kielzog/maak_kielzog.m: de golven achter een boot nemen precies die energie mee.
## Draaien: godot --headless --path . -s tools/kielzog/reken_weerstand.gd      (past niets aan)
## Verandert de weerstand van een boot, neem de getallen dan over in maak_kielzog.m en draai dat opnieuw.

const RHO := 1000.0
const G := 9.81


func _initialize() -> void:
	_reken.call_deferred()


func _reken() -> void:
	print("vlet")
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vlet_physics.json"))["weerstand"]
	for v: float in [0.8, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0, 3.5]:
		_regel(v, 900.0 * G * ThorPhysics._tabel(w["golf_froude"], w["golf_per_gewicht"], v / sqrt(G * 4.7)))
	print("thor")
	for v: float in [1.5, 2.0, 2.5, 3.0, 3.3, 3.62]:
		var t := ThorPhysics.new()
		t.u = v
		var rr := ThorPhysics._tabel(ThorPhysics.FN_TAB, ThorPhysics.RR_TAB, v / sqrt(G * ThorPhysics.LWL)) * ThorPhysics.MASS * G
		_regel(v, rr)
	print("avontuur")
	for v: float in [1.5, 2.0, 2.5, 3.0]:
		var a := WachtschipPhysics.new()
		a.u = v
		var fn := v / sqrt(G * WachtschipPhysics.LWL)
		var kop: float = 0.5 * RHO * a.vorm["wet_s"] * WachtschipPhysics.CR * v * v      # het vaste deel is wervelweerstand, het deel met fn^4 golven
		_regel(v, kop * pow(fn / 0.30, 4.0))
	print("rib")
	var env := EnvState.new()
	env.wind_speed = 0.0
	env.rebuild_waves()
	for doel: float in [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 9.0, 11.0]:
		var r := RibPhysics.new()
		r.reset_state(0, 0, PI / 2, 0.1)
		r.trim = 0.5
		var kracht := 0.0
		var v := 0.0
		var nat := 0.0
		for i in 2400:
			r.throttle = clampf(r.throttle + (doel - r.speed) * 0.004, 0.0, 1.0)
			r.step(env, null, 1.0 / 60.0)
			env.sim_time += 1.0 / 60.0
			if i >= 1800:
				kracht += r.thrust * r.basis.x.dot(r.vel.normalized()) / 600.0
				v += r.speed / 600.0
				nat += r.wet_frac / 600.0
		var vlak := 0.0
		for a: float in r._area:
			vlak += a
		vlak *= nat
		var lucht := 0.6 * RibPhysics.AIR_CDA * v * v
		var huid := 0.5 * RHO * vlak * RibPhysics.CF * v * v
		var traag := vlak * RibPhysics.LOW_DRAG * v
		print("  (stuw %.0f N, lucht %.0f, huid %.0f, traag %.0f)" % [kracht, lucht, huid, traag])
		_regel(v, kracht - lucht - huid)
	for soort: String in Bijboot.SOORTEN:
		print(soort)
		for doel: float in [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 9.0, 11.0, 13.0, 16.0]:
			var b := Bijboot.fysica(soort)
			b.reset_state(0, 0, PI / 2)
			b.start_engine()
			var weg := 0.0
			var v := 0.0
			for i in 2400:
				b.lever = clampf(b.lever + (doel - b.speed) * 0.003, 0.0, 1.0)
				b.step(env, null, 1.0 / 60.0)
				env.sim_time += 1.0 / 60.0
				if i >= 1800:
					weg += b.water_weerstand / 600.0
					v += b.speed / 600.0
			_regel(v, weg)
	quit()


func _regel(v: float, kracht: float) -> void:
	print("  %5.2f m/s: %7.1f N" % [v, kracht])
