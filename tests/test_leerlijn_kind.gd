extends SceneTree
## Haalt een onhandig kind WSA 1, ook als het alleen doet wat de instructeur zegt? Het drukt volle toetsen in, reageert laat
## (0,6 s) en kiest zelf niets. Zo weten we dat de aanwijzingen en de hulp genoeg zijn. Duurt minuten, dus voor de nachtronde.
## Run: godot --headless --path . --script res://tests/test_leerlijn_kind.gd   Eén les met de zinnen erbij: -- --les=W1-08

const DT := 1.0 / 60.0
const MAX := 600.0          # s vaartijd per les
const REACTIE := 0.6        # s
var _fout := 0
var _alleen := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--les="):
			_alleen = a.get_slice("=", 1)
	for l: Dictionary in Leerlijn.niveau(1)["lessen"]:
		if l.has("opdrachten") and _alleen in ["", l["id"]]:
			_vaar(l)
	print("Klaar, %d fout" % _fout)
	quit(1 if _fout > 0 else 0)


func _vaar(l: Dictionary) -> void:
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	var env := EnvState.new()
	env.wind_speed = float(l["wind"])
	env.wind_base_from = deg_to_rad(225.0)
	env.wind_from = env.wind_base_from
	env.gust_enabled = bool(l.get("vlagen", false))
	env.reset_rng(7)
	env.rebuild_waves()
	var loop := LesLoop.new(l, Oefenveld.new(Vector2.ZERO, env.wind_base_from, Leerlijn.STRAAL))
	phys.obstacles = loop.obstakels()
	phys.impact.connect(func(v: float, _s: String, _w: Vector2) -> void: loop.stoot(v))
	var inp := {"rudder": 0.0, "player": 0.0, "sheet": 0.45, "jib_sheet": 0.45, "jib_mode": "normal", "board": 1.0, "main_hoist": 1.0, "jib_hoist": 1.0,
		"crew_count": 2, "auto_hike": true, "free_helm": false}
	loop.begin(phys, env, inp)
	var coach := LesCoach.new()
	var t := 0.0
	var kr := 0.0
	var schoot := 0.0
	var denk := 0.0
	var opnieuw := 0
	var vorige := ""
	while not loop.af and t < MAX:
		if loop.opdracht().mislukt or coach.zin.contains("{opnieuw}"):
			opnieuw += 1
			loop.opnieuw(phys, env, inp)
			coach.reset()
		loop.hulp.voor(inp)
		loop.stand.lees(phys, env, loop.veld, inp)
		var zin: String = coach.stap(loop.opdracht(), loop.stand, loop.hulp, loop.tot_steiger(), int(l["tips"]), DT)
		denk -= DT
		if denk <= 0.0:
			denk = REACTIE
			kr = 1.0 if zin.contains("rechts") else -1.0 if zin.contains("links") else kr if zin.begins_with("Goed zo") or zin.contains("rustig") else 0.0
			schoot = -1.0 if zin.contains("{schoot_aan}") else 1.0 if zin.contains("{schoot_los}") else 0.0
			if _alleen != "" and zin != vorige:
				print("    %5.0f %-9s %s   (u %.1f, %.0f graden van de wind, op %.0f, %.0f)" % [t, loop.opdracht().soort, zin, loop.stand.u, loop.stand.rel, loop.stand.p.x, loop.stand.p.y])
			vorige = zin
		inp["sheet"] = clampf(float(inp["sheet"]) + schoot * 0.3 * DT, 0.0, 1.0)
		inp["free_helm"] = kr == 0.0
		inp["player"] = phys.rudder if kr == 0.0 else lerpf(float(inp["player"]), kr, DT * 3.0)
		inp["rudder"] = inp["player"]
		loop.hulp.na(inp, kr, loop.stand, phys, DT, loop.tot_steiger(), loop.stil_mag())
		phys.step(inp, env, null, DT)
		phys.meld_stoten()
		env.sim_time += DT
		t += DT
		loop.stap(phys, env, inp, DT)
	var ok: bool = loop.af and (loop.geslaagd() or not l.get("examen", false))
	print("  [%s] %s %s: %s in %.0f s, gemiddeld %.1f, %d keer opnieuw" % ["PASS" if ok else "FAIL", l["id"], l["titel"], "gehaald" if ok else "NIET gehaald", t, loop.gemiddeld(), opnieuw])
	_fout += 0 if ok else 1
