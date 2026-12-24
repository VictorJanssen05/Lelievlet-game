extends SceneTree
## Headless test: de spiegelcamera (WaterSystem) laat alles onder de waterlijn weg en houdt de rest op zijn plek.
## Zonder dat stond het stuk paal onder water als spiegelbeeld boven en achter de paal.
## Run: godot --headless --path . --script res://tests/test_weerspiegeling.gd

var _fouten := 0


func _check(ok: bool, tekst: String) -> void:
	print("  [PASS] " if ok else "  [FAIL] ", tekst)
	if not ok:
		_fouten += 1


## Plek in beeld (x, y) en diepte (z): in beeld is z tussen -1 en 1.
func _beeld(pr: Projection, cam: Transform3D, p: Vector3) -> Vector3:
	var l := cam.affine_inverse() * p
	var c := pr * Vector4(l.x, l.y, l.z, 1.0)
	return Vector3(c.x, c.y, c.z) / c.w


func _initialize() -> void:
	print("=== Weerspiegeling ===")
	var recht := Projection.create_perspective(55.0, 16.0 / 9.0, 0.35, 12000.0)
	for geval: Array in [[-6.0, 0.35, 0.0], [-1.9, 0.05, -0.08], [-40.0, 0.9, -2.1]]:      # [hoogte camera, kijkt omhoog (rad), waterpeil]
		var peil: float = geval[2]
		var cam := Transform3D(Basis.from_euler(Vector3(geval[1], 0.7, 0.0)), Vector3(12.0, peil + geval[0], -5.0))
		var schuin := WaterSystem.schuin_voorvlak(recht, cam, peil)
		var onder := 0
		var boven := 0
		var verschoven := 0.0
		var n_onder := 0
		var n_boven := 0
		for i in 4000:
			var r := Vector3(sin(i * 1.7), sin(i * 2.9), -1.0) * Vector3(0.9, 0.5, 1.0)
			var p := cam * (r * (1.0 + pow(float(i) / 4000.0, 3.0) * 6000.0))
			if absf(p.y - peil) < 0.01:
				continue
			var a := _beeld(recht, cam, p)
			var b := _beeld(schuin, cam, p)
			verschoven = maxf(verschoven, Vector2(a.x - b.x, a.y - b.y).length())
			var ziet := b.z >= -1.0 and b.z <= 1.0001
			if p.y < peil:
				n_onder += 1
				onder += int(ziet)
			else:
				n_boven += 1
				boven += int(ziet)
		_check(n_onder > 20 and onder == 0, "camera %.1f m onder water: niets onder de waterlijn in beeld (%d punten)" % [-geval[0], n_onder])
		_check(n_boven > 20 and boven == n_boven, "alles boven water blijft in beeld (%d van %d)" % [boven, n_boven])
		_check(verschoven < 0.001, "en staat op dezelfde plek (%.6f)" % verschoven)
	print("DONE: %d failure(s)" % _fouten)
	quit(1 if _fouten > 0 else 0)
