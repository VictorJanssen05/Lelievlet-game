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
		bw.update(t, Vector2(u * t, 0.0), press)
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

func _initialize() -> void:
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

	print("=== DONE: %d failure(s) ===" % fails)
	quit(1 if fails > 0 else 0)
