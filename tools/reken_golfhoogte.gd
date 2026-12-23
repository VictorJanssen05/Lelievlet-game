extends SceneTree
## Rekent uit hoe hoog de golven van elke boot horen te zijn: de tabel GolfSporen.HOGER.
## Draaien: godot --headless --path . -s tools/reken_golfhoogte.gd   (drukt de tabel af, past niets aan)
##
## Golven kosten energie, en die energie is precies de golfweerstand die de boot voelt. De energie gaat met het kwadraat
## van de hoogte. Dus: factor = wortel(golfweerstand uit de fysica van de boot / golfweerstand van de golven die we tekenen).
##
## Golfweerstand van een rij drukpunten V_j (m³) op x_j met vaart v, waterdiepte H en voetafdruk A (zie build_wave_green.py):
##   R = rho g / (2 pi) * integraal over theta van -pi/2 tot pi/2 van
##       k² cos(theta) w² |som V_j e^(-i k cos(theta) x_j)|² e^(-2 (k A)²) / |D'(k)|
## met w² = g k tanh(k H) = (k v cos(theta))² en D(k) = w² - (k v cos(theta))².

const RHO := 1000.0
const G := 9.81
const H := 2.0
const A := 0.28
const N := 4000


func _initialize() -> void:
	_reken.call_deferred()


static func golfweerstand(bronnen: Array, v: float, a := A) -> float:
	var som := 0.0
	var dth := PI / N
	for i in N:
		var c := cos(-PI / 2.0 + (i + 0.5) * dth)
		var q := v * v * c * c / G              # tanh(k H) = k q
		if q >= H:
			continue                             # hier loopt geen golf mee: de boot is sneller dan elke golf in dit water
		var k := 1.0 / q
		for _s in 60:
			k = tanh(k * H) / q
		if k * a > 6.0:
			continue
		var w2 := G * k * tanh(k * H)
		var ch := cosh(minf(k * H, 300.0))
		var d := G * tanh(k * H) + G * k * H / (ch * ch) - 2.0 * k * v * v * c * c
		var re := 0.0
		var im := 0.0
		for b: Vector3 in bronnen:
			re += b.z * cos(k * c * b.x)
			im += b.z * sin(k * c * b.x)
		som += k * k * c * w2 * (re * re + im * im) * exp(-2.0 * k * k * a * a) / absf(d) * dth
	return RHO * G / TAU * som


func _reken() -> void:
	var xf := Transform3D.IDENTITY
	print("vlet")
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/vlet_physics.json"))["weerstand"]
	for v: float in [0.8, 1.0, 1.25, 1.5, 1.75, 2.0, 2.25, 2.5, 2.75, 3.0, 3.5]:
		var br := GolfSporen.naar_buiten("vlet", GolfSporen.vlet_bronnen(xf, 0.0, 900.0), v, false)
		_regel(v, 900.0 * G * ThorPhysics._tabel(w["golf_froude"], w["golf_per_gewicht"], v / sqrt(G * 4.7)), br)
	print("thor")
	for v: float in [1.5, 2.0, 2.5, 3.0, 3.3, 3.62]:
		var t := ThorPhysics.new()
		t.u = v
		var br := BoatWaves.generic_sources(xf, 3.48 * t.golf_deel(), ThorPhysics.LWL)
		var rr := ThorPhysics._tabel(ThorPhysics.FN_TAB, ThorPhysics.RR_TAB, v / sqrt(G * ThorPhysics.LWL)) * ThorPhysics.MASS * G
		_regel(v, rr, br)
		print("      met de brede druk: %.2f" % sqrt(rr / golfweerstand(br, v, 0.45)))
	print("avontuur")
	for v: float in [1.5, 2.0, 2.5, 3.0]:
		var a := WachtschipPhysics.new()
		a.u = v
		var fn := v / sqrt(G * WachtschipPhysics.LWL)
		var kop: float = 0.5 * RHO * a.vorm["wet_s"] * WachtschipPhysics.CR * v * v      # het vaste deel is wervelweerstand, het deel met fn^4 golven
		var br := []
		var plek := a.get_transform().affine_inverse()
		for b: Vector3 in GolfSporen.avontuur_bronnen(a):
			var p := plek * Vector3(b.x, 0.0, b.y)
			br.append(Vector3(p.x, p.z, b.z))
		_regel(v, kop * pow(fn / 0.30, 4.0), br)
		_regel(v, kop * (1.0 + pow(fn / 0.30, 4.0)), br)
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
		var m3 := PackedFloat32Array()
		m3.resize(RibPhysics.SECTIES)
		for i in 2400:
			r.throttle = clampf(r.throttle + (doel - r.speed) * 0.004, 0.0, 1.0)
			r.step(env, null, 1.0 / 60.0)
			env.sim_time += 1.0 / 60.0
			if i >= 1800:
				var dr := r.drukken()
				for j in m3.size():
					m3[j] += dr[j] / 600.0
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
		_regel(v, kracht - lucht - huid, RibPhysics.bronnen_uit(xf, m3))
	print("baldur")
	for doel: float in [1.0, 1.5, 2.0, 2.5, 3.0, 4.0, 5.0, 6.0, 7.0, 9.0, 11.0]:
		var b := BaldurPhysics.new()
		b.reset_state(0, 0, PI / 2)
		b.start_engine()
		var weg := 0.0
		var v := 0.0
		var m3 := PackedFloat32Array()
		m3.resize(BaldurPhysics.SECTIES)
		for i in 2400:
			b.lever = clampf(b.lever + (doel - b.speed) * 0.003, 0.0, 1.0)
			b.step(env, null, 1.0 / 60.0)
			env.sim_time += 1.0 / 60.0
			if i >= 1800:
				var dr := b.drukken()
				for j in m3.size():
					m3[j] += dr[j] / 600.0
				weg += b.water_weerstand / 600.0
				v += b.speed / 600.0
		_regel(v, weg, BaldurPhysics.bronnen_van(xf, m3))
	quit()


func _regel(v: float, echt: float, bronnen: Array) -> void:
	var r := golfweerstand(bronnen, v)
	print("  %5.2f m/s: boot %7.1f N, getekend %7.1f N, factor %.2f" % [v, echt, r, sqrt(maxf(echt, 0.0) / maxf(r, 1e-6))])
