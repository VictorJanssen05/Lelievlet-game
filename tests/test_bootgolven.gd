extends SceneTree
## Boat waves (scripts/render/boat_waves.gd): the CPU copy of the GPU sum, for a hull that sails a
## straight line. Checks the physics: flat water around a boat at rest, waves inside the Kelvin wedge
## (19.5 deg) and not outside it, and wave height that grows with speed (Froude number).

var fails := 0
var green := PackedFloat32Array()

func _ok(c: bool, msg: String) -> void:
	print("  [%s] %s" % ["PASS" if c else "FAIL", msg])
	if not c:
		fails += 1

## Sail along +x at speed u for 20 s (7 sources over 4.7 m, 0.9 m3), return the BoatWaves at t = 20.
func _sail(u: float) -> BoatWaves:
	var bw := BoatWaves.new()
	root.add_child(bw)
	bw.setup(64)
	var dt := 1.0 / 30.0
	var t := 0.0
	while t < 20.0:
		t += dt
		var press: Array[Vector3] = []
		for s in range(BoatWaves.SOURCES):
			var xo := -2.35 + 4.7 * (s + 1.0) / (BoatWaves.SOURCES + 1.0)
			var w := 1.0 - pow(2.0 * xo / 4.7, 2.0)
			press.append(Vector3(u * t + xo, 0.0, 0.9 * w / 4.666))
		bw.update(t, Vector2(u * t, 0.0), [{"id": "self", "press": press, "vel": Vector2(u, 0.0)}], PackedVector2Array())
	return bw

## Largest |height| on a cross line x_behind metres behind the bow-mid, between two angles off the track.
func _max_band(bw: BoatWaves, u: float, behind: float, a0: float, a1: float) -> float:
	var m := 0.0
	var x := u * 20.0 - behind
	for i in range(41):
		var ang := deg_to_rad(lerpf(a0, a1, i / 40.0))
		var y := behind * tan(ang)
		m = maxf(m, absf(bw.height_at(Vector2(x, y), 20.0, green)))
	return m

## Independently integrate z² times local draft over the horizontal projection
## of the reference hull. A Gaussian exp(-r²/4A²) has transverse variance 2A².
func _check_hull() -> void:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var h := phys.hydro
	var y := -h.rest_keel_depth - h.keel_y_local
	var volume := 0.0
	var moment := 0.0
	const N := 48
	for i in h.n_tris:
		var a := h._v_local[h._tri_ia[i]]
		var b := h._v_local[h._tri_ib[i]]
		var c := h._v_local[h._tri_ic[i]]
		var da := -h._tri_n[i].y * (b-a).cross(c-a).length() / (2.0*N*N)
		for j in N:
			for k in range(N-j):
				for u in [1.0/3.0, 2.0/3.0]:
					if j + k + 2.0*u >= N:
						continue
					var p: Vector3 = a + (b-a)*((j+u)/N) + (c-a)*((k+u)/N)
					var dv := maxf(-p.y-y,0.0)*da
					volume += dv
					moment += dv*p.z*p.z
	var bw := BoatWaves.new()
	root.add_child(bw)
	bw.setup(64)
	var radius := sqrt(moment/(2.0*volume))
	_ok(absf(radius-bw.footprint_a)<0.001, "drukbreedte uit romp: A = %.4f m" % radius)
	var env := EnvState.new()
	env.wind_speed = 0.0
	env.rebuild_waves()
	for roll in [0.0, 0.25, -0.25]:
		var xf := Transform3D(Basis(Vector3.RIGHT, roll), Vector3(0,y,0))
		h.integrate_hydrostatics(xf.origin, xf.basis, Vector3.ZERO, Vector3.ZERO, env)
		bw.clear()
		var sources := bw.player_sources(xf,h,0.016)
		var total := 0.0
		var center := Vector2.ZERO
		for src in sources:
			total += src.z
			center += Vector2(src.x,src.y)*src.z
		var sum_v := 0.0
		for v in h.wave_volume:
			sum_v += v
		_ok(absf(sum_v-h.submerged_volume)<0.0001 and absf(total-h.total_mass/1000.0)<0.0001,
			"volume en belasting bij %.1f graden" % rad_to_deg(roll))
		if roll == 0.0:
			var vel := Vector2(2.2,0.0)
			var drag := bw.pressure_drag(sources,vel)
			var limited := bw.radiating_sources(sources,vel,0.25*drag)
			_ok(drag>0 and is_equal_approx(bw.pressure_drag(limited,vel),0.25*drag), "vermogen begrensd door golfweerstand")
			_ok(bw.radiating_sources(sources,vel,2.0*drag)==sources, "geen versterking als de weerstand hoger is")
			_ok(absf(center.y/total)<0.001, "rechte romp heeft symmetrische druk")


func _initialize() -> void:
	_check_hull()
	green = FileAccess.get_file_as_bytes(BoatWaves.GREEN_BIN).to_float32_array()
	_ok(green.size() == 384 * 256, "tabel geladen (%d waarden)" % green.size())

	var rest := _sail(0.0)
	var flat := 0.0
	for p in [Vector2(3.5, 0.0), Vector2(0.0, 2.0), Vector2(-4.0, 1.0), Vector2(8.0, 6.0)]:
		flat = maxf(flat, absf(rest.height_at(p, 20.0, green)))
	_ok(flat < 0.004, "stilliggende boot: water naast de romp vlak (%.1f mm)" % (flat * 1000.0))

	var bw := _sail(2.2)
	# Just outside the cusp line the wave has one more trough (Airy tail), so "outside" starts at 30 deg.
	var inside := _max_band(bw, 2.2, 22.0, 10.0, 21.0)
	var outside := _max_band(bw, 2.2, 22.0, 30.0, 45.0)
	print("    2.2 m/s, 22 m achter: in de wig %.1f cm, buiten %.2f cm" % [inside * 100.0, outside * 100.0])
	_ok(inside > 0.01 and inside < 0.10, "golven in de Kelvin-wig van 1-10 cm (%.1f cm)" % (inside * 100.0))
	_ok(outside < 0.3 * inside, "buiten de wig (30-45 graden) veel kleiner")

	var slow := _max_band(_sail(1.5), 1.5, 10.0, 0.0, 19.5)
	var fast := _max_band(_sail(2.5), 2.5, 10.0, 0.0, 19.5)
	print("    10 m achter: 1.5 m/s %.1f cm, 2.5 m/s %.1f cm" % [slow * 100.0, fast * 100.0])
	_ok(fast > 2.0 * slow, "sneller (hoger Froude-getal) geeft veel hogere golven")

	# A boat that appears (start, reset) must not send out a ring: its track is filled in as if it had
	# lain there for 20 s.
	var fresh := BoatWaves.new()
	root.add_child(fresh)
	fresh.setup(64)
	var still: Array[Vector3] = []
	for s in range(BoatWaves.SOURCES):
		still.append(Vector3(-2.0 + 0.66 * s, 0.0, 0.9 / BoatWaves.SOURCES))
	fresh.update(0.5, Vector2.ZERO, [{"id": "self", "press": still, "vel": Vector2.ZERO}], PackedVector2Array())
	var ring := 0.0
	for r in [3.0, 5.0, 8.0, 12.0]:
		ring = maxf(ring, absf(fresh.height_at(Vector2(r, 2.0), 0.5, green)))
	_ok(ring < 0.004, "boot die net verschijnt: geen startring (%.1f mm)" % (ring * 1000.0))

	# The hull feels only the unsteady part of its own waves: nothing sailing straight on, something
	# after a turn (the steady part is the wave resistance in the physics already).
	var hull := [Vector2(2.2 * 20.0 + 1.5, 0.0), Vector2(2.2 * 20.0, 0.9), Vector2(2.2 * 20.0 - 1.5, -0.9)]
	var straight := 0.0
	for p in hull:
		straight = maxf(straight, absf(bw.own_felt_at(p, 20.0, green)))
	var turn := BoatWaves.new()
	root.add_child(turn)
	turn.setup(64)
	var t := 0.0
	var pos := Vector2.ZERO
	var hd := 0.0
	while t < 24.0:
		t += 1.0 / 30.0
		if t > 20.0:
			hd += deg_to_rad(20.0) / 30.0
		var dir := Vector2(cos(hd), sin(hd))
		pos += dir * 2.2 / 30.0
		var press: Array[Vector3] = []
		for k in range(BoatWaves.SOURCES):
			var xo := -2.35 + 4.7 * (k + 1.0) / (BoatWaves.SOURCES + 1.0)
			var c := pos + dir * xo
			press.append(Vector3(c.x, c.y, 0.9 * (1.0 - pow(2.0 * xo / 4.7, 2.0)) / 4.666))
		turn.update(t, pos, [{"id": "self", "press": press, "vel": dir * 2.2, "pose": Vector3(pos.x, pos.y, hd)}], PackedVector2Array())
	var bent := 0.0
	var d2 := Vector2(cos(hd), sin(hd))
	for o in [1.5, 0.0, -1.5]:
		bent = maxf(bent, absf(turn.own_felt_at(pos + d2 * o + d2.orthogonal() * 0.9, t, green)))
	print("    eigen golf onder de romp: rechtdoor %.2f mm, na een bocht van 80 graden %.1f mm" % [straight * 1000.0, bent * 1000.0])
	_ok(straight < 0.001, "rechtdoor voelt de romp zijn eigen golven niet (dat is de golfweerstand)")
	_ok(bent > 5.0 * straight and bent > 0.002, "na een bocht voelt de romp zijn eigen golven wel")

	print("=== DONE: %d failure(s) ===" % fails)
	quit(1 if fails > 0 else 0)
