"""De grond langs de vaarroute en in Harderhaven: gras, bosgrond, asfalt, klinkers, tegels en schelpen volgens de gemeentekaart.

De kaarten komen uit gereedschap/grond/kaartgrond.py, de foto's zijn die van de Kralingse Plas (ondergrond.py). Een materiaal voor alles; elk vak van
de route krijgt een eigen variant met zijn kaart. Eerst het onderdeel "kaartgrond", daarna de modellen (verf_grond).
"""
import unreal

from .basis import MAP, MP, eal, mel, zeg
from .inlezen import plaatje, slots
from .materialen import bewaar, getal, hlsl, knoop, vast, ververs_materiaal
from .ondergrond import F1, F2, F3, RUIS, foto, instellen, monster, plek

NAAM = "M_kaartgrond"
VAK, VAK_X = 250.0, 50.0                              # m, zoals in route.gd
# noordwesthoek en maat van de tint (m): zie x0, z0 in gereedschap/grond/soortkaart.py
TINT = {"route": (-5950.0, -1000.0, 4750.0, 4250.0), "harderhaven": (-1200.0, -1200.0, 2400.0, 2400.0)}
MAAT = {"gras": 2.0, "bos": 2.3, "asfalt": 4.0, "klinkers": 2.4, "stoep": 1.8, "schelpen": 3.0}      # m per foto
RELIEF = ("gras", "asfalt", "klinkers", "stoep")      # de rest gebruikt dat van het gras: scheelt foto's lezen

WEEG = ("float2 p = P.xz;\n"
        "float r = s.n(p * 0.9) * 0.5 + s.n(p * 3.7) * 0.3 + s.n(p * 11.0) * 0.2 - 0.5;\n"      # grillige randen aan het gras
        "float2 q = (p - V.xy) / V.z;\n"
        "float3 m = all(abs(q - 0.5) < 0.5) ? M : float3(1, 0, 0);\n"      # buiten de kaart is alles gras
        "float g = smoothstep(0.38, 0.62, m.r + r * 0.4), b = smoothstep(0.38, 0.62, m.g + r * 0.5), h = m.b * 3.0;\n"
        "h = floor(h) + smoothstep(0.42, 0.58, frac(h));\n"      # twee soorten verharding lopen niet in elkaar over
        "float4 w = saturate(float4(1.0 - h, 1.0 - abs(h - 1.0), 1.0 - abs(h - 2.0), h - 2.0));\n")      # asfalt, klinkers, tegels, schelpen


def kaart(m, naam, tex, uv, y):
    k = knoop(m, unreal.MaterialExpressionTextureSampleParameter2D, -900, y, texture=tex, parameter_name=naam,
              sampler_type=unreal.MaterialSamplerType.SAMPLERTYPE_MASKS, sampler_source=unreal.SamplerSourceMode.SSM_CLAMP_WORLD_GROUP_SETTINGS)
    if not mel.connect_material_expressions(uv, "", k, "UVs") and not mel.connect_material_expressions(uv, "", k, "Coordinates"):
        zeg("LET OP: plek van kaart %s niet verbonden" % naam)
    return k


def plaat(naam, eind):
    return instellen(plaatje("kaartgrond/" + naam, eind), unreal.TextureCompressionSettings.TC_MASKS, False)


def kaartgrond(assen):
    m = ververs_materiaal(NAAM)
    m.set_editor_property("used_with_nanite", True)
    p = plek(m, assen)
    vak = knoop(m, unreal.MaterialExpressionVectorParameter, -1800, 300, parameter_name="Vak", default_value=unreal.LinearColor(-1200.0, -1200.0, 2400.0, 0.0))
    tvak = knoop(m, unreal.MaterialExpressionVectorParameter, -1800, 500, parameter_name="Tintvak", default_value=unreal.LinearColor(-1200.0, -1200.0, 2400.0, 0.0))
    thoog = knoop(m, unreal.MaterialExpressionScalarParameter, -1800, 700, parameter_name="Tinthoog", default_value=2400.0)
    masker = kaart(m, "Soort", plaat("harderhaven_soort", ".png"), hlsl(m, "return (P.xz - V.xy) / V.z;", [("P", p, ""), ("V", vak, "")], F2, 100), 0)
    tint = kaart(m, "Tint", plaat("harderhaven_tint", ".jpg"), hlsl(m, "return (P.xz - V.xy) / float2(V.z, W);", [("P", p, ""), ("V", tvak, ""), ("W", thoog, "")], F2, 300), 200)
    plaat("route_tint", ".jpg")
    kl, no = [], []
    for i, (naam, maat) in enumerate(MAAT.items()):
        uv = hlsl(m, "return P.xz / %.2f;" % maat, [("P", p, "")], F2, 400 + 300 * i)
        kl.append((naam[0].upper() + naam[1] + "k", monster(m, foto(naam, "kleur"), uv, "kleur", 400 + 300 * i), "RGB"))
        if naam in RELIEF:
            no.append((naam[0].upper() + naam[1] + "n", monster(m, foto(naam, "normaal"), uv, "normaal", 550 + 300 * i), "RGB"))
    vaste = [("P", p, ""), ("V", vak, ""), ("M", masker, "RGB")]
    code = RUIS + WEEG + (
        "float3 t = pow(max(T, 0.05) * 2.0, 1.6);\n"      # de tint komt van een foto, de sommen hier zijn met echt licht
        "float vlek = lerp(0.84, 1.14, s.n(p * 0.45) * 0.5 + s.n(p * 0.11) * 0.5);\n"
        "float vuil = smoothstep(0.42, 0.72, s.n(p * 0.17) * 0.55 + s.n(p * 1.3) * 0.30 + s.n(p * 6.1) * 0.15);\n"      # op een erf van schelpen of zand: vegen aarde en natte plekken
        "float3 sc = lerp(Sck * 0.92, Bok * 1.15, vuil * 0.6);\n"
        "float3 k = (Ask * w.x + Klk * w.y + Stk * w.z + sc * w.w) * vlek;\n"
        "k = lerp(k, Bok * lerp(0.8, 1.2, s.n(p * 0.6)), b);\n"
        "k = lerp(k, Grk * lerp(0.78, 1.16, s.n(p * 0.23) * 0.6 + s.n(p * 0.05) * 0.4), g);\n"
        "return k * t;")
    vast(hlsl(m, code, vaste + kl + [("T", tint, "RGB")], F3, 0), "", MP.MP_BASE_COLOR)
    code = RUIS + WEEG + "return normalize(lerp(Asn * w.x + Kln * w.y + Stn * w.z + Grn * w.w, Grn, max(g, b)));"
    vast(hlsl(m, code, vaste + no, F3, 400), "", MP.MP_NORMAL)
    vast(hlsl(m, RUIS + WEEG + "return lerp(0.78, 0.92, max(g, b));", vaste, F1, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.35, 900), "", MP.MP_SPECULAR)
    bewaar(m)


def _variant(naam, vak, gebied, soort=None, tint=None):
    pad = MAP + "/materialen/" + naam
    v = eal.load_asset(pad) if eal.does_asset_exist(pad) else unreal.AssetToolsHelpers.get_asset_tools().create_asset(
        naam, MAP + "/materialen", unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    mel.set_material_instance_parent(v, eal.load_asset(MAP + "/materialen/" + NAAM))
    mel.set_material_instance_vector_parameter_value(v, "Vak", unreal.LinearColor(*vak, 0.0))
    mel.set_material_instance_vector_parameter_value(v, "Tintvak", unreal.LinearColor(*(tint or TINT[gebied])[:3], 0.0))
    mel.set_material_instance_scalar_parameter_value(v, "Tinthoog", (tint or TINT[gebied])[3])
    mel.set_material_instance_texture_parameter_value(v, "Tint", eal.load_asset(MAP + "/plaatjes/%s_tint" % gebied))
    if soort:
        mel.set_material_instance_texture_parameter_value(v, "Soort", soort)
    eal.save_loaded_asset(v)
    return v


def verf_grond(m):
    """De luchtfoto op een model vervangen door echte grond. Doet niets bij een model zonder luchtfoto."""
    klaar = {}
    for i, n in enumerate(slots(m)):
        if n.startswith("luchtfoto_"):
            if n not in klaar:
                a, b = (int(q) for q in n.split("_")[1:3])
                klaar[n] = _variant("MI_" + n, ((a - 100) * VAK + VAK_X, (b - 100) * VAK, VAK), "route", plaat("route_%d_%d_soort" % (a, b), ".png"))
        elif n.startswith("verre_grond") and "grond_ver" in m.get_name():      # Harderhaven: overal de tint van de westrand van de kaart, die is neutraal
            klaar[n] = _variant("MI_verre_grond_harderhaven", (1.0e6, 1.0e6, 1.0), "harderhaven", tint=(1.0e6, -5.5e6, 1.0e7, 1.0e7))
        elif n.startswith("verre_grond"):
            klaar[n] = _variant("MI_verre_grond", (1.0e6, 1.0e6, 1.0), "route")      # ver van elke kaart: gewoon gras
        elif n.startswith("grond"):
            klaar[n] = _variant("MI_grond_harderhaven", TINT["harderhaven"][:3], "harderhaven", eal.load_asset(MAP + "/plaatjes/harderhaven_soort"))
        else:
            continue
        m.set_material(i, klaar[n])
    if klaar:
        zeg("%d stukken echte grond" % len(klaar))
