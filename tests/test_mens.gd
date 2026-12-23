extends SceneTree
## Headless test voor de echte mensen in de lelievlet (scripts/render/mens.gd en mens_zit.gd): billen op het hout,
## hand aan de helmstok, bukken onder de giek, oversteken en over de doften naar voren tot op het voordek.
## Run: godot --headless --path . --script res://tests/test_mens.gd

var _fouten := 0
var bb: BoatBuilder
var parts: Dictionary
var groep: Node3D
var t := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, wat: String) -> void:
	print(("  [PASS] " if ok else "  [FAIL] ") + wat)
	if not ok:
		_fouten += 1


func _stap(xs: Array, kant: float, giek: float, hel_graden: float, roer := 0.0) -> void:
	groep.rotation = Vector3(deg_to_rad(hel_graden), 0.0, 0.0)
	(parts["boom"] as Node3D).rotation.y = giek
	(parts["rud"] as Node3D).basis = Basis(parts["rud_axis"] as Vector3, roer)
	var kanten: Array = []
	for x in xs:
		kanten.append(kant)
	bb._zet_mensen(parts, xs, kanten, t, true)
	t += 1.0 / 60.0


func _zit(i: int) -> MensZit:
	return parts["crew"][i]["zit"]


func _s(i: int) -> Sailor:
	return parts["crew"][i]["node"]


func _stokafstand() -> float:      # hand van de stuurman tot de lijn van de helmstok
	var rud: Node3D = parts["rud"]
	var tip: Vector3 = parts["tiller_tip"]
	var a := rud.transform * tip
	var b := rud.transform * Vector3(0.0, tip.y, 0.0)
	var h := _s(0).transform * _s(0).mens.palm_plek(_zit(0).stuurhand(a))
	return h.distance_to(Geometry3D.get_closest_point_to_segment(h, a, b))


func _hoofd_giek(i: int) -> float:
	var bn: Node3D = parts["boom"]
	var h := _s(i).transform * _s(i).mens.hoofd()
	return h.distance_to(Geometry3D.get_closest_point_to_segment(h, bn.position, bn.position + bn.transform.basis * Vector3(-3.2, 0.0, 0.0)))


## Laagste punt van de gebogen huid onder de billen ten opzichte van het hout.
func _gat(i: int) -> float:
	var m := _s(i).mens
	var laagst := INF
	for mi: MeshInstance3D in m.sk.find_children("Shorts*", "MeshInstance3D", true, false):
		var botten: Array[Transform3D] = []
		for k in mi.skin.get_bind_count():
			var b := m.sk.find_bone(mi.skin.get_bind_name(k)) if mi.skin.get_bind_name(k) != &"" else mi.skin.get_bind_bone(k)
			botten.append(_s(i).transform * m.transform * m.sk.get_bone_global_pose(b) * mi.skin.get_bind_pose(k))
		var a := mi.mesh.surface_get_arrays(0)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var bi: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var n := bi.size() / v.size()
		for j in v.size():
			var p := Vector3.ZERO
			for k in n:
				p += botten[bi[j * n + k]] * v[j] * bw[j * n + k]
			if Vector2(p.x - _zit(i).heup.x, p.z - _zit(i).heup.z).length() < 0.11:
				laagst = minf(laagst, p.y - MensZit.vloer(p.x, p.z))
	return laagst


func _loef_proef(md: ModelData) -> void:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = 3.0
	env.gust_enabled = false
	env.rebuild_waves()
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(md)
	phys.reset_state(0.0, 0.0, deg_to_rad(225.0 + 90.0))
	for kant: float in [-1.0, 1.0]:      # bemanning met de hand naar bakboord en naar stuurboord, zelfde wind
		for k in 240:
			env.sim_time += 1.0 / 60.0
			phys.step({"rudder": 0.0, "sheet": 0.5, "jib_sheet": 0.5, "board": 1.0, "auto_hike": false, "crew_hike_z": kant, "crew_count": 2}, env, null, 1.0 / 60.0)
			bb.pose_boat_fsi(parts, phys, t, false)
			t += 1.0 / 60.0
		var aw := phys.eval_wind_at_local(Vector3(phys.mast_x_local, 2.5, 0.0))
		_check(_zit(0).heup.z * aw.z < 0.0, "bemanning naar %s: roerganger blijft aan loef (z = %.2f)" % ["bakboord" if kant < 0.0 else "stuurboord", _zit(0).heup.z])
		_check(_zit(1).heup.z * kant > 0.0, "de bemanning gaat wel (z = %.2f)" % _zit(1).heup.z)


## Lopen, werken, zwemmen en zitten aan wal: voeten op de grond, billen op de bank, gereedschap in de hand.
func _op_het_land() -> void:
	var s := Sailor.new({"hat": 4})
	root.add_child(s)
	var zool := Mens.ENKEL * Mens.SCHAAL
	for mode: String in ["stand", "wave", "walk", "duw", "klus", "buk", "trek", "land"]:
		var fout := 0.0
		for k in 60:
			s.pose({"mode": mode, "phase": k * TAU / 24.0, "speed": 1.2, "t": k * 0.09})
			s.mens.volg()
			if k > 5:      # eerst overvloeien uit de vorige houding
				var opgenomen := mode in ["stand", "wave", "walk"]
				fout = maxf(fout, absf(s.mens.zolen()) if opgenomen else absf(minf(s.mens.enkel(0).y, s.mens.enkel(1).y) - zool))
		_check(fout < 0.005, "%s: er staat altijd een voet op de grond (%.3f m)" % [mode, fout])
	# opgenomen bewegingen: de voet die staat glijdt niet, zwemmen gaat vooruit en overgangen springen niet
	for v: float in [1.3, 2.4]:
		var glij := 0.0
		var n := 0
		var vorige := [Vector3.ZERO, Vector3.ZERO]
		for k in 120:
			s.pose({"mode": "walk", "speed": v, "t": 10.0 + k / 60.0})
			s.mens.volg()
			for i in 2:
				var q: Vector3 = s.mens.enkel(i) + Vector3(v * k / 60.0, 0.0, 0.0)
				if k > 20 and s.mens.enkel(i).y < zool + 0.012:
					glij += absf(q.x - vorige[i].x) * 60.0
					n += 1
				vorige[i] = q
		_check(n > 20 and glij / n < v * 0.35, "lopen met %.1f m/s: de voet op de grond blijft bijna staan (glijdt %.2f m/s)" % [v, glij / maxi(n, 1)])
	var sprong := 0.0
	var hand := s.mens.palm_plek(0)
	var trap := [["stand", 0.0], ["walk", 2.4], ["run", 6.4], ["jump", 6.4], ["land", 3.0], ["stand", 0.0], ["swim", 0.0], ["swim", 1.8], ["wave", 0.0]]
	for k in trap.size() * 40:
		var h: Array = trap[k / 40]
		s.pose({"mode": h[0], "speed": h[1], "t": 20.0 + k / 60.0})
		s.mens.volg()
		if k > 0:
			sprong = maxf(sprong, s.mens.palm_plek(0).distance_to(hand))
		hand = s.mens.palm_plek(0)
	_check(sprong < 0.30, "van de ene beweging naar de andere zonder sprong (hand hoogstens %.2f m per beeldje)" % sprong)
	for k in 30:
		s.pose({"mode": "swim", "speed": 1.8, "t": 30.0 + k / 60.0})
		s.mens.volg()
	_check(s.mens.hoofd().x > 0.4 and s.mens.enkel(0).x < -0.4, "zwemmen: hoofd voorop, benen achter")
	for k in 6:
		s.pose({"mode": "sit", "t": 40.0 + k * 0.09, "vloer": 0.47})
		s.mens.volg()
	_check(absf(s.mens.heupgewricht(0).y - Mens.BIL - Sailor.HIP_H) < 0.03, "op een bank: billen op de zitting")
	_check(absf(s.mens.enkel(0).y - zool - (Sailor.HIP_H - 0.47)) < 0.02, "op een bank: voeten op de vloer")
	var kwast := Node3D.new()
	s.add_child(kwast)
	s.mens.houd(kwast, 1)
	s.pose({"mode": "klus", "phase": 1.0, "t": 1.0})
	s.reach(1, Vector3(0.45, 0.95, 0.1))
	_check(kwast.global_position.distance_to(s.hand_position(1)) < 0.001, "gereedschap gaat met de hand mee")
	var los := s.find_children("*", "MeshInstance3D", true, false).filter(func(m: Node) -> bool: return m not in s.mens._delen and (m as Node3D).is_visible_in_tree())
	_check(los.is_empty(), "geen hoed, das of andere losse vormen op het model")
	s.queue_free()


## Heen en weer sturen: hoofd, handen en elleboog bewegen vloeiend, ook als hij van hand wisselt.
func _trilt_niet(xs: Array) -> void:
	var was: Array = []
	var stap: Array = []
	var schok := [0.0, 0.0, 0.0, 0.0, 0.0]
	var wissels := 0
	var hand := _zit(0)._hand
	for k in 900:
		_stap(xs, -1.0, 0.6, 2.0, deg_to_rad(45.0) * sin(k / 60.0 * 0.8))
		var s := _s(0)
		var m := s.mens
		var nu: Array = [s.transform * m.hoofd(), s.transform * m.palm_plek(0), s.transform * m.palm_plek(1)]
		for b: String in ["LLowerArm", "RLowerArm"]:
			nu.append(s.transform * (m.transform * m._nu[m._bot[b]].origin))
		wissels += 1 if hand != _zit(0)._hand else 0
		hand = _zit(0)._hand
		for i in nu.size():
			var d: Vector3 = nu[i] - was[i] if k > 0 else Vector3.ZERO
			if k > 1:
				schok[i] = maxf(schok[i], (d - (stap[i] as Vector3)).length())
			if stap.size() <= i:
				stap.append(d)
			stap[i] = d
		was = nu
	_check(wissels > 0 and schok[0] < 0.05, "sturen: het hoofd van de stuurman trilt niet (%.3f m, %d keer van hand gewisseld)" % [schok[0], wissels])
	_check(maxf(schok[1], schok[2]) < 0.10 and maxf(schok[3], schok[4]) < 0.30, "sturen: armen bewegen vloeiend (handen %.3f m, ellebogen %.3f m)" % [maxf(schok[1], schok[2]), maxf(schok[3], schok[4])])


func _run() -> void:
	print("=== Mensen in de vlet ===")
	var md := ModelData.new()
	md.load_from_file("res://data/lelievlet.json")
	bb = BoatBuilder.new(md, Vector3(0.3, 0.8, 0.2).normalized())
	var boot := bb.build_lelievlet({"logo": false, "crew": true, "low_detail": false, "fsi": true, "crew_seed": 3})
	parts = boot["parts"]
	groep = boot["group"]
	root.add_child(groep)
	await process_frame
	_check(_s(0).mens != null and _s(1).mens != null, "de bemanning bestaat uit echte mensen")
	_check(not _s(0).body.visible, "de oude figuur is niet te zien")
	_op_het_land()
	var xs := [-1.6, -0.25]
	for k in 90:
		_stap(xs, -1.0, 0.6, 2.0)
	for i in 2:
		var g := _gat(i)
		_check(absf(g) < 0.03, "%s: billen op het hout (%.3f m)" % ["stuurman" if i == 0 else "bemanning", g])
	_check(_stokafstand() < 0.05, "hand aan de helmstok (%.3f m)" % _stokafstand())
	_trilt_niet(xs)
	var ergst := 0.0
	for k in 240:
		_stap(xs, -1.0, 0.6, 2.0, deg_to_rad(35.0) * sin(k / 60.0 * 1.5))
		ergst = maxf(ergst, _stokafstand())
	_check(ergst < 0.08, "hand blijft bij 35 graden roer naar beide kanten (%.3f m)" % ergst)

	# Overstag: de giek komt over en iedereen schuift over zijn doft naar de andere kant
	var krap := INF
	var sprong := 0.0
	var vorig := [_zit(0).heup, _zit(1).heup]
	for k in 420:
		var f := smoothstep(0.0, 1.0, clampf((k - 60) / 150.0, 0.0, 1.0))
		_stap(xs, lerpf(-1.0, 1.0, f), lerpf(0.35, -0.35, f), lerpf(12.0, -12.0, f))
		for i in 2:
			krap = minf(krap, _hoofd_giek(i))
			sprong = maxf(sprong, _zit(i).heup.distance_to(vorig[i]))
			vorig[i] = _zit(i).heup
	_check(krap > 0.13, "overstag: hoofden onder de giek door (kleinste afstand %.2f m)" % krap)
	_check(sprong < 0.04, "overstag: niemand verspringt (grootste stap %.3f m per beeldje)" % sprong)
	_check(_zit(0).heup.z > 0.25 and _zit(1).heup.z > 0.5, "overstag: iedereen zit aan de nieuwe hoge kant")
	_check(_zit(1).hang > 0.6 and _zit(1).heup.y > 0.55, "bij 12 graden helling hangt de bemanning op het boord")

	# Naar voren: over de doften, tot op het voordek en niet verder
	var laag_voet := INF
	var voor_x := 0.0
	var voor_plek := -1
	var voor_gat := 1.0
	var over := 0.0
	var fout_voet := 0      # voet neergezet op een doft of een dek: mag niet
	for k in 960:            # heen naar het voordek en weer terug
		_stap([-0.4, 1.85 if k < 480 else -0.25], 1.0, 0.9, 1.0)
		if k == 479:
			voor_x = _zit(1).heup.x
			voor_plek = _zit(1).plek
			voor_gat = _gat(1)
		for i in 2:
			for b in 2:
				var e := _s(i).transform * _s(i).mens.enkel(b)
				if _zit(i)._stap[b] >= 1.0 and (e.y - Mens.ENKEL > 0.15 or MensZit.vloer(e.x + 0.10, e.z) > 0.25 or MensZit.vloer(e.x - 0.05, e.z) > 0.25):
					fout_voet += 1
				laag_voet = minf(laag_voet, e.y - Mens.ENKEL - MensZit.vloer(e.x, e.z))
			if _zit(i).loopt_nu() and _zit(i).heup.x > 0.31 and _zit(i).heup.x < 0.51:
				over = maxf(over, _zit(i).heup.y - MensZit.DOFT_Y)
	_check(voor_plek == MensZit.VOORDEK and absf(voor_x - 1.41) < 0.02, "helemaal voorin zit je op het voordek (x = %.2f)" % voor_x)
	_check(absf(voor_gat) < 0.05, "billen op het voordek (%.3f m)" % voor_gat)
	_check(fout_voet == 0, "nooit staan op een doft of een dek (%d keer)" % fout_voet)
	_check(_zit(1).plek == 1 and not _zit(1).loopt_nu(), "en weer terug op de middelste doft")
	_check(over > 0.25, "over de doft heen gestapt (heup %.2f m erboven)" % over)
	_check(laag_voet > -0.06, "voeten zakken niet door vloer of doft (%.3f m)" % laag_voet)
	_check(_zit(0).plek == 0, "de stuurman blijft bij de helmstok")

	# De roerganger zit aan loef, ook als de bemanning naar lij wordt gestuurd
	_check(BoatBuilder.loef_kant(1.0, Vector3(-3, 0, 3), 0.4) < 0.0, "wind van bakboord: loef is bakboord")
	_check(BoatBuilder.loef_kant(-1.0, Vector3(-3, 0, -3), -0.4) > 0.0, "wind van stuurboord: loef is stuurboord")
	_check(BoatBuilder.loef_kant(-1.0, Vector3(-3, 0, 0.1), 0.0) < 0.0, "in de wind: blijven zitten")
	var tip := Basis(Vector3.UP, 1.2) * Vector3(-3.2, 0.0, 0.0)
	_check(BoatBuilder.loef_kant(signf(tip.z), Vector3(3, 0, 0.0), 1.2) == -signf(tip.z), "voor de wind: tegenover de giek")
	_loef_proef(md)

	# Vier aan boord: naar voren, overstag, weer naar achter en nog eens overstag. Nooit door elkaar heen.
	var kleinst := INF
	var wie := ""
	var staat_fout := 0
	var trim := [[-1.6, -0.25, -0.75, 0.35], [-0.4, 1.1, 0.65, 1.7], [-0.4, 1.1, 0.65, 1.7], [-1.6, -0.25, -0.75, 0.35], [-2.2, -1.5, -1.6, -0.8]]
	var zij := [-1.0, -1.0, 1.0, 1.0, -1.0]
	var plekken: Array = []
	for f in trim.size():
		for k in 600:
			_stap(trim[f], lerpf(zij[maxi(f - 1, 0)], zij[f], minf(1.0, k / 60.0)), -0.6 * zij[f], 2.0)
			if f == 0 and k < 300:
				continue
			for i in 4:
				for j in i:
					var d := minf(_zit(i).heup.distance_to(_zit(j).heup), (_s(i).transform * _s(i).mens.hoofd()).distance_to(_s(j).transform * _s(j).mens.hoofd()))
					if d < kleinst:
						kleinst = d
						wie = "%d en %d, deel %d, %.1f s" % [j, i, f, k / 60.0]
				for b in 2:
					var e := _s(i).transform * _s(i).mens.enkel(b)
					if _zit(i)._stap[b] >= 1.0 and (e.y - Mens.ENKEL > 0.15 or MensZit.vloer(e.x + 0.10, e.z) > 0.25 or MensZit.vloer(e.x - 0.05, e.z) > 0.25):
						staat_fout += 1
		plekken.append([_zit(0).plek, _zit(1).plek, _zit(2).plek, _zit(3).plek])
	print("  plekken per deel: ", plekken)
	_check(kleinst > 0.28, "vier aan boord lopen en zitten nooit door elkaar (%.2f m: %s)" % [kleinst, wie])
	_check(staat_fout == 0, "vier aan boord: nooit staan op een doft of een dek (%d)" % staat_fout)
	_check(plekken[0].count(1) == 2 and plekken[1].has(3) and plekken[1].count(2) == 2, "vier aan boord schuiven door naar voren")
	_check(plekken[3].count(1) == 2 and plekken[3].count(3) == 0, "en ook weer terug")
	var t0 := Time.get_ticks_usec()
	for k in 200:
		_stap(xs, -1.0, 0.6, 2.0)
	print("  rekentijd: %.2f ms per beeldje voor twee mensen" % ((Time.get_ticks_usec() - t0) / 200000.0))
	print("\n=== KLAAR: %d fout(en) ===" % _fouten)
	quit(1 if _fouten > 0 else 0)
