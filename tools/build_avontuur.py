#!/usr/bin/env python3
"""Bouwt een nauwkeurig 3D-model van wachtschip Avontuur (Maasgroep 18, ENI 02304822) in Blender,
volledig vanaf nul opgezet naar de echte foto's met een gladde, bolle tjalkboeg (waterlijn-lofting),
volledig vlakke bodem zonder kielbalk, loefbijter voor, zwaardachtige achterscheg met gebogen roerhak
en 3-blads bronzen schroef, zwart klipanker, 6 patrijspoorten, ankerlier met geel spaakwiel en
bewegende stuurhut.

Gebruik:
    blender --background --python tools/build_avontuur.py
    blender --background --python tools/build_avontuur.py -- --render C:/pad/naar/renders

Uitvoer:
    - tools/bron/Avontuur.blend      (bewerkbaar Blender-bestand, geordend in collecties)
    - assets/schepen/avontuur.glb    (geëxporteerd voor Godot 4.8, exacte pivots voor animatie)

Assen in het spel (Godot, scheeps-lokaal, meter):
    +X = boeg (voor), +Y = omhoog (0 = waterlijn), +Z = stuurboord.
In Blender (voor export met glTF +Y up):
    bx = gx, by = -gz, bz = gy   -->   glTF exporteert (bx, bz, -by) = (gx, gy, gz).
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

# ---------------------------------------------------------------------------
# Hoofdmaten (werkelijke afmetingen Avontuur + exacte stuurhut-pivots voor het spel)
# ---------------------------------------------------------------------------
LEN = 25.0
BEAM = 4.6
DRAFT = 0.95

ROEF_X0, ROEF_X1 = -4.60, 7.00
ROEF_B = 1.72
ROEF_TOP = 1.98

HUT_X0, HUT_X1 = -7.75, -5.35
HUT_B = 1.28
HUT_TOP = 3.22
RAAM_Y = 2.02
VLOER = 1.14
DEUR_X0, DEUR_X1 = -6.72, -5.95
WIEL_POS = (-6.12, 2.06, 0.0)
HANDEL_PIVOT = (-5.84, 1.68, 0.40)

ACHTER_X0, ACHTER_X1 = -11.45, -7.75
ACHTER_TOP = 2.16

ROER_X = -LEN * 0.5 - 0.06         # -12.56 (sluit strak aan op de verticale achtersteven op -12.50!)
SCHROEF_POS = (-12.00, -0.51, 0.0)
PROP_R = 0.415                     # vult het schroefraam exact zoals foto 2 (D ≈ 0.83 m, top vlak onder cavitatieplaat)

# ---------------------------------------------------------------------------
# Hulpfuncties: coördinaten & wiskundig bolle waterlijn-romplijnen (C2-glad!)
# ---------------------------------------------------------------------------
def to_bl(gx: float, gy: float, gz: float) -> Vector:
    return Vector((gx, -gz, gy))


def clamp(v: float, lo: float, hi: float) -> float:
    return lo if v < lo else (hi if v > hi else v)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def smoothstep(e0: float, e1: float, x: float) -> float:
    if e0 == e1:
        return 0.0
    t = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def smootherstep(e0: float, e1: float, x: float) -> float:
    if e0 == e1:
        return 0.0
    t = clamp((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * t * (t * (t * 6.0 - 15.0) + 10.0)


def s_van(x: float) -> float:
    return clamp((x + LEN * 0.5) / LEN, 0.0, 1.0)


def reling(s: float) -> float:
    """Zeeglijn van de reling (foto 4 & 12): lang recht middenschip, sierlijk oplopend naar kop en kont."""
    return 0.98 + 1.36 * (max(s - 0.38, 0.0) / 0.62) ** 2.1 + 0.50 * (max(0.35 - s, 0.0) / 0.35) ** 2.0


def dek_y(s: float) -> float:
    return reling(s) - 0.20 - 0.28 * smoothstep(0.76, 0.95, s)


def lijn(s: float) -> float:
    """Bovenkant van het berghout: voor en achter dichter onder de reling, midscheeps lager (foto 4, 12, 13)."""
    mid = smoothstep(0.0, 0.22, s) * smoothstep(1.0, 0.80, s)
    return reling(s) - lerp(0.30, 0.50, mid)


def wl_y(s: float) -> float:
    """Bovenrand zwarte antifouling (loopt voor en achter licht op met de zeeg, foto 4 & 7)."""
    return 0.08 + 0.09 * smoothstep(0.80, 1.0, s) + 0.08 * smoothstep(0.18, 0.0, s)


# ---- Zijaanzicht voor- en achtersteven als strikt bolle curven x_bow(y) en x_stern(y) ----
def x_bow_profile(y: float) -> float:
    """X-positie van de voorsteven op hoogte y (100% bolle tjalkvoorsteven zonder deuk, foto 1, 3, 7, 13!).
    - Van relingtop (y=2.34, x=12.50) zacht achterover vallend naar de waterlijn (y=0.15, x=11.96).
    - Vanaf y=0.15 vloeiend als een zuivere bolle kwart-ellips omlaag naar het vlak (y=-0.95, x=8.35).
    """
    y_kn = 0.22   # hoogte waar de voorsteven overgaat in het ronde opboeisel onder water
    if y >= y_kn:
        # Boven water: licht achterover vallende, flauw gebogen tjalksteven (foto 3 & 13)
        t = clamp((y - y_kn) / (2.34 - y_kn), 0.0, 1.0)
        return 11.98 + 0.52 * (t ** 0.82)
    # Onder water: zuivere bolle kwart-ellips vanaf (11.98, 0.22) naar raakpunt op het vlak (8.35, -0.95)
    # Controle: op y=-0.95 -> x=8.35; op y=-0.85 -> x=9.82; op y=-0.60 -> x=11.12; op y=-0.20 -> x=11.79; op y=0.22 -> x=11.98
    v = clamp((y_kn - y) / (y_kn - (-DRAFT)), 0.0, 1.0)  # 0 bij y_kn, 1 bij vlak -0.95
    # Exponent 2.05 = volle bolle boeg onder water, raakt vloeiend horizontaal aan het vlak (geen knik, geen deuk!)
    rad = max(1.0 - (v ** 2.05), 0.0) ** (1.0 / 2.05)
    return 8.35 + (11.98 - 8.35) * rad


def x_stern_profile(y: float) -> float:
    """X-positie van het achterschip op hoogte y (foto 2, 4, 8, 9!).
    - Boven water: volle ronde kont tot x=-12.50.
    - Onder water: vloeiend bol oplopend vanaf het vlak (x=-6.80, y=-0.95) naar de achtersteven (x=-12.10, y=0.10),
      zodat er precies ruimte is voor het zwaardachtige stuk (achterscheg) en de schroef!
    """
    y_kn = 0.14
    if y >= y_kn:
        t = clamp((y - y_kn) / (1.48 - y_kn), 0.0, 1.0)
        return -12.12 - 0.38 * (t ** 0.85)
    v = clamp((y_kn - y) / (y_kn - (-DRAFT)), 0.0, 1.0)
    rad = max(1.0 - (v ** 1.95), 0.0) ** (1.0 / 1.95)
    return -6.80 + (-12.12 - (-6.80)) * rad


def midship_half_beam(y: float) -> float:
    """Dwarsprofiel midscheeps op hoogte y: verticale zijwand met zachte ronde kim (R=0.58 m)
    overgaand in het volledig vlakke vlak op y=-0.95 (halve breedte vlak = 1.72 m, GEEN kielbalk!).
    """
    r_kim = 0.58
    y_kim = -DRAFT + r_kim   # -0.37 m
    b_max = BEAM * 0.5       # 2.30 m
    if y >= y_kim:
        return b_max
    dy = clamp((y_kim - y) / r_kim, 0.0, 1.0)
    # Zuivere kwartcirkel-kim: C1-raak aan zowel de verticale zijwand (dy=0) als het horizontale vlak (dy=1)!
    return (b_max - r_kim) + r_kim * math.sqrt(max(1.0 - dy * dy, 0.0))


def hull_half_beam_at(x: float, y: float) -> float:
    """Halve breedte z(x, y) via klassieke waterlijn-lofting:
    OP ELKE HOOGTE y is de waterlijn 100% bol van middenschip tot voorsteven x_bow(y) en achtersteven x_stern(y)!
    Resultaat: gegarandeerd deukvrije, gladde, volle Hollandse tjalkboeg en ronde kont!
    """
    xb = x_bow_profile(y)
    xs = x_stern_profile(y)
    if x >= xb - 1e-4 or x <= xs + 1e-4:
        return 0.0

    b_mid = midship_half_beam(y)

    # ---- VOORSCHIP (volle, ronde, bolle tjalkkop — foto 1, 3, 7, 12, 13!) ----
    # De kop rondt rustig en vol over de laatste ~3.6 m voor de steven (korter onder water meeschalend met xb).
    # Onder water blijft de boeg vol en bol zonder enige inknijping!
    uw = clamp((0.25 - y) / (0.25 + DRAFT), 0.0, 1.0)
    bow_len = lerp(3.45, 2.75, uw)
    bow_start = xb - bow_len

    # ---- ACHTERSCHIP (boven water vol rond, onder water sierlijk slanker naar de achterscheg — foto 2, 8, 9!) ----
    stern_len = lerp(3.25, 4.40, uw)
    stern_end = xs + stern_len

    f = 1.0
    # Lichte natuurlijke versmalling richting de schouders (alleen zacht 4%)
    f -= 0.04 * smootherstep(3.5, bow_start, x)
    f -= 0.04 * smootherstep(-3.5, stern_end, x)

    if x > bow_start:
        t = clamp((x - bow_start) / max(bow_len, 0.2), 0.0, 1.0)
        # Volle, ronde, strikt bolle tjalkkop! (p=2.10, q=0.48 -> volle appelwang bij t=0.6..0.9, nooit ingedeukt!)
        p_bow = lerp(2.15, 1.95, uw)
        q_bow = lerp(0.47, 0.50, uw)
        f *= max(1.0 - (t ** p_bow), 0.0) ** q_bow
    elif x < stern_end:
        t = clamp((stern_end - x) / max(stern_len, 0.2), 0.0, 1.0)
        # Boven water volle ronde kont (p=2.1, q=0.47); onder water zacht ingesnoerd richting de scheg (foto 2 & 9!)
        p_st = lerp(2.10, 1.55, uw)
        q_st = lerp(0.47, 0.68, uw)
        f *= max(1.0 - (t ** p_st), 0.0) ** q_st

    return max(b_mid * f, 0.0)


def breed(s: float) -> float:
    """Halve breedte aan de reling (voor dek, gangboorden en afstemming op AvontuurLopen)."""
    x = -LEN * 0.5 + LEN * s
    return max(hull_half_beam_at(x, reling(s)), 0.04)


def hull_surface_pt(u_len: float, y: float, zij: float) -> Vector:
    """Glad punt op de buitenhuid voor lengteparameter u_len in [0, 1] op hoogte y.
    u_len = 0 -> achtersteven x_stern(y); u_len = 1 -> voorsteven x_bow(y).
    """
    xs = x_stern_profile(y)
    xb = x_bow_profile(y)
    # Cosine-verdichting aan boeg en kont voor boterzachte rondingen
    frac = 0.5 - 0.5 * math.cos(math.pi * clamp(u_len, 0.0, 1.0))
    x = lerp(xs, xb, frac)
    z = hull_half_beam_at(x, y)
    return Vector((x, y, z * zij))


def huid_pt_xy(x: float, y: float, zij: float) -> Vector:
    return Vector((x, y, hull_half_beam_at(x, y) * zij))


def huid_n_xy(x: float, y: float, zij: float) -> Vector:
    """Analytische buitenwaartse normaal op de gladde romphuid bij (x, y, zij)."""
    xb = x_bow_profile(y)
    xs = x_stern_profile(y)
    xc = clamp(x, xs + 0.04, xb - 0.04)
    dx = 0.03
    dy = 0.025
    x0, x1 = max(xs + 0.01, xc - dx), min(xb - 0.01, xc + dx)
    y0, y1 = max(-DRAFT + 0.005, y - dy), min(reling(s_van(xc)) - 0.005, y + dy)
    # Clamp x binnen geldige waterlijn op y0 en y1
    px0 = Vector((x0, y, hull_half_beam_at(x0, y) * zij))
    px1 = Vector((x1, y, hull_half_beam_at(x1, y) * zij))
    py0 = Vector((clamp(xc, x_stern_profile(y0) + 0.01, x_bow_profile(y0) - 0.01), y0,
                  hull_half_beam_at(clamp(xc, x_stern_profile(y0) + 0.01, x_bow_profile(y0) - 0.01), y0) * zij))
    py1 = Vector((clamp(xc, x_stern_profile(y1) + 0.01, x_bow_profile(y1) - 0.01), y1,
                  hull_half_beam_at(clamp(xc, x_stern_profile(y1) + 0.01, x_bow_profile(y1) - 0.01), y1) * zij))
    n = (px1 - px0).cross(py1 - py0)
    if n.length < 1e-8:
        return Vector((1.0 if x > 10.0 else (-1.0 if x < -10.0 else 0.0), 0.0, zij)).normalized()
    n.normalize()
    uit = Vector((1.0 if x > xb - 0.6 else (-1.0 if x < xs + 0.6 else 0.0), 0.0, zij))
    return n if n.dot(uit) >= 0.0 else -n


def x_bij_breedte(w: float, y_approx: float, voor: bool) -> float:
    """Zoekt x aan de boeg of kont waar de halve breedte ongeveer w is."""
    xb = x_bow_profile(y_approx)
    xs = x_stern_profile(y_approx)
    lo, hi = (xb - 4.0, xb - 0.005) if voor else (xs + 0.005, xs + 4.0)
    for _ in range(28):
        mid = 0.5 * (lo + hi)
        b = hull_half_beam_at(mid, y_approx)
        if voor:
            if b > w:
                lo = mid
            else:
                hi = mid
        else:
            if b < w:
                lo = mid
            else:
                hi = mid
    return 0.5 * (lo + hi)


def rand_pt(s: float, inw: float, zij: float) -> Vector:
    x = -LEN * 0.5 + LEN * s
    yr = reling(s)
    p = huid_pt_xy(x, yr, zij)
    n = huid_n_xy(x, yr - 0.03, zij)
    n.y = 0.0
    if n.length > 1e-6:
        n.normalize()
    p = p - n * inw
    p.z = zij * max(p.z * zij, 0.0)
    return p


def achter_b(f: float) -> float:
    return 1.66 * (max(1.0 - (f ** 5.5), 0.0) ** 0.42)


def achter_pt(t: float, zij: float) -> tuple[float, float]:
    h = math.sin(t * math.pi * 0.5)
    x = lerp(ACHTER_X1, ACHTER_X0, smoothstep(0.0, 1.0, t) * 0.25 + 0.75 * h)
    f = clamp((ACHTER_X1 - x) / (ACHTER_X1 - ACHTER_X0), 0.0, 1.0)
    return x, zij * achter_b(f)


# ---------------------------------------------------------------------------
# Materialen (gekalibreerd op de echte foto's)
# ---------------------------------------------------------------------------
def srgb_to_lin(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_rgba(h: str, a: float = 1.0) -> tuple[float, float, float, float]:
    h = h.lstrip("#")
    return (srgb_to_lin(int(h[0:2], 16) / 255.0),
            srgb_to_lin(int(h[2:4], 16) / 255.0),
            srgb_to_lin(int(h[4:6], 16) / 255.0), a)


def make_mat(name: str, rgba: tuple, roughness: float = 0.5, metallic: float = 0.0,
             coat: float = 0.0, coat_rough: float = 0.14, alpha: float = 1.0,
             emission: tuple = None, emission_str: float = 0.0, double_sided: bool = False) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = coat_rough
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    if emission is not None and emission_str > 0.0:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = emission_str
    mat.use_backface_culling = not double_sided
    return mat


def create_materials() -> dict[str, bpy.types.Material]:
    m = {}
    m["rood"] = make_mat("Mat_Romp_Rood", hex_rgba("#761F22"), roughness=0.40, coat=0.28)
    m["zwart"] = make_mat("Mat_Romp_Zwart", hex_rgba("#191A1C"), roughness=0.58)
    m["antifouling"] = make_mat("Mat_Antifouling", hex_rgba("#1C1D20"), roughness=0.72)
    m["geel"] = make_mat("Mat_Romp_Geel", hex_rgba("#E4B012"), roughness=0.42, coat=0.20)
    m["creme"] = make_mat("Mat_Roef_Creme", hex_rgba("#D8BF91"), roughness=0.52, coat=0.10)
    m["dak"] = make_mat("Mat_Roef_Dak", hex_rgba("#BD8A4D"), roughness=0.68)  # exact zelfde beige als de vletten (ModelData.COL_BEIGE)
    m["dak_rvs"] = make_mat("Mat_Dak_RVS", hex_rgba("#B8BFC6"), roughness=0.34, metallic=0.85)
    m["dek"] = make_mat("Mat_Dek", hex_rgba("#27292D"), roughness=0.88)
    m["bruin"] = make_mat("Mat_Hut_Bruin", hex_rgba("#41251E"), roughness=0.42, coat=0.22)
    m["binnen"] = make_mat("Mat_Hout_Binnen", hex_rgba("#8A542D"), roughness=0.46, coat=0.28)
    m["eik"] = make_mat("Mat_Eik", hex_rgba("#BD925B"), roughness=0.55)
    m["wit"] = make_mat("Mat_Wit", hex_rgba("#E1DFD7"), roughness=0.45)
    m["oranje"] = make_mat("Mat_Oranje", hex_rgba("#E33B14"), roughness=0.45, coat=0.15)
    m["blusser"] = make_mat("Mat_Blusser", hex_rgba("#B81914"), roughness=0.35, coat=0.35)
    m["touw"] = make_mat("Mat_Touw", hex_rgba("#B09B72"), roughness=0.92)
    m["paal"] = make_mat("Mat_Wrijfpaal", hex_rgba("#5A422C"), roughness=0.86)
    m["rubber"] = make_mat("Mat_Rubber", hex_rgba("#18191B"), roughness=0.82)
    m["brons"] = make_mat("Mat_Brons", hex_rgba("#A27A3E"), roughness=0.30, metallic=0.88)
    m["koper"] = make_mat("Mat_Koper_Donker", hex_rgba("#45382E"), roughness=0.42, metallic=0.68)
    m["messing"] = make_mat("Mat_Messing", hex_rgba("#B89244"), roughness=0.28, metallic=0.86)
    m["zink"] = make_mat("Mat_Zink", hex_rgba("#A2A7AC"), roughness=0.52, metallic=0.72)
    m["staal"] = make_mat("Mat_Staal", hex_rgba("#383C40"), roughness=0.46, metallic=0.78)
    m["uitlaat"] = make_mat("Mat_Uitlaat", hex_rgba("#4D2E22"), roughness=0.68, metallic=0.32)
    m["rvs"] = make_mat("Mat_RVS", hex_rgba("#CDD2D7"), roughness=0.20, metallic=0.95)
    m["alu"] = make_mat("Mat_Alu", hex_rgba("#B6B9BD"), roughness=0.32, metallic=0.86)
    m["marifoon_groen"] = make_mat("Mat_Sailor_Groen", hex_rgba("#5D734E"), roughness=0.50)
    m["marifoon_oranje"] = make_mat("Mat_Icom_Scherm", hex_rgba("#F28C1A"), roughness=0.30,
                                    emission=hex_rgba("#FF8C1E"), emission_str=0.8)
    m["marifoon_lcd"] = make_mat("Mat_LCD", hex_rgba("#9EA89E"), roughness=0.30,
                                 emission=hex_rgba("#8C9E94"), emission_str=0.35)
    m["zonnepaneel"] = make_mat("Mat_Zonnepaneel", hex_rgba("#0F182D"), roughness=0.16, metallic=0.25, coat=0.5)
    m["glas_dicht"] = make_mat("Mat_Glas_Dicht", hex_rgba("#141F24"), roughness=0.05, metallic=0.15, coat=0.85)
    m["ruit"] = make_mat("Mat_Glas_Ruit", hex_rgba("#1E2C30", 0.28), roughness=0.04, metallic=0.05,
                         coat=0.6, alpha=0.28, double_sided=True)
    m["licht_groen"] = make_mat("Mat_Licht_Groen", hex_rgba("#087C28"), roughness=0.20,
                                emission=hex_rgba("#0AE044"), emission_str=0.45)
    m["licht_rood"] = make_mat("Mat_Licht_Rood", hex_rgba("#B50E0E"), roughness=0.20,
                               emission=hex_rgba("#FF2018"), emission_str=0.45)
    m["licht_wit"] = make_mat("Mat_Licht_Wit", hex_rgba("#FFF5DC"), roughness=0.20,
                              emission=hex_rgba("#FFF3D0"), emission_str=0.55)
    m["vlag_rood"] = make_mat("Mat_Vlag_Rood", hex_rgba("#AE1C28"), roughness=0.82, double_sided=True)
    m["vlag_wit"] = make_mat("Mat_Vlag_Wit", hex_rgba("#EAEAE6"), roughness=0.82, double_sided=True)
    m["vlag_blauw"] = make_mat("Mat_Vlag_Blauw", hex_rgba("#21468B"), roughness=0.82, double_sided=True)
    m["tekst_donker"] = make_mat("Mat_Tekst_Donker", hex_rgba("#1B1917"), roughness=0.55)
    return m


# ---------------------------------------------------------------------------
# BMesh Bouwhulp (in Godot-assen relatief aan pivot)
# ---------------------------------------------------------------------------
class MeshBuilder:
    def __init__(self, name: str, mats: dict[str, bpy.types.Material],
                 pivot_godot: tuple[float, float, float] = (0.0, 0.0, 0.0)):
        self.name = name
        self.mats = mats
        self.pivot = Vector(pivot_godot)
        self.bm = bmesh.new()
        self.mat_list: list[bpy.types.Material] = []
        self.mat_idx: dict[str, int] = {}

    def _mi(self, key: str) -> int:
        if key not in self.mat_idx:
            self.mat_idx[key] = len(self.mat_list)
            self.mat_list.append(self.mats[key])
        return self.mat_idx[key]

    def _v(self, p: Vector):
        q = p - self.pivot
        return self.bm.verts.new(to_bl(q.x, q.y, q.z))

    def _v3(self, x: float, y: float, z: float):
        return self.bm.verts.new(to_bl(x - self.pivot.x, y - self.pivot.y, z - self.pivot.z))

    def face(self, pts: list[Vector], mat_key: str, smooth: bool = False, flip: bool = False):
        if len(pts) < 3:
            return None
        vs = [self._v(p) for p in (reversed(pts) if flip else pts)]
        try:
            f = self.bm.faces.new(vs)
            f.material_index = self._mi(mat_key)
            f.smooth = smooth
            return f
        except ValueError:
            return None

    def quad_oriented(self, pts: list[Vector], desired_normal_godot: Vector, mat_key: str, smooth: bool = False):
        if len(pts) < 3:
            return None
        b0 = to_bl(pts[0].x, pts[0].y, pts[0].z)
        b1 = to_bl(pts[1].x, pts[1].y, pts[1].z)
        b2 = to_bl(pts[2].x, pts[2].y, pts[2].z)
        bn = (b1 - b0).cross(b2 - b0)
        dn = to_bl(desired_normal_godot.x, desired_normal_godot.y, desired_normal_godot.z)
        return self.face(pts, mat_key, smooth=smooth, flip=(bn.dot(dn) < 0.0))

    def box(self, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float,
            mat_key: str, bevel: float = 0.0):
        if x0 > x1: x0, x1 = x1, x0
        if y0 > y1: y0, y1 = y1, y0
        if z0 > z1: z0, z1 = z1, z0
        sx, sy, sz = x1 - x0, y1 - y0, z1 - z0
        if sx < 1e-6 or sy < 1e-6 or sz < 1e-6:
            return
        cx, cy, cz = 0.5 * (x0 + x1), 0.5 * (y0 + y1), 0.5 * (z0 + z1)
        bc = to_bl(cx - self.pivot.x, cy - self.pivot.y, cz - self.pivot.z)
        mat_xform = Matrix.Translation(bc) @ Matrix.Diagonal((sx, sz, sy, 1.0))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat_xform)
        verts = res["verts"]
        faces = list({f for v in verts for f in v.link_faces})
        mi = self._mi(mat_key)
        for f in faces:
            f.material_index = mi
            f.smooth = False
        if bevel > 0.0:
            edges = list({e for f in faces for e in f.edges})
            bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
            for v in verts:
                if v.is_valid:
                    for f in v.link_faces:
                        f.material_index = mi

    def oriented_box(self, center: Vector, ax: Vector, ay: Vector, az: Vector, mat_key: str):
        bc = to_bl(center.x - self.pivot.x, center.y - self.pivot.y, center.z - self.pivot.z)
        bx = to_bl(ax.x, ax.y, ax.z) * 2.0
        by = to_bl(ay.x, ay.y, ay.z) * 2.0
        bz = to_bl(az.x, az.y, az.z) * 2.0
        if bx.cross(by).dot(bz) < 0.0:
            bz = -bz
        m4 = Matrix((
            (bx.x, by.x, bz.x, bc.x),
            (bx.y, by.y, bz.y, bc.y),
            (bx.z, by.z, bz.z, bc.z),
            (0.0, 0.0, 0.0, 1.0),
        ))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=m4)
        mi = self._mi(mat_key)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = mi
            f.smooth = False

    def cyl(self, p0: Vector, p1: Vector, r0: float, r1: float, mat_key: str,
            segs: int = 16, cap: bool = True, smooth: bool = True):
        d = p1 - p0
        length = d.length
        if length < 1e-6:
            return
        b0 = to_bl(p0.x - self.pivot.x, p0.y - self.pivot.y, p0.z - self.pivot.z)
        b1 = to_bl(p1.x - self.pivot.x, p1.y - self.pivot.y, p1.z - self.pivot.z)
        mid = 0.5 * (b0 + b1)
        bdir = (b1 - b0).normalized()
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(bdir)
        m4 = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
        res = bmesh.ops.create_cone(
            self.bm, cap_ends=cap, cap_tris=False, segments=segs,
            radius1=r0, radius2=r1, depth=length, matrix=m4
        )
        mi = self._mi(mat_key)
        for f in {f for v in res["verts"] for f in v.link_faces}:
            f.material_index = mi
            f.smooth = smooth and abs(f.normal.dot(bdir)) < 0.85

    def beam(self, p0: Vector, p1: Vector, w: float, h: float, mat_key: str,
             up_hint: Vector = Vector((0.0, 1.0, 0.0))):
        d = p1 - p0
        L = d.length
        if L < 1e-6:
            return
        ax = d.normalized()
        u = up_hint.normalized()
        if abs(ax.dot(u)) > 0.96:
            u = Vector((1.0, 0.0, 0.0)) if abs(ax.x) < 0.9 else Vector((0.0, 0.0, 1.0))
        side = ax.cross(u).normalized()
        up = side.cross(ax).normalized()
        self.oriented_box(0.5 * (p0 + p1), ax * (L * 0.5), up * (h * 0.5), side * (w * 0.5), mat_key)

    def sweep_rect_tube(self, pts: list[Vector], w_z: float, h_perp: float, mat_key, smooth: bool = True):
        """Vloeiende gebogen stalen balk/strip langs een reeks 3D-punten in het (X, Y)-vlak (geen sprongetjes!).
        mat_key mag een string zijn of een functie mat_key(p_mid) -> str voor naadloze kleurovergang.
        """
        rings = []
        n = len(pts)
        for i, p in enumerate(pts):
            t_prev = (p - pts[i - 1]).normalized() if i > 0 else (pts[1] - p).normalized()
            t_next = (pts[i + 1] - p).normalized() if i < n - 1 else (p - pts[i - 1]).normalized()
            tang = (t_prev + t_next).normalized()
            perp = Vector((tang.y, -tang.x, 0.0)).normalized()
            hz = Vector((0.0, 0.0, w_z * 0.5))
            hp = perp * (h_perp * 0.5)
            ring = [
                self._v(p - hz - hp),
                self._v(p + hz - hp),
                self._v(p + hz + hp),
                self._v(p - hz + hp),
            ]
            rings.append(ring)
        created = []
        for i in range(n - 1):
            r0, r1 = rings[i], rings[i + 1]
            mk = mat_key(0.5 * (pts[i] + pts[i + 1])) if callable(mat_key) else mat_key
            mi = self._mi(mk)
            for k in range(4):
                kn = (k + 1) % 4
                try:
                    f = self.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
                    f.material_index = mi
                    f.smooth = False
                    created.append(f)
                except ValueError:
                    pass
        mi0 = self._mi(mat_key(pts[0]) if callable(mat_key) else mat_key)
        mi1 = self._mi(mat_key(pts[-1]) if callable(mat_key) else mat_key)
        try:
            f0 = self.bm.faces.new(list(reversed(rings[0])))
            f0.material_index = mi0
            created.append(f0)
        except ValueError:
            pass
        try:
            f1 = self.bm.faces.new(rings[-1])
            f1.material_index = mi1
            created.append(f1)
        except ValueError:
            pass
        bmesh.ops.recalc_face_normals(self.bm, faces=created)

    def torus_ring(self, center: Vector, normal: Vector, R: float, r: float, mat_key: str,
                   major_segs: int = 28, minor_segs: int = 12, smooth: bool = True):
        n = normal.normalized()
        ref = Vector((0.0, 1.0, 0.0)) if abs(n.y) < 0.9 else Vector((1.0, 0.0, 0.0))
        u = n.cross(ref).normalized()
        v = n.cross(u).normalized()
        rings = []
        for i in range(major_segs):
            a = 2.0 * math.pi * i / major_segs
            rad_dir = u * math.cos(a) + v * math.sin(a)
            c_pt = center + rad_dir * R
            ring = []
            for j in range(minor_segs):
                b = 2.0 * math.pi * j / minor_segs
                pt = c_pt + (rad_dir * math.cos(b) + n * math.sin(b)) * r
                ring.append(self._v(pt))
            rings.append(ring)
        mi = self._mi(mat_key)
        for i in range(major_segs):
            r0 = rings[i]
            r1 = rings[(i + 1) % major_segs]
            for j in range(minor_segs):
                jn = (j + 1) % minor_segs
                try:
                    f = self.bm.faces.new([r0[j], r1[j], r1[jn], r0[jn]])
                    f.material_index = mi
                    f.smooth = smooth
                except ValueError:
                    pass

    def extruded_poly_z(self, pts_xy: list[tuple[float, float]], z0: float, z1: float,
                        mat_key: str, smooth_sides: bool = False):
        if z0 > z1:
            z0, z1 = z1, z0
        v0 = [self._v3(x, y, z0) for x, y in pts_xy]
        v1 = [self._v3(x, y, z1) for x, y in pts_xy]
        mi = self._mi(mat_key)
        n = len(pts_xy)
        area2 = sum(pts_xy[i][0] * pts_xy[(i + 1) % n][1] - pts_xy[(i + 1) % n][0] * pts_xy[i][1] for i in range(n))
        created = []
        try:
            f0 = self.bm.faces.new(v0 if area2 > 0 else list(reversed(v0)))
            f0.material_index = mi
            created.append(f0)
        except ValueError:
            pass
        try:
            f1 = self.bm.faces.new(list(reversed(v1)) if area2 > 0 else v1)
            f1.material_index = mi
            created.append(f1)
        except ValueError:
            pass
        for i in range(n):
            j = (i + 1) % n
            try:
                fs = self.bm.faces.new([v0[i], v0[j], v1[j], v1[i]])
                fs.material_index = mi
                fs.smooth = smooth_sides
                created.append(fs)
            except ValueError:
                pass
        bmesh.ops.recalc_face_normals(self.bm, faces=created)

    def rounded_rect_2d(self, x0: float, y0: float, x1: float, y1: float, r: float, segs: int = 5) -> list[tuple[float, float]]:
        r = min(r, 0.45 * abs(x1 - x0), 0.45 * abs(y1 - y0))
        pts = []
        corners = [
            (x1 - r, y0 + r, -math.pi * 0.5, 0.0),
            (x1 - r, y1 - r, 0.0, math.pi * 0.5),
            (x0 + r, y1 - r, math.pi * 0.5, math.pi),
            (x0 + r, y0 + r, math.pi, math.pi * 1.5),
        ]
        for cx, cy, a0, a1 in corners:
            for k in range(segs + 1):
                a = lerp(a0, a1, k / segs)
                pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
        return pts

    def wall_with_window(self, outer_rect: tuple[float, float, float, float],
                         win_rect: tuple[float, float, float, float], win_r: float,
                         map_fn, normal_godot: Vector,
                         mat_out: str, mat_in: str, mat_glass: str,
                         thick: float = 0.045, gasket_w: float = 0.036, gasket_out: float = 0.018):
        ox0, oy0, ox1, oy1 = outer_rect
        wx0, wy0, wx1, wy1 = win_rect
        hole = self.rounded_rect_2d(wx0, wy0, wx1, wy1, win_r, segs=5)
        n = len(hole)
        cx, cy = 0.5 * (wx0 + wx1), 0.5 * (wy0 + wy1)

        outer_ring = []
        for hx, hy in hole:
            dx, dy = hx - cx, hy - cy
            tx = ((ox1 - cx) / dx if dx > 1e-6 else ((ox0 - cx) / dx if dx < -1e-6 else 1e9))
            ty = ((oy1 - cy) / dy if dy > 1e-6 else ((oy0 - cy) / dy if dy < -1e-6 else 1e9))
            t = min(tx, ty)
            outer_ring.append((clamp(cx + dx * t, ox0, ox1), clamp(cy + dy * t, oy0, oy1)))

        for i in range(n):
            j = (i + 1) % n
            ho0, ho1 = hole[i], hole[j]
            ou0, ou1 = outer_ring[i], outer_ring[j]
            self.quad_oriented(
                [map_fn(ou0[0], ou0[1], 0.0), map_fn(ou1[0], ou1[1], 0.0),
                 map_fn(ho1[0], ho1[1], 0.0), map_fn(ho0[0], ho0[1], 0.0)],
                normal_godot, mat_out
            )
            self.quad_oriented(
                [map_fn(ho0[0], ho0[1], -thick), map_fn(ho1[0], ho1[1], -thick),
                 map_fn(ou1[0], ou1[1], -thick), map_fn(ou0[0], ou0[1], -thick)],
                -normal_godot, mat_in
            )
            p_ou0 = map_fn(ou0[0], ou0[1], 0.0)
            p_ou1 = map_fn(ou1[0], ou1[1], 0.0)
            p_ou1i = map_fn(ou1[0], ou1[1], -thick)
            p_ou0i = map_fn(ou0[0], ou0[1], -thick)
            if (p_ou1 - p_ou0).length > 1e-5:
                out_dir = map_fn(ou0[0], ou0[1], 0.0) - map_fn(cx, cy, 0.0)
                self.quad_oriented([p_ou0, p_ou1, p_ou1i, p_ou0i], out_dir, mat_out)

        gasket_inner = self.rounded_rect_2d(wx0 + gasket_w, wy0 + gasket_w,
                                            wx1 - gasket_w, wy1 - gasket_w, max(win_r - gasket_w * 0.8, 0.02), segs=5)
        for i in range(n):
            j = (i + 1) % n
            a0, a1 = hole[i], hole[j]
            b0, b1 = gasket_inner[i], gasket_inner[j]
            self.quad_oriented(
                [map_fn(a0[0], a0[1], gasket_out), map_fn(a1[0], a1[1], gasket_out),
                 map_fn(b1[0], b1[1], gasket_out), map_fn(b0[0], b0[1], gasket_out)],
                normal_godot, "rubber"
            )
            p_c = map_fn(cx, cy, 0.0)
            out_n = map_fn(a0[0], a0[1], 0.0) - p_c
            self.quad_oriented(
                [map_fn(a0[0], a0[1], -thick - 0.008), map_fn(a1[0], a1[1], -thick - 0.008),
                 map_fn(a1[0], a1[1], gasket_out), map_fn(a0[0], a0[1], gasket_out)],
                out_n, "rubber"
            )
            self.quad_oriented(
                [map_fn(b0[0], b0[1], gasket_out), map_fn(b1[0], b1[1], gasket_out),
                 map_fn(b1[0], b1[1], -thick - 0.008), map_fn(b0[0], b0[1], -thick - 0.008)],
                -out_n, "rubber"
            )
            self.quad_oriented(
                [map_fn(b0[0], b0[1], -thick - 0.008), map_fn(b1[0], b1[1], -thick - 0.008),
                 map_fn(a1[0], a1[1], -thick - 0.008), map_fn(a0[0], a0[1], -thick - 0.008)],
                -normal_godot, "rubber"
            )

        if mat_glass:
            g_pts = [map_fn(x, y, -thick * 0.45) for x, y in gasket_inner]
            pc_g = map_fn(cx, cy, -thick * 0.45)
            for i in range(n):
                j = (i + 1) % n
                self.quad_oriented([pc_g, g_pts[i], g_pts[j]], normal_godot, mat_glass, smooth=False)

    def finalize(self, collection: bpy.types.Collection, parent: bpy.types.Object = None,
                 parent_pivot_godot: tuple[float, float, float] = (0.0, 0.0, 0.0),
                 weld_dist: float = 0.0003) -> bpy.types.Object:
        if weld_dist > 0.0:
            bmesh.ops.remove_doubles(self.bm, verts=self.bm.verts, dist=weld_dist)
        uv_layer = self.bm.loops.layers.uv.verify()
        for f in self.bm.faces:
            n = f.normal
            ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
            for loop in f.loops:
                co = loop.vert.co
                if az >= ax and az >= ay:
                    loop[uv_layer].uv = (co.x, co.y)
                elif ax >= ay:
                    loop[uv_layer].uv = (co.y, co.z)
                else:
                    loop[uv_layer].uv = (co.x, co.z)

        mesh = bpy.data.meshes.new(self.name + "_Mesh")
        self.bm.to_mesh(mesh)
        self.bm.free()
        for mat in self.mat_list:
            mesh.materials.append(mat)
        mesh.update()

        obj = bpy.data.objects.new(self.name, mesh)
        collection.objects.link(obj)
        rel = self.pivot - Vector(parent_pivot_godot)
        obj.location = to_bl(rel.x, rel.y, rel.z)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        if parent is not None:
            obj.parent = parent
        return obj


def build_curved_text(name: str, text_str: str, size: float, depth: float,
                      mat: bpy.types.Material, collection: bpy.types.Collection,
                      parent: bpy.types.Object, map_pos_fn) -> bpy.types.Object:
    font_curve = bpy.data.curves.new(name=name + "_Curve", type="FONT")
    font_curve.body = text_str
    font_curve.size = size
    font_curve.align_x = "CENTER"
    font_curve.align_y = "CENTER"
    font_curve.extrude = depth * 0.5
    font_curve.resolution_u = 3
    font_curve.bevel_depth = 0.0015
    font_curve.bevel_resolution = 1
    obj = bpy.data.objects.new(name, font_curve)
    collection.objects.link(obj)

    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(eval_obj)
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.curves.remove(font_curve, do_unlink=True)

    for v in mesh.vertices:
        gp = map_pos_fn(v.co.x, v.co.y, v.co.z)
        v.co = to_bl(gp.x, gp.y, gp.z)
    mesh.materials.append(mat)
    mesh.update()

    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    mobj = bpy.data.objects.new(name, mesh)
    collection.objects.link(mobj)
    mobj.parent = parent
    return mobj


# ---------------------------------------------------------------------------
# 1. ROMP (WATERLIJN-LOFTING: BOLLE DEUKVRIJE BOEG, VLAKKE BODEM, LOEFBIJTER, ACHTERSCHEG, ROERHAK)
# ---------------------------------------------------------------------------
def build_hull(mats, col, root):
    mb = MeshBuilder("Romp", mats)

    # ---- A. Gladde waterlijn-gelofte romphuid ----
    # Boven water (van reling tot waterlijn wl_y): kleur- en klinknagelbanden volgen de zeeg!
    # Onder water (van waterlijn tot vlak -0.95): dichte, vloeiende horizontale waterlijnen (100% bol en deukvrij!)
    nx = 128
    u_vals = [i / nx for i in range(nx + 1)]
    s_top_vals = [0.5 - 0.5 * math.cos(math.pi * u) for u in u_vals]

    def above_bands(s: float):
        yt = reling(s)
        yl = lijn(s)
        yw = wl_y(s)
        eind = max(smoothstep(0.68, 0.84, s), smoothstep(0.28, 0.14, s))
        bh_top = yl
        bh_mid_a = yl - lerp(0.105, 0.085, eind)
        bh_mid_b = bh_mid_a - lerp(0.004, 0.068, eind)
        bh_bot = bh_mid_b - lerp(0.095, 0.080, eind)
        # 5 subtiele klinknagelgangen tussen berghout en waterlijn (foto 3, 7, 13!)
        g1 = lerp(bh_bot, yw, 0.22)
        g2 = lerp(bh_bot, yw, 0.44)
        g3 = lerp(bh_bot, yw, 0.65)
        g4 = lerp(bh_bot, yw, 0.84)
        return [
            (yt, yt - 0.065, "zwart", 1, 0.0, 0.0),
            (yt - 0.065, bh_top, "rood", 3, 0.0, 0.0),
            (bh_top, bh_mid_a, "geel", 2, 0.0, 0.048),
            (bh_mid_a, bh_mid_b, "zwart", 1, 0.048, 0.056),
            (bh_mid_b, bh_bot, "geel", 2, 0.048, 0.0),
            # Klinkwerk: lichte fysieke overlapping (3-4 mm) in dezelfde rode lak — vangt echt zonlicht!
            (bh_bot, g1, "rood", 2, 0.006, 0.006),
            (g1, g2, "rood", 2, 0.003, 0.003),
            (g2, g3, "rood", 2, 0.006, 0.006),
            (g3, g4, "rood", 2, 0.003, 0.003),
            (g4, yw, "rood", 2, 0.000, 0.000),
        ]

    # Bovenwaterhuid (10 banden, gevolgd langs de waterlijn-breedte op (x, y)!)
    for zij in (-1.0, 1.0):
        for b_idx in range(10):
            _, _, mat_k, nrows, _, _ = above_bands(0.5)[b_idx]
            grid = []
            for r in range(nrows + 1):
                f = r / nrows
                row = []
                for u in u_vals:
                    s_ref = 0.5 - 0.5 * math.cos(math.pi * u)
                    y0, y1, _, _, bol0, bol1 = above_bands(s_ref)[b_idx]
                    y = lerp(y0, y1, f)
                    bol = lerp(bol0, bol1, f)
                    p = hull_surface_pt(u, y, zij)
                    if bol != 0.0:
                        n = huid_n_xy(p.x, y, zij)
                        p = p + n * bol
                    row.append(p)
                grid.append(row)

            for r in range(nrows):
                for i in range(nx):
                    p00, p01 = grid[r][i], grid[r][i + 1]
                    p11, p10 = grid[r + 1][i + 1], grid[r + 1][i]
                    xm = 0.25 * (p00.x + p01.x + p11.x + p10.x)
                    ym = 0.25 * (p00.y + p01.y + p11.y + p10.y)
                    mb.quad_oriented([p00, p01, p11, p10], huid_n_xy(xm, ym, zij), mat_k, smooth=True)

            # Subtiele fysieke overlapping (klinkrand) tussen rode huidgangen
            if b_idx in (5, 6, 7, 8):
                next_bol = above_bands(0.5)[b_idx + 1][4]
                cur_bol = above_bands(0.5)[b_idx][5]
                if abs(cur_bol - next_bol) > 0.001:
                    for i in range(nx):
                        u0, u1 = u_vals[i], u_vals[i + 1]
                        ya = above_bands(0.5 - 0.5 * math.cos(math.pi * u0))[b_idx][1]
                        yb = above_bands(0.5 - 0.5 * math.cos(math.pi * u1))[b_idx][1]
                        pa = hull_surface_pt(u0, ya, zij)
                        pb = hull_surface_pt(u1, yb, zij)
                        na = huid_n_xy(pa.x, ya, zij)
                        nb = huid_n_xy(pb.x, yb, zij)
                        mb.quad_oriented(
                            [pa + na * cur_bol, pb + nb * cur_bol,
                             pb + nb * next_bol, pa + na * next_bol],
                            Vector((0.0, -1.0 if cur_bol > next_bol else 1.0, 0.0)), "rood", smooth=False
                        )

        # Onderwaterhuid (zwart antifouling): van wl_y(u) vloeiend over de ronde kimmen naar het vlak y=-0.95!
        # Verdicht onderaan rond de kim (sin-spacing) zodat de ronde kim en bolle boeg spiegelglad zijn!
        ny_uw = 18
        uw_grid = []
        for r in range(ny_uw + 1):
            # Cosine-like spacing met extra rijen dichtbij de ronde kim & bodem
            fr = math.sin(0.5 * math.pi * (r / ny_uw)) ** 1.15
            row = []
            for u in u_vals:
                s_ref = 0.5 - 0.5 * math.cos(math.pi * u)
                y_top_uw = wl_y(s_ref)
                y = lerp(y_top_uw, -DRAFT, fr)
                row.append(hull_surface_pt(u, y, zij))
            uw_grid.append(row)

        for r in range(ny_uw):
            for i in range(nx):
                p00, p01 = uw_grid[r][i], uw_grid[r][i + 1]
                p11, p10 = uw_grid[r + 1][i + 1], uw_grid[r + 1][i]
                xm = 0.25 * (p00.x + p01.x + p11.x + p10.x)
                ym = 0.25 * (p00.y + p01.y + p11.y + p10.y)
                nd = huid_n_xy(xm, ym, zij)
                if r >= ny_uw - 3:
                    nd = (nd + Vector((0.0, -0.45, 0.0))).normalized()
                mb.quad_oriented([p00, p01, p11, p10], nd, "antifouling", smooth=True)

    # ---- VOLLEDIG VLAKKE BODEM (VLAK) OP y = -0.95 m — GEEN KIELBALK! ----
    # Verbindt de onderste kimrand van bakboord met stuurboord op y = -0.95 (van x=-6.80 tot x=+8.35)
    for i in range(nx):
        u0, u1 = u_vals[i], u_vals[i + 1]
        p0_bb = hull_surface_pt(u0, -DRAFT, -1.0)
        p0_sb = hull_surface_pt(u0, -DRAFT, 1.0)
        p1_bb = hull_surface_pt(u1, -DRAFT, -1.0)
        p1_sb = hull_surface_pt(u1, -DRAFT, 1.0)
        mb.quad_oriented([p0_bb, p1_bb, p1_sb, p0_sb], Vector((0.0, -1.0, 0.0)), "antifouling", smooth=True)

    # ---- VLOEIENDE ZWARTE VOORSTEVEN + LOEFBIJTER (DIEPER, KORTER, STRAK VERSTEK ZONDER UITSTEKEND PUNTJE!) ----
    # Exact afgemeten op de droogdokfoto's (hoogte achterrand ≈ 0.57 m onder vlak, lengte onderkant ≈ 1.27 m, verhouding ~2:1):
    # - Achterrand op x = 9.55, verticaal omlaag van het vlak (-0.95) naar y = -1.52
    # - Onderkant loopt licht schuin omlaag naar de voor-onderhoek (10.82, -1.62)
    # - Voorrand stijgt onder ~46° vloeiend C1-glad op naar de voorsteven bij y = 0.22 (geen uitstekend puntje onderaan!)
    lb_x_aft = 9.55
    lb_y_aft = -1.52
    lb_x_fwd = 10.82
    lb_y_fwd = -1.62
    p_bot_out = Vector((lb_x_fwd, lb_y_fwd, 0.0))
    p_join_out = Vector((x_bow_profile(0.22) + 0.125, 0.22, 0.0))
    p_ctrl_out = Vector((11.90, -0.48, 0.0))

    stem_bot_out = []
    for k in range(17):
        t = k / 16.0
        q = ((1 - t) ** 2) * p_bot_out + 2 * (1 - t) * t * p_ctrl_out + (t ** 2) * p_join_out
        stem_bot_out.append(q)
    stem_top_out = []
    for k in range(1, 18):
        y = lerp(0.22, reling(1.0) + 0.22, k / 17.0)
        x = x_bow_profile(min(y, reling(1.0))) + 0.125
        stem_top_out.append(Vector((x, y, 0.0)))
    outer_stem = stem_bot_out + stem_top_out

    # Binnenrand van de voorstevenbalk (dikte 0.185 m), onderaan strak in verstek gelijk met de onderlijn van de loefbijter!
    stem_thick = 0.185
    inner_stem = []
    n_st = len(outer_stem)
    for i, p in enumerate(outer_stem):
        if i == 0:
            # Exact snijpunt van de binnen-voorrand met de onderlijn (9.55, -1.52) -> (10.82, -1.62)
            t0 = (outer_stem[1] - outer_stem[0]).normalized()
            inw0 = Vector((-t0.y, t0.x, 0.0))  # naar binnen-boven loodrecht op de voorrand
            p_off = p + inw0 * stem_thick
            slope_bot = (lb_y_fwd - lb_y_aft) / (lb_x_fwd - lb_x_aft)
            # Los op: p_off.y + s * t0.y = lb_y_aft + slope_bot * (p_off.x + s * t0.x - lb_x_aft)
            denom = t0.y - slope_bot * t0.x
            s_hit = (lb_y_aft + slope_bot * (p_off.x - lb_x_aft) - p_off.y) / denom
            inner_stem.append(p_off + t0 * s_hit)
        else:
            t_prev = (p - outer_stem[i - 1]).normalized()
            t_next = (outer_stem[i + 1] - p).normalized() if i < n_st - 1 else t_prev
            tang = (t_prev + t_next).normalized()
            inw = Vector((-tang.y, tang.x, 0.0)).normalized()
            inner_stem.append(p + inw * stem_thick)

    # Bouw de stevenbalk als strakke 4-zijdige strip tussen inner_stem en outer_stem (breedte z = ±0.0725 m)
    yw_bow = wl_y(1.0)
    hz_st = Vector((0.0, 0.0, 0.0725))
    st_rings = [
        [mb._v(inner_stem[i] - hz_st), mb._v(inner_stem[i] + hz_st),
         mb._v(outer_stem[i] + hz_st), mb._v(outer_stem[i] - hz_st)]
        for i in range(n_st)
    ]
    st_faces = []
    for i in range(n_st - 1):
        r0, r1 = st_rings[i], st_rings[i + 1]
        y_mid = 0.5 * (outer_stem[i].y + outer_stem[i + 1].y)
        mi = mb._mi("antifouling" if y_mid < yw_bow else "zwart")
        for k in range(4):
            kn = (k + 1) % 4
            try:
                f = mb.bm.faces.new([r0[k], r0[kn], r1[kn], r1[k]])
                f.material_index = mi
                f.smooth = False
                st_faces.append(f)
            except ValueError:
                pass
    for ring_end, rev, mk_end in ((st_rings[0], True, "antifouling"), (st_rings[-1], False, "zwart")):
        try:
            fe = mb.bm.faces.new(list(reversed(ring_end)) if rev else ring_end)
            fe.material_index = mb._mi(mk_end)
            st_faces.append(fe)
        except ValueError:
            pass
    bmesh.ops.recalc_face_normals(mb.bm, faces=st_faces)

    # Verticale stalen bolderpaal net achter de bovenkant van de voorsteven (foto 3!)
    top_x = outer_stem[-1].x - 0.24
    top_y = reling(1.0)
    mb.cyl(Vector((top_x, top_y - 0.20, 0.0)), Vector((top_x, top_y + 0.28, 0.0)), 0.052, 0.048, "zwart", 14)

    # Loefbijter-plaat strak achter de vloeiende voorsteven (diep ~0.57..0.67 m onder vlak, kort ~1.27 m lang!)
    lb_inner_bot = inner_stem[:len(stem_bot_out)]
    lb_poly = [(lb_x_aft, -0.82)] + [(p.x + 0.06, p.y) for p in reversed(lb_inner_bot[1:])] + [
        (lb_inner_bot[0].x + 0.04, lb_inner_bot[0].y + 0.005),
        (lb_x_aft, lb_y_aft),
    ]
    mb.extruded_poly_z(lb_poly, -0.052, 0.052, "antifouling")
    # Zware stalen zoolstrip plat onderaan de loefbijter (loopt 100% gelijk op de voorhoek, ZERO uitstekend puntje!)
    shoe_t = 0.036
    shoe_poly = [
        (lb_x_aft - 0.01, lb_y_aft),
        (lb_x_fwd, lb_y_fwd),
        (lb_x_fwd - 0.03, lb_y_fwd + shoe_t),
        (lb_x_aft - 0.01, lb_y_aft + shoe_t),
    ]
    mb.extruded_poly_z(shoe_poly, -0.0725, 0.0725, "antifouling")
    # Subtiele horizontale lasrand / overgangsflens bovenaan de loefbijter tegen het vlak (blijft netjes binnen de voorsteven!)
    mb.extruded_poly_z(
        [(lb_x_aft - 0.005, -0.975), (11.22, -0.975), (11.26, -0.935), (lb_x_aft - 0.005, -0.935)],
        -0.068, 0.068, "antifouling"
    )
    # Grijze ovale zinkanode met zwarte lasstrips midden op beide zijden van de loefbijter (exact droogdokfoto!)
    for zij in (-1.0, 1.0):
        ac = Vector((10.22, -1.26, zij * 0.068))
        mb.beam(ac + Vector((-0.17, 0.012, -zij * 0.008)), ac + Vector((0.17, -0.012, -zij * 0.008)), 0.024, 0.034, "zwart")
        mb.cyl(ac + Vector((-0.10, 0.007, 0.0)), ac + Vector((0.10, -0.007, 0.0)), 0.036, 0.036, "zink", 12)
        mb.cyl(ac + Vector((0.10, -0.007, 0.0)), ac + Vector((0.145, -0.010, 0.0)), 0.036, 0.012, "zink", 12)
        mb.cyl(ac + Vector((-0.10, 0.007, 0.0)), ac + Vector((-0.145, 0.010, 0.0)), 0.036, 0.012, "zink", 12)

    # ---- MASSIEVE VERTICALE ACHTERSTEVEN / ACHTERPLAAT (ZERO DRIELHOEKSGAT — EXACT FOTO 2 & 9!) ----
    # De echte achtersteven heeft een kaarsrechte verticale achterrand op x = -12.50 vanaf de cavitatieplaat (y = -0.05)
    # tot de reling (y = 1.50), en sluit aan de voorkant naadloos aan in de ronde kont!
    yl_stern = lijn(0.0)
    y_st_geel0 = yl_stern - 0.50   # ~0.68
    y_st_geel1 = yl_stern + 0.035  # ~1.22

    def stern_plate_band(y_a: float, y_b: float, mat_k: str, half_t: float = 0.082):
        pts = [(-12.50, y_a), (-12.50, y_b)]
        for k in range(7):
            yk = lerp(y_b, y_a, k / 6.0)
            xk = x_stern_profile(min(yk, reling(0.0))) + 0.24   # steekt ruim in de ronde kont (0 kier!)
            pts.append((xk, yk))
        mb.extruded_poly_z(pts, -half_t, half_t, mat_k)

    stern_plate_band(-0.05, y_st_geel0, "antifouling", 0.082)
    stern_plate_band(y_st_geel0, y_st_geel1, "geel", 0.086)
    stern_plate_band(y_st_geel1, reling(0.0) + 0.04, "zwart", 0.082)

    # ---- SLANKE GELE KLOSSEN AAN DE BOEG & STRAK GEEL HALFROND OP DE KONT (u-geparametriseerd: 0 clipping!) ----
    def add_hull_strip_u(u_list, zij, y_top_fn, y_bot_fn, off_fn, mat_k, cap_ends=False):
        n_s = len(u_list)
        for i in range(n_s - 1):
            u0, u1 = u_list[i], u_list[i + 1]
            f0, f1 = i / (n_s - 1), (i + 1) / (n_s - 1)
            off0 = off_fn(f0) if callable(off_fn) else off_fn
            off1 = off_fn(f1) if callable(off_fn) else off_fn
            s0 = 0.5 - 0.5 * math.cos(math.pi * u0)
            s1 = 0.5 - 0.5 * math.cos(math.pi * u1)
            yt0, yb0 = y_top_fn(s0, f0), y_bot_fn(s0, f0)
            yt1, yb1 = y_top_fn(s1, f1), y_bot_fn(s1, f1)
            pt0, pb0 = hull_surface_pt(u0, yt0, zij), hull_surface_pt(u0, yb0, zij)
            pt1, pb1 = hull_surface_pt(u1, yt1, zij), hull_surface_pt(u1, yb1, zij)
            nt0, nb0 = huid_n_xy(pt0.x, yt0, zij), huid_n_xy(pb0.x, yb0, zij)
            nt1, nb1 = huid_n_xy(pt1.x, yt1, zij), huid_n_xy(pb1.x, yb1, zij)
            mb.quad_oriented([pt0 + nt0 * off0, pt1 + nt1 * off1,
                              pb1 + nb1 * off1, pb0 + nb0 * off0],
                             (nt0 + nb0).normalized(), mat_k, smooth=True)
            if cap_ends:
                mb.quad_oriented([pt0, pt1, pt1 + nt1 * off1, pt0 + nt0 * off0], Vector((0, 1, 0)), mat_k)
                mb.quad_oriented([pb0 + nb0 * off0, pb1 + nb1 * off1, pb1, pb0], Vector((0, -1, 0)), mat_k)
        if cap_ends:
            ue = u_list[-1]
            se = 0.5 - 0.5 * math.cos(math.pi * ue)
            off_e = off_fn(1.0) if callable(off_fn) else off_fn
            yt, yb = y_top_fn(se, 1.0), y_bot_fn(se, 1.0)
            pt, pb = hull_surface_pt(ue, yt, zij), hull_surface_pt(ue, yb, zij)
            nt, nb = huid_n_xy(pt.x, yt, zij), huid_n_xy(pb.x, yb, zij)
            mb.quad_oriented([pt, pt + nt * off_e, pb + nb * off_e, pb],
                             Vector((-1.0 if ue > 0.5 else 1.0, 0.0, zij)).normalized(), mat_k)

    for zij in (-1.0, 1.0):
        # Slanke gebogen gele klossen tegen de voorsteven (foto 3 & 13: strak op de u-parameter, glad en vloeiend!)
        u_klos = [lerp(0.996, 0.942, i / 12.0) for i in range(13)]
        add_hull_strip_u(
            u_klos, zij,
            lambda s, f: lijn(s) + 0.015 + 0.14 * ((1.0 - f) ** 2.2),
            lambda s, f: lijn(s) - 0.195 - 0.035 * (1.0 - f),
            lambda f: lerp(0.088, 0.052, smoothstep(0.0, 1.0, f)),
            "geel", cap_ends=True
        )
        # Ronde verhaalkluis in de rode boeiing (foto 3 & 13!)
        x_kluis = x_bij_breedte(1.62, 2.0, True)
        y_kluis = 0.5 * (reling(s_van(x_kluis)) - 0.06 + lijn(s_van(x_kluis))) + 0.03
        p_kluis = huid_pt_xy(x_kluis, y_kluis, zij)
        n_kluis = huid_n_xy(x_kluis, y_kluis, zij)
        mb.torus_ring(p_kluis + n_kluis * 0.008, n_kluis, 0.045, 0.012, "zwart", 14, 6)
        mb.cyl(p_kluis - n_kluis * 0.04, p_kluis + n_kluis * 0.006, 0.038, 0.038, "zwart", 14)

        # Gele achterklos + strak, 100% glad geel halfrond op de kont (foto 2, 5, 9!)
        u_st = [lerp(0.004, 0.055, i / 10.0) for i in range(11)]
        add_hull_strip_u(
            u_st, zij,
            lambda s, f: lijn(s) + 0.028,
            lambda s, f: lijn(s) - 0.195,
            lambda f: lerp(0.082, 0.020, smoothstep(0.0, 1.0, f)),
            "geel", cap_ends=True
        )
        u_half = [lerp(0.003, 0.115, i / 18.0) for i in range(19)]
        add_hull_strip_u(
            u_half, zij,
            lambda s, f: lijn(s) - 0.15,
            lambda s, f: lijn(s) - 0.15 - 0.54 * math.sqrt(max(1.0 - f * f, 0.0)),
            0.016, "geel", cap_ends=False
        )

    # ---- ACHTERSCHEG (ZWAARDACHTIG STUK) + COMPACT SCHROEFRAAM + U-VORMIGE ROERHAK TOT CAVITATIEPLAAT (EXACT FOTO 2!) ----
    skeg_poly = [
        (-6.75, -0.95),    # vloeiend in lijn met de vlakke bodem (geen balk, geen opstap!)
        (-10.85, -0.95),   # recht horizontaal (rust vlak op de hellingkar, foto 2 & 8!)
        (-11.22, -1.00),   # begin driehoekige hiel onder de schroefas (foto 2!)
        (-11.54, -1.16),   # spitse onder-achterhoek van de achterscheg
        (-11.54, -0.04),   # kaarsrechte verticale achterrand van het schroefraam
        (-11.25, 0.06),    # steekt veilig in de ronde kont
        (-8.70, -0.58),    # volgt de oplopende bodem binnenin
        (-6.75, -0.86),
    ]
    mb.extruded_poly_z(skeg_poly, -0.075, 0.075, "antifouling")
    # Compacte schroefas-lagerbus strak op de verticale achterrand van de scheg (foto 2!)
    mb.cyl(Vector((-11.46, SCHROEF_POS[1], 0.0)), Vector((-11.62, SCHROEF_POS[1], 0.0)), 0.074, 0.064, "antifouling", 16)
    # Zinkanode netjes vlak op de zijkant van de achterscheg (exact foto 2!)
    for zij in (-1.0, 1.0):
        sc = Vector((-11.08, -0.58, zij * 0.090))
        mb.beam(sc + Vector((-0.17, 0.0, -zij * 0.010)), sc + Vector((0.17, 0.0, -zij * 0.010)), 0.022, 0.032, "zwart")
        mb.cyl(sc + Vector((-0.10, 0.0, 0.0)), sc + Vector((0.10, 0.0, 0.0)), 0.038, 0.038, "zink", 12)
        mb.cyl(sc + Vector((0.10, 0.0, 0.0)), sc + Vector((0.145, 0.0, 0.0)), 0.038, 0.012, "zink", 12)
        mb.cyl(sc + Vector((-0.10, 0.0, 0.0)), sc + Vector((-0.145, 0.0, 0.0)), 0.038, 0.012, "zink", 12)
        for ax, az in ((-8.6, 0.78), (-9.6, 0.48)):
            mb.cyl(Vector((ax, -0.82, zij * az)), Vector((ax, -0.78, zij * az)), 0.052, 0.042, "zink", 12)

    # U-vormige gesmede stalen ROERHAK (EXACT foto 2!):
    # Loopt vanuit de onderste punt van de achterscheg (-11.52, -1.11) in een vloeiende U-bocht onder de schroef door
    # en daarna RECHT OMHOOG aan de achterkant van het schroefraam (x = -12.46) tot aan de cavitatieplaat (y = -0.05)!
    hak_ctrl = [
        Vector((-11.50, -1.11, 0.0)),
        Vector((-11.88, -1.21, 0.0)),
        Vector((-12.46, -1.21, 0.0)),
        Vector((-12.46, -0.86, 0.0)),
    ]
    hak_pts = []
    for k in range(21):
        t = k / 20.0
        omt = 1.0 - t
        hak_pts.append((omt ** 3) * hak_ctrl[0] + 3 * (omt ** 2) * t * hak_ctrl[1]
                       + 3 * omt * (t ** 2) * hak_ctrl[2] + (t ** 3) * hak_ctrl[3])
    # Vervolgt recht omhoog van y=-0.86 tot in de cavitatieplaat bij y=-0.03 (exact foto 2!)
    for k in range(1, 9):
        hak_pts.append(Vector((-12.46, lerp(-0.86, -0.03, k / 8.0), 0.0)))
    mb.sweep_rect_tube(hak_pts, 0.095, 0.072, "antifouling")
    # Onderste vingerling-oog aan de verticale roerhak-stijl (op y = -0.73, onderkant van het roerblad!)
    mb.box(-12.59, -12.43, -0.78, -0.68, -0.055, 0.055, "antifouling")

    # Horizontale cavitatieplaat strak onderaan de verticale achtersteven + 2 zichtbare schuine steunpijpen per kant (EXACT foto 2!)
    cav_pts = [
        Vector((-11.46, -0.06, -0.32)),
        Vector((-11.46, -0.06, 0.32)),
        Vector((-12.52, -0.06, 0.18)),
        Vector((-12.52, -0.06, -0.18)),
    ]
    cav_top = [p + Vector((0, 0.032, 0)) for p in cav_pts]
    mb.quad_oriented(cav_top, Vector((0, 1, 0)), "antifouling")
    mb.quad_oriented(list(reversed(cav_pts)), Vector((0, -1, 0)), "antifouling")
    for k in range(4):
        kn = (k + 1) % 4
        mb.face([cav_pts[k], cav_pts[kn], cav_top[kn], cav_top[k]], "antifouling")
    # Twee schuine steunpijpen per kant, allebei duidelijk zichtbaar aan de buitenzijde op de zwarte kont/achtersteven (foto 2!)
    for zij in (-1.0, 1.0):
        mb.cyl(Vector((-12.06, -0.04, zij * 0.24)), Vector((-11.96, 0.25, zij * 0.33)), 0.026, 0.026, "antifouling", 10)
        mb.cyl(Vector((-12.39, -0.04, zij * 0.17)), Vector((-12.24, 0.44, zij * 0.095)), 0.026, 0.026, "antifouling", 10)

    # ---- DEK, GANGBOORDEN, POTDEKSEL & BINNENVERSCHANSING ----
    for i in range(nx):
        s0, s1 = s_top_vals[i], s_top_vals[i + 1]
        for zij in (-1.0, 1.0):
            u0 = rand_pt(s0, 0.0, zij)
            u1 = rand_pt(s1, 0.0, zij)
            i0 = rand_pt(s0, 0.11, zij)
            i1 = rand_pt(s1, 0.11, zij)
            op = Vector((0.0, 0.032, 0.0))
            mb.quad_oriented([u0 + op, u1 + op, i1 + op, i0 + op], Vector((0, 1, 0)), "zwart")
            mb.quad_oriented([u0, u1, u1 + op, u0 + op], Vector((0, 0, zij)), "zwart")
            mb.cyl(u0 + op * 0.4, u1 + op * 0.4, 0.028, 0.028, "zwart", 8, cap=False)
            # Binnenkant verschansing: op het voordek (x > 6.6) zwart (foto's voordek 1-5!), langs de gangboorden rood
            x_mid = 0.5 * (i0.x + i1.x)
            mat_binnen_rand = "zwart" if x_mid > 6.65 else "rood"
            d0 = Vector((i0.x, dek_y(s0), i0.z))
            d1 = Vector((i1.x, dek_y(s1), i1.z))
            mb.quad_oriented([i0 + op, i1 + op, d1, d0], Vector((0, 0, -zij)), mat_binnen_rand)
            mb.quad_oriented([d0, d1, Vector((d1.x, d1.y, 0.0)), Vector((d0.x, d0.y, 0.0))], Vector((0, 1, 0)), "dek")

    # ---- ZWART KLIPANKER OP DE BAKBOORDBOEG (FOTO 3, 10, 12!) ----
    zij_ank = -1.0  # bakboord
    x_ank = x_bij_breedte(1.18, 1.15, True)
    n_ank = huid_n_xy(x_ank, 1.15, zij_ank)
    langs = n_ank.cross(Vector((0.0, 1.0, 0.0))).normalized()
    up_ank = langs.cross(n_ank).normalized()
    if up_ank.y < 0.0:
        up_ank = -up_ank
    ank_slot = huid_pt_xy(x_ank, 1.18, zij_ank) + n_ank * 0.02
    ank_kroon = huid_pt_xy(x_ank, 0.84, zij_ank) + n_ank * 0.055
    mb.oriented_box(ank_slot - n_ank * 0.01, langs * 0.055, up_ank * 0.14, n_ank * 0.035, "zwart")
    mb.beam(ank_slot - n_ank * 0.02, ank_kroon + n_ank * 0.07, 0.072, 0.072, "zwart", up_hint=n_ank)
    mb.oriented_box(ank_kroon + n_ank * 0.08, langs * 0.42, up_ank * 0.055, n_ank * 0.11, "zwart")
    for side_f in (-1.0, 1.0):
        base_c = ank_kroon + langs * (side_f * 0.24) + n_ank * 0.06
        tip = base_c + up_ank * 0.62 + langs * (side_f * 0.14) + n_ank * 0.045
        v_in = base_c - langs * (side_f * 0.15)
        v_out = base_c + langs * (side_f * 0.17)
        t_off = n_ank * 0.050
        mb.quad_oriented([v_in + t_off, v_out + t_off, tip + t_off * 0.45], n_ank, "zwart")
        mb.quad_oriented([v_out, v_in, tip], -n_ank, "zwart")
        mb.face([v_in, v_out, v_out + t_off, v_in + t_off], "zwart")
        mb.face([v_out, tip, tip + t_off * 0.45, v_out + t_off], "zwart")
        mb.face([tip, v_in, v_in + t_off, tip + t_off * 0.45], "zwart")
        mb.beam(base_c + n_ank * 0.055, tip + n_ank * 0.03, 0.045, 0.052, "zwart", up_hint=n_ank)

    return mb.finalize(col, parent=root)


# ---------------------------------------------------------------------------
# 2. DRAAIENDE 3-BLADS BRONZEN SCHROEF (superglad, linksdraaiend — foto 2, 8, 9!)
# ---------------------------------------------------------------------------
def build_propeller(mats, col, root):
    mb = MeshBuilder("Schroef", mats, pivot_godot=SCHROEF_POS)
    px, py, pz = SCHROEF_POS
    # Schroefas vanuit de scheg (-11.54) naar de bronzen schroefnaaf (-11.98)
    mb.cyl(Vector((-11.54, py, pz)), Vector((px + 0.08, py, pz)), 0.042, 0.042, "staal", 16)
    mb.cyl(Vector((px + 0.10, py, pz)), Vector((px - 0.10, py, pz)), 0.084, 0.068, "brons", 20)
    mb.cyl(Vector((px - 0.10, py, pz)), Vector((px - 0.19, py, pz)), 0.068, 0.012, "brons", 16)

    # 3 gladde, volle bronzen scheepsschroefbladen (gesloten ellipsoïde-doorsneden rondom elk blad!)
    r_hub = 0.060
    r_tip = PROP_R
    n_rad = 14
    n_loop = 16  # gesloten omtrek rondom het bladprofiel -> 100% waterdicht zonder knijp-artefacten!
    for b_i in range(3):
        base_ang = b_i * (2.0 * math.pi / 3.0) + 0.15
        rings = []
        for ir in range(n_rad + 1):
            fr = ir / n_rad
            r = lerp(r_hub, r_tip, fr)
            # Brede B-serie bladcontour (rond 0.65R het breedst, vloeiend afgeronde tip)
            env = math.sin(math.pi * (0.06 + 0.91 * fr)) ** 0.70
            chord = max(0.31 * env * (0.72 + 0.42 * fr), 0.025)
            thick = max(lerp(0.030, 0.008, fr) * (0.35 + 0.65 * env), 0.006)
            pitch_ang = math.atan2(0.52, 2.0 * math.pi * r)
            skew = -0.14 * (fr ** 1.4)
            ang_c = base_ang + skew
            er = Vector((0.0, math.cos(ang_c), math.sin(ang_c)))
            et = Vector((0.0, -math.sin(ang_c), math.cos(ang_c)))
            ex = Vector((1.0, 0.0, 0.0))
            ec = ex * math.sin(pitch_ang) + et * math.cos(pitch_ang)
            en = ex * math.cos(pitch_ang) - et * math.sin(pitch_ang)
            ring = []
            for il in range(n_loop):
                th = 2.0 * math.pi * il / n_loop
                s_c = math.cos(th) * chord * 0.5
                t_c = math.sin(th) * thick * 0.5
                camber = 0.008 * (math.sin(th) ** 2) * env
                pt = Vector((px, py, pz)) + er * r + ec * s_c + en * (t_c + camber)
                ring.append(mb._v(pt))
            rings.append(ring)
        mi = mb._mi("brons")
        blade_faces = []
        for ir in range(n_rad):
            r0, r1 = rings[ir], rings[ir + 1]
            for il in range(n_loop):
                iln = (il + 1) % n_loop
                try:
                    f = mb.bm.faces.new([r0[il], r1[il], r1[iln], r0[iln]])
                    f.material_index = mi
                    f.smooth = True
                    blade_faces.append(f)
                except ValueError:
                    pass
        # Bladtip netjes sluiten
        try:
            ft = mb.bm.faces.new(rings[-1])
            ft.material_index = mi
            ft.smooth = True
            blade_faces.append(ft)
        except ValueError:
            pass
        bmesh.ops.recalc_face_normals(mb.bm, faces=blade_faces)

    return mb.finalize(col, parent=root, weld_dist=0.0001)


# ---------------------------------------------------------------------------
# 3. GROOT AANGEHANGEN ROER (EXACT FOTO 2, 5 & 9: STRAK TEGEN DE ACHTERSTEVEN,
#    ONDERKANT BOVEN DE U-HAK, AFGERONDE BOVENKOP, GEEN ZWEVENDE HELMSTOK!)
# ---------------------------------------------------------------------------
def build_rudder(mats, col, root):
    mb = MeshBuilder("Roer", mats, pivot_godot=(ROER_X, 0.0, 0.0))
    x1 = ROER_X          # -12.56 (strak achter de verticale achtersteven op -12.50!)
    yw = wl_y(0.0)       # ~0.16 m
    y_bot = -0.76        # onderkant roerblad hangt ruim BOVEN de bocht van de U-hak (-1.21), ter hoogte van onderblad schroef (foto 2!)
    geel_top = lijn(0.0) + 0.035

    # Zware vierkante/afgeschuinde stalen voorstijl (roerkoning) langs de voorrand van het roer (foto 2 & 9!)
    mb.box(x1 - 0.14, x1 + 0.02, y_bot, yw, -0.072, 0.072, "antifouling")
    mb.box(x1 - 0.14, x1 + 0.02, yw, 2.08, -0.072, 0.072, "rood")
    # Gele strook ook strak over de voorstijl van het roer (foto 2!)
    mb.box(x1 - 0.145, x1 + 0.025, geel_top - 0.56, geel_top, -0.076, 0.076, "geel")
    # Bovenflens / roerkop bovenop de voorstijl (foto 9!)
    mb.box(x1 - 0.17, x1 + 0.06, 2.06, 2.13, -0.088, 0.088, "rood")
    # Vingerling-scharnieren strak richting de verticale achtersteven (-12.50) en roerhak (-12.46)
    for yb_p, mk_p in ((-0.73, "antifouling"), (-0.02, "antifouling"), (0.66, "antifouling"), (1.36, "rood")):
        mb.box(x1 - 0.04, x1 + 0.08, yb_p - 0.045, yb_p + 0.045, -0.055, 0.055, mk_p)

    # Onderwaterschip van het roer (zwart, y = -0.76..yw, foto 2 & 9!)
    # Slanker & rechter dan voorheen (~1.04 m breed onderaan, strak en vloeiend omhoog lopend!)
    mb.extruded_poly_z([(x1, y_bot), (x1 - 1.04, y_bot), (x1 - 1.00, yw), (x1, yw)],
                       -0.046, 0.046, "antifouling")

    # Bovenwatergedeelte van het roer (rood, rechte licht toelopende achterrand + vloeiende 14-punts ronde bovenboog, foto 5 & 9!)
    poly_top = [(x1, yw), (x1 - 1.00, yw), (x1 - 0.90, 1.38)]
    # Vloeiende kwartcirkel-kop van (x1 - 0.90, 1.38) naar (x1, 2.08)
    for k in range(1, 13):
        ang = math.pi * 0.5 * (k / 12.0)
        poly_top.append((x1 - 0.90 * math.cos(ang), 1.38 + 0.70 * math.sin(ang)))
    mb.extruded_poly_z(poly_top, -0.046, 0.046, "rood")

    # Geel halfrond op het roerblad (loopt naadloos aan op het geel van de verticale achtersteven!)
    boog = [(x1, geel_top)]
    for i in range(19):
        h = math.pi * 0.5 * i / 18.0
        boog.append((x1 - 0.84 * math.cos(h), geel_top - 0.58 * math.sin(h)))
    mb.extruded_poly_z(boog, -0.052, 0.052, "geel")

    # Karakteristieke licht schuine versterkingsrib onderaan het zwarte roerblad (hoger bij roerkoning, lager achteraan — EXACT foto 2!)
    mb.extruded_poly_z([(x1, -0.35), (x1 - 1.02, -0.47), (x1 - 1.02, -0.35), (x1, -0.23)],
                       -0.088, 0.088, "antifouling")
    # Subtiele horizontale las-/verstevigingsstrip op het rode blad
    mb.box(x1 - 0.94, x1 + 0.01, 0.24, 0.29, -0.062, 0.062, "rood")
    mb.box(x1 - 0.86, x1 + 0.01, 1.34, 1.39, -0.062, 0.062, "rood")

    return mb.finalize(col, parent=root)


# ---------------------------------------------------------------------------
# 4. LANGE CRÈME ROEF (6 patrijspoorten, glad crème dak, koekoek — foto 4, 10, 11, 12!)
# ---------------------------------------------------------------------------
def build_roef(mats, col, root):
    mb = MeshBuilder("Roef", mats)
    x0, x1 = ROEF_X0, ROEF_X1
    B = ROEF_B
    top = ROEF_TOP

    # Donkere stalen voetrand + crème stalen roefwanden (foto 11 & 12!)
    mb.box(x0 - 0.01, x1 + 0.01, 0.62, 0.88, -B - 0.012, B + 0.012, "dek")
    mb.box(x0, x1, 0.88, top, -B, B, "creme", bevel=0.025)
    for x in (x0, x1):
        for zij in (-1.0, 1.0):
            mb.cyl(Vector((x, 0.85, zij * B)), Vector((x, top, zij * B)), 0.035, 0.035, "creme", 10)

    # Strak, licht bol crèmewit dak (foto 11 & 12 — geen lompe donkere balk rondom, alleen dunne nette dakrand!)
    n_arc = 16
    dx0, dx1 = x0 - 0.03, x1 + 0.03
    half = B + 0.035
    bol = 0.085
    for j in range(n_arc):
        a = -1.0 + 2.0 * j / n_arc
        c = -1.0 + 2.0 * (j + 1) / n_arc
        ya = top + bol * (1.0 - a * a)
        yc = top + bol * (1.0 - c * c)
        mb.quad_oriented(
            [Vector((dx0, ya, a * half)), Vector((dx1, ya, a * half)),
             Vector((dx1, yc, c * half)), Vector((dx0, yc, c * half))],
            Vector((0, 1, 0)), "dak", smooth=True
        )
        for x_end, nx_e in ((dx0, -1.0), (dx1, 1.0)):
            mb.quad_oriented(
                [Vector((x_end, top - 0.025, a * half)), Vector((x_end, ya, a * half)),
                 Vector((x_end, yc, c * half)), Vector((x_end, top - 0.025, c * half))],
                Vector((nx_e, 0, 0)), "dak"
            )
    # Dunne, strakke dakrand-bies (foto 11 & 12!)
    for zij in (-1.0, 1.0):
        mb.cyl(Vector((dx0, top, zij * half)), Vector((dx1, top, zij * half)), 0.018, 0.018, "creme", 8)

    # ---- 5 RONDE PATRIJSPOORTEN PER KANT (exacte verdeling uit foto 4, 10, 11, 12 en zijfoto's!) ----
    # Op stuurboord zit voor de 5e patrijspoort het bruine schuifluik met 2 klapdeurtjes (x = 4.95..5.95).
    porthole_xs = [-3.70, -1.82, 0.06, 1.94, 3.82]
    for zij in (-1.0, 1.0):
        n_v = Vector((0.0, 0.0, zij))
        for px in porthole_xs:
            c = Vector((px, 1.55, zij * B))
            mb.cyl(c - n_v * 0.005, c + n_v * 0.014, 0.165, 0.165, "glas_dicht", 24)
            mb.torus_ring(c + n_v * 0.016, n_v, 0.175, 0.026, "koper", 24, 10)
            for k in range(8):
                h = 2.0 * math.pi * k / 8.0
                bp = c + Vector((math.cos(h), math.sin(h), 0.0)) * 0.188
                mb.cyl(bp, bp + n_v * 0.032, 0.009, 0.008, "koper", 6)

    # ---- BRUIN SCHUIFLUIK MET TWEE KLAPDEURTJES EN SCHUIFLUIK BOVENOP (STUURBOORD VOORIN DE ROEF — EXACT FOTO'S!) ----
    cx0, cx1 = 4.95, 5.95
    cmid = 0.5 * (cx0 + cx1)
    # 1. Kozijn en donkere achterplaat op de stuurboordwand van de roef (y = 0.88..top)
    mb.box(cx0, cx1, 0.89, top, B - 0.01, B + 0.012, "zwart")
    mb.box(cx0, cx0 + 0.052, 0.89, top + 0.01, B - 0.01, B + 0.028, "bruin")
    mb.box(cx1 - 0.052, cx1, 0.89, top + 0.01, B - 0.01, B + 0.028, "bruin")
    mb.box(cx0, cx1, 0.89, 0.945, B - 0.01, B + 0.030, "bruin")
    mb.box(cx0, cx1, top - 0.045, top + 0.015, B - 0.01, B + 0.030, "bruin")

    # 2. Twee donkerbruine klapdeurtjes (elk met verzonken naad in het midden, 3 scharnieren aan de buitenkant en deurklink!)
    mb.box(cx0 + 0.054, cmid - 0.009, 0.945, top - 0.032, B + 0.008, B + 0.038, "bruin", bevel=0.005)
    mb.box(cmid + 0.009, cx1 - 0.054, 0.945, top - 0.032, B + 0.008, B + 0.038, "bruin", bevel=0.005)
    # Subtiele verticale aanslaglat / naald op het voorste deurtje over de middennaad
    mb.box(cmid - 0.016, cmid + 0.022, 0.955, top - 0.036, B + 0.035, B + 0.046, "bruin", bevel=0.003)
    # 3 scharnieren per klapdeurtje aan beide buitenstijlen (exact te zien op de close-up foto!)
    for hx_s in (cx0 + 0.052, cx1 - 0.052):
        for hy_s in (1.12, 1.45, 1.78):
            mb.cyl(Vector((hx_s, hy_s - 0.035, B + 0.038)), Vector((hx_s, hy_s + 0.035, B + 0.038)), 0.011, 0.011, "staal", 8)
    # Klink / sluiting op het voorste klapdeurtje naast de middennaad (exact close-up foto!)
    mb.box(cmid + 0.045, cmid + 0.085, 1.38, 1.50, B + 0.036, B + 0.048, "staal")
    mb.cyl(Vector((cmid + 0.065, 1.45, B + 0.042)), Vector((cmid + 0.065, 1.45, B + 0.086)), 0.010, 0.010, "staal", 8)
    mb.cyl(Vector((cmid + 0.065, 1.45, B + 0.086)), Vector((cmid + 0.145, 1.45, B + 0.086)), 0.010, 0.009, "staal", 8)

    # 3. Bruin schuifluik bovenop het roefdak (schuift dwars naar binnen over twee zichtbare geleiderails — exact luchtfoto!)
    def roof_y_at(z_val: float) -> float:
        f_r = clamp(z_val / half, -1.0, 1.0)
        return top + bol * (1.0 - f_r * f_r)

    # Twee dwars-geleiderails langs de voor- en achterrand van het luik (lopen naar binnen over het dak tot z = 0.15)
    n_rail = 10
    z_rail_in, z_rail_out = 0.15, B + 0.03
    for rx in (cx0 + 0.015, cx1 - 0.015):
        for ir in range(n_rail):
            za = lerp(z_rail_in, z_rail_out, ir / n_rail)
            zb = lerp(z_rail_in, z_rail_out, (ir + 1) / n_rail)
            pa = Vector((rx, roof_y_at(za) + 0.022, za))
            pb = Vector((rx, roof_y_at(zb) + 0.022, zb))
            mb.beam(pa, pb, 0.036, 0.048, "bruin")

    # Opstand / luikrand onder het schuifluik (van z = 0.76 tot aan de stuurboord dakrand)
    z_lid_in, z_lid_out = 0.74, B + 0.062
    n_lid = 8
    for il in range(n_lid):
        za = lerp(z_lid_in + 0.03, z_lid_out - 0.04, il / n_lid)
        zb = lerp(z_lid_in + 0.03, z_lid_out - 0.04, (il + 1) / n_lid)
        ya0, yb0 = roof_y_at(za) - 0.005, roof_y_at(zb) - 0.005
        ya1, yb1 = roof_y_at(za) + 0.060, roof_y_at(zb) + 0.060
        # Zijwanden van de opstand
        mb.quad_oriented([Vector((cx0 + 0.02, ya0, za)), Vector((cx0 + 0.02, ya0, zb)),
                          Vector((cx0 + 0.02, yb1, zb)), Vector((cx0 + 0.02, ya1, za))], Vector((-1, 0, 0)), "bruin")
        mb.quad_oriented([Vector((cx1 - 0.02, ya0, zb)), Vector((cx1 - 0.02, ya0, za)),
                          Vector((cx1 - 0.02, ya1, za)), Vector((cx1 - 0.02, yb1, zb))], Vector((1, 0, 0)), "bruin")
    # Binnenste dwarswand van de opstand
    y_in0 = roof_y_at(z_lid_in + 0.03)
    mb.box(cx0 + 0.02, cx1 - 0.02, y_in0 - 0.005, y_in0 + 0.062, z_lid_in + 0.02, z_lid_in + 0.055, "bruin")

    # Bovenplaat van het bruine schuifluik (volgt de lichte dakbolling, steekt strak over de opstand en de twee klapdeurtjes uit!)
    lx0, lx1 = cx0 - 0.035, cx1 + 0.035
    lid_h = 0.062
    lid_t = 0.032
    for il in range(n_lid):
        za = lerp(z_lid_in, z_lid_out, il / n_lid)
        zb = lerp(z_lid_in, z_lid_out, (il + 1) / n_lid)
        ya_b, yb_b = roof_y_at(za) + lid_h, roof_y_at(zb) + lid_h
        ya_t, yb_t = ya_b + lid_t, yb_b + lid_t
        # Bovenkant & onderkant luikplaat
        mb.quad_oriented([Vector((lx0, ya_t, za)), Vector((lx1, ya_t, za)),
                          Vector((lx1, yb_t, zb)), Vector((lx0, yb_t, zb))], Vector((0, 1, 0)), "bruin")
        mb.quad_oriented([Vector((lx0, ya_b, zb)), Vector((lx1, ya_b, zb)),
                          Vector((lx1, yb_b, za)), Vector((lx0, yb_b, za))], Vector((0, -1, 0)), "bruin")
        # Voor- en achterrand van het schuifdeksel (met overstekende zijschort over de rails)
        mb.quad_oriented([Vector((lx0, ya_b - 0.020, za)), Vector((lx0, yb_b - 0.020, zb)),
                          Vector((lx0, yb_t, zb)), Vector((lx0, ya_t, za))], Vector((-1, 0, 0)), "bruin")
        mb.quad_oriented([Vector((lx1, yb_b - 0.020, zb)), Vector((lx1, ya_b - 0.020, za)),
                          Vector((lx1, ya_t, za)), Vector((lx1, yb_t, zb))], Vector((1, 0, 0)), "bruin")
    # Binnenrand (z_lid_in) & buitenste druiprand (z_lid_out, valt strak over de klapdeurtjes!)
    y_li = roof_y_at(z_lid_in) + lid_h
    mb.box(lx0, lx1, y_li - 0.015, y_li + lid_t, z_lid_in - 0.008, z_lid_in + 0.018, "bruin")
    y_lo = roof_y_at(z_lid_out) + lid_h
    mb.box(lx0, lx1, y_lo - 0.068, y_lo + lid_t, z_lid_out - 0.016, z_lid_out + 0.010, "bruin")
    # Metalen handgreep (beugel) bovenop het bruine schuifluik (exact zichtbaar op de luchtfoto!)
    zh_g = 0.96
    yh_g = roof_y_at(zh_g) + lid_h + lid_t
    mb.cyl(Vector((cmid - 0.065, yh_g - 0.005, zh_g)), Vector((cmid - 0.065, yh_g + 0.045, zh_g)), 0.010, 0.010, "staal", 8)
    mb.cyl(Vector((cmid + 0.065, yh_g - 0.005, zh_g)), Vector((cmid + 0.065, yh_g + 0.045, zh_g)), 0.010, 0.010, "staal", 8)
    mb.cyl(Vector((cmid - 0.070, yh_g + 0.045, zh_g)), Vector((cmid + 0.070, yh_g + 0.045, zh_g)), 0.011, 0.011, "staal", 8)

    # ---- VOORKANT VAN DE ROEF (exact voordekfoto's 1 & 5!): vlak crème schot met 2 grote patrijspoorten,
    # reddingsboei concentrisch om de BB-patrijspoort en centrale donkerbruine mastkoker! (GEEN deur/schuifkap!) ----
    y_poort = 1.66
    for zij_p in (-1.0, 1.0):
        pc_f = Vector((x1, y_poort, zij_p * 0.86))
        nf = Vector((1.0, 0.0, 0.0))
        mb.cyl(pc_f - nf * 0.005, pc_f + nf * 0.014, 0.195, 0.195, "glas_dicht", 26)
        mb.torus_ring(pc_f + nf * 0.016, nf, 0.205, 0.024, "bruin", 26, 10)
    # Oranje-witte reddingsboei concentrisch rond de bakboord-patrijspoort, ruim vrij boven het voordek (foto 1 & 5!)
    add_lifebuoy(mb, Vector((x1 + 0.070, y_poort, -0.86)), Vector((1.0, 0.0, 0.0)), scale=0.92)
    # Zware donkerbruine stalen mastkoker tegen het midden van het voorschot (foto 1 & 5!)
    y_dek_m = dek_y(s_van(x1 + 0.12))
    mb.box(x1 - 0.01, x1 + 0.26, y_dek_m - 0.04, top + 0.05, -0.145, -0.095, "bruin", bevel=0.006)
    mb.box(x1 - 0.01, x1 + 0.26, y_dek_m - 0.04, top + 0.05, 0.095, 0.145, "bruin", bevel=0.006)
    mb.box(x1 - 0.01, x1 + 0.08, y_dek_m - 0.04, top + 0.05, -0.145, 0.145, "bruin")
    # Lichtgrijze metalen vulplaat / draaipunt aan de voorkant onderin de mastkoker (foto 1!)
    mb.box(x1 + 0.19, x1 + 0.24, y_dek_m + 0.06, y_dek_m + 0.50, -0.095, 0.095, "zink")
    # Korte schuine rode stut / spanner op de uiterste stuurboordhoek van het voorschot (foto 1 & 5 links!)
    mb.cyl(Vector((x1 + 0.05, y_dek_m, B - 0.02)), Vector((x1 + 0.12, top - 0.08, B + 0.10)), 0.028, 0.025, "rood", 10)

    # ---- HOUTEN KOEKOEK (SKYLIGHT) OP HET DAK (foto 11 & 12: rank en laag met 2×2 ruiten + koperen stangen!) ----
    kx0, kx1 = 1.65, 3.15
    mb.box(kx0, kx1, top + 0.02, top + 0.16, -0.62, 0.62, "bruin", bevel=0.008)
    for zij in (-1.0, 1.0):
        n_k = Vector((0.0, 1.0, zij * 0.26)).normalized()
        c_k = Vector((0.5 * (kx0 + kx1), top + 0.22, zij * 0.32))
        side_k = n_k.cross(Vector((1.0, 0.0, 0.0))).normalized()
        mb.oriented_box(c_k, Vector((0.78, 0.0, 0.0)), side_k * 0.34, n_k * 0.020, "bruin")
        for ix in (-0.36, 0.36):
            rc = c_k + Vector((ix, 0.0, 0.0)) + n_k * 0.022
            mb.oriented_box(rc, Vector((0.30, 0.0, 0.0)), side_k * 0.25, n_k * 0.005, "glas_dicht")
            for bar in (-0.11, 0.0, 0.11):
                p_b = rc + side_k * bar + n_k * 0.014
                mb.cyl(p_b - Vector((0.32, 0, 0)), p_b + Vector((0.32, 0, 0)), 0.007, 0.007, "messing", 6)

    # ---- SCHOON ROEFDAK NAAR FOTO 11 & 12 (opgeschoten tros, lage dakontluchters, subtiele handgrepen) ----
    yd = top + 0.08
    # Opgeschoten crème tros op het achter-bakboord dak (foto 11 rechts!)
    for k in range(3):
        mb.torus_ring(Vector((-2.80, yd + 0.02 + 0.024 * k, -0.85)), Vector((0, 1, 0)), 0.24 - 0.018 * k, 0.015, "touw", 20, 8)
    # Twee subtiele lage dakventilatoren (ruim vrij van het schuifluik)
    for vx in (0.75, 3.60):
        mb.cyl(Vector((vx, yd - 0.02, -0.15)), Vector((vx, yd + 0.12, -0.15)), 0.055, 0.055, "creme", 14)
        mb.cyl(Vector((vx, yd + 0.12, -0.15)), Vector((vx, yd + 0.19, -0.15)), 0.125, 0.042, "creme", 16)
    # Subtiele lage houten handgreep / grijprail langs het roefdak (aan SB stopt hij net voor het schuifluik — exact luchtfoto!)
    for zij in (-1.0, 1.0):
        rx_end = 6.20 if zij < 0.0 else 4.65
        mb.cyl(Vector((-3.8, yd + 0.045, zij * 1.48)), Vector((rx_end, yd + 0.045, zij * 1.48)), 0.014, 0.014, "binnen", 8)
        st_xs = (-3.6, -1.2, 1.2, 3.6, 5.8) if zij < 0.0 else (-3.6, -1.2, 1.2, 3.6, 4.55)
        for sx in st_xs:
            mb.cyl(Vector((sx, yd - 0.03, zij * 1.48)), Vector((sx, yd + 0.045, zij * 1.48)), 0.012, 0.012, "binnen", 6)

    return mb.finalize(col, parent=root)


def add_lifebuoy(mb: MeshBuilder, center: Vector, normal: Vector, scale: float = 1.0):
    n = normal.normalized()
    mb.torus_ring(center, n, 0.275 * scale, 0.060 * scale, "oranje", 26, 12)
    ref = Vector((0.0, 1.0, 0.0)) if abs(n.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = n.cross(ref).normalized()
    v = n.cross(u).normalized()
    for k in range(4):
        h = math.pi * 0.25 + math.pi * 0.5 * k
        rad = u * math.cos(h) + v * math.sin(h)
        tan = -u * math.sin(h) + v * math.cos(h)
        mb.cyl(center + rad * (0.275 * scale) - tan * (0.048 * scale),
               center + rad * (0.275 * scale) + tan * (0.048 * scale),
               0.065 * scale, 0.065 * scale, "wit", 12)


# ---------------------------------------------------------------------------
# 5. ACHTERROEF (ronde crème roef met 3 ramen/kant, slanke reling, vlag, boei — foto 5, 6, 8, 9, 12!)
# ---------------------------------------------------------------------------
def build_achterroef(mats, col, root):
    mb = MeshBuilder("Achterroef", mats)
    n_seg = 28
    top = ACHTER_TOP

    for zij in (-1.0, 1.0):
        for i in range(n_seg):
            t0, t1 = i / n_seg, (i + 1) / n_seg
            x0, z0 = achter_pt(t0, zij)
            x1, z1 = achter_pt(t1, zij)
            dx, dz = x1 - x0, z1 - z0
            n_out = Vector((-abs(dz), 0.0, zij * abs(dx))).normalized()
            mb.quad_oriented([Vector((x0, 0.80, z0)), Vector((x1, 0.80, z1)),
                              Vector((x1, 1.05, z1)), Vector((x0, 1.05, z0))], n_out, "dek", smooth=True)
            mb.quad_oriented([Vector((x0, 1.05, z0)), Vector((x1, 1.05, z1)),
                              Vector((x1, top, z1)), Vector((x0, top, z0))], n_out, "creme", smooth=True)
            mb.quad_oriented([Vector((x0, top + 0.015, z0)), Vector((x1, top + 0.015, z1)),
                              Vector((x1, top + 0.068, 0.0)), Vector((x0, top + 0.068, 0.0))],
                             Vector((0, 1, 0)), "dak", smooth=True)
            mb.cyl(Vector((x0, top + 0.008, z0)), Vector((x1, top + 0.008, z1)), 0.020, 0.020, "creme", 8, cap=False)

        # ---- 3 GROTERE AFGERONDE RECHTHOEKIGE RAMEN PER KANT IN ZWART RUBBER (foto 5, 6, 8, 9!) ----
        for wx in (-10.28, -9.35, -8.42):
            def map_aft(px, py, out):
                f = clamp((ACHTER_X1 - px) / (ACHTER_X1 - ACHTER_X0), 0.0, 1.0)
                return Vector((px, py, zij * (achter_b(f) + out)))

            outer = mb.rounded_rect_2d(wx - 0.31, 1.52, wx + 0.31, 1.97, 0.095, segs=5)
            inner = mb.rounded_rect_2d(wx - 0.27, 1.56, wx + 0.27, 1.93, 0.070, segs=5)
            m_n = len(outer)
            n_w = Vector((0.0, 0.0, zij))
            for k in range(m_n):
                kn = (k + 1) % m_n
                o0, o1 = outer[k], outer[kn]
                i0, i1 = inner[k], inner[kn]
                mb.quad_oriented([map_aft(o0[0], o0[1], 0.022), map_aft(o1[0], o1[1], 0.022),
                                  map_aft(i1[0], i1[1], 0.022), map_aft(i0[0], i0[1], 0.022)], n_w, "rubber")
                mb.quad_oriented([map_aft(o0[0], o0[1], -0.005), map_aft(o1[0], o1[1], -0.005),
                                  map_aft(o1[0], o1[1], 0.022), map_aft(o0[0], o0[1], 0.022)],
                                 Vector((o0[0] - wx, o0[1] - 1.75, 0.0)).normalized(), "rubber")
                mb.quad_oriented([map_aft(wx, 1.75, 0.012), map_aft(i0[0], i0[1], 0.012),
                                  map_aft(i1[0], i1[1], 0.012)], n_w, "glas_dicht")

        # Slanke reling rond het dak van de achterroef (foto 5, 6, 9: ~0.38 m hoog, krult vooraan netjes omlaag)
        prev_q = None
        for i in range(15):
            fi = i / 14.0
            px, pz = achter_pt(lerp(0.06, 1.0, fi), zij)
            h_rel = 0.38 * smoothstep(0.0, 0.14, fi)
            q = Vector((px, top + h_rel, pz * 0.94))
            if prev_q is not None:
                mb.cyl(prev_q, q, 0.016, 0.016, "bruin", 8)
            if i > 0 and i % 3 == 0:
                mb.cyl(Vector((px, top, pz * 0.94)), q, 0.014, 0.014, "bruin", 8)
            prev_q = q

        add_edge_aft_bollard(mb, -10.85, zij)

    # Gesloten voorwand van de achterroef bij x = ACHTER_X1 (steekt netjes ~38 cm buiten de stuurhut)
    b_front = achter_b(0.0)
    mb.quad_oriented([Vector((ACHTER_X1, 0.80, -b_front)), Vector((ACHTER_X1, 0.80, b_front)),
                      Vector((ACHTER_X1, 1.05, b_front)), Vector((ACHTER_X1, 1.05, -b_front))],
                     Vector((1.0, 0.0, 0.0)), "dek")
    mb.quad_oriented([Vector((ACHTER_X1, 1.05, -b_front)), Vector((ACHTER_X1, 1.05, b_front)),
                      Vector((ACHTER_X1, top + 0.015, b_front)), Vector((ACHTER_X1, top + 0.015, -b_front))],
                     Vector((1.0, 0.0, 0.0)), "creme")
    mb.quad_oriented([Vector((ACHTER_X1, top + 0.015, -b_front)), Vector((ACHTER_X1, top + 0.015, b_front)),
                      Vector((ACHTER_X1, top + 0.068, 0.0))],
                     Vector((1.0, 0.0, 0.0)), "dak")

    # Ontluchter aan SB tussen de achterramen (foto 9) + achterpatrijspoort op SB-kwartier (foto 5)
    mb.cyl(Vector((-9.82, 1.52, 1.54)), Vector((-9.82, 1.96, 1.54)), 0.070, 0.070, "zwart", 14)
    mb.cyl(Vector((-11.30, 1.80, 0.86)), Vector((-11.33, 1.80, 0.88)), 0.11, 0.11, "glas_dicht", 16)
    mb.torus_ring(Vector((-11.33, 1.80, 0.88)), Vector((-0.88, 0.0, 0.48)).normalized(), 0.115, 0.022, "koper", 16, 8)
    mb.box(-9.60, -8.70, top + 0.04, top + 0.19, -0.46, 0.46, "bruin", bevel=0.012)
    add_lifebuoy(mb, Vector((-11.35, 1.98, 1.06)), Vector((-0.82, 0.10, 0.56)).normalized())
    # Heklicht achterop de achterroef (foto 8 & 9!)
    mb.cyl(Vector((-11.15, top + 0.06, -0.35)), Vector((-11.15, top + 0.30, -0.35)), 0.072, 0.072, "staal", 14)
    mb.cyl(Vector((-11.15, top + 0.12, -0.35)), Vector((-11.15, top + 0.24, -0.35)), 0.076, 0.076, "licht_wit", 14)

    # Vlaggenstok & Nederlandse vlag (foto 12!)
    voet = Vector((-11.72, 1.55, 0.0))
    vtop = voet + Vector((-0.88, 2.15, 0.0))
    mb.cyl(voet, vtop, 0.026, 0.016, "binnen", 10)
    mb.cyl(vtop, vtop + Vector((-0.02, 0.055, 0.0)), 0.032, 0.032, "geel", 10)
    langs_v = (voet - vtop).normalized()

    def vlag_pt(u: float, h: float) -> Vector:
        return (vtop + langs_v * (0.06 + h)
                + Vector((-0.76 * u, -0.58 * u * u - 0.16 * u,
                          0.10 * math.sin(u * 7.0 + h * 2.0) * min(u * 3.0, 1.0))))

    for b_i, m_key in enumerate(("vlag_rood", "vlag_wit", "vlag_blauw")):
        for i in range(14):
            for j in range(3):
                u0, u1 = i / 14.0, (i + 1) / 14.0
                h0 = (b_i + j / 3.0) * 0.27
                h1 = (b_i + (j + 1) / 3.0) * 0.27
                mb.face([vlag_pt(u0, h0), vlag_pt(u1, h0), vlag_pt(u1, h1), vlag_pt(u0, h1)], m_key, smooth=True)

    return mb.finalize(col, parent=root)


def add_edge_aft_bollard(mb: MeshBuilder, x_c: float, zij: float):
    """Achterbolder strak op/tegen de binnenrand van de verschansing (volgt de rompkromming, foto 9!)."""
    xa, xb = x_c - 0.16, x_c + 0.16
    pa = rand_pt(s_van(xa), 0.16, zij)
    pb = rand_pt(s_van(xb), 0.16, zij)
    ya_d, yb_d = dek_y(s_van(xa)), dek_y(s_van(xb))
    ya_r, yb_r = reling(s_van(xa)), reling(s_van(xb))
    # Consolesteun strak tegen de verschansing op relinghoogte
    ax = (Vector((pb.x, 0.0, pb.z)) - Vector((pa.x, 0.0, pa.z))).normalized()
    inw_v = Vector((-ax.z * zij, 0.0, ax.x * zij))
    if inw_v.z * zij > 0.0:
        inw_v = -inw_v
    mid_xz = 0.5 * (Vector((pa.x, 0.0, pa.z)) + Vector((pb.x, 0.0, pb.z)))
    ym_r = 0.5 * (ya_r + yb_r)
    ym_d = 0.5 * (ya_d + yb_d)
    mb.oriented_box(
        Vector((mid_xz.x, ym_r - 0.045, mid_xz.z)) - inw_v * 0.03,
        ax * 0.26, Vector((0.0, 0.055, 0.0)), inw_v * 0.11, "zwart"
    )
    mb.oriented_box(
        Vector((mid_xz.x, 0.5 * (ym_d + ym_r), mid_xz.z)) - inw_v * 0.05,
        ax * 0.23, Vector((0.0, 0.5 * (ym_r - ym_d) + 0.02, 0.0)), inw_v * 0.08, "zwart"
    )
    for px, py_d, py_r in ((pa, ya_d, ya_r), (pb, yb_d, yb_r)):
        mb.cyl(Vector((px.x, py_d - 0.02, px.z)), Vector((px.x, py_r + 0.18, px.z)), 0.062, 0.058, "zwart", 14)
        mb.cyl(Vector((px.x, py_r + 0.18, px.z)), Vector((px.x, py_r + 0.215, px.z)), 0.080, 0.078, "zwart", 14)


# ---------------------------------------------------------------------------
# 6. STUURHUT (SLANK OVERSTEKEND DAK, ÉÉN HOOFDUITLAAT, ALLE 12 BEWEGENDE DELEN!)
# ---------------------------------------------------------------------------
def build_stuurhut(mats, col, root):
    X0, X1, B, RY, Y1 = HUT_X0, HUT_X1, HUT_B, RAAM_Y, HUT_TOP
    D = 0.045

    mb = MeshBuilder("Stuurhut_Onderbouw", mats)
    mb.box(X0 + D, X1 - D, 1.08, VLOER, -B + D, B - D, "binnen")
    for zij in (-1.0, 1.0):
        for s_a, s_b in ((X0, DEUR_X0), (DEUR_X1, X1)):
            mb.box(s_a, s_b, 0.72, RY, zij * (B - D), zij * B, "rood")
            mb.box(s_a, s_b, RY - 0.025, RY + 0.012, zij * (B - 0.10), zij * (B + 0.025), "bruin")
        mb.box(DEUR_X0, DEUR_X1, 0.72, VLOER + 0.04, zij * (B - D), zij * B, "bruin")
        mb.cyl(Vector((X1, 0.72, zij * B)), Vector((X1, RY, zij * B)), 0.032, 0.032, "rood", 10)
    for x_w in (X0 + D * 0.5, X1 - D * 0.5):
        mb.box(x_w - D * 0.5, x_w + D * 0.5, 0.72, RY, -B + D, B - D, "rood")
    mb.box(X1, X1 + 0.028, 1.10, 1.92, -0.35, 0.35, "rood")
    mb.cyl(Vector((X1, 1.62, 0.62)), Vector((X1 + 0.055, 1.62, 0.62)), 0.088, 0.088, "rubber", 16)
    mb.box(X1, X1 + 0.032, RY - 0.032, RY + 0.020, -B - 0.025, B + 0.025, "bruin")
    mb.box(X0 - 0.032, X0, RY - 0.032, RY + 0.020, -B - 0.025, B + 0.025, "bruin")

    # Oranje reddingsboei + rode brandblusser aan bakboord voor de deur (exact foto 6 & 12!)
    add_lifebuoy(mb, Vector((-5.56, 1.68, -B - 0.065)), Vector((0.0, 0.0, -1.0)), scale=0.78)
    mb.cyl(Vector((-5.89, 1.38, -B - 0.082)), Vector((-5.89, 1.74, -B - 0.082)), 0.056, 0.056, "blusser", 14)
    mb.cyl(Vector((-5.89, 1.74, -B - 0.082)), Vector((-5.89, 1.80, -B - 0.082)), 0.054, 0.020, "blusser", 14)
    mb.cyl(Vector((-5.89, 1.80, -B - 0.082)), Vector((-5.89, 1.85, -B - 0.082)), 0.020, 0.020, "zwart", 10)
    mb.beam(Vector((-5.89, 1.83, -B - 0.082)), Vector((-5.82, 1.86, -B - 0.082)), 0.015, 0.020, "zwart")

    # Rode beugel voor de stuurhut (steun bij gestreken stuurhut, foto 10 & 12) + reddingsboei
    bx = X1 + 0.42
    mb.cyl(Vector((bx, 1.98, -1.45)), Vector((bx, 1.98, 1.18)), 0.028, 0.028, "rood", 10)
    for bz in (-1.45, -0.15, 1.18):
        mb.cyl(Vector((bx, 0.85, bz)), Vector((bx, 1.98, bz)), 0.028, 0.028, "rood", 10)
    add_lifebuoy(mb, Vector((bx + 0.08, 1.60, -0.72)), Vector((1.0, 0.12, 0.0)).normalized())

    # Één karakteristieke dikke verticale uitlaat aan stuurboord + dunne nevenleiding (foto 5, 6, 9, 10, 12!)
    ux = X1 + 0.34
    mb.cyl(Vector((ux, 0.85, 1.36)), Vector((ux, 3.72, 1.36)), 0.095, 0.090, "uitlaat", 16)
    mb.cyl(Vector((ux, 2.04, 1.36)), Vector((ux, 2.12, 1.36)), 0.099, 0.099, "geel", 16)
    mb.cyl(Vector((ux, 3.72, 1.36)), Vector((ux, 3.80, 1.36)), 0.082, 0.075, "staal", 14)
    # Dunne hulpuitlaat / ontluchtingspijp strak ernaast (foto 9)
    mb.cyl(Vector((ux, 0.85, 1.56)), Vector((ux, 3.15, 1.56)), 0.036, 0.034, "uitlaat", 12)

    # Interieur stuurhut (stuurkolom, schuine lessenaar + alu plaat, marifoonkastje)
    mb.box(-5.95, X1 - 0.04, VLOER, 2.06, -0.62, 0.30, "binnen", bevel=0.008)
    hp = Vector((-5.84, 1.62, 0.40))
    mb.box(hp.x - 0.07, hp.x + 0.07, VLOER, hp.y, hp.z - 0.07, hp.z + 0.07, "binnen")
    mb.box(hp.x - 0.09, hp.x + 0.09, hp.y, hp.y + 0.06, hp.z - 0.06, hp.z + 0.06, "staal", bevel=0.006)
    mb.box(-5.93, X1 - 0.04, VLOER, 1.66, 0.48, B - 0.04, "binnen")
    lage = Vector((-5.86, 1.66, 0.0))
    hoge = Vector((-5.46, 1.94, 0.0))
    pu = (hoge - lage).normalized()
    pr = Vector((0.0, 0.0, 1.0))
    pn = pr.cross(pu).normalized()
    if pn.x > 0.0:
        pn = -pn
    pc = 0.5 * (lage + hoge) + Vector((0.0, 0.0, 0.87))

    def paneel_pt(px_l: float, py_l: float, uit: float = 0.0) -> Vector:
        return pc + pr * px_l + pu * py_l + pn * uit

    for z_side, zn in ((0.50, -1.0), (B - 0.05, 1.0)):
        mb.quad_oriented([
            Vector((-5.93, VLOER, z_side)), Vector((X1 - 0.04, VLOER, z_side)),
            Vector((X1 - 0.04, 2.00, z_side)), Vector((-5.46, 1.98, z_side)),
            Vector((-5.93, 1.66, z_side))
        ], Vector((0, 0, zn)), "binnen")
    mb.oriented_box(paneel_pt(0, 0, -0.022), pr * 0.37, pu * 0.26, pn * 0.020, "binnen")
    mb.oriented_box(paneel_pt(0, 0, 0.003), pr * 0.33, pu * 0.205, pn * 0.003, "alu")
    for hx in (-0.31, 0.31):
        for hy in (-0.185, 0.185):
            mb.cyl(paneel_pt(hx, hy, 0.006), paneel_pt(hx, hy, 0.013), 0.008, 0.008, "staal", 6)
    for cx_m, cy_m, rm in ((-0.21, 0.07, 0.068), (0.0, 0.08, 0.098), (0.215, 0.07, 0.066), (0.215, -0.11, 0.064)):
        cm = paneel_pt(cx_m, cy_m, 0.0)
        mb.cyl(cm, cm + pn * 0.014, rm * 1.18, rm * 1.12, "koper", 24)
        mb.cyl(cm + pn * 0.014, cm + pn * 0.016, rm, rm, "zwart", 24)
    hc = paneel_pt(0.0, -0.115, 0.0)
    mb.cyl(hc, hc + pn * 0.012, 0.078, 0.078, "rvs", 24)
    mb.cyl(hc + pn * 0.012, hc + pn * 0.016, 0.066, 0.066, "zonnepaneel", 24)
    mb.cyl(paneel_pt(-0.16, -0.155, 0.0), paneel_pt(-0.16, -0.155, 0.03), 0.030, 0.026, "staal", 14)
    mb.oriented_box(paneel_pt(-0.16, -0.155, 0.04), pr * 0.006, pu * 0.03, pn * 0.012, "rvs")
    mb.cyl(paneel_pt(-0.18, -0.06, 0.0), paneel_pt(-0.18, -0.06, 0.04), 0.030, 0.030, "zwart", 14)
    mb.cyl(paneel_pt(0.12, -0.14, 0.0), paneel_pt(0.12, -0.14, 0.05), 0.006, 0.008, "rvs", 8)

    # Marifoonkastje aan bakboord
    zb = -B + 0.045
    XA, XB = -7.66, -6.82
    mb.box(XA, XB, 1.38, 1.40, zb, zb + 0.46, "eik")
    mb.box(XA, XB, 1.92, 1.95, zb, zb + 0.52, "eik")
    mb.box(XA, XA + 0.02, 1.38, 1.92, zb, zb + 0.46, "binnen")
    mb.box(XB - 0.02, XB, 1.38, 1.92, zb, zb + 0.46, "eik")
    mb.box(XA, XB, 1.38, 1.92, zb, zb + 0.016, "binnen")
    mb.box(XA, XB, VLOER, 1.38, zb + 0.40, zb + 0.42, "eik")
    mb.box(-7.58, -7.18, 1.40, 1.68, zb + 0.06, zb + 0.32, "marifoon_groen", bevel=0.006)
    mb.cyl(Vector((-7.47, 1.53, zb + 0.32)), Vector((-7.47, 1.53, zb + 0.336)), 0.085, 0.085, "zwart", 22)
    mb.cyl(Vector((-7.47, 1.53, zb + 0.336)), Vector((-7.47, 1.53, zb + 0.342)), 0.076, 0.076, "wit", 22)
    mb.cyl(Vector((-7.25, 1.62, zb + 0.32)), Vector((-7.25, 1.62, zb + 0.35)), 0.015, 0.015, "zwart", 10)
    mb.cyl(Vector((-7.25, 1.48, zb + 0.32)), Vector((-7.25, 1.48, zb + 0.35)), 0.015, 0.015, "zwart", 10)
    for gx_b in (-7.565, -7.195):
        mb.cyl(Vector((gx_b, 1.44, zb + 0.35)), Vector((gx_b, 1.64, zb + 0.35)), 0.006, 0.006, "rvs", 6)
    mb.box(-7.50, -7.24, 1.68, 1.78, zb + 0.08, zb + 0.30, "zwart", bevel=0.004)
    mb.box(-7.46, -7.33, 1.70, 1.765, zb + 0.30, zb + 0.306, "marifoon_oranje")
    mb.box(-7.12, -6.88, 1.70, 1.86, zb + 0.10, zb + 0.20, "zwart", bevel=0.004)
    mb.box(-7.06, -6.94, 1.73, 1.83, zb + 0.20, zb + 0.206, "marifoon_lcd")
    mb.cyl(Vector((-6.91, 1.74, zb + 0.20)), Vector((-6.91, 1.74, zb + 0.23)), 0.018, 0.018, "zwart", 10)
    mb.box(-7.66, -7.62, 1.46, 1.70, zb + 0.12, zb + 0.20, "zwart")
    mb.beam(Vector((-7.61, 1.68, zb + 0.16)), Vector((-7.61, 1.47, zb + 0.16)), 0.05, 0.036, "zwart")
    prev_s = Vector((-7.61, 1.47, zb + 0.16))
    for i in range(1, 36):
        f = i / 35.0
        ang = f * 2.0 * math.pi * 7.0
        p_s = Vector((-7.56 + 0.10 * f, 1.47 - 0.40 * f, zb + 0.20)) + Vector((math.cos(ang), 0.0, math.sin(ang))) * 0.018
        mb.cyl(prev_s, p_s, 0.0045, 0.0045, "zwart", 5)
        prev_s = p_s
    mb.box(-6.98, -6.90, 1.40, 1.56, zb + 0.30, zb + 0.36, "zwart")
    mb.box(-6.965, -6.915, 1.56, 1.66, zb + 0.32, zb + 0.34, "zwart")
    mb.finalize(col, parent=root)

    # Zijwanden + tweedelige deuren
    for zij in (-1.0, 1.0):
        tag = "SB" if zij > 0.0 else "BB"
        piv_w = (-6.55, RY, zij * B)
        mw = MeshBuilder("Zijwand" + tag, mats, pivot_godot=piv_w)
        n_w = Vector((0.0, 0.0, zij))
        for a_x, c_x in ((X0, DEUR_X0), (DEUR_X1, X1)):
            mw.wall_with_window(
                (a_x, RY, c_x, Y1),
                (a_x + 0.09, RY + 0.16, c_x - 0.09, Y1 - 0.13), 0.10,
                lambda px, py, out: Vector((px, py, zij * (B + out))),
                n_w, "bruin", "binnen", "ruit", thick=0.045
            )
        for cx in (X0, X1):
            mw.cyl(Vector((cx, RY, zij * B)), Vector((cx, Y1, zij * B)), 0.032, 0.032, "bruin", 10)
        for dx in (DEUR_X0, DEUR_X1):
            mw.box(dx - 0.025, dx + 0.025, RY, Y1 - 0.02, zij * (B - 0.02), zij * (B + 0.03), "bruin")
        mw.box(DEUR_X0, DEUR_X1, Y1 - 0.045, Y1, zij * (B - 0.025), zij * (B + 0.03), "bruin")
        wall_obj = mw.finalize(col, parent=root)

        piv_d = (DEUR_X1, 0.0, zij * (B + 0.01))
        mdo = MeshBuilder("DeurOnder" + tag, mats, pivot_godot=piv_d)
        mdo.box(DEUR_X0 + 0.025, DEUR_X1 - 0.025, VLOER + 0.05, RY, zij * (B + 0.005), zij * (B + 0.032), "bruin")
        mdo.box(DEUR_X0 + 0.025, DEUR_X1 - 0.025, VLOER + 0.05, RY, zij * (B - 0.015), zij * (B + 0.005), "eik")
        mdo.box(DEUR_X0 + 0.10, DEUR_X1 - 0.10, VLOER + 0.18, RY - 0.14, zij * (B + 0.030), zij * (B + 0.042), "bruin")
        mdo.cyl(Vector((DEUR_X0 + 0.12, 1.85, zij * (B + 0.035))), Vector((DEUR_X0 + 0.12, 1.85, zij * (B + 0.10))), 0.011, 0.011, "rvs", 8)
        mdo.cyl(Vector((DEUR_X0 + 0.12, 1.85, zij * (B + 0.10))), Vector((DEUR_X0 + 0.24, 1.85, zij * (B + 0.10))), 0.012, 0.012, "rvs", 8)
        mdo.cyl(Vector((DEUR_X0 + 0.12, 1.85, zij * (B - 0.015))), Vector((DEUR_X0 + 0.12, 1.85, zij * (B - 0.075))), 0.011, 0.011, "rvs", 8)
        mdo.finalize(col, parent=root)

        mdb = MeshBuilder("DeurBoven" + tag, mats, pivot_godot=piv_d)
        a_d, c_d = DEUR_X0 + 0.025, DEUR_X1 - 0.025
        mdb.wall_with_window(
            (a_d, RY, c_d, Y1 - 0.04),
            (a_d + 0.08, RY + 0.16, c_d - 0.08, Y1 - 0.15), 0.08,
            lambda px, py, out: Vector((px, py, zij * (B + 0.02 + out))),
            n_w, "bruin", "binnen", "ruit", thick=0.040
        )
        mdb.finalize(col, parent=wall_obj, parent_pivot_godot=piv_w)

    # Klapramen voor & achter
    br = 2.0 * B / 3.0
    for k in range(3):
        z0, z1 = -B + br * k, -B + br * (k + 1)
        zm = 0.5 * (z0 + z1)
        for r_dir, prefix, x_w in ((1.0, "Voorraam", X1), (-1.0, "Achterraam", X0)):
            piv = (x_w, RY, zm)
            mr = MeshBuilder(f"{prefix}{k}", mats, pivot_godot=piv)
            mr.wall_with_window(
                (z0, RY, z1, Y1),
                (z0 + 0.095, RY + 0.16, z1 - 0.095, Y1 - 0.13), 0.10,
                lambda pz, py, out: Vector((x_w + r_dir * out, py, pz)),
                Vector((r_dir, 0.0, 0.0)), "bruin", "binnen", "ruit", thick=0.042
            )
            mr.box(x_w - 0.022, x_w + 0.022, Y1 - 0.04, Y1, z0 + 0.015, z1 - 0.015, "bruin")
            for hz in (z0 + 0.24, z1 - 0.24):
                mr.cyl(Vector((x_w + r_dir * 0.012, RY, hz - 0.05)),
                       Vector((x_w + r_dir * 0.012, RY, hz + 0.05)), 0.018, 0.018, "rvs", 8)
            mr.finalize(col, parent=root)

    # Slank, scherp overstekend stuurhutdak (foto 6 & 9!)
    piv_dak = (-6.55, Y1, 0.0)
    md = MeshBuilder("Dak", mats, pivot_godot=piv_dak)
    dx0, dx1 = X0 - 0.22, X1 + 0.28
    half_d = B + 0.19
    # Dunne donkerbruine dakplaat met strakke rand (5.5 cm dik — exact zoals foto 6 & 9!)
    md.box(dx0, dx1, Y1, Y1 + 0.055, -half_d, half_d, "bruin", bevel=0.006)
    # RVS bovenlaag netjes verzonken binnen de bruine rand
    md.box(dx0 + 0.03, dx1 - 0.03, Y1 + 0.055, Y1 + 0.070, -half_d + 0.03, half_d - 0.03, "dak_rvs")
    for zij in (-1.0, 1.0):
        # Lage, slanke zonnepanelen
        md.box(-6.45, -5.42, Y1 + 0.085, Y1 + 0.115, zij * 0.06, zij * 1.08, "zonnepaneel")
        for rz in (0.06, 1.08):
            md.box(-6.47, -5.40, Y1 + 0.068, Y1 + 0.120, zij * rz - 0.014, zij * rz + 0.014, "zink")
        # Compacte boordlichten strak tegen de voor-buitenrand van het dak
        md.box(-5.68, -5.44, Y1 - 0.02, Y1 + 0.075, zij * (half_d - 0.01), zij * (half_d + 0.08), "bruin")
        md.cyl(Vector((-5.50, Y1 + 0.00, zij * (half_d + 0.085))), Vector((-5.50, Y1 + 0.065, zij * (half_d + 0.085))),
               0.028, 0.028, "licht_groen" if zij > 0.0 else "licht_rood", 12)
    # Ranke antennes & compacte daklichtjes (foto 5, 6, 9)
    md.cyl(Vector((-7.30, Y1 + 0.06, -1.12)), Vector((-7.30, Y1 + 1.95, -1.12)), 0.010, 0.004, "wit", 8)
    md.cyl(Vector((-7.55, Y1 + 0.06, 0.88)), Vector((-7.55, Y1 + 1.55, 0.88)), 0.009, 0.004, "wit", 8)
    md.cyl(Vector((-7.05, Y1 + 0.07, 0.0)), Vector((-7.05, Y1 + 0.15, 0.0)), 0.028, 0.026, "geel", 12)
    md.finalize(col, parent=root)

    # Stuurwiel & gashendel
    mwiel = MeshBuilder("Stuurwiel", mats, pivot_godot=WIEL_POS)
    wc = Vector(WIEL_POS)
    mwiel.torus_ring(wc, Vector((1.0, 0.0, 0.0)), 0.36, 0.022, "binnen", 32, 12)
    mwiel.torus_ring(wc, Vector((1.0, 0.0, 0.0)), 0.335, 0.012, "messing", 32, 8)
    mwiel.cyl(wc + Vector((-0.065, 0, 0)), wc + Vector((0.10, 0, 0)), 0.062, 0.062, "binnen", 16)
    mwiel.cyl(wc + Vector((-0.075, 0, 0)), wc + Vector((-0.062, 0, 0)), 0.042, 0.030, "messing", 14)
    mwiel.cyl(wc + Vector((0.10, 0, 0)), wc + Vector((0.18, 0, 0)), 0.040, 0.040, "staal", 12)
    for k in range(8):
        ang = 2.0 * math.pi * k / 8.0
        r_v = Vector((0.0, math.cos(ang), math.sin(ang)))
        mwiel.cyl(wc, wc + r_v * 0.36, 0.015, 0.019, "binnen", 8)
        mwiel.cyl(wc + r_v * 0.37, wc + r_v * 0.44, 0.021, 0.023, "binnen", 10)
        mwiel.cyl(wc + r_v * 0.44, wc + r_v * 0.51, 0.023, 0.015, "binnen", 10)
    mwiel.finalize(col, parent=root)

    mhd = MeshBuilder("Handel", mats, pivot_godot=HANDEL_PIVOT)
    h0 = Vector(HANDEL_PIVOT)
    htop = h0 + Vector((-0.04, 0.36, -0.03))
    mhd.cyl(h0, htop, 0.018, 0.014, "rvs", 12)
    mhd.cyl(htop + Vector((0, -0.02, 0)), htop + Vector((0, 0.065, 0)), 0.052, 0.044, "zwart", 14)
    mhd.finalize(col, parent=root)


# ---------------------------------------------------------------------------
# 7. VOORDEK (EXACT NAAR DE 5 VOORDEKFOTO'S: MAST IN KOKER, 3 LAGE BRUINE LUIKEN,
#    DUBBELE BOLDERS MET GELE KOPPEN, ANKERLIER IN VERDIEPTE TRAANPLAATBAK MET 2 GELE WIELEN!)
# ---------------------------------------------------------------------------
def add_foredeck_bollard(mb: MeshBuilder, x_c: float, zij: float, with_rope: bool = False):
    """Zware dubbele bolder HELEMAAL OP/TEGEN DE RAND (verschansing) met verhoogde zwarte console,
    dikke zwarte palen die boven het potdeksel uitsteken, VLAKKE GELE BOVENKANTEN en kruispennen (voordekfoto 2, 4, 5 & 13!).
    """
    xa, xb = x_c - 0.25, x_c + 0.25
    sa, sb = s_van(xa), s_van(xb)
    # Palen staan pal tegen de binnenrand van het potdeksel (inw = 0.175 -> buitenzijde paal raakt het potdeksel!)
    pa = rand_pt(sa, 0.175, zij)
    pb = rand_pt(sb, 0.175, zij)
    ya_d, yb_d = dek_y(sa), dek_y(sb)
    ya_r, yb_r = reling(sa), reling(sb)

    # Tangens langs de gekromde boegrand + naar binnen wijzende normaal
    ax = (Vector((pb.x, 0.0, pb.z)) - Vector((pa.x, 0.0, pa.z))).normalized()
    inw_v = Vector((-ax.z, 0.0, ax.x)).normalized()
    if inw_v.z * zij > 0.0:
        inw_v = -inw_v
    mid_xz = 0.5 * (Vector((pa.x, 0.0, pa.z)) + Vector((pb.x, 0.0, pb.z)))
    ym_r = 0.5 * (ya_r + yb_r)
    ym_d = 0.5 * (ya_d + yb_d)

    # Zware zwarte stalen bolderkast/console: op potdekselhoogte tegen de verschansing gelast (exact foto 4!)
    mb.oriented_box(
        Vector((mid_xz.x, ym_r - 0.06, mid_xz.z)) - inw_v * 0.025,
        ax * 0.40, Vector((0.0, 0.065, 0.0)), inw_v * 0.13, "zwart"
    )
    # Ondersteunende steunkast direct tegen de verschansing (loopt omlaag naar het dek, strak op de rand)
    mb.oriented_box(
        Vector((mid_xz.x, 0.5 * (ym_d + ym_r - 0.05), mid_xz.z)) - inw_v * 0.055,
        ax * 0.36, Vector((0.0, 0.5 * (ym_r - ym_d) + 0.02, 0.0)), inw_v * 0.095, "zwart"
    )

    for p_b, y_d, y_r in ((pa, ya_d, ya_r), (pb, yb_d, yb_r)):
        # Dikke verticale zwarte bolderpaal vanaf het dek tot ~24 cm BOVEN de reling/rand (foto 4 & 13!)
        y_top = y_r + 0.24
        mb.cyl(Vector((p_b.x, y_d - 0.03, p_b.z)), Vector((p_b.x, y_top, p_b.z)), 0.094, 0.090, "zwart", 18)
        # Vlakke felgele bovenkant (exact foto 4 & 5!)
        mb.cyl(Vector((p_b.x, y_top, p_b.z)), Vector((p_b.x, y_top + 0.014, p_b.z)), 0.089, 0.089, "geel", 18)
        # Dwars-kruispen door de bolder (langs de boegrand, net boven het potdeksel)
        pin_y = y_r + 0.14
        mb.cyl(Vector((p_b.x, pin_y, p_b.z)) - ax * 0.135, Vector((p_b.x, pin_y, p_b.z)) + ax * 0.135, 0.017, 0.017, "zwart", 8)

    if with_rope:
        # Grijze/hennep landvast om beide stuurboord-bolders op randhoogte + losse tros op het dek direct naast de achterste bolder (foto 4 & 5!)
        for p_b, y_r in ((pa, ya_r), (pb, yb_r)):
            for k in range(3):
                mb.torus_ring(Vector((p_b.x, y_r + 0.04 + 0.042 * k, p_b.z)), Vector((0, 1, 0)), 0.112, 0.020, "touw", 18, 8)
        coil_c = Vector((pa.x, ya_d, pa.z)) + inw_v * 0.34
        for k in range(3):
            mb.torus_ring(Vector((coil_c.x, ya_d + 0.028 + 0.032 * k, coil_c.z)), Vector((0, 1, 0)), 0.175 - 0.014 * k, 0.017, "touw", 18, 8)


def add_spoked_wheel(mb: MeshBuilder, center: Vector, axis_normal: Vector, R: float, rim_r: float,
                     n_spokes: int, rim_mat: str, spoke_mat: str):
    """Klassiek gietijzeren lierwiel met gebogen gele S-spaken (exact voordekfoto 3 & 5!)."""
    n = axis_normal.normalized()
    ref = Vector((0.0, 1.0, 0.0)) if abs(n.y) < 0.9 else Vector((1.0, 0.0, 0.0))
    u = n.cross(ref).normalized()
    v = n.cross(u).normalized()
    mb.torus_ring(center, n, R, rim_r, rim_mat, 30, 12)
    mb.cyl(center - n * (rim_r * 1.4), center + n * (rim_r * 1.4), R * 0.16, R * 0.16, spoke_mat, 14)
    for k in range(n_spokes):
        a0 = 2.0 * math.pi * k / n_spokes
        # Gebogen S-spaak in 3 segmenten (foto 3!)
        pts = [
            center,
            center + (u * math.cos(a0 + 0.35) + v * math.sin(a0 + 0.35)) * (R * 0.42),
            center + (u * math.cos(a0 + 0.15) + v * math.sin(a0 + 0.15)) * (R * 0.74),
            center + (u * math.cos(a0) + v * math.sin(a0)) * (R * 0.96),
        ]
        for s_i in range(len(pts) - 1):
            mb.cyl(pts[s_i], pts[s_i + 1], rim_r * 0.68, rim_r * 0.58, spoke_mat, 8)


def build_deck_equipment(mats, col, root):
    mb = MeshBuilder("Uitrusting", mats)

    # ---- HOUTEN MAST IN DE MASTKOKER TEGEN HET VOORSCHOT (x = 7.12, foto 1, 5 & 12!) ----
    mx = ROEF_X1 + 0.13   # 7.13 m: staat exact in de mastkoker tegen het crème voorschot!
    mtop = 7.90
    y_mbase = dek_y(s_van(mx))
    # Vierkante mastvoet in de koker met gladde overgang naar de ronde houten mast (foto 1!)
    mb.box(mx - 0.082, mx + 0.082, y_mbase + 0.02, ROEF_TOP + 0.14, -0.082, 0.082, "binnen")
    mb.cyl(Vector((mx, ROEF_TOP + 0.12, 0.0)), Vector((mx, ROEF_TOP + 0.30, 0.0)), 0.095, 0.088, "binnen", 16)
    mb.cyl(Vector((mx, ROEF_TOP + 0.28, 0.0)), Vector((mx, mtop, 0.0)), 0.088, 0.050, "bruin", 16)
    mb.cyl(Vector((mx, mtop, 0.0)), Vector((mx, mtop + 0.09, 0.0)), 0.058, 0.024, "messing", 12)
    # Ra / dwarsstang bovenin + stagen
    mb.cyl(Vector((mx, 7.05, -0.66)), Vector((mx, 7.05, 0.66)), 0.018, 0.018, "wit", 8)
    for zij in (-1.0, 1.0):
        voet = Vector((6.30, 2.00, zij * 1.70))
        mb.cyl(Vector((mx, 7.75, 0.0)), Vector((mx, 7.05, zij * 0.66)), 0.006, 0.006, "rvs", 6)
        mb.cyl(Vector((mx, 7.05, zij * 0.66)), voet, 0.006, 0.006, "rvs", 6)
    mb.cyl(Vector((mx, 7.75, 0.0)), Vector((12.22, reling(0.99) + 0.05, 0.0)), 0.007, 0.007, "rvs", 6)
    # Toplicht aan de voorkant van de mast (foto 12: één strak toplicht ~2/3 hoogte)
    ly = 6.05
    mb.box(mx + 0.05, mx + 0.27, ly - 0.10, ly - 0.08, -0.09, 0.09, "staal")
    mb.cyl(Vector((mx + 0.17, ly - 0.08, 0.0)), Vector((mx + 0.17, ly + 0.10, 0.0)), 0.072, 0.072, "licht_wit", 14)
    mb.cyl(Vector((mx + 0.17, ly + 0.10, 0.0)), Vector((mx + 0.17, ly + 0.16, 0.0)), 0.090, 0.030, "staal", 14)

    # ---- VOORDEK: 1 PAAR ZWARE DUBBELE BOLDERS PER KANT HELEMAAL OP DE RAND MET GELE KOPPEN (voordekfoto 2, 4, 5 & 13!) ----
    add_foredeck_bollard(mb, 9.65, -1.0, with_rope=False)   # bakboord op de rand
    add_foredeck_bollard(mb, 9.65, 1.0, with_rope=True)     # stuurboord op de rand (met landvast, foto 4 & 5!)

    # Kleine vlakke metalen dekdop (water/vulopening) tussen mast en middenluik (voordekfoto 1 & 2!)
    y_dop = dek_y(s_van(7.72))
    mb.cyl(Vector((7.72, y_dop, -0.22)), Vector((7.72, y_dop + 0.012, -0.22)), 0.075, 0.072, "zink", 14)

    # ---- 3 LAGE DONKERBRUINE VLAKKE STALEN LUIKEN (voordekfoto 1, 2, 3, 4, 5!) ----
    # 1. Centraal vierkant voorluik (laag profiel ~10 cm hoog, roestvrijstalen handgreepjes op de hoeken!)
    yl_c = dek_y(s_van(8.75))
    mb.box(8.22, 9.26, yl_c - 0.05, yl_c + 0.055, -0.52, 0.52, "zwart")
    mb.box(8.18, 9.30, yl_c + 0.055, yl_c + 0.105, -0.56, 0.56, "bruin", bevel=0.008)
    # Kleine RVS handgreepjes langs de rand van het middenluik (foto 2 & 5!)
    for hx_g in (8.20, 9.28):
        for hz_g in (-0.34, 0.34):
            mb.cyl(Vector((hx_g, yl_c + 0.08, hz_g - 0.05)), Vector((hx_g, yl_c + 0.08, hz_g + 0.05)), 0.009, 0.009, "rvs", 6)

    # 2 & 3. Twee lage bruine zijluiken VERDER NAAR VOREN, strak links en rechts van de ankerlier en gedraaid met de boegrand (foto 3, 4, 5!)
    for zij_l in (-1.0, 1.0):
        hc_x, hc_z = 11.28, zij_l * 1.06
        ang_h = math.radians(24.0)
        # Lokale assen: ax loopt schuin vooruit langs de boegrand, az loopt naar buiten richting de verschansing
        ax_h = Vector((math.cos(ang_h), 0.15, -zij_l * math.sin(ang_h))).normalized()
        az_h = Vector((math.sin(ang_h), 0.0, zij_l * math.cos(ang_h))).normalized()
        ay_h = az_h.cross(ax_h).normalized()
        if ay_h.y < 0.0:
            ay_h = -ay_h
        yl_s = dek_y(s_van(hc_x))
        c_s = Vector((hc_x, yl_s, hc_z))
        # Donkere stalen ondercoaming + vlak bruin stalen luikdeksel (~8 cm hoog, volgt de zeeg!)
        mb.oriented_box(c_s + ay_h * 0.005, ax_h * 0.33, ay_h * 0.042, az_h * 0.285, "zwart")
        mb.oriented_box(c_s + ay_h * 0.058, ax_h * 0.35, ay_h * 0.025, az_h * 0.31, "bruin")

    # ---- ANKERLIER VERDER NAAR VOREN IN DE BOEG (EXACT VOORDEKFOTO 2, 3, 5 & 13!!) ----
    # Zwarte stalen traanplaat-omranding / verzonken bak loopt voorin door tot tegen de gekromde boeg (x = 11.00..12.22)
    xw = 11.68
    yw = dek_y(s_van(xw))
    mb.box(11.02, 12.22, yw - 0.05, yw + 0.015, -0.56, 0.50, "staal")
    mb.box(11.00, 11.04, yw - 0.03, yw + 0.026, -0.56, 0.50, "zwart")
    mb.box(11.00, 12.22, yw - 0.03, yw + 0.026, 0.47, 0.51, "zwart")
    mb.box(11.00, 12.22, yw - 0.03, yw + 0.026, -0.58, -0.54, "zwart")

    # 1. Grote ronde donkerbruine tandwielkast-kap aan BAKBOORD (links op foto 3!) + afgeronde bovenkap
    mb.cyl(Vector((xw + 0.02, yw + 0.32, -0.44)), Vector((xw + 0.02, yw + 0.32, -0.24)), 0.34, 0.34, "bruin", 24)
    # Afgeronde bruine bovenkap over het voorste deel van de lier (foto 3!)
    mb.cyl(Vector((xw + 0.24, yw + 0.48, -0.38)), Vector((xw + 0.24, yw + 0.48, 0.08)), 0.21, 0.21, "bruin", 20)
    mb.box(xw + 0.02, xw + 0.42, yw + 0.02, yw + 0.48, -0.38, 0.08, "bruin", bevel=0.01)
    # Verticale stalen zijplaat aan stuurboord (draagt het grote wiel, foto 3!)
    mb.box(xw - 0.18, xw + 0.32, yw + 0.01, yw + 0.58, 0.05, 0.10, "bruin")

    # 2. Centrale kettingschijf (nestenschijf) & trommel tussen tandwielkast en groot wiel (foto 3!)
    mb.cyl(Vector((xw + 0.05, yw + 0.32, -0.25)), Vector((xw + 0.05, yw + 0.32, 0.14)), 0.16, 0.16, "staal", 20)
    mb.cyl(Vector((xw + 0.05, yw + 0.32, -0.14)), Vector((xw + 0.05, yw + 0.32, -0.05)), 0.21, 0.21, "staal", 20)
    mb.cyl(Vector((xw + 0.05, yw + 0.32, -0.02)), Vector((xw + 0.05, yw + 0.32, 0.05)), 0.20, 0.20, "staal", 20)
    # Bruine bolle kettingpijp-kap op het dek + kettingschakels erin (foto 3 onderin!)
    mb.cyl(Vector((xw - 0.18, yw + 0.01, -0.18)), Vector((xw - 0.18, yw + 0.16, -0.18)), 0.13, 0.09, "bruin", 16)
    mb.cyl(Vector((xw - 0.14, yw + 0.12, -0.18)), Vector((xw + 0.02, yw + 0.30, -0.12)), 0.026, 0.026, "staal", 8)
    # Kettingstopper-stang met ketting naar achter op de grondplaat (foto 3 linksonder!)
    mb.beam(Vector((xw - 0.44, yw + 0.04, -0.26)), Vector((xw - 0.20, yw + 0.08, -0.26)), 0.045, 0.045, "bruin")

    # 3. GROTE ICONISCHE HANDWIEL AAN STUURBOORD (bruine velg, 5 gebogen GELE S-spaken, lange bruine slinger — foto 3 & 13!)
    big_wheel_c = Vector((xw + 0.12, yw + 0.56, 0.16))
    add_spoked_wheel(mb, big_wheel_c, Vector((0.0, 0.0, 1.0)), R=0.41, rim_r=0.036,
                     n_spokes=5, rim_mat="bruin", spoke_mat="geel")
    # Zware dwarsbeugel over de naaf + uitstekende bruine slinger-handgreep naar SB (foto 3 rechts!)
    mb.beam(big_wheel_c + Vector((-0.18, -0.08, 0.04)), big_wheel_c + Vector((0.18, 0.08, 0.04)), 0.036, 0.045, "bruin")
    mb.cyl(big_wheel_c + Vector((-0.14, -0.36, 0.02)), big_wheel_c + Vector((-0.14, -0.36, 0.38)), 0.024, 0.022, "bruin", 10)

    # 4. KLEINER SCHUIN HANDWIELTJE OP DE REM/KOPPELING AAN ACHTER-BAKBOORD (ruim vrij van de kap — foto 3 & 5!)
    rem_base = Vector((xw - 0.42, yw + 0.04, -0.20))
    rem_top = Vector((xw - 0.28, yw + 0.62, -0.20))
    mb.cyl(rem_base, rem_top, 0.022, 0.020, "bruin", 10)
    mb.beam(rem_base + Vector((0.0, 0.02, -0.04)), Vector((xw - 0.32, yw + 0.28, -0.20)), 0.025, 0.045, "bruin")
    add_spoked_wheel(mb, rem_top, Vector((-0.24, 0.97, 0.0)), R=0.140, rim_r=0.020,
                     n_spokes=4, rim_mat="bruin", spoke_mat="geel")

    # 5. Losse stalen rem-/bedieningsstang liggend naast de lier op de traanplaat (leuk echt detail uit foto 3!)
    mb.cyl(Vector((xw - 0.62, yw + 0.04, 0.28)), Vector((xw + 0.42, yw + 0.04, 0.18)), 0.022, 0.022, "staal", 10)

    # ---- TWEE AUTHENTIEKE TOUWFENDERS LANGS HET VOORSCHIP (foto 12, vrij van het schuifluik!) ----
    for zij in (-1.0, 1.0):
        for wx in (2.80, 4.55):
            s = s_van(wx)
            r_p = rand_pt(s, 0.0, zij)
            top_p = Vector((wx, r_p.y - 0.14, r_p.z + zij * 0.11))
            mb.cyl(top_p, top_p + Vector((0.03, -0.78, 0.0)), 0.072, 0.068, "touw", 12)
            mb.cyl(Vector((wx, r_p.y + 0.04, r_p.z - zij * 0.06)), top_p + Vector((0.0, 0.02, 0.0)), 0.015, 0.015, "touw", 8)

    return mb.finalize(col, parent=root)


# ---------------------------------------------------------------------------
# 8. SCHEEPSNAMEN & ENI-NUMMER (3D gebogen tekst — foto 4, 5, 6, 9, 10, 12, 13!)
# ---------------------------------------------------------------------------
def build_lettering(mats, col, root):
    # 1. Gele "AVONTUUR" op beide boegen (volgt exact de gladde bolle kromming van de boeg!)
    for zij in (-1.0, 1.0):
        tag = "SB" if zij > 0.0 else "BB"
        x_center = 8.65

        def map_bow(u: float, vv: float, w: float, _zij=zij) -> Vector:
            gx = x_center + u * _zij
            s = s_van(gx)
            y_mid = 0.5 * (reling(s) - 0.07 + lijn(s))
            gy = y_mid + vv
            n = huid_n_xy(gx, gy, _zij)
            return huid_pt_xy(gx, gy, _zij) + n * (0.014 + w)

        build_curved_text(f"Naam_AVONTUUR_{tag}", "AVONTUUR", 0.30, 0.014,
                          mats["geel"], col, root, map_bow)

    # 2. Witte "02304822" op beide zijkanten van de rode stuurhut-onderbouw (foto 4, 6, 8, 12!)
    for zij in (-1.0, 1.0):
        tag = "SB" if zij > 0.0 else "BB"

        def map_eni(u: float, vv: float, w: float, _zij=zij) -> Vector:
            gx = -5.66 + u * _zij
            gy = 1.15 + vv
            gz = _zij * (HUT_B + 0.010 + w)
            return Vector((gx, gy, gz))

        build_curved_text(f"ENI_02304822_{tag}", "02304822", 0.130, 0.010,
                          mats["wit"], col, root, map_eni)

    # 3. Donkere "Avontuur" & "Rotterdam" op de ronde achterkant van de achterroef (foto 5 & 9!)
    for line_idx, (txt, y_line, sz) in enumerate((("Avontuur", 1.91, 0.165), ("Rotterdam", 1.70, 0.135))):
        def map_stern_txt(u: float, vv: float, w: float, _yl=y_line) -> Vector:
            gz = u
            f_z = clamp(abs(gz) / 1.66, 0.0, 0.96)
            f_x = (1.0 - (f_z ** (1.0 / 0.42))) ** (1.0 / 5.5) if f_z < 0.999 else 0.0
            gx = lerp(ACHTER_X1, ACHTER_X0, clamp(f_x, 0.0, 1.0))
            n_out = Vector((-1.0, 0.0, gz * 0.45)).normalized()
            return Vector((gx, _yl + vv, gz)) + n_out * (0.015 + w)

        build_curved_text(f"Achter_Naam_{line_idx}", txt, sz, 0.010,
                          mats["tekst_donker"], col, root, map_stern_txt)


# ---------------------------------------------------------------------------
# Render-hulpfunctie (inclusief clay-boegcontrole vanuit exact de gebruikershoek!)
# ---------------------------------------------------------------------------
def render_inspection_views(out_dir: str):
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 1024
    scene.render.resolution_y = 576
    if hasattr(scene.eevee, "taa_render_samples"):
        scene.eevee.taa_render_samples = 16
    scene.render.image_settings.file_format = "PNG"

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.38, 0.50, 0.68, 1.0)
        bg.inputs["Strength"].default_value = 0.85

    def add_light(name, energy, loc, rot):
        ldata = bpy.data.lights.new(name=name, type="SUN")
        ldata.energy = energy
        lobj = bpy.data.objects.new(name, ldata)
        scene.collection.objects.link(lobj)
        lobj.location = loc
        lobj.rotation_euler = rot

    add_light("SunKey", 3.5, (10, -15, 20), (math.radians(52), 0, math.radians(32)))
    add_light("SunFill", 1.8, (-10, 15, 10), (math.radians(65), 0, math.radians(-140)))
    add_light("UnderFill", 1.7, (0, 0, -15), (math.radians(150), math.radians(15), 0))

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    views = [
        ("01_companionway_side",     (5.45, 1.85, 5.6),    (5.45, 1.65, 1.5),   42.0),  # close-up klapdeurtjes + schuifluik (match foto 3)
        ("02_companionway_overhead", (6.9, 5.6, 4.2),      (5.2, 1.85, 0.4),    34.0),  # bovenaanzicht schuifluik + rails (match foto 2)
        ("03_companionway_3q",       (3.0, 2.35, 9.2),     (5.8, 1.55, 0.5),    38.0),  # schuin voor-stuurboord (match foto 1)
        ("04_side_starboard",        (-0.3, 1.8, 33.5),    (-0.3, 1.1, 0.0),    42.0),  # volledig zijaanzicht stuurboord
        ("05_side_port",             (-0.3, 1.8, -33.5),   (-0.3, 1.1, 0.0),    42.0),  # volledig zijaanzicht bakboord
        ("06_top_aft_3q",            (-19.5, 11.5, 5.0),   (-2.5, 1.8, 0.0),    36.0),  # hoog achteraanzicht daken (beige roefdak + RVS stuurhutdak)
    ]

    for vname, eye_g, tgt_g, lens in views:
        cam_data.lens = lens
        eye = to_bl(*eye_g)
        tgt = to_bl(*tgt_g)
        cam_obj.location = eye
        cam_obj.rotation_euler = (tgt - eye).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out_dir, f"{vname}.png")
        bpy.ops.render.render(write_still=True)


# ---------------------------------------------------------------------------
# Hoofdfunctie
# ---------------------------------------------------------------------------
def main():
    script_dir = os.path.dirname(os.path.abspath(__file__))
    project_root = os.path.dirname(script_dir)
    blend_out = os.path.join(project_root, "tools", "bron", "Avontuur.blend")
    glb_out = os.path.join(project_root, "assets", "schepen", "avontuur.glb")
    os.makedirs(os.path.dirname(blend_out), exist_ok=True)
    os.makedirs(os.path.dirname(glb_out), exist_ok=True)

    render_dir = None
    if "--" in sys.argv:
        extra = sys.argv[sys.argv.index("--") + 1:]
        for i, arg in enumerate(extra):
            if arg == "--render" and i + 1 < len(extra):
                render_dir = extra[i + 1]

    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    col_ship = bpy.data.collections.new("Avontuur")
    scene.collection.children.link(col_ship)
    col_hull = bpy.data.collections.new("Romp_En_Aandrijving")
    col_super = bpy.data.collections.new("Opbouw")
    col_hut = bpy.data.collections.new("Stuurhut")
    col_equip = bpy.data.collections.new("Uitrusting_En_Tekst")
    for c in (col_hull, col_super, col_hut, col_equip):
        col_ship.children.link(c)

    mats = create_materials()
    root = bpy.data.objects.new("AvontuurModel", None)
    col_ship.objects.link(root)

    build_hull(mats, col_hull, root)
    build_propeller(mats, col_hull, root)
    build_rudder(mats, col_hull, root)
    build_roef(mats, col_super, root)
    build_achterroef(mats, col_super, root)
    build_stuurhut(mats, col_hut, root)
    build_deck_equipment(mats, col_equip, root)
    build_lettering(mats, col_equip, root)

    tot_v = sum(len(o.data.vertices) for o in bpy.data.objects if o.type == "MESH")
    tot_f = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH")
    print(f"Avontuur v3 gebouwd: {len(bpy.data.objects)} objecten, {tot_v} vertices, {tot_f} vlakken")

    bpy.ops.wm.save_as_mainfile(filepath=blend_out)
    print(f"Opgeslagen: {blend_out}")

    bpy.ops.export_scene.gltf(
        filepath=glb_out,
        export_format="GLB",
        export_yup=True,
        export_apply=False,
        export_normals=True,
        export_texcoords=True,
        export_materials="EXPORT",
    )
    print(f"Geëxporteerd: {glb_out} ({os.path.getsize(glb_out) / 1024:.1f} KiB)")

    if render_dir:
        render_inspection_views(render_dir)


if __name__ == "__main__":
    main()
