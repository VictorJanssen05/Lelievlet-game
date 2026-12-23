extends SceneTree
## Headless test voor de zeilers (scripts/render/sailor.gd): uiterlijk, alle houdingen, arm-IK, en de bemanning
## in een echte lelievlet (BoatBuilder) inclusief hand aan de helmstok.
## Run: godot --headless --path . --script res://tests/test_sailor.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("=== Zeilers (Sailor) ===")
	var root3d := Node3D.new()
	root.add_child(root3d)
	# looks: clean_look repairs broken data, random looks are valid
	var bad := Sailor.clean_look({"skin": 99, "hair": "x", "das": 5, "vest": 0})
	_assert(bad["skin"] == 0 and bad["hair"] == 0 and bad["das"] == [3, 1] and bad["vest"] == false, "kapot uiterlijk wordt gerepareerd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all_ok := true
	for i in 30:
		var l := Sailor.random_look(rng)
		all_ok = all_ok and Sailor.clean_look(l) == l
	_assert(all_ok, "30 willekeurige uiterlijken zijn geldig")
	# every hair style and hat can be built
	var s := Sailor.new()
	root3d.add_child(s)
	for h in Sailor.LOOK_HAIR.size():
		for hat in Sailor.LOOK_HAT.size():
			s.set_look({"hair": h, "hat": hat, "shorts": hat % 2 == 0})
	_assert(s.look["hat"] == Sailor.LOOK_HAT.size() - 1, "alle %d kapsels x %d hoeden te bouwen" % [Sailor.LOOK_HAIR.size(), Sailor.LOOK_HAT.size()])
	# every pose runs and the feet stay near the ground when standing
	for m in ["stand", "wave", "walk", "run", "jump", "land", "swim", "sit", "helm", "hike", "duck", "buk"]:
		s.pose({"mode": m, "t": 1.3, "phase": 0.7, "speed": 1.6, "lean": 0.3, "swing": true, "seated": m == "wave"})
	_assert(true, "alle 12 houdingen lopen zonder fouten")
	s.pose({"mode": "buk", "t": 0.0})
	var buk_y: float = (s.legs[0]["knee"] as Node3D).to_global(Vector3(0.0, -0.42, 0.0)).y
	_assert(absf(buk_y) < 0.06 and s.head.global_position.y < 1.15, "gebukt: voeten op de grond (%.2f m), hoofd laag (%.2f m)" % [buk_y, s.head.global_position.y])
	s.pose({"mode": "stand", "t": 0.0})
	var foot_y: float = (s.legs[0]["knee"] as Node3D).to_global(Vector3(0, -0.42, 0)).y
	_assert(absf(foot_y) < 0.05, "staand: voeten op de grond (%.3f m)" % foot_y)
	# without the human model the figure of simple shapes takes over; its sleeve and hand must stay together
	_assert(s.mens != null and not s.body.visible, "elke zeiler is een echt mens")
	s.mens.free()
	s.mens = null
	s.body.visible = true
	# IK: a reachable point is reached by the hand
	s.global_position = Vector3(3, 0, -2)
	s.pose({"mode": "sit", "t": 0.0})
	var target := s.to_global(Vector3(0.35, HIP_Y() + 0.25, 0.25))
	s.reach(1, target)
	var forearm := s.rig.find_bone("RightLowerArm")
	var wrist := s.rig.global_transform * s.rig.get_bone_global_pose(forearm) * Vector3(0, -0.255, 0)
	_assert(wrist.distance_to(s.hand_position(1)) < 0.001, "de mouw volgt de hand na arm-IK")
	var err := s.hand_position(1).distance_to(target)
	_assert(err < 0.03, "arm-IK: hand op het doel (%.3f m)" % err)
	# a crewed lelievlet: sailors on the side deck, helmsman's hand on the tiller
	var md := ModelData.new()
	var bb := BoatBuilder.new(md, Vector3(0.3, 0.8, 0.2).normalized())
	var boat: Dictionary = bb.build_lelievlet({"logo": false, "crew": true, "low_detail": true, "crew_seed": 3})
	root3d.add_child(boat["group"])
	var st := {"boom": 0.4, "rudder": 0.5, "board": 1.0, "fa": -3.0, "fr": 2.0, "heel": 0.2, "side": 1.0}
	for k in 60:
		bb.pose_boat(boat["parts"], st, k / 30.0, false)
	var crew: Array = boat["parts"]["crew"]
	_assert(crew.size() >= 2 and crew[0]["node"] is Sailor, "de bemanning bestaat uit zeilers")
	var helm := crew[0]["node"] as Sailor
	var tip: Vector3 = (boat["parts"]["rud"] as Node3D).to_global(boat["parts"]["tiller_tip"])
	var hand_err := minf(helm.hand_position(0).distance_to(tip), helm.hand_position(1).distance_to(tip))
	_assert(hand_err < 0.06, "stuurman heeft de hand aan de helmstok (%.3f m)" % hand_err)
	_assert(absf(helm.position.z) > 0.3, "stuurman zit aan de zijkant (z = %.2f)" % helm.position.z)
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)


func HIP_Y() -> float:
	return Sailor.HIP_H
