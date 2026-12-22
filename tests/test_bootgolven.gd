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

func _check_water_grid() -> void:
	var half_size := WaterSystem.WATER_HALF
	for segments in [100, 160, 220, 320]:
		var last := -half_size
		var valid := is_equal_approx(WaterSystem._grid_offset(-1.0, half_size), last)
		for i in range(1, segments + 1):
			var u := 2.0 * i / float(segments) - 1.0
			var x := WaterSystem._grid_offset(u, half_size)
			valid = valid and x > last and is_zero_approx(x + WaterSystem._grid_offset(-u, half_size))
			if segments == 220 and absf(x) <= 11.5:
				valid = valid and is_equal_approx(x - last, 0.25)
			last = x
		_ok(valid and is_equal_approx(last, half_size), "waterrooster symmetrisch en aansluitend (%d)" % segments)


func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	_check_water_grid()
	green = FileAccess.get_file_as_bytes(BoatWaves.GREEN_BIN).to_float32_array()
	_ok(green.size() == 384 * 256, "tabel geladen (%d waarden)" % green.size())
	_check_v()
	_check_fleet()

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


## The V stays on the water: straight on it is the old V, and what was made before a turn does not turn along.
func _check_v() -> void:
	var g := BoegGolf.new()
	var p := Vector2.ZERO
	var dir := Vector2(1, 0)
	var t := 0.0
	for i in 600:
		t += 1.0 / 60.0
		p += dir * 2.0 / 60.0
		g.volg("self", p, dir, 2.0, t)
	var a := g.arm("self", 1.0)
	var boeg := p + dir * BoegGolf.BOEG
	var fout := 0.0
	for j in a.size():
		var af := BoegGolf.AF[j] as float
		fout = maxf(fout, Vector2(a[j].x, a[j].y).distance_to(boeg + Vector2(-af, af * 0.354 + 0.44 * smoothstep(0.0, 1.5, af))))
	_ok(fout < 0.05, "rechtdoor is het de gewone V (%.3f m)" % fout)
	var kant := g.arm("self", 1.0)[8]
	for i in 90:      # 90 graden in 1,5 s
		t += 1.0 / 60.0
		dir = dir.rotated(-PI / 2.0 / 90.0)
		p += dir * 2.0 / 60.0
		g.volg("self", p, dir, 2.0, t)
	var naar := Vector2(kant.x, kant.y) + Vector2(1, 0) * 1.0 + Vector2(0, 1) * (2.0 * 1.5 * 2.0 / 3.0 * 0.354)
	var dicht := INF
	var b := g.arm("self", 1.0)
	for j in range(1, b.size()):
		dicht = minf(dicht, naar.distance_to(Geometry2D.get_closest_point_to_segment(naar, Vector2(b[j - 1].x, b[j - 1].y), Vector2(b[j].x, b[j].y))))
	_ok(dicht < 0.1, "na een bocht van 90 graden loopt de oude golf gewoon door in zijn eigen richting (%.2f m)" % dicht)


func _check_fleet() -> void:
	var scene := NetSpel.new()
	var boats_root := Node3D.new()
	root.add_child(boats_root)
	scene.net = NetClient.new()
	scene.net.mijn_id = 99
	scene.add_child(scene.net)
	for i in 9:
		var g := Node3D.new()
		boats_root.add_child(g)
		g.position = Vector3(i * 12.0, 0, 0)
		g.visible = i != 7
		scene.vloot[99 if i == 8 else i] = {"groep": g, "golf_vel": Vector2(2.25, 0)}
	var all := scene.golf_boten()
	_ok(all.size() == 7 and all[0].id == "net0", "alle zeven zichtbare tegenstanders, zonder eigen boot")
	var near := BoatWaves.nearby(all, Vector2.ZERO, 36.0)
	_ok(near.size() == 3, "dichtbij volledige berekening, veraf tabel")
	var sys := WaterSystem.new()
	root.add_child(sys)
	sys.boat_waves = BoatWaves.new()
	sys.add_child(sys.boat_waves)
	var bw := sys.boat_waves
	bw.setup(128)
	var data := FileAccess.get_file_as_bytes("res://data/bootgolf_ver.bin")
	_ok(data.size() == 128*48*16*3, "zestien snelheden voor verre boten")
	sys._far_waves = ImageTexture.create_from_image(Image.create_from_data(128,768,false,Image.FORMAT_RGB8,data))
	sys.mat_inner = ShaderMaterial.new()
	sys.mat_outer = ShaderMaterial.new()
	sys.mat_inner.shader = load("res://shaders/water.gdshader")
	sys.mat_outer.shader = load("res://shaders/water_woest.gdshader")
	var boats := []
	for b in near:
		boats.append({"id": b.id, "press": BoatWaves.generic_sources(b.xf), "vel": b.vel})
	sys.update_boat_waves(1.0, Vector2.ZERO, boats, PackedVector2Array(), all)
	for mat in [sys.mat_inner, sys.mat_outer]:
		var modes: PackedVector2Array = mat.get_shader_parameter("u_far_speed")
		_ok(mat.get_shader_parameter("u_far_count") == 7 and modes[0].y == 1 and modes[6].y == 0, "netwerkboten en overlapcorrectie in "+mat.shader.resource_path)
	_ok(bw._mat.get_shader_parameter("u_draw") == Vector4(0,1,1,1) and bw._pmat.get_shader_parameter("u_draw") == Vector4.ZERO, "netwerksporen zijn zichtbaar zonder extra lokale krachten")
	# Test one moving ship in isolation. Its pressure field has two shoulders
	# already beside the hull, well forward of the stern.
	bw.update(1.01, Vector2.ZERO, [boats[0]], PackedVector2Array())
	var left := bw.height_at(Vector2(1.75,1.0),1.01,green)
	var right := bw.height_at(Vector2(1.75,-1.0),1.01,green)
	_ok(left > 0.005 and absf(left-right) < 0.0001, "boeggolf aan twee zijden naast voorschip (%.1f mm)" % (left*1000))
	var atlas := (data[((6*48+4)*128+9)*3]-128)*0.001
	_ok(absf(atlas-left) < 0.008, "verre golf sluit aan op drukveld (%.1f mm)" % (atlas*1000))
	sys.update_boat_waves(1.02, Vector2.ZERO, [], PackedVector2Array(), [])
	_ok(not bw.has_track("net0") and sys.mat_inner.get_shader_parameter("u_far_count") == 0 and is_zero_approx(bw.height_at(Vector2(1.75,1),1.02,green)), "vertrokken spelers laten geen vast spoor achter")
	sys.free()
	boats_root.free()
	scene.free()
