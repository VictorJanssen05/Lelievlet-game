extends SceneTree
## Schroefwater (scripts/render/schroefwater.gd, schroef_bronnen.gd): spuit de straal de goede kant op, blijft het spoor liggen
## waar het gemaakt is, en verdwijnt het weer.

const DT := 1.0 / 60.0
var fout := 0


func _ok(goed: bool, tekst: String) -> void:
	print("  [%s] %s" % ["PASS" if goed else "FAIL", tekst])
	if not goed:
		fout += 1


func _initialize() -> void:
	_ga.call_deferred()


func _ga() -> void:
	_bronnen()
	_spoor()
	_plekken()
	print("%s: %d fout" % ["KLAAR" if fout == 0 else "MISLUKT", fout])
	quit(1 if fout > 0 else 0)


func _bronnen() -> void:
	for r: RibPhysics in [RibPhysics.new(), BaldurPhysics.new()]:
		var naam := "Baldur" if r is BaldurPhysics else "RIB"
		r.reset_state(0.0, 0.0, 0.7, 0.0)
		var voor := Vector2(r.basis.x.x, r.basis.x.z).normalized()
		_ok(SchroefBronnen.rib("a", r)["wit"] == 0.0, "%s: gas los, geen schroefwater" % naam)
		r.throttle = 1.0
		var stil := SchroefBronnen.rib("a", r)
		_ok((stil["straal"] as Vector2).normalized().dot(voor) < -0.95 and stil["wit"] > 0.9, "%s: vol gas spuit naar achteren" % naam)
		_ok(((stil["p"] as Vector2) - Vector2(r.pos.x, r.pos.z)).dot(voor) < -1.0, "%s: het begint achter de boot" % naam)
		r.vel = r.basis.x * 10.0
		var snel := SchroefBronnen.rib("a", r)
		_ok((snel["straal"] as Vector2).length() < 0.4 * (stil["straal"] as Vector2).length() and snel["wit"] > 0.8, "%s: varend blijft het water vrijwel liggen, wel wit" % naam)
		r.vel = Vector3.ZERO
		r.throttle = -1.0
		var terug := SchroefBronnen.rib("a", r)
		_ok((terug["straal"] as Vector2).dot(voor) > 1.0 and terug["terug"], "%s: achteruit spuit naar voren" % naam)
	for s: Variant in [ThorPhysics.new(), WachtschipPhysics.new()]:
		var naam := "Thor" if s is ThorPhysics else "Avontuur"
		s.reset_state(0.0, 0.0, 0.7)
		var haal := func() -> Dictionary: return SchroefBronnen.thor("a", s) if s is ThorPhysics else SchroefBronnen.avontuur("a", s)
		var voor := Vector2(s.forward().x, s.forward().z)
		var zij := Vector2(s.starboard().x, s.starboard().z)
		s.running = true
		s.rpm = 1500.0
		_ok(haal.call()["wit"] == 0.0, "%s: handel in neutraal, geen schroefwater" % naam)
		s.lever = 0.8
		s.rudder = 0.5
		var q: Dictionary = haal.call()
		_ok((q["straal"] as Vector2).dot(voor) < -1.0, "%s: vooruit spuit naar achteren" % naam)
		_ok((q["straal"] as Vector2).dot(zij) > 0.3, "%s: roer naar stuurboord buigt de straal naar stuurboord" % naam)
		s.lever = -0.8
		_ok((haal.call()["straal"] as Vector2).dot(voor) > 1.0, "%s: achteruit spuit naar voren" % naam)
	# de kracht hier moet dezelfde zijn als die in de fysica van de schepen
	var t := ThorPhysics.new()
	t.reset_state(0.0, 0.0, 0.0)
	t.running = true
	t.rpm = 1500.0
	t.lever = 0.7
	t._motor_en_schroef(DT)
	var f := SchroefBronnen._stuw(t.lever, ThorPhysics.NEUTRAL, absf(t.prop_n), 0.0, ThorPhysics.PROP_D, ThorPhysics.KT0, ThorPhysics.J_T)
	_ok(absf(f / t.thrust - 1.0) < 0.02, "Thor: stuwkracht gelijk aan de fysica (%.0f en %.0f N)" % [f, t.thrust])


func _q(id: String, p: Vector2, wit := 1.0) -> Dictionary:
	return {"id": id, "soort": "rib", "p": p, "straal": Vector2(-1.0, 0.0) if wit > 0.0 else Vector2.ZERO, "wit": wit, "glad": wit}


func _spoor() -> void:
	var s := Schroefwater.new()
	root.add_child(s)
	s.setup(256)
	for i in 300:      # 5 s met 6 m/s
		s.bronnen = [_q("a", Vector2(i * 0.1, 3.0))]
		s.update(DT, Vector2.ZERO)
	_ok(s.aan and s.texture() != null, "varen met gas: er staat iets op de kaart")
	var kop := s._img.get_pixel(0, 0)
	_ok(absf(kop.r - 29.9) < 0.01 and absf(kop.g - 3.0) < 0.01, "het lint begint bij de schroef")
	var goed := true
	for i in range(1, 30):
		var p := s._img.get_pixel(i, 0)
		goed = goed and p.r < s._img.get_pixel(i - 1, 0).r and p.b <= s._img.get_pixel(i - 1, 0).b
	_ok(goed, "daarachter ligt het op volgorde van oud")
	var oud := s._img.get_pixel(20, 0)
	for i in 36:
		s.bronnen = [_q("a", Vector2(30.0 + i * 0.1, 3.0))]
		s.update(DT, Vector2.ZERO)
	var blijft := false
	for i in range(20, 30):
		blijft = blijft or s._img.get_pixel(i, 0).is_equal_approx(oud)
	_ok(blijft, "een pakketje water blijft liggen waar het gemaakt is")
	s.bronnen = [_q("a", Vector2(500.0, 3.0))]
	s.update(DT, Vector2.ZERO)
	_ok(s._img.get_pixel(1, 0).b < -1e5, "na een sprong (terug naar de box) loopt er geen streep over het water")
	for i in 60 * 17:
		s.bronnen = [_q("a", Vector2(500.0, 3.0), 0.0)]
		s.update(DT, Vector2.ZERO)
	_ok(not s.aan and s._vp.render_target_update_mode == SubViewport.UPDATE_DISABLED, "gas los: na een kwart minuut is het weg en kost het niets meer")
	s.free()


func _plekken() -> void:
	var s := Schroefwater.new()
	root.add_child(s)
	s.setup(256)
	var t0 := Time.get_ticks_usec()
	for i in 120:
		s.bronnen = []
		for k in 12:
			s.bronnen.append(_q("b%d" % k, Vector2(i * 0.1, k * 10.0)))
		s.update(DT, Vector2.ZERO)
	var ms := (Time.get_ticks_usec() - t0) / 120000.0
	_ok(s._plek.size() == Schroefwater.BOTEN, "meer boten dan plekken: de eerste acht krijgen schroefwater")
	print("  acht boten kosten %.2f ms per beeldje op de processor" % ms)
	_ok(ms < 4.0, "rekentijd blijft klein")
	s.wis()
	_ok(not s.aan and s._plek.is_empty(), "wissen maakt alles leeg")
	s.free()
