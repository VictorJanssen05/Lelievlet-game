"""Het terrein van Maasgroep 18 en Stella Maris: tegels en gras op de grond, en de kade, hekken, bootjes en banken uit gereedschap/haventerrein.

Hout en beton krijgen dezelfde stoffen als de sluizen (sluis.py), met een natte rand op de hoogte van de plas.
"""
import json
import os
import random

import unreal

from .basis import BRON, MAP, MP, eal, probeer, zeg
from .inlezen import bewaar_als, importeer, mesh, nanite, slots
from .materialen import bewaar, hlsl, vast
from .neerzetten import _soorten, groep, schaduw_vast, zet_model
from .ondergrond import F1, F2, F3, RUIS, foto, monster, nieuw, plek
from .sluis import bekleed
from .waterkant import vast_materiaal

# d = haaks op de kade, a = langs de kade, in m (gereedschap/haventerrein/terreinplek.py)
NAAR = "float2 w = P.xz - float2(-566.59985, -68.39957);\nfloat2 q = float2(dot(w, float2(0.91063378, 0.41321437)), dot(w, float2(-0.41321437, 0.91063378)));\n"
# waar gras ligt, zoals afstand() in scripts/world/terrein/terrein_groen.gd: positief is in het gras
VELD = (RUIS + NAAR +
        "struct V { float4 m; float vak(float2 q, float x0, float x1, float a0, float a1) { return min(min(q.x - x0, x1 - q.x), min(q.y - a0, a1 - q.y)); } } v;\n"
        "float ran = 13.15 + max(-32.6 - q.x, 0.0) * 1.6 + max(q.x + 21.6, 0.0) * 1.2;\n"
        "float veld = min(min(q.y - ran, 28.95 - q.y), min(q.x + 33.6, -14.0 - q.x));\n"
        "veld = min(veld, -v.vak(q, -21.0, -10.0, 18.35, 22.75));\n"                                                    # de helling
        "veld = min(veld, -max(v.vak(q, -40.0, -30.7, 22.9, 30.0), v.vak(q, -31.5, -26.6, 23.85, 30.0)));\n"            # overkapping en fietsen
        "veld = max(veld, max(v.vak(q, -13.7, -1.05, 23.0, 28.95), v.vak(q, -30.0, -9.2, -8.8, 1.0)));\n"
        "float rul = s.n(q * 1.3) * 0.5 + s.n(q * 5.0) * 0.3 + s.n(q * 17.0) * 0.2 - 0.5;\n"
        "float gras = smoothstep(-0.10, 0.16, veld + rul * 0.7);\n")
KLEUR = (VELD + "float vlek = s.n(q * 0.33) * 0.6 + s.n(q * 1.1) * 0.4;\n"
         "float3 t = T * float3(0.86, 0.81, 0.73) * lerp(0.72, 1.12, vlek);\n"
         "float mos = smoothstep(0.56, 0.80, s.n(q * 0.8 + 7.0) * 0.6 + s.n(q * 6.0) * 0.4) * lerp(0.35, 0.9, smoothstep(-1.4, 0.0, veld));\n"      # groen en aarde, het meest langs het gras
         "t = lerp(t, t * float3(0.55, 0.62, 0.36), mos);\n"
         "t *= lerp(0.45, 1.0, smoothstep(0.7, 2.0, length(q - float2(-4.3, -7.8)) + rul));\n"                          # roet om de vuurplaats
         "float kaal = smoothstep(0.55, 0.78, s.n(q * 0.45 + 3.0) * 0.7 + s.n(q * 2.1) * 0.3);\n"                       # platgelopen gras
         "float3 g = G * lerp(float3(0.80, 0.95, 0.55), float3(1.05, 1.0, 0.70), s.n(q * 0.6));\n"
         "g = lerp(g, float3(0.115, 0.090, 0.058) * lerp(0.7, 1.3, rul + 0.5), kaal * 0.55);\n"
         "return lerp(t, g, gras);")
GLAD = VELD + "return lerp(R, 0.95, gras);"
BOBBEL = VELD + "return normalize(lerp(N, M, gras));"


def erf(m, assen):
    """De grond onder het terrein zit in haven_0.glb; alleen het materiaal is van hier. Langs d en a liggen de tegels recht."""
    f = nieuw("M_haventerrein_grond")
    p = plek(f, assen)
    beeld = {}
    for i, (naam, maat) in enumerate((("stoep", 1.8), ("gras", 2.0))):
        uv = hlsl(f, NAAR + "return q / %.2f;" % maat, [("P", p, "")], F2, 200 + 700 * i)
        beeld[naam] = [monster(f, foto(naam, q), uv, q, 200 + 700 * i + 200 * j) for j, q in enumerate(("kleur", "normaal", "ruw"))]
    (tk, tn, tr), (gk, gn, _) = beeld["stoep"], beeld["gras"]
    vast(hlsl(f, KLEUR, [("P", p, ""), ("T", tk, "RGB"), ("G", gk, "RGB")], F3, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(f, BOBBEL, [("P", p, ""), ("N", tn, "RGB"), ("M", gn, "RGB")], F3, 600), "", MP.MP_NORMAL)
    vast(hlsl(f, GLAD, [("P", p, ""), ("R", tr, "G")], F1, 1200), "", MP.MP_ROUGHNESS)
    bewaar(f)
    for i, n in enumerate(slots(m)):
        if n.startswith("erf_"):
            m.set_material(i, f)


def haventerrein(n, s, assen):
    """haven_0: de gebouwen en de grond. haventerrein: wat gereedschap/haventerrein erbij maakt."""
    m = mesh(n)
    if n == "haven_0":
        probeer("grond van het haventerrein", erf, m, assen)
    else:
        bekleed(m, n, assen)
        with open(os.path.join(BRON, n + ".json"), encoding="utf-8") as f:
            los = json.load(f)
        for soort in ("picknick", "bank"):
            probeer("haventerrein " + soort, _los, soort, los[soort], assen, "Haventerrein")
        probeer("struiken van het haventerrein", _soorten, los["struiken"], "Haventerrein ", s, assen)
    probeer("nanite " + n, nanite, m)
    zet_model(m, n)


def zeilschool(n, s, assen):
    """Harderhaven: hagen, tonnen, boten op de kant en banken bij de zeilschool (gereedschap/zeilschool)."""
    m = mesh(n)
    bekleed(m, "zeilschool", assen)
    with open(os.path.join(BRON, n + ".json"), encoding="utf-8") as f:
        los = json.load(f)
    for soort in ("picknick", "bank"):
        probeer("zeilschool " + soort, _los, soort, los[soort], assen, "Zeilschool")
    probeer("hagen van de zeilschool", _soorten, los["haag"], "Zeilschool ", s, assen)
    probeer("nanite " + n, nanite, m)
    zet_model(m, n)


def _los(soort, rij, assen, terrein):
    """De bank en de picknicktafel van Poly Haven (gereedschap/meubels), in een eigen map: bouwt iemand alleen de straat opnieuw, dan gaat die map weg."""
    map_ = MAP + "/%s_%s" % (terrein.lower(), soort)
    if eal.does_directory_exist(map_):
        eal.delete_directory(map_)
    m = next(a for a in importeer("straat_%s.glb" % soort, map_) if isinstance(a, unreal.StaticMesh))
    nanite(m)
    groep(terrein + " " + soort, m).add_instances([unreal.Transform(assen.punt(q[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-q[3])) for q in rij], False, True)


def sprieten(assen):
    """Gemaaid gras op het terrein. Het eigen onderdeel "terreingras", na plant_kort (te vol: een op de drie plekken is genoeg): het model en het materiaal komen daarvandaan."""
    with open(os.path.join(BRON, "haventerrein.json"), encoding="utf-8") as f:
        rijen = json.load(f)["gras"]
    rijen = random.Random(4).sample(rijen, len(rijen) // 3)
    model = bewaar_als(eal.load_asset(MAP + "/vlet/groei_kort"), "haventerrein_gras")
    model.set_material(0, vast_materiaal("kort", bij="haventerrein", kaart=0.0))
    nanite(model, True, True)
    comp = groep("Terreingras", model, unreal.HierarchicalInstancedStaticMeshComponent)
    comp.set_editor_property("world_position_offset_disable_distance", 2500)
    comp.set_cull_distances(6000, 8000)      # cm: verder weg zie je alleen de kleur van de grond
    probeer("schaduw gras haventerrein", schaduw_vast, comp)
    comp.add_instances([unreal.Transform(assen.punt(t[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[3]), unreal.Vector(t[4], t[4], t[5])) for t in rijen], False, True)
    zeg("haventerrein: %d pollen gras" % len(rijen))
