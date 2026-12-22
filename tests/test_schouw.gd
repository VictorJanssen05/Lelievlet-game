extends SceneTree
## Headless test: de lelieschouw rekent met dezelfde BoatPhysics als de lelievlet, met zijn eigen vorm
## (data/schouw_physics.json, data/lelieschouw.json). En van boot wisselen: vlet, schouw en weer terug.
## Run: godot --headless --path . --script res://tests/test_schouw.gd

const DT := 1.0 / 60.0
var _failures := 0


func _check(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _boot(soort: String) -> BoatPhysics:
	var p := BoatPhysics.new()
	p.load_config(BootType.van(soort)["config"])
	p.init_geometry(BootType.model(soort))
	p.reset_state(0.0, 0.0, 0.0)
	return p


func _wind(e: EnvState) -> float:      # kompasrichting waar de wind vandaan komt
	var w: Vector2 = e.wind_vec_at(0.0, 0.0, 0.0)
	return atan2(-w.x, w.y)


## Vaar op een koers t.o.v. de wind (rad, + = wind over bakboord).
## Geeft de gemiddelde zijkracht van het zwaard over de laatste 5 s terug (N, + = naar bakboord); de golven zwaaien mee.
func _vaar(p: BoatPhysics, e: EnvState, twa: float, sec: float, schoot: float, fok: float) -> float:
	var koers := _wind(e) + twa
	var som := 0.0
	var ig := 0.0
	for i in int(sec * 60.0):
		var err := angle_difference(p.get_compass_heading(), koers)
		ig = clampf(ig + err * DT * 0.3, -0.4, 0.4)
		e.sim_time += DT
		p.step({"sheet": schoot, "jib_sheet": fok, "board": 1.0, "rudder": clampf(err * 1.5 + p.r * 0.8 + ig, -0.6, 0.6)}, e, null, DT)
		if i >= int(sec * 60.0) - 300:
			som += float(p.telemetry["zwaard_Fport_N"]) / 300.0
	return som


func _run() -> void:
	print("=== Lelieschouw ===")
	var e := EnvState.new()
	e.set("wind_speed", 5.0)
	var s := _boot(BootType.SCHOUW)
	var v := _boot(BootType.VLET)
	_check(s.soort == "schouw" and v.soort == "vlet" and absf(s.mass - 950.0) < 1.0, "zelfde fysica, eigen config: %.0f kg met twee scouts (vlet %.0f)" % [s.mass, v.mass])
	_check(s.hydro.rest_keel_depth > 0.18 and s.hydro.rest_keel_depth < 0.32, "drijft op %.2f m diepgang (vlet %.2f)" % [s.hydro.rest_keel_depth, v.hydro.rest_keel_depth])
	_check(s.vlm.spec_area_main + s.vlm.spec_area_jib > 15.5 and s.vlm.spec_area_main + s.vlm.spec_area_jib < 16.5, "16 m2 zeil")

	# 1. halve wind over bakboord: het lijzwaard (stuurboord) neer, het loefzwaard op
	s.reset_state(0.0, 0.0, _wind(e) + 1.4)
	_vaar(s, e, 1.4, 40.0, 0.45, 0.45)   # uit stilstand op gang: zonder pompen met het roer duurt dat even
	var snel := Vector2(s.u, s.v).length()
	_check(s.zwaard_standen[0] > 0.95 and s.zwaard_standen[1] < 0.05, "wind over bakboord: stuurboordzwaard neer, bakboordzwaard op")
	_check(snel > 1.3 and snel < 3.2 and s.phi > 0.0 and s.phi < deg_to_rad(20.0), "halve wind %.1f kn, %.0f graden helling naar lij" % [snel * 1.944, rad_to_deg(s.phi)])

	# 2. aan de wind: hoogte winnen, weinig drift, geen zwaar roer
	var fz := _vaar(s, e, deg_to_rad(50.0), 30.0, 0.1, 0.2)
	snel = Vector2(s.u, s.v).length()
	_check(snel > 1.0 and absf(s.leeway) < deg_to_rad(16.0) and float(s.telemetry["vmg_kn"]) > 1.0, "aan de wind: %.1f kn, drift %.0f graden, %.1f kn hoogte" % [snel * 1.944, rad_to_deg(absf(s.leeway)), s.telemetry["vmg_kn"]])
	_check(absf(float(s.telemetry["roer_angle_deg"])) < 12.0, "roer bijna midscheeps (%.0f graden)" % s.telemetry["roer_angle_deg"])

	# 3. over de andere boeg: nu het bakboordzwaard neer
	var t := s
	t.reset_state(0.0, 0.0, _wind(e) - 1.4)
	var fz2 := _vaar(t, e, -1.4, 10.0, 0.45, 0.45)
	_check(t.zwaard_standen[1] > 0.95 and t.zwaard_standen[0] < 0.05 and t.phi < 0.0, "wind over stuurboord: bakboordzwaard neer, helling naar de andere kant")
	_check(fz > 50.0 and fz2 < -50.0, "het zwaard duwt steeds naar loef (%.0f en %.0f N)" % [fz, fz2])

	# 4. zwaarden op: veel meer drift
	var o := _boot(BootType.SCHOUW)
	o.reset_state(0.0, 0.0, _wind(e) + 1.4)
	for i in 60 * 8:
		e.sim_time += DT
		var err := angle_difference(o.get_compass_heading(), _wind(e) + 1.4)
		o.step({"sheet": 0.45, "jib_sheet": 0.45, "board": 0.0, "rudder": clampf(err * 1.5 + o.r * 0.8, -0.6, 0.6)}, e, null, DT)
	_check(o.zwaard_standen[0] < 0.05 and absf(o.leeway) > absf(t.leeway) + deg_to_rad(2.0), "met de zwaarden op drijf je weg (%.0f tegen %.0f graden)" % [rad_to_deg(absf(o.leeway)), rad_to_deg(absf(t.leeway))])

	# 5. dezelfde BoatPhysics van vlet naar schouw en terug (BootWissel) rekent precies als een nieuwe
	var w := _boot(BootType.VLET)
	for soort: String in [BootType.SCHOUW, BootType.VLET]:
		w.load_config(BootType.van(soort)["config"])
		w.init_geometry(BootType.model(soort))
	w.reset_state(0.0, 0.0, 1.0)
	v.reset_state(0.0, 0.0, 1.0)
	var ea := EnvState.new()
	for i in 240:
		ea.sim_time += DT
		for b: BoatPhysics in [w, v]:
			b.step({"sheet": 0.4, "jib_sheet": 0.4, "board": 1.0, "rudder": 0.1}, ea, null, DT)
	_check(w.pos.distance_to(v.pos) < 1e-4 and absf(w.phi - v.phi) < 1e-5, "vlet, schouw, vlet: de vlet vaart daarna precies zoals eerst")

	# 6. het model
	var b := BootType.bouwer(BootType.SCHOUW, Vector3.UP)
	var boot := b.build_lelievlet({"fsi": true, "crew": false, "nummer": "72", "romp_naam": "Poseidon"})
	var d: Dictionary = boot["parts"]
	s.reset_state(0.0, 0.0, _wind(e) + 1.4)
	_vaar(s, e, 1.4, 4.0, 0.45, 0.45)
	b.pose_boat_fsi(d, s, 0.0, false)
	_check((d["zwaarden"][0] as Node3D).rotation.z > 1.0 and (d["zwaarden"][1] as Node3D).rotation.z < 0.2, "je ziet het lijzwaard hangen en het loefzwaard langs het boord")
	_check(d["naamplaten"]["voor"][0].text == "Poseidon" and d["naamplaten"]["achter"][1].text == "72" and (boot["group"] as Node3D).get_meta("soort") == "schouw", "naam en nummer op het boeisel")
	(boot["group"] as Node3D).free()
	print("\n=== DONE: %d failure(s) ===" % _failures)
	quit(1 if _failures > 0 else 0)
