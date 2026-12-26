#!/usr/bin/env python3
"""Zet de zeilberekening uit het Godot-spel (GDScript met vaste types) om naar gewone C++ in unreal/zeilkern/bron/.

    python3 unreal/gereedschap/gd2cpp.py

Een vertaler in plaats van overtypen: zo sluipen er geen tikfouten in 5000 regels rekenwerk, en verandert er nog iets in
de Godot-versie, dan is de C++ in een seconde weer gelijk. De uitkomst wordt getest met unreal/zeilkern/test.sh.
Wat er bewust niet meegaat (havens, bruggen, schade, wind van andere boten) staat in PLEISTERS.
"""
import os
import re
import sys

WORTEL = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
UIT = os.path.join(WORTEL, "unreal", "zeilkern", "bron")

# bestand, klasse, headers
KLASSEN = [
    ("scripts/core/golf_veld.gd", "GolfVeld", []),
    ("scripts/core/env_state.gd", "EnvState", ["GolfVeld"]),
    ("scripts/physics/hull_volume.gd", "HullVolume", ["ModelData"]),
    ("scripts/physics/hull_hydrostatics.gd", "HullHydrostatics", ["EnvState", "HullVolume"]),
    ("scripts/physics/sail_vlm.gd", "SailVLM", ["EnvState"]),
    ("scripts/physics/sail_cloth.gd", "SailCloth", ["ModelData", "SailVLM"]),
    ("scripts/core/boat_physics.gd", "BoatPhysics", ["HullHydrostatics", "LakeData", "SailCloth"]),
]
HEADER = {"GolfVeld": "golf_veld", "EnvState": "env_state", "HullVolume": "hull_volume", "HullHydrostatics": "hull_hydrostatics",
          "SailVLM": "sail_vlm", "SailCloth": "sail_cloth", "BoatPhysics": "boat_physics", "ModelData": "model_data", "LakeData": "lake_data"}
NAMEN = [k for _, k, _ in KLASSEN] + ["ModelData", "LakeData"]

TYPES = {"float": "double", "int": "int64_t", "bool": "bool", "String": "std::string", "Dictionary": "Variant", "Array": "Variant",
         "Variant": "Variant", "void": "void"}
PACKED = {"PackedFloat32Array": "double", "PackedFloat64Array": "double", "PackedInt32Array": "int64_t", "PackedByteArray": "int64_t",
          "PackedVector2Array": "Vector2", "PackedVector3Array": "Vector3"}
CALLABLES = {"amp_scale_cb": "double(double, double)", "shelter_cb": "double(double, double)", "fetch_cb": "double(double, double)",
             "golf_map_cb": "Vector2(double, double)", "golf_at_cb": "Vector2(double, double)", "water_override": "bool(double, double)",
             "wind_fn": "Vector3(const Vector3&)"}
FUNCTIES = {"sin": "double", "cos": "double", "tan": "double", "sqrt": "double", "pow": "double", "exp": "double", "log": "double", "atan2": "double",
            "tanh": "double", "atan": "double", "asin": "double", "acos": "double", "absf": "double", "minf": "double", "maxf": "double",
            "clampf": "double", "lerpf": "double", "signf": "double", "floorf": "double", "ceilf": "double", "roundf": "double", "floor": "double",
            "deg_to_rad": "double", "rad_to_deg": "double", "fposmod": "double", "wrapf": "double", "move_toward": "double", "smoothstep": "double", "is_equal_approx": "bool",
            "mini": "int64_t", "maxi": "int64_t", "clampi": "int64_t"}
HERNOEM = {"floorf": "std::floor", "ceilf": "std::ceil", "roundf": "std::round", "floor": "std::floor", "float": "getal", "int": "geheel", "bool": "ja", "str": "tekst",
           "sin": "std::sin", "cos": "std::cos", "tan": "std::tan", "sqrt": "std::sqrt", "pow": "std::pow", "exp": "std::exp", "log": "std::log",
           "atan2": "std::atan2", "tanh": "std::tanh", "atan": "std::atan", "asin": "std::asin", "acos": "std::acos"}
CONSTANTEN = {"PI": "GD_PI", "TAU": "GD_TAU", "INF": "GD_INF", "true": "true", "false": "false", "null": "nullptr"}
METHODEN = {"dot": "double", "length": "double", "length_squared": "double", "distance_to": "double", "distance_squared_to": "double",
            "cross": "Vector3", "rotated": "Vector3", "direction_to": "Vector3", "inverse": "Basis", "transposed": "Basis", "determinant": "double",
            "size": "int64_t", "is_empty": "bool", "has": "bool", "randf": "double", "is_valid": "bool"}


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
            ("signal impact(speed: float, kind: String, point: Vector2)\n", "", 1), ("var _stoten: Array = []\n", "", 1),
            ("var static_obstacles: Array = []", "var static_obstacles: Array = []", 1),
            ("	tab.sort_custom(func(a, b): return float(a[\"massa_kg\"]) < float(b[\"massa_kg\"]))\n", "	_sorteer_op_massa(tab)\n", 1),
            ("h_cfg[\"tabel\"].duplicate()", "(h_cfg[\"tabel\"] as Array).duplicate()", 1),
            ("pt is Array and ", "", 1), ("func get_boat_transform() -> Transform3D:\n	return Transform3D(get_boat_basis(), pos)\n\n\n", "", 1),
            ("Geometry2D.is_point_in_polygon", "punt_in_veelhoek", 1),
            ("	var obs := obstacles + static_obstacles if not static_obstacles.is_empty() else obstacles\n",
             "	var obs: Array = []\n	for ob: Dictionary in obstacles:\n		obs.append(ob)\n	for ob: Dictionary in static_obstacles:\n		obs.append(ob)\n", 1),
            ("	if havens != null:\n		var hier := havens.bij(pos.x, pos.z)\n		if not hier.is_empty():\n			obs = obs + hier\n", "", 1),
            ("	if meter != null:\n		meter.stap(dt)\n", "", 1),
            ("		if meter != null:\n			meter.wal(u >= 0.0, vel_w.dot(-port), maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), mass)\n", "", 1),
            ("Vector2(cp[0].x - pos.x, cp[0].y - pos.z)", "Vector2((cp[0] as Vector2).x - pos.x, (cp[0] as Vector2).y - pos.z)", 1),
            ("var d_vec: Vector2 = cp[0] - cp[1]", "var d_vec: Vector2 = (cp[0] as Vector2) - (cp[1] as Vector2)", 1),
            ("	var brug_bij := pos.x < -780.0 and lake != null and lake.route != null      # Vaarroute: bruggen en sluizen naar de Coolhaven\n", "", 1),
            ("	# onder een lage brug ligt de mast plat: hijsen kan daar niet\n	var mast_plat := brug_bij and not Vaarroute.brug_boven(Vector2(pos.x + fwd.x * mast_x_local, pos.z + fwd.z * mast_x_local)).is_empty()\n", "", 1),
            ("0.0 if mast_plat else ", "", 2),
            ("	if lake == null or lake.route == null or pos.x > Vaarroute.BRUG_OOST:\n		return _stap(input, env, lake, dt)\n	# voorbij de sluis staat het water hoger: hieronder rekent alles met het water op 0\n"
             "	pos.y -= lake.peil(pos.x, pos.z, env.sim_time)\n	var uit := _stap(input, env, lake, dt)\n	pos.y += lake.peil(pos.x, pos.z, env.sim_time + dt)\n	return uit\n", "	return _stap(input, env, lake, dt)\n", 1),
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
        a = s.index("	if OS.get_thread_caller_id()")
        s = s[:a] + s[s.index("# Lesson and benchmark pilots were tuned"):]
        # schade meten: twee lange aanroepen
        s, n = re.subn(r"\n(\t+)(?:var lp_hit := [^\n]*\n\t+)?if meter != null:\n(?:\1\t[^\n]*\n)+", "\n", s)
        a = s.index("	# Andere boten: hun zeilen buigen")
        s = s[:a] + "	fleet_zone = \"\"; fleet_speed = 1.0; fleet_shift_deg = 0.0\n" + s[s.index("	var first_wind := not _aw_init"):]
        a = s.index("	# ---- 9aa. Een staande mast")
        s = s[:a] + s[s.index("	# ---- 9b. WP-3.3"):]
        if re.search(r"\bmeter\b\.|Vaarroute|havens\b\.|P4Fleet\.", s):
            sys.exit("er is nog een verwijzing naar iets dat niet meegaat")
        s += ("\n\nstatic func _sorteer_op_massa(tab: Array) -> void:\n	for i in range(1, tab.size()):\n		var j := i\n		while j > 0 and float(tab[j][\"massa_kg\"]) < float(tab[j - 1][\"massa_kg\"]):\n"
              "			var ruil: Dictionary = tab[j]\n			tab[j] = tab[j - 1]\n			tab[j - 1] = ruil\n			j -= 1\n")
    return s


# ---------------------------------------------------------------- lezen

TOK = re.compile(r"""\s*(?:(?P<num>0x[0-9a-fA-F]+|(?:\d[\d_]*\.\d*|\.\d+|\d[\d_]*)(?:[eE][+-]?\d+)?)|(?P<str>&?"(?:[^"\\]|\\.)*")|(?P<id>[A-Za-z_]\w*)"""
                 r"""|(?P<op>:=|->|==|!=|<=|>=|\+=|-=|\*=|/=|%=|&&|\|\||<<|>>|[-+*/%<>=!.,:;()\[\]{}&|~^@$]))""")


def tokens(s):
    uit, i = [], 0
    s = s.rstrip()
    while i < len(s):
        m = TOK.match(s, i)
        if not m:
            raise SyntaxError("teken %r in %s" % (s[i:i + 20], s[:200]))
        uit.append((m.lastgroup, m.group(m.lastgroup)))
        i = m.end()
    return uit


def zonder_commentaar(r):
    in_str = False
    for i, c in enumerate(r):
        if c == '"' and (i == 0 or r[i - 1] != "\\"):
            in_str = not in_str
        elif c == "#" and not in_str:
            return r[:i].rstrip(), r[i:]
    return r.rstrip(), ""


class Regel:
    def __init__(self, diep, code, com, nr):
        self.diep, self.code, self.com, self.nr, self.blok = diep, code, com, nr, []


def lees_regels(s):
    """Logische regels (haakjes over meer regels samen), als boom op inspringing."""
    plat, open_, buf, com, diep, start = [], 0, "", [], 0, 0
    for nr, ruw in enumerate(s.split("\n"), 1):
        code, c = zonder_commentaar(ruw)
        if not open_:
            if not code.strip():
                if c:
                    plat.append(Regel(len(ruw) - len(ruw.lstrip("\t")), "", c, nr))
                elif plat and not (plat[-1].code == "" and plat[-1].com == ""):
                    plat.append(Regel(-1, "", "", nr))
                continue
            diep, buf, com, start = len(code) - len(code.lstrip("\t")), code.strip(), [], nr
        else:
            buf += " " + code.strip()
        if c:
            com.append(c)
        zin = re.sub(r'"(?:[^"\\]|\\.)*"', '""', buf)
        open_ = sum(zin.count(x) for x in "([{") - sum(zin.count(x) for x in ")]}")
        if buf.endswith("\\"):
            buf, open_ = buf[:-1], open_ + 1
            continue
        if not open_:
            plat.append(Regel(diep, buf, " ".join(com), start))
    wortel = Regel(-1, "", "", 0)
    stapel = [wortel]
    for i, r in enumerate(plat):
        if r.code == "":      # commentaar en witregels horen bij de eerstvolgende code
            volg = next((q for q in plat[i + 1:] if q.code), None)
            r.diep = max(r.diep, volg.diep if volg else 0) if r.com and volg and volg.diep >= r.diep else (r.diep if r.com else (volg.diep if volg else 0))
        while stapel[-1].diep >= r.diep:
            stapel.pop()
        stapel[-1].blok.append(r)
        if r.code:
            stapel.append(r)
    return wortel.blok


# ---------------------------------------------------------------- types

def ctype(t):
    t = t.strip()
    m = re.match(r"Array\[(.+)\]$", t)
    if m:
        return "Lijst<%s>" % ctype(m.group(1))
    return TYPES.get(t, t)


def element(t):
    if t in PACKED:
        return PACKED[t]
    m = re.match(r"Lijst<(.+)>$", t or "")
    return m.group(1) if m else "Variant" if t == "Variant" else None


class Klasse:
    def __init__(self, naam):
        self.naam, self.velden, self.consts, self.funcs = naam, {}, {}, {}


KENNIS = {}
KENNIS["ModelData"] = Klasse("ModelData")
KENNIS["ModelData"].velden = {"meta": "Variant"}
KENNIS["ModelData"].funcs = {"st_at": "double", "jib_geometry": "Lijst<Vector3>", "lees_onderdeel": "bool"}
KENNIS["ModelData"].consts = {"JIB_TOP": "double"}
KENNIS["LakeData"] = Klasse("LakeData")
KENNIS["LakeData"].funcs = {"land_sdf": "double", "land_grad": "Vector2", "heeft_diepte": "bool", "bodem_op": "double"}


# ---------------------------------------------------------------- uitdrukkingen

VOORRANG = {"or": 1, "and": 2, "&": 7, "==": 5, "!=": 5, "<": 6, ">": 6, "<=": 6, ">=": 6, "+": 9, "-": 9, "*": 10, "/": 10, "%": 10}


class Zin:
    def __init__(self, vert, code):
        self.v, self.t, self.i, self.code = vert, tokens(code), 0, code

    def kijk(self, k=0):
        return self.t[self.i + k][1] if self.i + k < len(self.t) else None

    def neem(self, w=None):
        if self.i >= len(self.t):
            raise SyntaxError("einde: " + self.code)
        s, x = self.t[self.i]
        if w is not None and x != w:
            raise SyntaxError("verwacht %r, kreeg %r in: %s" % (w, x, self.code))
        self.i += 1
        return s, x

    def alles(self):
        r = self.uitdr()
        if self.i != len(self.t):
            raise SyntaxError("rest %s in: %s" % (self.t[self.i:self.i + 5], self.code))
        return r

    def uitdr(self):
        a, ta = self.bin(1)
        if self.kijk() == "if":
            self.neem()
            c = self.voorwaarde(self.bin(1))
            self.neem("else")
            b, tb = self.uitdr()
            t = ta if ta == tb else "double" if {ta, tb} <= {"double", "int64_t"} else ta or tb
            if ta != tb and "Variant" in (ta, tb):
                t = tb if ta == "Variant" else ta
                a, b = "%s(%s)" % (t, a), "%s(%s)" % (t, b)
            return "%s ? %s : %s" % (c, a, b), t, "tern"
        return a, ta

    @staticmethod
    def voorwaarde(r):
        return "ja(%s)" % r[0] if r[1] in ("Variant", None) else r[0]

    def bin(self, p):
        if self.kijk() == "not" and p <= 3:
            self.neem()
            x = self.voorwaarde(self.bin(3))
            links = ("!" + x if re.match(r"^[\w.\->:]+(\([^()]*\))?$", x) else "!(%s)" % x), "bool"
        else:
            links = self.eenv()
        while True:
            o = self.kijk()
            if o == "as":
                self.neem()
                t = ctype(self.neem()[1])
                links = (links[0] if t == "Variant" else "%s(%s)" % (t, links[0])), t
                continue
            if o not in VOORRANG or VOORRANG[o] < p:
                return links
            q = VOORRANG[o]
            self.neem()
            rechts = self.bin(q + 1)
            a, ta = links[:2]
            b, tb = rechts[:2]
            if o in ("and", "or"):
                a, b = self.voorwaarde(links), self.voorwaarde(rechts)
                if o == "or":
                    a, b = ["(%s)" % x if "&&" in re.sub(r"\([^()]*(\([^()]*\)[^()]*)*\)", "", x) else x for x in (a, b)]
                links = "%s %s %s" % (a, "&&" if o == "and" else "||", b), "bool"
            elif q in (5, 6):
                if ta == "Variant" and tb != "nullptr_t":
                    a = "%s(%s)" % ("getal" if tb in ("double", "int64_t") else tb if tb != "std::string" else "tekst", a)
                if tb == "Variant":
                    b = "%s(%s)" % ("getal" if ta in ("double", "int64_t") else ta if ta != "std::string" else "tekst", b)
                links = "%s %s %s" % (a, o, b), "bool"
            else:
                t = None
                for x in (ta, tb):
                    if x in ("Vector2", "Vector3", "Basis", "std::string"):
                        t = x
                if ta == "Basis" and tb == "Vector3":
                    t = "Vector3"
                if t is None:
                    t = "int64_t" if ta == tb == "int64_t" else "double" if ta and tb else None
                if t == "std::string":      # "tekst %d" % getal
                    links = "tekst_met(%s, %s)" % (a, re.sub(r"^Variant::lijst\(\{(.*)\}\)$", r"\1", b)), t
                    continue
                if ta == "Variant":
                    a = "getal(%s)" % a
                if tb == "Variant":
                    b = "getal(%s)" % b
                links = "%s %s %s" % (a, o, b), t

    def eenv(self):
        o = self.kijk()
        if o == "-":
            self.neem()
            r = self.eenv()
            return "-" + r[0], r[1]
        if o == "+":
            self.neem()
            return self.eenv()
        return self.achter(self.kern())

    def args(self, eind=")"):
        uit = []
        while self.kijk() != eind:
            uit.append(self.uitdr())
            if self.kijk() == ",":
                self.neem()
        self.neem(eind)
        return uit

    def lijst(self):
        return "Variant::lijst({%s})" % ", ".join(self.als_variant(x) for x in self.args("]"))

    @staticmethod
    def als_variant(x):
        return x[0]

    def kern(self):
        s, x = self.neem()
        if s == "num":
            x = x.replace("_", "")
            if re.match(r"^\d+$|^0x", x):
                return x, "int64_t"
            if x.startswith("."):
                x = "0" + x
            return re.sub(r"\.(?=$|e|E)", ".0", x), "double"
        if s == "str":
            return x, "std::string"
        if x == "(":
            r = self.uitdr()
            self.neem(")")
            return "(%s)" % r[0], r[1]
        if x == "[":
            return self.lijst(), "Variant"
        if x == "{":
            paren = []
            while self.kijk() != "}":
                k = self.neem()[1]
                self.neem(":")
                paren.append("{%s, %s}" % (k, self.uitdr()[0]))
                if self.kijk() == ",":
                    self.neem()
            self.neem("}")
            return "Variant::boek({%s})" % ", ".join(paren), "Variant"
        if s != "id":
            raise SyntaxError("onverwacht %r in %s" % (x, self.code))
        if self.kijk() == "(":
            return self.aanroep(x)
        if x in CONSTANTEN:
            return CONSTANTEN[x], {"true": "bool", "false": "bool", "null": "nullptr_t"}.get(x, "double")
        if x in KENNIS or x in ("Vector2", "Vector3", "Basis", "RandomNumberGenerator") or x in PACKED:
            self.neem(".")
            y = self.neem()[1]
            if y == "new":
                self.neem("("); self.neem(")")
                return x + "()", x
            if x in KENNIS:
                k = KENNIS[x]
                if self.kijk() == "(":
                    self.neem()
                    return "%s::%s(%s)" % (x, y, self.argtekst(self.args())), k.funcs[y]
                return "%s::%s" % (x, y), k.consts[y]
            return "%s::%s" % (x, y), x
        return x, self.v.soort(x)

    @staticmethod
    def argtekst(args):
        return ", ".join(a[0] for a in args)

    def aanroep(self, x):
        self.neem("(")
        if x == "func":
            raise SyntaxError("lambda")
        args = self.args()
        t = None
        if x in ("float", "int", "bool", "str"):
            t = {"float": "double", "int": "int64_t", "bool": "bool", "str": "std::string"}[x]
            if args[0][1] == t:
                return (args[0][0] if re.match(r"^[\w.]+$|^\w[\w.]*\([^()]*\)$", args[0][0]) else "(%s)" % args[0][0]), t
        elif x in FUNCTIES:
            t = FUNCTIES[x]
        elif x in ("Vector2", "Vector3", "Basis"):
            t = x
        elif x in PACKED:
            if not args:
                return x + "()", x
            m = re.match(r"Variant::lijst\((\{.*\})\)$", args[0][0])
            if m:
                inh = m.group(1)
                return x + inh, x
            return "naar_%s(%s)" % (x, args[0][0]), x
        elif x == "Callable":
            return "nullptr", "Callable"
        elif x == "punt_in_veelhoek":
            t = "bool"
        elif x in self.v.kl.funcs:
            t = self.v.kl.funcs[x]
        else:
            raise SyntaxError("onbekende functie %s in %s" % (x, self.code))
        return "%s(%s)" % (HERNOEM.get(x, x), self.argtekst(args)), t

    def achter(self, r):
        while True:
            o = self.kijk()
            a, t = r[:2]
            if o == ".":
                self.neem()
                y = self.neem()[1]
                pijl = "->" if t == "LakeData" else "."
                if self.kijk() == "(":
                    self.neem()
                    args = self.args()
                    tx = self.argtekst(args)
                    if t == "Callable" or a in CALLABLES:
                        if y == "is_valid":
                            r = "static_cast<bool>(%s)" % a, "bool"
                        else:
                            r = "%s(%s)" % (a, tx), CALLABLES[a].split("(")[0] if a in CALLABLES else "Vector3"
                    elif t in KENNIS:
                        r = "%s%s%s(%s)" % (a, pijl, y, tx), KENNIS[t].funcs[y]
                    elif y == "get":
                        r = "%s.get(%s)" % (a, tx), "Variant"
                    elif y == "duplicate":
                        r = "%s.duplicate()" % a, t
                    elif y in ("lerp", "normalized", "snapped") or y in METHODEN:
                        r = "%s.%s(%s)" % (a, y, tx), METHODEN.get(y, t)
                    else:
                        r = "%s.%s(%s)" % (a, y, tx), "void"
                elif t in KENNIS:
                    k = KENNIS[t]
                    r = "%s%s%s" % (a, pijl, y), k.velden.get(y) or k.consts[y]
                elif t == "Basis" and y in "xyz":
                    r = "%s.kolom(%d)" % (a, "xyz".index(y)), "Vector3"
                elif t in ("Vector2", "Vector3"):
                    r = "%s.%s" % (a, y), "double"
                elif t == "Variant":
                    r = '%s["%s"]' % (a, y), "Variant"
                else:
                    raise SyntaxError("veld .%s van %s (%s) in %s" % (y, a, t, self.code))
            elif o == "[":
                self.neem()
                k = self.uitdr()
                self.neem("]")
                r = "%s[%s]" % (a, k[0]), element(t)
            else:
                return r


# ---------------------------------------------------------------- opdrachten

class Vertaler:
    def __init__(self, kl):
        self.kl, self.lagen, self.uit = kl, [], []

    def soort(self, x):
        for laag in reversed(self.lagen):
            if x in laag:
                return laag[x]
        if x in self.kl.velden:
            return self.kl.velden[x]
        if x in self.kl.consts:
            return self.kl.consts[x]
        raise SyntaxError("onbekende naam %s" % x)

    def zin(self, code):
        return Zin(self, code).alles()

    def schrijf(self, diep, s, com=""):
        self.uit.append("\t" * diep + s + ("  " if s and com else "") + com)

    def com(self, c):
        return ("//" + c.lstrip("#").rstrip().replace("\\", "/")) if c else ""

    @staticmethod
    def delen(code, scheider=";"):
        uit, buf, d, q = [], "", 0, False
        for c in code:
            if c == '"':
                q = not q
            if not q:
                d += c in "([{"
                d -= c in ")]}"
                if c == scheider and d == 0:
                    uit.append(buf.strip()); buf = ""
                    continue
            buf += c
        return [x for x in uit + [buf.strip()] if x]

    def decl(self, code):
        """var-regel -> (naam, ctype, waarde of None)"""
        m = re.match(r"(?:var|const)\s+(\w+)\s*(?::\s*([\w\[\]]+))?\s*(?::?=\s*(.+))?$", code, re.S)
        naam, t, w = m.groups()
        t = ctype(t) if t else None
        if t is None and re.search(r":=|^const", code) is None and w is not None:
            t = "Variant"
        if t == "Callable":
            return naam, t, w, None
        if w is None:
            return naam, t, None, None
        r = self.zin(w)
        if t is None:
            t = r[1]
            if t in (None, "void"):
                raise SyntaxError("geen type voor " + code)
        return naam, t, r[0], r[1]

    def opdracht(self, code, diep, com):
        c = self.com(com)
        w = re.match(r"\w+", code)
        w = w.group(0) if w else ""
        if code == "pass":
            return
        if w == "var":
            m = re.match(r"var (\w+) := func\((\w+): Vector3\) -> Vector3:$", code)
            naam, t, x, tx = self.decl(code)
            self.lagen[-1][naam] = t
            if x is None:
                x = {"double": " = 0.0", "int64_t": " = 0", "bool": " = false"}.get(t, "")
            elif x == t + "()" or (t.startswith("Lijst<") and x == "Variant::lijst({})"):
                x = ""
            elif t in PACKED and x.startswith(t + "{"):
                x = " = " + x
            elif tx == "Variant" and t in PACKED:
                raise SyntaxError("lijst uit variant: " + code)
            elif tx == "Variant" and t in ("int64_t", "bool"):
                x = " = %s(%s)" % ("geheel" if t == "int64_t" else "ja", x)
            else:
                x = " = " + x
            self.schrijf(diep, "%s %s%s;" % (t, naam, x), c)
        elif w in ("return", "break", "continue"):
            r = code[len(w):].strip()
            if r.startswith("[") and self.terug.startswith("Lijst<"):
                w, r = "return {%s}" % self.zin(r)[0][len("Variant::lijst({"):-2], ""
            self.schrijf(diep, w + (" " + self.zin(r)[0] if r else "") + ";", c)
        else:
            m = re.match(r"(.+?[^=!<>+\-*/%])\s*(\+=|-=|\*=|/=|%=|=)(?!=)\s*(.+)$", self.maskeer(code), re.S)
            if m:
                a = code[:m.end(1)]
                b = code[m.start(3):]
                la, lb = self.zin(a), self.zin(b)
                rb = lb[0]
                if la[1] in PACKED or (la[1] or "").startswith("Lijst<"):
                    rb = re.sub(r"^Variant::lijst\(\{(.*)\}\)$", r"{\1}", rb)
                if lb[1] == "Variant" and la[1] in ("double", "int64_t", "bool", "std::string"):
                    rb = "%s(%s)" % ({"double": "getal", "int64_t": "geheel", "bool": "ja", "std::string": "tekst"}[la[1]], rb)
                if la[1] == "Variant" and m.group(2) != "=":
                    raise SyntaxError("rekenen op een variant: " + code)
                if la[1] in ("int64_t",) and "[" in la[0] and element(self._lijsttype(la[0])) == "int64_t" and self._lijsttype(la[0]) != "Lijst<int64_t>":
                    rb = "static_cast<%s>(%s)" % ("uint8_t" if self._lijsttype(la[0]) == "PackedByteArray" else "int32_t", rb)
                self.schrijf(diep, "%s %s %s;" % (la[0], m.group(2), rb), c)
            else:
                self.schrijf(diep, self.zin(code)[0] + ";", c)

    def _lijsttype(self, x):
        naam = x.split("[")[0].split(".")
        try:
            return self.soort(naam[0]) if len(naam) == 1 else KENNIS[self.soort(naam[0])].velden.get(naam[1])
        except (SyntaxError, KeyError):
            return None

    @staticmethod
    def maskeer(code):
        """Alles tussen haakjes en aanhalingstekens onzichtbaar maken, met dezelfde lengte."""
        uit, d, q = "", 0, False
        for c in code:
            if c == '"':
                q = not q
            if c in ")]}" and not q:
                d -= 1
            uit += c if d == 0 and not q else "_"
            if c in "([{" and not q:
                d += 1
        return uit

    def blok(self, regels, diep):
        self.lagen.append({})
        for r in regels:
            try:
                self.regel(r, diep)
            except (SyntaxError, KeyError, AttributeError) as e:
                raise SystemExit("%s regel %d: %r\n   %s" % (self.kl.naam, r.nr, e, r.code))
        self.lagen.pop()

    def met_blok(self, kop, r, diep, na=""):
        """Kop met een blok eronder, of met de opdracht op dezelfde regel."""
        self.schrijf(diep, kop + " {", self.com(r.com))
        if na:
            self.lagen.append({})
            for d in self.delen(na):
                self.opdracht(d, diep + 1, "")
            self.lagen.pop()
        self.blok(r.blok, diep + 1)
        self.schrijf(diep, "}")

    def kop(self, code):
        """Splitst 'if x: y' in voorwaarde en rest."""
        m = self.maskeer(code)
        i = m.index(":")
        return code[:i], code[i + 1:].strip()

    def regel(self, r, diep):
        code = r.code
        if not code:
            self.schrijf(diep if r.com else 0, "", self.com(r.com))
            return
        w = re.match(r"\w*", code).group(0)
        if w in ("if", "elif", "while"):
            v, na = self.kop(code)
            z = self.zin(v[len(w):])
            c = Zin.voorwaarde(z)
            if w == "elif":
                while self.uit[-1].strip() == "":
                    self.uit.pop()
                if self.uit[-1].strip() != "}":      # commentaar tussen } en else
                    i = len(self.uit) - 1
                    while self.uit[i].strip().startswith("//"):
                        i -= 1
                    self.uit[i], w = self.uit[i][:-1] + "} else if", "if"
                    raise SyntaxError("commentaar voor elif")
                self.uit.pop()
                self.met_blok("} else if (%s)" % c, r, diep, na)
            else:
                self.met_blok("%s (%s)" % (w, c), r, diep, na)
        elif w == "else":
            _, na = self.kop(code)
            while self.uit[-1].strip() == "":
                self.uit.pop()
            if self.uit[-1].strip() != "}":
                raise SyntaxError("commentaar voor else")
            self.uit.pop()
            self.met_blok("} else", r, diep, na)
        elif w == "for":
            v, na = code, ""
            m = re.match(r"for (\w+)(?::\s*(\w+))? in (.+)$", code)
            naam, t, rest = m.groups()
            k = self.maskeer(rest).rindex(":") if ":" in self.maskeer(rest) else len(rest)
            bron, na = rest[:k], rest[k + 1:].strip()
            self.lagen.append({})
            g = re.match(r"range\((.+)\)$", bron)
            if g:
                a = [self.zin(x)[0] for x in self.delen(g.group(1), ",")]
                van, tot, stap = ("0", a[0], "1") if len(a) == 1 else (a[0], a[1], "1") if len(a) == 2 else a
                self.lagen[-1][naam] = "int64_t"
                if stap.startswith("-"):
                    kop = "for (int64_t %s = %s; %s > %s; %s)" % (naam, van, naam, tot, naam + "--" if stap == "-1" else "%s += %s" % (naam, stap))
                else:
                    kop = "for (int64_t %s = %s; %s < %s; %s)" % (naam, van, naam, tot, naam + "++" if stap == "1" else "%s += %s" % (naam, stap))
            else:
                z = self.zin(bron)
                if z[1] == "int64_t":
                    self.lagen[-1][naam] = "int64_t"
                    kop = "for (int64_t %s = 0; %s < %s; %s++)" % (naam, naam, z[0], naam)
                else:
                    e = ctype(t) if t else element(z[1])
                    self.lagen[-1][naam] = e
                    kop = "for (%s %s : %s)" % ("const " + e + "&" if e in ("Vector2", "Vector3") else e, naam, z[0])
            self.met_blok(kop, r, diep, na)
            self.lagen.pop()
        elif w == "match":
            v = self.zin(self.kop(code)[0][5:])[0]
            eerste = True
            for q in r.blok:
                if not q.code:
                    self.schrijf(diep, "", self.com(q.com)) if q.com else None
                    continue
                geval, na = self.kop(q.code)
                if geval == "_":
                    kop = "} else"
                else:
                    kop = ("" if eerste else "} else ") + "if (%s == %s)" % (v, geval)
                if not eerste:
                    self.uit.pop()
                eerste = False
                self.met_blok(kop, q, diep, na)
        elif re.match(r"var \w+ := func\(", code):
            m = re.match(r"var (\w+) := func\((\w+): Vector3\) -> Vector3:$", code)
            self.lagen[-1][m.group(1)] = "Callable"
            self.schrijf(diep, "const auto %s = [&](const Vector3& %s) -> Vector3 {" % m.groups(), self.com(r.com))
            self.lagen.append({m.group(2): "Vector3"})
            self.blok(r.blok, diep + 1)
            self.lagen.pop()
            self.schrijf(diep, "};")
        else:
            d = self.delen(code)
            for i, x in enumerate(d):
                self.opdracht(x, diep, r.com if i == len(d) - 1 else "")


# ---------------------------------------------------------------- klassen

def params(tekst):
    uit = []
    for p in Vertaler.delen(tekst, ","):
        m = re.match(r"(\w+)\s*(?::\s*([\w\[\]]+))?\s*(?::?=\s*(.+))?$", p)
        n, t, d = m.groups()
        if t is None:
            t = "bool" if d in ("true", "false") else "float" if d and "." in d else "int"
        uit.append((n, ctype(t), d))
    return uit


def pcpp(p, lijf, kl, v, met_std):
    n, t, d = p
    if t == "Callable":
        s = "const std::function<%s>& %s" % (CALLABLES[n], n)
    elif t in PACKED or t.startswith("Lijst<"):
        wijzigt = re.search(r"\b%s(\[[^=\n]*\]\s*[-+*/]?=[^=]|\.(append|fill|resize|clear|lees)\b)" % n, lijf) or n in ("v", "idx") and False
        s = "%s%s& %s" % ("" if wijzigt else "const ", t, n)
    elif t in ("Vector2", "Vector3", "Basis", "std::string"):
        s = ("const %s& %s" if not re.search(r"(?m)(^|;)\s*%s(\.\w)?\s*[-+*/]?=[^=]" % n, lijf) else "%s %s") % (t, n)
    elif t == "LakeData":
        s = "LakeData* " + n
    elif t in KENNIS:
        s = "%s& %s" % (t, n)
    else:
        s = "%s %s" % (t, n)
    if d and met_std:
        s += " = " + v.zin(d)[0]
    return s


FUNC = re.compile(r"(static )?func (\w+)\((.*)\)\s*(?:->\s*([\w\[\]]+))?\s*:$", re.S)


def verzamel(kl, regels):
    v = Vertaler(kl)
    for r in regels:
        m = FUNC.match(r.code)
        if m:
            kl.funcs[m.group(2)] = ctype(m.group(4) or "void")
    for soort, doel in (("const ", kl.consts), ("var ", kl.velden)):      # eerst de vaste getallen: een var mag er een gebruiken die lager staat
        for r in regels:
            for d in Vertaler.delen(r.code) if r.code.startswith(soort) else []:
                naam, t, _, _ = v.decl(d)
                doel[naam] = t


def vertaal(bestand, kl, headers, regels):
    v = Vertaler(kl)
    h, c = [], []
    com = []
    for r in regels:
        if not r.code:
            com.append(v.com(r.com)) if r.com else (com.append("") if com and com[-1] else None)
            continue
        m = FUNC.match(r.code)
        if r.code.startswith(("class_name", "extends")):
            com = []
            continue
        tc = v.com(r.com)
        if m:
            stat, naam, ps, terug = m.groups()
            ps = params(ps)
            terug = ctype(terug or "void")
            lijf = "\n".join(alle_code(r.blok))
            h += ["\t" + x if x else "" for x in com]
            c += com
            com = []
            if naam == "_init":
                h.append("\t%s();" % kl.naam)
                c.append("%s::%s() {" % (kl.naam, kl.naam))
            else:
                h.append("\t%s%s %s(%s);" % (stat or "", terug, naam, ", ".join(pcpp(p, lijf, kl, v, True) for p in ps)))
                c.append("%s %s::%s(%s) {" % (terug, kl.naam, naam, ", ".join(pcpp(p, lijf, kl, v, False) for p in ps)) + ("  " + tc if tc else ""))
            v.uit, v.terug = [], terug
            v.lagen = [{n: t for n, t, _ in ps}]
            v.blok(r.blok, 1)
            while v.uit and not v.uit[-1].strip():
                v.uit.pop()
            c += v.uit + ["}", ""]
            v.lagen = []
            continue
        h += ["\t" + x if x else "" for x in com]
        com = []
        d = Vertaler.delen(r.code)
        for i, x in enumerate(d):
            naam, t, w, tw = v.decl(x)
            cc = "  " + tc if tc and i == len(d) - 1 else ""
            if x.startswith("const"):
                if t in ("double", "int64_t", "bool"):
                    h.append("\tstatic constexpr %s %s = %s;%s" % (t, naam, w, cc))
                else:
                    h.append("\tstatic const %s %s;%s" % (t, naam, cc))
                    c.append("const %s %s::%s = %s;\n" % (t, kl.naam, naam, w))
            elif t == "Callable":
                h.append("\tstd::function<%s> %s;%s" % (CALLABLES[naam], naam, cc))
            elif w is None or w == t + "()" or (t.startswith("Lijst<") and w == "Variant::lijst({})"):
                h.append("\t%s %s%s;%s" % (t, naam, " = 0" if t == "int64_t" else "", cc))
            else:
                if tw == "Variant" and t in PACKED:
                    raise SystemExit("lijst uit variant " + x)
                h.append("\t%s %s = %s;%s" % (t, naam, w, cc))
    kopje = "// Gemaakt uit %s met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.\n" % bestand
    b = HEADER[kl.naam]
    with open(os.path.join(UIT, b + ".h"), "w") as f:
        f.write(kopje + "#pragma once\n#include \"gd.h\"\n" + "".join('#include "%s.h"\n' % HEADER[x] for x in headers)
                + "\nnamespace zeil {\n\nclass %s {\npublic:\n" % kl.naam + "\n".join(h) + "\n};\n\n}  // namespace zeil\n")
    with open(os.path.join(UIT, b + ".cpp"), "w") as f:
        f.write(kopje + '#include "%s.h"\n\nnamespace zeil {\n\n' % b + "\n".join(c) + "\n}  // namespace zeil\n")


def alle_code(regels):
    for r in regels:
        yield r.code
        yield from alle_code(r.blok)


def main():
    werk = []
    for bestand, naam, headers in KLASSEN:
        with open(os.path.join(WORTEL, bestand)) as f:
            s = pleisters(bestand, f.read())
        kl = KENNIS[naam] = Klasse(naam)
        regels = lees_regels(s)
        verzamel(kl, regels)
        werk.append((bestand, kl, headers, regels))
    for w in werk:
        vertaal(*w)
        print(w[0], "->", HEADER[w[1].naam] + ".h/.cpp")


main()
