class_name ShoreScouts
extends Node3D
## Scouts aan wal op het terrein van Maasgroep 18 (en een paar bij Stella Maris): ze zitten aan
## de picknicktafel, kletsen bij de hal, zwaaien, en lopen heen en weer over de steiger en het erf.
## Wie bij Maasgroep 18 hoort kun je roepen om mee te trekken op de helling (HellingHulp zet dan mode "hulp").
## Puur beeld (geen botsing). Gebouwd door MaasgroepBuilder; update() elk frame.

const H := MaasgroepSite.QUAY_H
const SEAT := 0.47
const TAFEL := [[Vector2(-32.92, 11.0), Vector2(1, 0)], [Vector2(-31.08, 12.0), Vector2(-1, 0)], [Vector2(-32.90, 12.1), Vector2(1, 0)]]

var site: MaasgroepSite
var root: Node3D
var scouts: Array = []      # [{node: Sailor, mode, ...}]
var _last_t := -1.0


func build_scouts(site_in: MaasgroepSite) -> void:
	site = site_in
	name = "ScoutsAanWal"
	root = Node3D.new()
	root.transform = site.site_xform()
	add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1818
	# Picknicktafel bij het Ravennest (midden op d -32.0, a 11.4)
	for q: Array in TAFEL:
		_add(rng, {"mode": "sit", "p": q[0], "face": q[1]})
	# Kletsen voor de hal, één zwaait af en toe naar het water
	_add(rng, {"mode": "chat", "p": Vector2(-2.6, 10.2), "face": Vector2(0.3, -1), "wave": true})
	_add(rng, {"mode": "chat", "p": Vector2(-2.9, 9.0), "face": Vector2(0.2, 1)})
	# Bij de mastenkraan
	_add(rng, {"mode": "chat", "p": Vector2(-1.9, 24.6), "face": Vector2(1, 0.3)})
	# Heen en weer over de onderste steiger en over het erf
	_add(rng, {"mode": "walk", "a": Vector2(-1.0, 12.0), "b": Vector2(28.0, 12.0), "y": MaasgroepSite.JETTY_H, "v": 1.1})
	_add(rng, {"mode": "walk", "a": Vector2(-44.5, 19.2), "b": Vector2(-34.8, 19.2), "y": H, "v": 1.3})
	_add(rng, {"mode": "walk", "a": Vector2(-37.0, 14.6), "b": Vector2(-25.0, 12.8), "y": H, "v": 1.2})
	# Stella Maris: twee bij de vuurplaats
	_add(rng, {"mode": "chat", "p": Vector2(-5.6, -7.0), "face": Vector2(1, -0.6)})
	_add(rng, {"mode": "sit", "p": Vector2(-3.3, -8.9), "face": Vector2(-0.8, 0.9), "ground": true})


func _add(rng: RandomNumberGenerator, spec: Dictionary) -> void:
	var s := Sailor.new(Sailor.random_look(rng))
	root.add_child(s)
	var sc := spec.duplicate()
	sc["node"] = s
	sc["ph"] = rng.randf() * TAU
	sc["s"] = 0.0
	sc["dir"] = 1.0
	if sc["mode"] == "walk":
		sc["s"] = rng.randf()
	scouts.append(sc)
	_place(sc, 0.0, 0.0)


static func _yaw(face: Vector2) -> float:   # face = (d, a) in site-assen; Sailor kijkt langs lokaal +X
	return atan2(-face.y, face.x)


func _place(sc: Dictionary, t: float, dt: float) -> void:
	var s: Sailor = sc["node"]
	match String(sc["mode"]):
		"sit":
			var p: Vector2 = sc["p"]
			var zit := 0.12 if sc.get("ground", false) else SEAT
			var y := H + zit - Sailor.HIP_H
			s.position = Vector3(p.x, y, p.y)
			s.rotation.y = _yaw(sc["face"])
			s.pose({"mode": "sit", "t": t + float(sc["ph"]), "vloer": zit})
		"chat":
			var p: Vector2 = sc["p"]
			s.position = Vector3(p.x, H, p.y)
			s.rotation.y = _yaw(sc["face"])
			var waving: bool = sc.get("wave", false) and fmod(t + float(sc["ph"]), 11.0) < 2.2
			s.pose({"mode": "wave" if waving else "stand", "t": t + float(sc["ph"])})
		"walk":
			var a: Vector2 = sc["a"]; var b: Vector2 = sc["b"]
			var l := a.distance_to(b)
			var v: float = sc["v"]
			var wil := _yaw((b - a) * float(sc["dir"]))
			if absf(angle_difference(s.rotation.y, wil)) > 0.6 and dt > 0.0:      # eerst rustig omdraaien, dan pas lopen
				v = 0.0
			var st: float = sc["s"] + float(sc["dir"]) * v * dt / maxf(l, 0.1)
			if st >= 1.0 or st <= 0.0:
				st = clampf(st, 0.0, 1.0)
				sc["dir"] = -float(sc["dir"])
			sc["s"] = st
			var p := a.lerp(b, st)
			s.position = Vector3(p.x, float(sc["y"]), p.y)
			s.rotation.y = wil if dt <= 0.0 else rotate_toward(s.rotation.y, wil, dt * 2.6)
			sc["ph"] = float(sc["ph"]) + dt * TAU * (0.9 + v * 0.42) / 2.0
			s.pose({"mode": "walk" if v > 0.0 else "stand", "phase": sc["ph"], "speed": v, "t": t})


func update(sim_t: float) -> void:
	var dt := 0.0 if _last_t < 0.0 else clampf(sim_t - _last_t, 0.0, 0.1)
	_last_t = sim_t
	for sc: Dictionary in scouts:
		_place(sc, sim_t, dt)
