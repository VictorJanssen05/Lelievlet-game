class_name HarderhavenDetails
extends HarbourDetails
## Meertouwen, palen en eenden voor de haven van de zeilschool. Een vlet in een box ligt hier net zo vast als in de andere haven;
## het schip aan de steiger krijgt stootwillen en landvasten. Geen waterlelies: die staan niet op de foto's.


func _build_mooring() -> void:
	super()
	# de vrije box voor bezoekers: alleen de palen, zoals bij de andere boxen
	var vrij := {"a": -0.9 - 0.3 - MaasgroepSite.VLET_HALF_LEN, "d": 12.6 + 2.9 * 9.0, "dir": Vector2(-1, 0), "kind": "vlet"}
	_pile(float(vrij["d"]) + 1.3, float(vrij["a"]) - MaasgroepSite.VLET_HALF_LEN - 0.5)


func _box_lijnen(b: Dictionary, a: float, d: float, dir: Vector2, kind: String, top: float, hl: float) -> void:
	if b.has("langszij") or absf(dir.y) > 0.5:
		return
	super(b, a, d, dir, kind, top, hl)


func _build_fenders() -> void:
	wacht_lijnen = Node3D.new()
	root.add_child(wacht_lijnen)
	var blauw := _mat("fender", Color(0.12, 0.22, 0.55), 0.4)
	for q: Array in [[HarderhavenSite.SCHIP, 0.9, -1.0], [HarderhavenSite.SCHIP2, HarderhavenSite.DERDE + 0.9, -1.0]]:
		var s: Dictionary = q[0]
		var d0 := float(s["d"]) - float(s["lengte"]) * 0.5
		var zij := float(s["a"]) - float(s["breed"]) * 0.5
		for k in 5:
			_cyl(0.13, 0.55, d0 + float(s["lengte"]) * (0.22 + 0.14 * k), 0.55, zij - 0.13, blauw)
		for f: float in [0.10, 0.30, 0.70, 0.93]:
			var d := d0 + float(s["lengte"]) * f
			_rope(Vector3(d, 1.15, zij + 0.25), Vector3(d + (-1.8 if f < 0.5 else 1.8), MaasgroepSite.JETTY_H + 0.03, float(q[1]) - 0.15), 0.06)


func _build_lilies() -> void:
	pass


func _build_ducks() -> void:
	super()
	var plek := [Vector2(-18.0, 8.0), Vector2(24.0, 12.0), Vector2(33.0, 24.0), Vector2(60.0, 9.0), Vector2(-20.0, 30.0), Vector2(90.0, 16.0), Vector2(56.0, 30.0)]
	for i in ducks.size():
		ducks[i]["c"] = plek[i % plek.size()]
