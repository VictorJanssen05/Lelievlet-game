extends RefCounted
## De Avontuur voor meet_motorboten.gd: zijn gemeten vorm en landvasten voor Bron/motorboten.json, en proeven in Godot
## (varen, afvaren op de voorspring, 4000 plekken op het dek) voor zeilkern/boten/test_avontuur.cpp.

const THUIS := Vector3(40.0, 0.3, -20.0)      # x, koers (rad) en z van de ligplaats in de proef

static func maten() -> Dictionary:
	var v := AvontuurVorm.haal()
	assert(v["bron_geladen"])
	var vorm := {}
	for k: String in v:
		if v[k] is float: vorm[k] = v[k]
	vorm["strips"] = v["strips"].map(func(s: Vector4): return [s.x, s.y, s.z, s.w])
	vorm["wind_strips"] = v["wind_strips"].map(func(s: Vector3): return [s.x, s.y, s.z])
	vorm["hull_pts"] = v["hull_pts"].map(func(s: Vector2): return [s.x, s.y])
	var lijnen := []
	for i in AvontuurLijnen.LIJNEN.size():
		var l: Dictionary = AvontuurLijnen.LIJNEN[i]
		lijnen.append({"naam": l["naam"], "bolder": _drie(AvontuurLijnen._bolder3(i)), "uit": _drie(AvontuurLijnen._uit3(i)), "wal": [l["wal"].x, MaasgroepSite.JETTY_H, l["wal"].y]})
	return {"vorm": vorm, "lijnen": lijnen, "steiger": MaasgroepSite.JETTY_H}


static func proeven(lucht: Callable, wal: LakeData) -> Dictionary:
	return {"avontuur": _vaar(lucht.call(6.0), wal), "avontuur_lijnen": _lijnen(lucht.call(5.0)), "avontuur_dek": _dek()}


static func _drie(p: Vector3) -> Array: return [p.x, p.y, p.z]


static func _rij(b: WachtschipPhysics) -> Array:
	return [b.pos.x, b.pos.z, b.yaw, b.u, b.v, b.r, b.roll, b.pitch, b.heave, b.rpm, b.thrust, b.impact_count]


## 90 s: gas, bochten, stuurhut omlaag, achteruit naar een paal, weer vooruit.
static func _vaar(env: EnvState, wal: LakeData) -> Array:
	var b := WachtschipPhysics.new()
	b.reset_state(0.0, 0.0, 0.0)
	b.start_engine()
	b.obstacles = [{"a": Vector2(-7.0, -30.0), "b": Vector2(-5.0, -30.0), "r": 0.3}]
	var rijen := []
	for i in 90 * 60:
		var t := i / 60.0
		b.lever = 0.0 if t < 1.0 else 1.0 if t < 40.0 else -1.0 if t < 65.0 else 0.5
		b.rudder_cmd = 1.0 if t > 15.0 and t < 22.0 else -0.6 if t > 25.0 and t < 31.0 else -1.0 if t > 70.0 and t < 80.0 else 0.0
		b.hut_f = clampf((t - 20.0) / 8.0, 0.0, 1.0)
		b.step(env, wal, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		if i % 30 == 29: rijen.append(_rij(b))
	return rijen


static func _schip() -> WachtschipMode:
	var m := WachtschipMode.new()
	m.node = Node3D.new()
	m.ship.reset_state(THUIS.x, THUIS.z, THUIS.y)
	m._thuis = THUIS
	return m


## Afvaren op de voorspring: 25 s langzaam vooruit met het roer naar de steiger, dan alles weer vast en ingehaald.
static func _lijnen(env: EnvState) -> Array:
	var m := _schip()
	var l := AvontuurLijnen.new()
	m.lijnen = l
	l.setup(m, m.ship.get_transform())
	m.ship.start_engine()
	for i in [0, 2, 3]: l.zet(i, false)
	var rijen := []
	for i in 60 * 60:
		var t := i / 60.0
		m.ship.lever = 0.2 if t < 25.0 else 0.0
		m.ship.rudder_cmd = 1.0 if t < 25.0 else 0.0
		if i == 35 * 60: for k in 4: l.zet(k, true)
		m.ship.lijn_kracht = l.kracht(1.0 / 60.0)
		m.ship.step(env, null, 1.0 / 60.0)
		env.sim_time += 1.0 / 60.0
		if i % 30 == 29: rijen.append(_rij(m.ship) + l.spanning + [l.bits()])
	l.free()
	m.node.free()
	m.free()
	return rijen


## Hoe hoog het dek is (null = buiten het schip) en of je er vanaf een plek ernaast heen mag: deuren open of dicht, stuurhut omhoog of omlaag.
static func _dek() -> Array:
	var m := _schip()
	m.ship.reset_state(0.0, 0.0, 0.0)
	var a := AvontuurLopen.new(m)
	var r := RandomNumberGenerator.new()
	r.seed = 18
	var rijen := []
	for i in 6000:
		var x := r.randf_range(-13.0, 13.0) if i % 2 == 0 else r.randf_range(-8.5, -5.0)
		var z := r.randf_range(-3.4, 3.4)
		var stand := i % 8
		a.deur_f = [1.0 if stand & 1 else 0.0, 1.0 if stand & 1 else 0.0]
		m.hut_f = 1.0 if stand & 2 else 0.0
		a.plank_uit = stand & 4 != 0
		var h := a.top(x, z)
		var naar := Vector2(x, z) + Vector2.from_angle(r.randf() * TAU) * 0.08
		var voet := h if not is_nan(h) else 0.69
		rijen.append([x, z, stand, null if is_nan(h) else h, naar.x, naar.y, 1 if a.mag(Vector3(x, voet, z), naar.x, naar.y, false) else 0])
	m.node.free()
	m.free()
	return rijen
