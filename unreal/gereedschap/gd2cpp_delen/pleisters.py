"""Wat er bewust anders gaat dan in Godot: havens, schade en wind van andere boten gaan niet mee."""
import os
import re
import sys

from .pleister_oorzaak import oorzaak
from .pleister_motorboten import baldur, botsing, thor, wachtschip
from .pleister_rib import rib


def pleister(tekst, stukken, bestand):
    for oud, nieuw, n in stukken:
        if tekst.count(oud) != n:
            sys.exit("pleister past niet meer op %s (%d x in plaats van %d):\n%s" % (bestand, tekst.count(oud), n, oud))
        tekst = tekst.replace(oud, nieuw)
    return tekst


def zonder(tekst, begin, eind):
    """Haalt een stuk weg: van de regel die met begin start tot de regel die met eind start."""
    a = tekst.index("\n" + begin) + 1
    return tekst[:a] + tekst[tekst.index("\n" + eind, a) + 1:]


def pleisters(bestand, s):
    b = os.path.basename(bestand)
    if b == "root_cause_analyzer.gd":
        return oorzaak(s)
    if b == "rib_physics.gd":
        return rib(s, pleister, zonder)
    for naam, doe in (("schip_botsing.gd", botsing), ("thor_physics.gd", thor), ("wachtschip_physics.gd", wachtschip), ("baldur_physics.gd", baldur)):
        if b == naam:
            return doe(s, pleister, zonder)
    if b == "golf_veld.gd":
        s = zonder(s, "## WMO-golfhoogte", "## Golfgetal k")
        s = s[:s.index("## Korte golfjes die alleen")]
        s = pleister(s, [("	uit.append_array([steil, opzet, sqrt(spreid), 0.0])", "\tuit.append(steil)\n\t\tuit.append(opzet)\n\t\tuit.append(sqrt(spreid))\n\t\tuit.append(0.0)", 1),
                         ("rng.seed = SEED", "rng.zet_seed(SEED)", 1)], b)
    if b == "env_state.gd":
        s = zonder(s, "## Alles wat shaders/plasgolven", "func water_height")
        s = zonder(s, "## Neemt een kant-en-klare lijst", "func gerstner")
        s = pleister(s, [("GolfSpectrum.woest == 0 and ", "", 1),
                         ("	if GolfSpectrum.woest > 0:      # instelling \"Soort golven\" > Woest (scripts/core/golf_spectrum.gd)\n		_zet_golven(GolfSpectrum.build_waves(wind_speed, wind_from))\n		return\n", "", 1),
                         ("	for arr: PackedFloat32Array in [_s_dx, _s_dz, _s_k, _s_w, _s_ph, _s_kx, _s_kz, _s_ux, _s_uz]:\n		arr.resize(n)\n",
                          "	_s_dx.resize(n); _s_dz.resize(n); _s_k.resize(n); _s_w.resize(n); _s_ph.resize(n)\n	_s_kx.resize(n); _s_kz.resize(n); _s_ux.resize(n); _s_uz.resize(n)\n", 1)], b)
        s = pleister(s, [("	spec_f = sp[\"f\"]\n	spec_df = sp[\"df\"]\n", "	_neem_over(spec_f, sp[\"f\"])\n	_neem_over(spec_df, sp[\"df\"])\n", 1)], b)
        s += "\n\nstatic func _neem_over(doel: PackedFloat32Array, bron: Array) -> void:\n	doel.clear()\n	for g in bron:\n		doel.append(float(g))\n"
    if b == "hull_volume.gd":
        a = s.index("	for si in range(mesh.get_surface_count()):")
        e = s.index("			var det := (b.y - c.y)")
        s = s[:a] + ("	var ntri := idx.size() / 3\n	if true:\n		for t in range(ntri):\n			var a: Vector3 = v[idx[3 * t]]\n			var b: Vector3 = v[idx[3 * t + 1]]\n"
                     "			var c: Vector3 = v[idx[3 * t + 2]]\n") + s[e:]
        s = pleister(s, [("	var mesh := model.get_part_mesh(\"hull\", Vector3.ZERO)\n	if mesh == null:\n		return false\n",
                          "	var v := PackedVector3Array()\n	var idx := PackedInt32Array()\n	if not model.lees_onderdeel(\"hull\", v, idx):\n		return false\n", 1)], b)
    if b == "sail_cloth.gd":
        s = pleister(s, [("	var was := [pos.duplicate(), prev_pos.duplicate(), node_vel.duplicate(), ", "	var was_pos := pos.duplicate(); var was_prev := prev_pos.duplicate(); var was_vel := node_vel.duplicate()\n	var was := [0, 0, 0, ", 1),
                         ("	pos = was[0]", "	pos = was_pos", 1), ("prev_pos = was[1]", "prev_pos = was_prev", 1), ("node_vel = was[2]", "node_vel = was_vel", 1)], b)
    if b == "boat_physics.gd":
        s = pleister(s, [
            ("var havens: Havens = null\n", "", 1), ("var meter: SchadeMeter = null\n", "", 1),
            ("signal impact(speed: float, kind: String, point: Vector2)\n", "var impact_point := Vector2.ZERO  # waar de laatste klap was, wereld-XZ\n## wind (x, z in m/s) naar de wind met andere boten in de buurt\nvar vuile_wind_cb: Callable = Callable()\n## luisteren mee met botsingen, voor schade aan je eigen vlet (eigen/schade_meter.h)\nvar raak_cb: Callable = Callable()\nvar wal_cb: Callable = Callable()\n", 1), ("var _stoten: Array = []\n", "", 1),
            ("var static_obstacles: Array = []", "var static_obstacles: Array = []", 1),
            ("	tab.sort_custom(func(a, b): return float(a[\"massa_kg\"]) < float(b[\"massa_kg\"]))\n", "	_sorteer_op_massa(tab)\n", 1),
            ("h_cfg[\"tabel\"].duplicate()", "(h_cfg[\"tabel\"] as Array).duplicate()", 1),
            ("pt is Array and ", "", 1), ("func get_boat_transform() -> Transform3D:\n	return Transform3D(get_boat_basis(), pos)\n\n\n", "", 1),
            ("Geometry2D.is_point_in_polygon", "punt_in_veelhoek", 1),
            ("	var obs := obstacles + static_obstacles if not static_obstacles.is_empty() else obstacles\n",
             "	var obs: Array = []\n	for ob: Dictionary in obstacles:\n		obs.append(ob)\n	for ob: Dictionary in static_obstacles:\n		obs.append(ob)\n", 1),
            ("	if havens != null:\n		var hier := havens.bij(pos.x, pos.z)\n		if not hier.is_empty():\n			obs = obs + hier\n", "", 1),
            ("	if meter != null:\n		meter.stap(dt)\n", "", 1),
            ("		if meter != null:\n			meter.wal(u >= 0.0, vel_w.dot(-port), maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), mass)\n",
             "		if wal_cb.is_valid():\n			wal_cb.call(u >= 0.0, vel_w.dot(-port), maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), mass)\n", 1),
            ("Vector2(cp[0].x - pos.x, cp[0].y - pos.z)", "Vector2((cp[0] as Vector2).x - pos.x, (cp[0] as Vector2).y - pos.z)", 1),
            ("var d_vec: Vector2 = cp[0] - cp[1]", "var d_vec: Vector2 = (cp[0] as Vector2) - (cp[1] as Vector2)", 1),
            ("	var brug_bij := pos.x < -780.0 and lake != null and lake.route != null      # Vaarroute: bruggen en sluizen naar de Coolhaven\n", "	var brug_bij := lake != null and lake.op_route(pos.x)      # bruggen en sluizen naar de Coolhaven\n", 1),
            ("not Vaarroute.brug_boven(Vector2(pos.x + fwd.x * mast_x_local, pos.z + fwd.z * mast_x_local)).is_empty()", "lake.onder_brug(Vector2(pos.x + fwd.x * mast_x_local, pos.z + fwd.z * mast_x_local))", 1),
            ("Vaarroute.mast_kracht(", "lake.mast_kracht(", 1),
            ("lake.route == null or pos.x > Vaarroute.BRUG_OOST", "not lake.op_route(pos.x)", 1),
            ("var clr_result := ", "var clr_result: Dictionary = ", 1), ("clr_result.x", "clr_result[\"x\"]", 1),
            ("if clr_result.defined else", "if bool(clr_result[\"defined\"]) else", 2), ("bool(clr_result.defined)", "bool(clr_result[\"defined\"])", 1),
            ("icr.defined", "icr[\"defined\"]", 1), ("icr.x)", "icr[\"x\"])", 1), ("icr.y_port", "icr[\"y_port\"]", 1), ("icr.radius", "icr[\"radius\"]", 1),
            ("	var sail_pts := [Vector3.ZERO, Vector3.ZERO]\n	var sail_w := [0.0, 0.0]\n	var sail_f := [vlm.main_force * main_hoist, vlm.jib_force * jib_hoist]\n",
             "	var sail_pts := PackedVector3Array([Vector3.ZERO, Vector3.ZERO])\n	var sail_w := PackedFloat64Array([0.0, 0.0])\n	var sail_f := PackedVector3Array([vlm.main_force * main_hoist, vlm.jib_force * jib_hoist])\n", 1),
            ("	var sail_yaws := [0.0, 0.0]\n", "	var sail_yaws := PackedFloat64Array([0.0, 0.0])\n", 1),
        ], b)
        a = s.index("func load_config(")
        s = s[:a] + ("## Neemt de instellingen van data/vlet_physics.json over (Variant::lees_json).\nfunc load_config(instellingen: Dictionary) -> void:\n"
                     "	cfg = instellingen\n	_lees_boottype()\n	recalculate()\n\n\n") + s[s.index("## Maten die per boottype anders zijn."):]
        s = s.replace("	impact_count += 1\n", "	impact_point = point\n	impact_count += 1\n")
        a = s.index("	if OS.get_thread_caller_id()")
        s = s[:a] + s[s.index("# Lesson and benchmark pilots were tuned"):]
        # schade meten: twee lange aanroepen; waar het tegenaan komt zoekt spel/vlet_schade.cpp uit
        s, n = re.subn(r"if meter != null:", "if raak_cb.is_valid():", s)
        s, k = re.subn(r"meter\.contact\(ob\.get\(\"id\"[^\n]*?\"hout\"\), ", "raak_cb.call(ob, ", s)
        s = s.replace("raak_cb.call(ob, h[\"lp\"],", "raak_cb.call(ob, (h[\"lp\"] as Vector2),").replace("hn.dot(stbd_xz)), h[\"vn\"], hv.dot(tang)", "hn.dot(stbd_xz)), float(h[\"vn\"]), hv.dot(tang)")
        if n != 2 or k != 2:
            sys.exit("de aanroepen van de schademeter zijn veranderd")
        a = s.index("	# Andere boten: hun zeilen buigen")
        s = s[:a] + ("	fleet_zone = \"\"; fleet_speed = 1.0; fleet_shift_deg = 0.0\n"
                     "	if vuile_wind_cb.is_valid():      # boten/vuile_wind.cpp\n		var vw := vuile_wind_cb.call(target_wx, target_wz)\n		target_wx = vw.x\n		target_wz = vw.y\n") + s[s.index("	var first_wind := not _aw_init"):]
        if re.search(r"\bmeter\b\.|Vaarroute|havens\b\.|P4Fleet\.", s):
            sys.exit("er is nog een verwijzing naar iets dat niet meegaat")
        s += ("\n\nstatic func _sorteer_op_massa(tab: Array) -> void:\n	for i in range(1, tab.size()):\n		var j := i\n		while j > 0 and float(tab[j][\"massa_kg\"]) < float(tab[j - 1][\"massa_kg\"]):\n"
              "			var ruil: Dictionary = tab[j]\n			tab[j] = tab[j - 1]\n			tab[j - 1] = ruil\n			j -= 1\n")
    return s
