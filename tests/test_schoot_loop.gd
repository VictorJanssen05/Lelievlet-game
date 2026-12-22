extends SceneTree
## Headless test: na een gijp loopt de grootschoot vlotter uit (scripts/input/schoot_loop.gd), en alleen dan.
## Run: godot --headless --path . --script res://tests/test_schoot_loop.gd

const DT := 1.0 / 60.0
var _failures := 0


func _assert(cond: bool, msg: String) -> void:
	print("  [PASS] " if cond else "  [FAIL] ", msg)
	if not cond:
		_failures += 1


## Gijp met de schoot binnen; zodra de giek door het midden is, houdt de speler "vieren" vast.
## Geeft de tijd (s) van het midden tot de giek 60° uit staat.
func _gijp(vlot: bool) -> float:
	var env := EnvState.new()
	env.wind_from = deg_to_rad(225.0)
	env.wind_base_from = env.wind_from
	env.wind_speed = 6.2
	env.gust_enabled = false
	env.rebuild_waves()
	var model := ModelData.new()
	model.load_from_file("res://data/lelievlet.json")
	var phys := BoatPhysics.new()
	phys.load_config("res://data/vlet_physics.json")
	phys.init_geometry(model)
	phys.reset_state(0.0, 0.0, env.wind_from - deg_to_rad(165.0))
	phys.u = 1.5
	var loop := SchootLoop.new()
	var sheet := 0.15
	var t_midden := -1.0
	for i in int(40.0 / DT):
		var t := i * DT
		var twa := 165.0 + minf(maxf(0.0, t - 4.0) * 6.0, 65.0)
		var koers := env.wind_from - deg_to_rad(twa)
		var fout := wrapf(koers - phys.get_compass_heading(), -PI, PI)
		var f := loop.factor(phys.boom, env.wind_from - phys.get_compass_heading(), DT)
		if t_midden < 0.0 and t > 4.0 and phys.boom > 0.0:   # eerst de start laten uitslingeren
			t_midden = t
		if t_midden >= 0.0:
			sheet = minf(1.0, sheet + DT * SchootLoop.TEMPO * (f if vlot else 1.0))
			if phys.boom >= deg_to_rad(60.0):
				return t - t_midden
		phys.step({"rudder": clampf(fout * 2.6 + phys.r * 1.4, -1.0, 1.0), "sheet": sheet, "jib_sheet": 0.4, "jib_mode": "normal",
			"board": 1.0, "crew_count": 2, "auto_hike": true, "piekeval": 0.55, "outhaul": 0.5, "jib_lead": 0.45}, env, null, DT)
		env.sim_time += DT
	return INF


func _init() -> void:
	print("=== Grootschoot na een gijp ===")
	var l := SchootLoop.new()
	_assert(l.factor(-0.3, PI * 0.9, DT) == 1.0, "Zonder gijp gewoon tempo")
	_assert(l.factor(0.1, -PI * 0.9, DT) == SchootLoop.NA_GIJP, "Giek over voor de wind: vlotter")
	for i in int((SchootLoop.NA_GIJP_S + 0.1) / DT):
		l.factor(0.3, -PI * 0.9, DT)
	_assert(l.factor(0.3, -PI * 0.9, DT) == 1.0, "Na %d s weer gewoon tempo" % int(SchootLoop.NA_GIJP_S))
	_assert(l.factor(-0.3, deg_to_rad(20.0), DT) == 1.0, "Overstag is geen gijp")
	var gewoon := _gijp(false)
	var vlot := _gijp(true)
	print("    midden naar 60° uit: %.1f s, was %.1f s" % [vlot, gewoon])
	_assert(vlot < 1.6 and vlot < gewoon * 0.65, "Op de echte fysica gaat het zeil vlot naar buiten")
	print("=== %s (%d fouten) ===" % ["ALL PASS" if _failures == 0 else "FAIL", _failures])
	quit(1 if _failures > 0 else 0)
