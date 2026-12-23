extends SceneTree
## Maakt data/bootgolf_ver.bin: het kielzog van een vlet op een rechte koers, voor vletten in de verte. 16 vaarten (0,75 tot
## 4,5 m/s) van 128 x 48 vakjes van 0,25 m, naar achteren en opzij. Drie bytes per vakje: hoogte (mm) en twee hellingen (1/400),
## 128 = nul. Zo'n byte is te klein voor hoge golven, dus elke vaart wordt geschaald; de schaal drukt dit script af en hoort in
## Kielzog.VER_SCHAAL. Draaien: godot --headless --path . -s tools/kielzog/maak_ver.gd

func _initialize() -> void:
	Kielzog.laad()
	var uit := PackedByteArray()
	var schaal := []
	for i in 16:
		var v := 0.75 + 0.25 * i
		var veld := []
		var top := 0.001
		for iy in 48:
			for ix in 128:
				var h := func(dx: float, dy: float) -> float: return Kielzog.patroon("vlet", 4.0 - ix * 0.25 - dx, absf(iy * 0.25 + dy), v)
				var q := Vector3(h.call(0.0, 0.0), (h.call(0.125, 0.0) - h.call(-0.125, 0.0)) * 4.0, (h.call(0.0, 0.125) - h.call(0.0, -0.125)) * 4.0)
				veld.append(q)
				top = maxf(top, maxf(absf(q.x) / 0.126, maxf(absf(q.y), absf(q.z)) / 0.315))
		schaal.append(snappedf(top, 0.001))
		for q: Vector3 in veld:
			for g: float in [q.x * 1000.0, q.y * 400.0, q.z * 400.0]:
				uit.append(clampi(roundi(g / schaal[-1]) + 128, 0, 255))
	FileAccess.open("res://data/bootgolf_ver.bin", FileAccess.WRITE).store_buffer(uit)
	print("VER_SCHAAL := ", schaal)
	quit()
