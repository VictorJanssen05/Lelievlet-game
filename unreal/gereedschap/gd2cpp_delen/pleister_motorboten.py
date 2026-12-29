"""Thor en de open motorboten (Baldur, Whaly, Animal): hun maten komen uit motorboten.json in plaats van uit het 3D-model; golven van andere boten en sluizen gaan niet mee."""
import re


def _zonder_golf(s, n, bestand):
    s, k = re.subn(r" ?\+? ?\(golf\.hoogte\([^()]*\) if golf != null else 0\.0\)", "", s)
    if k != n:
        raise SystemExit("%s: golven van andere boten staan er %d keer in plaats van %d" % (bestand, k, n))
    return s


def botsing(s, pleister, zonder):
    return pleister(s, [
        ("	for p: Vector2 in pts:", "	for pt: Variant in pts:\n		var p: Vector2 = pt", 1),
        ("var ab: Vector2 = ob[\"b\"] - a", "var ab: Vector2 = (ob[\"b\"] as Vector2) - a", 1),
        ("ob.get(\"v\", Vector2.ZERO)", "ob.get(\"v\", Vector2.ZERO) as Vector2", 1),
        ("	var uit := {\"x\": 0.0, \"y\": 0.0, \"n\": 0.0, \"raak\": false, \"klap\": 0.0}\n", "	var fx := 0.0; var fy := 0.0; var fn := 0.0; var klap := 0.0\n	var raak := false\n", 1),
        ("uit[\"raak\"] = true", "raak = true", 1), ("uit[\"klap\"] = maxf(uit[\"klap\"], -vn)", "klap = maxf(klap, -vn)", 1),
        ("uit[\"x\"] +=", "fx +=", 1), ("uit[\"y\"] +=", "fy +=", 1), ("uit[\"n\"] +=", "fn +=", 1),
        ("	return uit\n", "	return {\"x\": fx, \"y\": fy, \"n\": fn, \"raak\": raak, \"klap\": klap}\n", 1),
    ], "schip_botsing.gd")


def thor(s, pleister, zonder):
    s = _zonder_golf(s, 1, "thor_physics.gd")
    s = zonder(s, "func get_transform()", "func compass_deg()")
    s = zonder(s, "static func _tabel(", "## Vollastkoppel")
    return pleister(s, [
        ("var golf: GolfSporen.Voeler = null   # golven van andere boten\n", "", 1),
        ("				if golf != null:\n					h += golf.hoogte(x, zz)\n", "", 1),
        ("func _init() -> void:\n	spanten = ThorData.kop()[\"spanten\"]\n",
         "static func _tabel(xs: Array, ys: Array, x: float) -> float:\n	if x <= float(xs[0]):\n		return float(ys[0])\n	for i in xs.size() - 1:\n		if x <= float(xs[i + 1]):\n"
         "			return lerpf(float(ys[i]), float(ys[i + 1]), (x - float(xs[i])) / (float(xs[i + 1]) - float(xs[i])))\n	return float(ys[ys.size() - 1])\n\n\n"
         "## De spanten uit motorboten.json (thor).\nfunc zet(maten: Dictionary) -> void:\n	spanten = maten[\"spanten\"]\n", 1),
        ("	if lake != null:\n		pos.y = lake.peil(pos.x, pos.z, env.sim_time + dt)      # voorbij de sluis staat het water hoger\n", "", 1),
        ("Vector2(w.x, w.z), \"mat\": \"staal\"}", "Vector2(w.x, w.z)}", 1),
        ("	for deel: float in [RUDDER_IN_PROP, 1.0 - RUDDER_IN_PROP]:\n", "	for deel: float in PackedFloat64Array([RUDDER_IN_PROP, 1.0 - RUDDER_IN_PROP]):\n", 1),
        ("bots[\"raak\"] and", "bool(bots[\"raak\"]) and", 1),
        ("env != null", "true", 5), ("env.sim_time if true else 0.0", "env.sim_time", 1),
        ("var spanten: Array", "var eigen_zij := false               # dwarskrachten van water en wind komen uit boten/zijvlak.cpp\nvar zij_water := Vector3.ZERO        # N vooruit, N naar stuurboord, N.m\nvar zij_wind := Vector3.ZERO\nvar spanten: Array", 1),
        ("	f_rudder = _roer()\n", "	if eigen_zij:\n		y_hull = zij_water.y\n		n_hull = zij_water.z\n\n	f_rudder = _roer()\n", 1),
        ("	var bots := SchipBotsing", "	var n_w := y_w * x_w\n	var x_wind := 0.5 * RHO_A * WIND_A_FRONT * 0.8 * vw * vwx\n	if eigen_zij:\n		y_w = zij_wind.y\n		n_w = zij_wind.z\n		x_wind = zij_wind.x + zij_water.x\n\n	var bots := SchipBotsing", 1),
        ("0.5 * RHO_A * WIND_A_FRONT * 0.8 * vw * vwx + float", "x_wind + float", 1), ("+ y_w * x_w +", "+ n_w +", 1),
        ("	var eta: Array[float] = []\n", "	var eta := PackedFloat64Array()\n", 1),
        ("float(_vak[i][3])", "float(_vak[i][3])", 1),
    ], "thor_physics.gd")


# Wat per schip en per plek anders is. Zonder deze pleister vaart hij precies als in Godot; boten/vaarwater.cpp vult het in.
WACHTSCHIP_EIGEN = '''var massa := MASS                    # kg
var schroef_d := PROP_D              # m
var keerkoppeling := GEAR
var scheef_langs := false            # het moment van scheef varen hoort bij de vaart vooruit: wie alleen opzij drijft, draait er niet van
var tegen_water := 1.0               # zoveel keer harder stroomt het water langs de romp in ondiep of smal water
var ondiep_y := 1.0                  # dwarskracht door scheef varen
var ondiep_n := 1.0                  # idem, draaien
var ondiep_r := 1.0                  # weerstand tegen draaien
var ondiep_dwars := 1.0              # weerstand tegen opzij schuiven
var ondiep_mee := 1.0                # water dat opzij meebeweegt
var inzakken := 0.0                  # m dat hij dieper ligt door zijn vaart
var roer_snel := RUDDER_RATE         # rad/s
var roer_max := RUDDER_MAX           # rad
var roer_slip := SLIP_FRAC           # zoveel van de schroefstraal telt mee in de kracht op het roer
var straal_x := 0.0                  # N, van schroefwater dat het roer opzij buigt (boten/vaarwater.cpp)
var straal_y := 0.0
var traag := 0.25                    # deel van zijn lengte: hoe ver zijn gewicht naar voren en achteren zit
var roer_opzij := 1.0                # zoveel keer schuift het roer hem opzij; meer legt zijn draaipunt naar voren
var eigen_zij := false               # dwarskrachten van water en wind komen uit boten/zijvlak.cpp
var zij_water := Vector3.ZERO        # N vooruit, N naar stuurboord, N.m
var zij_wind := Vector3.ZERO
var glij_romp := CD_CROSS            # weerstand van de romp recht opzij
var glij_scheg := CD_FIN             # hetzelfde voor scheg en loefbijter
var draai_deel := 1.0                # zoveel van de weerstand tegen draaien
var wind_opzij := 0.9                # hoe goed de opbouw dwarswind vangt
var rol_veer := 1.4                  # 1/s2
var rol_demp := 0.9                  # 1/s
var rol_kracht := 1.0 / 2.6e6        # rad per N opzij
var rol_bocht := 0.05                # rad per m/s2 in de bocht
'''


def wachtschip(s, pleister, zonder):
    s = re.sub(r"\bMASS\b(?! :=)", "massa", s)
    s = re.sub(r"\bPROP_D\b(?! :=)", "schroef_d", s)
    s = re.sub(r"\bGEAR\b(?! :=)", "keerkoppeling", s)
    s = zonder(s, "## Actuele x-positie van het draaipunt", "func reset_state(")
    s = zonder(s, "func get_transform()", "## Kompaskoers in graden")
    s = zonder(s, "## Punten langs de rand van de romp", "## Capsule van de romp")
    s = _zonder_golf(s, 1, "wachtschip_physics.gd")
    return pleister(s, [
        ("var golf: GolfSporen.Voeler = null   # golven van andere boten\n", "", 1),
        ("var vorm: Dictionary = {}            # 3D-gescande romp-, roer-, schroef- en windvanggegevens (AvontuurVorm)\n",
         "var vorm: Dictionary = {}            # gemeten aan het 3D-model: motorboten.json (avontuur)\nvar omtrek: Array = []               # punten langs de rand van de romp\n" + WACHTSCHIP_EIGEN, 1),
        ("func _init() -> void:\n	vorm = AvontuurVorm.haal()\n",
         "## Zijn deel van motorboten.json.\nfunc zet(maten: Dictionary) -> void:\n	vorm = maten[\"vorm\"]\n	omtrek.clear()\n	for p: Array in vorm[\"hull_pts\"]:\n		omtrek.append(Vector2(float(p[0]), float(p[1])))\n", 1),
        ("	for st: Vector4 in strips:\n		var sx := st.x\n", "	for st: Array in strips:\n		var sx := float(st[0])\n", 1),
        ("st.y * (CD_CROSS * st.z + CD_FIN * st.w)", "float(st[1]) * (glij_romp * float(st[2]) + glij_scheg * float(st[3]))", 1),
        ("	for ws: Vector3 in w_strips:\n		var wa := lerpf(ws.y, ws.z, hf)\n", "	for ws: Array in w_strips:\n		var wx := float(ws[0])\n		var wa := lerpf(float(ws[1]), float(ws[2]), hf)\n", 1),
        ("rudder_cmd * RUDDER_MAX, RUDDER_RATE * dt", "rudder_cmd * roer_max, roer_snel * dt", 1),
        ("SLIP_FRAC * slip", "roer_slip * slip", 1), ("pow(0.25 * lwl, 2.0)", "pow(traag * lwl, 2.0)", 1),
        ("var x_rud := -0.3", "var x_rud := straal_x - 0.3", 1), ("var y_rud := -1.2 * f_n * cos(rudder)", "var y_rud := roer_opzij * (straal_y - 1.2 * f_n * cos(rudder))", 1), ("var n_rud := -(rud_x", "var n_rud := straal_y * rud_x - (rud_x", 1),
        ("wa * 0.9 * vwi", "wa * wind_opzij * vwi", 1), ("r * ws.x", "r * wx", 1), ("dfy * ws.x", "dfy * wx", 1),
        ("vorm[\"hull_pts\"], obstacles", "omtrek, obstacles", 1),
        ("float(bots[\"klap\"]) > 0.3 and", "float(bots[\"klap\"]) > 0.3 and", 1),
        ("	if env != null:\n		var g", "	if true:\n		var g", 1),
        ("	if env == null:\n		return\n", "", 1),
        ("	var h := func(a: float, b: float) -> float:\n		var p := pos + f3 * a + s3 * b\n		return env.water_height(p.x, p.z, env.sim_time)\n", "", 1),
        ("h.call(LWL * 0.35, 0.0)", "_op_water(env, LWL * 0.35, 0.0)", 1), ("h.call(-LWL * 0.35, 0.0)", "_op_water(env, -LWL * 0.35, 0.0)", 1),
        ("h.call(0.0, BEAM * 0.4)", "_op_water(env, 0.0, BEAM * 0.4)", 1), ("h.call(0.0, -BEAM * 0.4)", "_op_water(env, 0.0, -BEAM * 0.4)", 1),
        ("## Deinen, rollen en stampen alleen", "## Hoogte van het water a m voor en b m rechts van het midden.\nfunc _op_water(env: EnvState, a: float, b: float) -> float:\n"
         "	var p := pos + forward() * a + starboard() * b\n	return env.water_height(p.x, p.z, env.sim_time)\n\n\n## Deinen, rollen en stampen alleen", 1),
        (", \"mat\": \"staal\"}     # zwemmers: AvontuurLopen.mag houdt ze buiten de romp", "}", 1),
        ("+ ROUGH + cr) * u * absf(u)", "+ ROUGH + cr) * u * absf(u) * tegen_water * tegen_water + zij_water.x", 1),
        ("var y_hull := y_lin\n", "var y_hull := zij_water.y if eigen_zij else y_lin\n", 1), ("var n_hull := n_lin\n", "var n_hull := zij_water.z if eigen_zij else n_lin\n", 1),
        ("a_front * 0.7 * vw * vw_x", "a_front * 0.7 * vw * vw_x * (0.0 if eigen_zij else 1.0) + zij_wind.x", 1), ("var y_w := 0.0\n", "var y_w := zij_wind.y\n", 1), ("var n_w := 0.0\n", "var n_w := zij_wind.z\n", 1),
        ("	var q1 := 0.5 * RHO * lwl * lwl * U\n", "	var q1 := 0.5 * RHO * lwl * lwl\n	var ua := absf(u) if scheef_langs else U\n	var us := u if scheef_langs else U\n", 1),
        ("(yv * v + yr * r * lwl)", "(yv * ondiep_y * v * ua + yr * ondiep_r * r * lwl * us)", 1),
        ("(nv * v + nr * r * lwl)", "(nv * ondiep_n * v * us + nr * draai_deel * ondiep_r * r * lwl * ua)", 1),
        ("* vl * absf(vl)", "* vl * absf(vl) * ondiep_dwars", 1),
        ("	var my: float = vorm[\"my\"]\n", "	var my: float = float(vorm[\"my\"]) * ondiep_mee\n", 1),
        ("	var myr: float = vorm[\"myr\"]\n", "	var myr: float = float(vorm[\"myr\"]) * ondiep_mee\n", 1),
        ("	var jz: float = vorm[\"jz\"]\n", "	var jz: float = float(vorm[\"jz\"]) * ondiep_mee\n", 1),
        ("(hv + ha + hs + hp) * 0.25, minf", "(hv + ha + hs + hp) * 0.25 - inzakken, minf", 1),
        ("side_f / 2.6e6 - u * r * 0.05", "side_f * rol_kracht - u * r * rol_bocht", 1),
        ("(roll_t - roll) * 1.4 - _roll_v * 0.9", "(roll_t - roll) * rol_veer - _roll_v * rol_demp", 1),
    ], "wachtschip_physics.gd")


def baldur(s, pleister, zonder):
    s = _zonder_golf(s, 3, "baldur_physics.gd")
    s = zonder(s, "func _build_points()", "func reset_state(")
    s = zonder(s, "## De druk per stuk van de romp zetten", "func uitslag()")
    s = zonder(s, "	for j in SECTIES:\n		_druk[j]", "	# golfweerstand: hoe verder")
    for i, as_ in enumerate("xyz"):
        s = re.sub(r"\bbasis\.%s\b" % as_, "basis.kolom(%d)" % i, s)
    lees = "\n".join("	%s = maten[\"%s\"]" % (v, v) for v in
                     "massa_kg lang breed statisch vermogen schroef_eta kantel_vrij staart lucht c_zuig c_wrijf c_schuin c_grip c_zij poot rem_los uitloop lang_demp klap golf_lang golf_deel stil vinnen".split())
    s = pleister(s, [
        ("var soort := Bijboot.BALDUR\n", "", 1),
        ("const KLEM := ", "const _KLEM := ", 1), ("const VIN_PLAAT := ", "const _VIN_PLAAT := ", 1),
        ("func reset_state(", "## Alles waarin de open motorboten verschillen, uit motorboten.json. Daarna reset_state.\nfunc zet(maten: Dictionary) -> void:\n" + lees + "\n"
         "	_x0 = maten[\"x0\"]\n	kantel = kantel_vrij\n	schroef_plek = _drie(maten[\"schroef\"])\n	inertia_body = _drie(maten[\"traagheid\"])\n"
         "	_pts.clear(); _nrm.clear(); _area.clear(); _paneel_v.clear(); _vin.clear(); _sectie.clear()\n	for p: Array in maten[\"vin\"]:\n		_vin.append(_drie(p))\n"
         "	for p: Array in maten[\"panelen\"]:\n		var plek := _drie(p)\n		var v := Vector3(float(p[3]), float(p[4]), float(p[5]))\n		_pts.append(plek)\n		_paneel_v.append(v)\n"
         "		_nrm.append(v.normalized())\n		_area.append(v.length())\n		_sectie.append(clampi(int((plek.x - _x0) / lang * SECTIES), 0, SECTIES - 1))\n\n\n"
         "static func _drie(p: Array) -> Vector3:\n	return Vector3(float(p[0]), float(p[1]), float(p[2]))\n\n\nfunc reset_state(", 1),
        (", \"boat\": true" if False else ", \"boot\": true, \"mat\": \"staal\"}", "}", 1),
        ("	var last := PackedVector4Array()\n	last.resize(SECTIES)\n", "	var rust := 0.0      # m3, wat hij aan water wegdrukt\n", 1),
        ("		last[_sectie[i]] += Vector4(_pts[i].x, _pts[i].y, _pts[i].z, 1.0) * maxf(f.y, 0.0) / (RHO * G)\n", "		rust += maxf(f.y, 0.0) / (RHO * G)\n", 1),
        ("		var rust := 0.0\n		for m in _druk:\n			rust += m.w\n", "", 1), ("clampf(rust * RHO", "clampf(_rust * RHO", 1),
        ("	# golfweerstand: hoe verder", "	_rust = lerpf(_rust, rust, 1.0 - exp(-dt / 0.3)) if nat > 0.0 else 0.0\n	# golfweerstand: hoe verder", 1),
        ("var _x0 := 0.0\n", "var _x0 := 0.0\nvar _rust := 0.0                   # idem, gladgestreken over 0,3 s\n", 1), ("	u = 0.0\n	lever = 0.0\n", "	_rust = 0.0\n	u = 0.0\n	lever = 0.0\n", 1),
        ("j / 2 + 0.5", "floorf(j / 2.0) + 0.5", 1),
        ("		torque += m\n		scheef", "		torque += m\n		scheef", 1),
        ("(vn - kalm * basis.kolom(0).dot(n))", "(vn - kalm * basis.kolom(0).dot(n) - kalm_dwars * basis.kolom(2).dot(n))", 1),
        ("	var schuin := vel", "	var kalm_dwars := dwars_vrij * (1.0 - hard) * vel.dot(basis.kolom(2))\n	var schuin := vel", 1),
        ("var _x0 := 0.0\n", "var dwars_vrij := 0.0              # zoveel van de demping door golven telt onder de rompsnelheid niet mee als hij opzij drijft\nvar _x0 := 0.0\n", 1),
        ("var cp := BoatPhysics.", "var cp: Array = BoatPhysics.", 1),
        ("var dv: Vector2 = cp[0] - cp[1]", "var dv: Vector2 = (cp[0] as Vector2) - (cp[1] as Vector2)", 1),
        ("Vector3(cp[0].x - pos.x, 0.0, cp[0].y - pos.z)", "Vector3((cp[0] as Vector2).x - pos.x, 0.0, (cp[0] as Vector2).y - pos.z)", 1),
        ("		force += l[1]\n", "		force += l[1] as Vector3\n", 1), (".cross(l[1])", ".cross(l[1] as Vector3)", 1),
        ("force += stoot[0]", "force += stoot[0] as Vector3", 1), ("torque += stoot[1]", "torque += stoot[1] as Vector3", 1),
    ], "baldur_physics.gd")
    return s
