extends SceneTree
## Headless test: de Avontuur als motorschip (scripts/physics/wachtschip_physics.gd).
## Motor en regulateur, vaart bij 2100 tpm (meting aan boord: ≈ 9 km/u), stoppen, draaien, schroefeffect, botsen.
## Run: godot --headless --path . --script res://tests/test_wachtschip.gd

var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	print("=== Wachtschip Avontuur: motor en vaargedrag ===")
	_vorm_3d()
	_motor()
	_vaart()
	_stoppen()
	_draaien()
	_schroefeffect()
	_verlijeren()
	_botsen()
	print("Resultaat: %s (%d fout)" % ["GROEN" if _failures == 0 else "ROOD", _failures])
	quit(1 if _failures > 0 else 0)


func _vorm_3d() -> void:
	print("-- 3D-rompscan (avontuur.glb)")
	var t0 := Time.get_ticks_msec()
	var v: Dictionary = AvontuurVorm.haal()
	var ms := Time.get_ticks_msec() - t0
	print("     scan in %d ms: LWL=%.2f m, BWL=%.2f m, T_vlak=%.2f m, T_loefbijter=%.2f m, S_nat=%.1f m², X_CLR=%+.2f m" % [
		ms, v["lwl"], v["bwl"], v["draft_body"], v["draft_max"], v["wet_s"], v["x_clr"]])
	print("     roer: A=%.2f m², x=%.2f m, lift=%.2f | wind op: %.1f m² (X_ce=%+.2f m, front %.1f m²) | wind neer: %.1f m² (front %.1f m²)" % [
		v["rudder_a"], v["rudder_x"], v["rudder_lift"], v["wind_a_lat_up"], v["wind_x_ce_up"], v["wind_a_front_up"], v["wind_a_lat_dn"], v["wind_a_front_dn"]])
	_assert(bool(v["bron_geladen"]), "3D-model assets/schepen/avontuur.glb ingescand")
	_assert(float(v["draft_body"]) > 0.85 and float(v["draft_body"]) < 1.05, "vlakke bodem ~0,95 m diep (%.2f m)" % v["draft_body"])
	_assert(float(v["draft_max"]) > 1.45, "diepe loefbijter voor herkend (%.2f m diep)" % v["draft_max"])
	_assert(float(v["x_clr"]) > 0.15 and float(v["myr"]) > 10000.0, "loefbijter trekt lateraal drukpunt en dwarsmassa naar voren (X_CLR=%+.2f m, myr=%+.0f)" % [v["x_clr"], v["myr"]])
	_assert(float(v["wet_s"]) > 120.0 and float(v["wet_s"]) < 155.0, "nat oppervlak uit 3D-model realistisch (%.1f m²)" % v["wet_s"])
	_assert(float(v["wind_a_lat_up"]) > float(v["wind_a_lat_dn"]) + 1.5 and float(v["wind_a_front_up"]) > float(v["wind_a_front_dn"]) + 1.0, "stuurhut strijken verkleint gescande windvang (%.1f -> %.1f m²)" % [v["wind_a_lat_up"], v["wind_a_lat_dn"]])
	var s := WachtschipPhysics.new()
	var xp0 := s.draaipunt_x()
	_assert(xp0 > 3.0 and xp0 < 7.0, "draaipunt bij stoot uit stilstand ligt voor midscheeps door loefbijter (%+.2f m)" % xp0)


func _env() -> EnvState:
	var e := EnvState.new()
	e.wind_speed = 0.0
	e.gust_enabled = false
	return e


func _run(s: WachtschipPhysics, e: EnvState, sec: float) -> void:
	for i in int(sec * 60.0):
		s.step(e, null, 1.0 / 60.0)
		e.sim_time += 1.0 / 60.0


## Handelstand waarbij de regulateur dit toerental vraagt.
func _lever_voor(rpm: float) -> float:
	var f := (rpm - WachtschipPhysics.RPM_IDLE) / (WachtschipPhysics.RPM_MAX - WachtschipPhysics.RPM_IDLE)
	return WachtschipPhysics.NEUTRAL + 0.05 + f * (1.0 - WachtschipPhysics.NEUTRAL - 0.05)


func _motor() -> void:
	print("-- motor")
	var nm := WachtschipPhysics.net_torque_nm(1600.0)
	_assert(absf(nm - 320.0 * 1.3558) < 1.0, "netto koppel bij 1600 tpm = 320 lb·ft (%.0f N·m)" % nm)
	var kw := WachtschipPhysics.net_torque_nm(2800.0) * 2800.0 / 60.0 * TAU / 1000.0
	_assert(kw > 95.0 and kw < 105.0, "netto vermogen bij 2800 tpm ≈ 133 pk (%.0f kW)" % kw)
	var s := WachtschipPhysics.new()
	var e := _env()
	s.lever = 0.6
	_assert(not s.start_engine(), "starten kan alleen met de handel in neutraal")
	s.lever = 0.0
	_assert(s.start_engine(), "starten in neutraal")
	_run(s, e, 6.0)
	_assert(absf(s.rpm - 575.0) < 40.0, "stationair ≈ 575 tpm (%.0f)" % s.rpm)
	_assert(absf(s.u) < 0.01, "in neutraal vaart hij niet (%.3f m/s)" % s.u)
	s.stop_engine()
	_run(s, e, 4.0)
	_assert(s.rpm < 5.0, "motor uit: toeren naar nul (%.0f)" % s.rpm)


func _vaart() -> void:
	print("-- vaart")
	var s := WachtschipPhysics.new()
	var e := _env()
	s.start_engine()
	s.lever = _lever_voor(2100.0)
	_run(s, e, 150.0)
	var kmh := s.u * 3.6
	print("     2100 tpm gevraagd: %.0f tpm, %.2f km/u, stuw %.0f N, motor %.0f N·m (vollast %.0f)" % [s.rpm, kmh, s.thrust, s.engine_q, WachtschipPhysics.net_torque_nm(s.rpm)])
	_assert(absf(s.rpm - 2100.0) < 60.0, "regulateur houdt ≈ 2100 tpm (%.0f)" % s.rpm)
	_assert(kmh > 8.3 and kmh < 9.7, "2100 tpm ≈ 9 km/u, zoals aan boord gemeten (%.2f)" % kmh)
	s.lever = 1.0
	_run(s, e, 120.0)
	print("     vol gas: %.0f tpm, %.2f km/u" % [s.rpm, s.u * 3.6])
	_assert(s.rpm <= 2810.0 and s.rpm > 2300.0, "vol gas: niet boven de regulateur van 2800 tpm (%.0f)" % s.rpm)
	_assert(s.u * 3.6 < 12.5, "vol gas: geen speedboot (%.1f km/u)" % (s.u * 3.6))
	_assert(s.engine_q <= WachtschipPhysics.net_torque_nm(s.rpm) + 0.1, "motor nooit boven zijn vollastkromme")
	var s2 := WachtschipPhysics.new()
	s2.start_engine()
	s2.lever = _lever_voor(1000.0)
	_run(s2, e, 150.0)
	_assert(s2.u * 3.6 > 3.0 and s2.u * 3.6 < 5.5, "1000 tpm: rustig manoeuvreren (%.1f km/u)" % (s2.u * 3.6))


func _stoppen() -> void:
	print("-- stoppen")
	var s := WachtschipPhysics.new()
	var e := _env()
	s.start_engine()
	s.lever = _lever_voor(2100.0)
	_run(s, e, 150.0)
	var x0 := s.pos.x
	# uitlopen in neutraal: 40 ton glijdt lang door
	var s2 := WachtschipPhysics.new()
	s2.u = s.u
	s2.start_engine()
	s2.lever = 0.0
	_run(s2, e, 30.0)
	_assert(s2.u > 0.5, "in neutraal glijdt hij na 30 s nog door (%.2f m/s)" % s2.u)
	# achteruit slaan: stopt veel sneller
	s.lever = -_lever_voor(1500.0)
	var tt := 0.0
	while s.u > 0.05 and tt < 120.0:
		_run(s, e, 0.25)
		tt += 0.25
	var dist := s.pos.x - x0
	print("     stoppen met achteruit 1500 tpm: %.1f s, %.1f m" % [tt, dist])
	_assert(tt < 40.0 and dist > 10.0 and dist < 60.0, "achteruit slaan: stil binnen een paar scheepslengtes (%.0f m, %.0f s)" % [dist, tt])
	_assert(s.running, "motor slaat niet af bij omschakelen")


func _draaien() -> void:
	print("-- draaien")
	var s := WachtschipPhysics.new()
	var e := _env()
	s.start_engine()
	s.lever = _lever_voor(1600.0)
	_run(s, e, 90.0)
	var y0 := s.yaw
	s.rudder_cmd = 1.0           # roer naar stuurboord
	_run(s, e, 8.0)
	_assert(s.yaw < y0 - 0.05, "roer stuurboord: boeg draait naar stuurboord")
	var pts := []
	for i in 120:
		_run(s, e, 0.5)
		pts.append(Vector2(s.pos.x, s.pos.z))
	var mn := Vector2(1e9, 1e9)
	var mx := Vector2(-1e9, -1e9)
	for p: Vector2 in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var diam := ((mx - mn).x + (mx - mn).y) * 0.5
	var xp_turn := s.draaipunt_x()
	print("     draaicirkel vol roer bij 1600 tpm: %.0f m (%.1f L), %.2f km/u, draaipunt %+.2f m (%.0f%% van boeg)" % [
		diam, diam / 25.0, s.speed * 3.6, xp_turn, (12.5 - xp_turn) / 25.0 * 100.0])
	_assert(diam > 37.0 and diam < 130.0, "draaicirkel 1,5-5 scheepslengtes (%.0f m)" % diam)
	_assert(xp_turn > 4.5 and xp_turn < 9.5, "draaipunt vooruit in bocht ligt op voorste kwart (%+.2f m)" % xp_turn)
	# gasstoot uit stilstand met roer: het achterschip zet weg
	var k := WachtschipPhysics.new()
	k.start_engine()
	k.rudder = -WachtschipPhysics.RUDDER_MAX
	k.rudder_cmd = -1.0
	k.lever = _lever_voor(1800.0)
	_run(k, e, 6.0)
	_assert(k.yaw > 0.03 and k.u < 1.2, "gasstoot met roer bakboord uit stilstand: draait al voor hij vaart heeft (%.1f°, %.2f m/s)" % [rad_to_deg(k.yaw), k.u])


func _schroefeffect() -> void:
	print("-- schroefeffect")
	var s := WachtschipPhysics.new()
	var e := _env()
	s.start_engine()
	s.lever = -_lever_voor(1200.0)
	_run(s, e, 15.0)
	_assert(s.u < -0.2, "achteruit vaart hij achteruit (%.2f m/s)" % s.u)
	_assert(s.yaw > 0.02 and s.yaw < 0.35, "linksdraaiende schroef achteruit: achterschip licht naar stuurboord, boeg naar bakboord (%.1f°)" % rad_to_deg(s.yaw))


## Wind op romp en opbouw: stil liggend drijft hij af, varend verlijert hij (zoals de vletjes).
func _verlijeren() -> void:
	print("-- verlijeren")
	var e := EnvState.new()
	e.gust_enabled = false
	e.wind_speed = 6.2                       # 4 Bft
	e.wind_from = 0.0                        # uit het noorden: waait naar het zuiden (+Z)
	e.wind_base_from = 0.0
	var s := WachtschipPhysics.new()         # boeg naar het oosten: wind dwars van bakboord
	_run(s, e, 60.0)
	print("     stil, motor uit, 4 Bft dwars: na 60 s %.1f m afgedreven, %.2f m/s" % [s.pos.z, s.v])
	_assert(s.pos.z > 5.0 and s.v > 0.15, "stil liggend drijft hij met de wind mee (%.1f m)" % s.pos.z)
	var k := WachtschipPhysics.new()
	k.start_engine()
	k.lever = _lever_voor(1200.0)
	for i in 120 * 60:
		# stuurman houdt koers oost met het roer
		k.rudder_cmd = clampf(k.yaw * 6.0 - k.r * 10.0, -1.0, 1.0)
		k.step(e, null, 1.0 / 60.0)
		e.sim_time += 1.0 / 60.0
	var drift := rad_to_deg(atan2(k.v, k.u))
	print("     1200 tpm, koers oost, 4 Bft dwars: %.2f km/u, drift %.1f°, koers %.1f°" % [k.u * 3.6, drift, rad_to_deg(k.yaw)])
	_assert(drift > 1.5 and drift < 20.0, "varend verlijert hij een paar graden (%.1f°)" % drift)
	_assert(absf(k.yaw) < 0.1, "met roer is de koers te houden (%.1f°)" % rad_to_deg(k.yaw))


func _botsen() -> void:
	print("-- botsen")
	var s := WachtschipPhysics.new()
	var e := _env()
	s.start_engine()
	s.lever = _lever_voor(1400.0)
	s.obstacles = [{"a": Vector2(30.0, -20.0), "b": Vector2(30.0, 20.0), "r": 0.6}]
	_run(s, e, 90.0)
	var verst := -1e9
	for p: Vector2 in WachtschipPhysics._hull_pts():
		verst = maxf(verst, s.pos.x + s.forward().x * p.x + s.starboard().x * p.y)
	_assert(verst < 30.0 - 0.4, "loopt niet door de steiger heen (verste punt x = %.2f, hart steiger 30)" % verst)
	_assert(s.impact_count >= 1, "botsing geteld")
	_assert(not is_nan(s.pos.x), "geen NaN")
