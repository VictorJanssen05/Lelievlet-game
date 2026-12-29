"""De buitenkant van de motorboten (RIB, Baldur, Thor, Avontuur, Whaly, Animal) en van wat er afgemeerd ligt.

Kleur, ruwheid en metaal blijven die van het model: die koos Victor. motorverf() kiest er per vak een stof bij die echt aanvoelt:
gladde lak met een blanke laag, doffe verf, kunststof, rubber, antislip, metaal of hout. Een vak zonder regel in _stof houdt zijn eigen stof.
Er zijn maar drie materialen, M_deel_lak, M_deel_mat en M_deel_huid (de Avontuur); elk vak krijgt daarvan een variant met eigen getallen. Dat scheelt veel shaders.
De Thor heeft voor zijn verf en touw eigen stoffen: thorverf.py.
"""
import json
import os

import unreal

from .basis import BRON, MAP, MP, eal, mel, zeg
from .bootverf import F1, F3, RUIS, bootverf, golfjes, plek
from .inlezen import KLAAR, slots
from .materialen import bewaar, getal, hlsl, knoop, nieuw_materiaal, vast
from .stella import SCHIP, sleper
from .thorverf import thorstof

REEKS = "M_deel1_"      # hoger maken als de code van de twee materialen verandert: een deelbouw houdt wat er al is (plas/deel.py)
GETALLEN = {"lak": {"Ruw": 0.3, "Golf": 1.0, "Streep": 0.0, "Grens": 9.0},
            "mat": {"Ruw": 0.5, "Metaal": 0.0, "Korrel": 0.3, "Maat": 400.0, "Kras": 0.0, "Streep": 0.0}}
GETALLEN["huid"] = GETALLEN["mat"]      # de verf van de Avontuur: als mat, maar egaal van kleur
# hout van de Avontuur, herkend aan de kleur in het model
HOUT = {(0.254, 0.089, 0.026): "binnenhout", (0.509, 0.287, 0.105): "eik", (0.233, 0.119, 0.047): "loopplank"}
FEL = 0.75      # lichter dan dit kaatst verf in het echt ook niet; Victor vond het beeld te fel
ONDERWATER = (0.0012, 0.0015, 0.0021)
TWEEKLEUR = {"baldur_": ((0.479, 0.0040, 0.0027), 0.5581)}      # lak met een plaatje: kleur, en v op het model waar het zwart begint
ZWART_ALU, ALU = 0.2, 1.25      # donkerder dan dit is het geverfd; blank aluminium kaatst als metaal minder terug dan als verf, dus lichter

# waarde van de ruis en zijn helling in een keer
HELLING = ("struct S { float h(float3 p) { return frac(sin(dot(p, float3(127.1, 311.7, 74.7))) * 43758.5453); }\n"
           "float4 g(float3 p) { float3 i = floor(p), f = frac(p), u = f * f * (3.0 - 2.0 * f), d = 6.0 * f * (1.0 - f); float2 e = float2(1, 0);\n"
           "float a = h(i), b = h(i + e.xyy), c = h(i + e.yxy), k = h(i + e.xxy), l = h(i + e.yyx), m = h(i + e.xyx), n = h(i + e.yxx), o = h(i + 1.0);\n"
           "float x0 = lerp(a, b, u.x), x1 = lerp(c, k, u.x), x2 = lerp(l, m, u.x), x3 = lerp(n, o, u.x), y0 = lerp(x0, x1, u.y), y1 = lerp(x2, x3, u.y);\n"
           "return float4(d.x * lerp(lerp(b - a, k - c, u.y), lerp(m - l, o - n, u.y), u.z), d.y * lerp(x1 - x0, x3 - x2, u.z), d.z * (y1 - y0), lerp(y0, y1, u.z)); } } s;\n")
# vegen die van boven naar beneden lopen, zoals onder een spuigat
STREPEN = "float veeg = smoothstep(0.55, 0.95, s.n(float3(P.x * 5.0, P.z * 0.45, P.y * 5.0))) * s.n(P * 1.3);\nk *= lerp(1.0, float3(0.62, 0.56, 0.50), veeg * Streep);\n"


def _param(m, naam, waarde, y):
    if isinstance(waarde, tuple):
        return (naam, knoop(m, unreal.MaterialExpressionVectorParameter, -900, y, parameter_name=naam, default_value=unreal.LinearColor(*waarde, 1.0)), "")
    return (naam, knoop(m, unreal.MaterialExpressionScalarParameter, -900, y, parameter_name=naam, default_value=waarde), "")


def _nieuw(naam, soort, **anders):
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("tangent_space_normal", False)
    p = plek(m)
    return m, p, {g: _param(m, g, w, 1500 + 80 * i) for i, (g, w) in enumerate({**GETALLEN[soort], **anders}.items())}


def _lak():
    m, p, g = _nieuw(REEKS + "lak", "lak")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_CLEAR_COAT)
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1500, 0)
    code = (RUIS + "float3 k = Kleur * lerp(0.92, 1.05, s.n(P * 3.1));\n" + STREPEN
            + "return lerp(k, float3(%.4f, %.4f, %.4f), smoothstep(Grens - 0.0007, Grens + 0.0007, U.y));" % ONDERWATER)
    vast(hlsl(m, code, [("P", p, ""), ("U", uv0, ""), _param(m, "Kleur", (0.1, 0.1, 0.1), 100), g["Streep"], g["Grens"]], F3, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(m, RUIS + "return saturate(Ruw + 0.12 * s.n(P * 6.0) * s.n(P * 1.7));", [("P", p, ""), g["Ruw"]], F1, 500), "", MP.MP_ROUGHNESS)
    n = knoop(m, unreal.MaterialExpressionVertexNormalWS, -500, 1300)
    vast(hlsl(m, "return normalize(lerp(N, G, Golf));", [("N", n, ""), ("G", golfjes(m, p), ""), g["Golf"]], F3, 1300), "", MP.MP_NORMAL)
    return bewaar(m)


def _korrel(m, p, g):
    """Kleine bobbels: ze vervagen met de afstand, want onder een beeldpunt groot gaan ze flikkeren."""
    hier = knoop(m, unreal.MaterialExpressionWorldPosition, -1500, 1150)
    oog = knoop(m, unreal.MaterialExpressionCameraPositionWS, -1500, 1250)
    code = HELLING + "float ver = length(W - C) * 0.01;\nreturn Korrel * saturate(1.5 - ver * Maat * 0.0006) * (s.g(P * Maat).xyz + 0.5 * s.g(P * Maat * 0.43).xyz);"
    bobbel = hlsl(m, code, [("P", p, ""), ("W", hier, ""), ("C", oog, ""), g["Korrel"], g["Maat"]], F3, 1100)
    helling = knoop(m, unreal.MaterialExpressionTransform, -500, 1100, transform_source_type=unreal.MaterialVectorCoordTransformSource.TRANSFORMSOURCE_LOCAL,
                    transform_type=unreal.MaterialVectorCoordTransform.TRANSFORM_WORLD)
    if not any(mel.connect_material_expressions(bobbel, "", helling, pin) for pin in ("", "Input")):
        zeg("LET OP: korrel van de motorboten niet verbonden")
    n = knoop(m, unreal.MaterialExpressionVertexNormalWS, -500, 1200)
    return hlsl(m, "return normalize(N - G + N * dot(N, G));", [("N", n, ""), ("G", helling, "")], F3, 1200)


def _mat(naam=REEKS + "mat", plaat=None, egaal=False, **anders):
    """Alles zonder blanke laag. Met plaat komt de kleur daarvandaan (het doek van de RIB, met zijn opdruk). egaal: bijna geen vlekken in kleur en glans."""
    m, p, g = _nieuw(naam, "mat", **anders)
    if plaat:
        kleur = ("Kleur", knoop(m, unreal.MaterialExpressionTextureSample, -900, 100, texture=plaat), "RGB")
    else:
        kleur = _param(m, "Kleur", (0.1, 0.1, 0.1), 100)
    code = RUIS + "float3 k = Kleur * lerp(%.3f, %.3f, s.n(P * 3.1)) * lerp(0.94, 1.03, s.n(P * 41.0));\n" % ((0.985, 1.01) if egaal else (0.88, 1.06)) + STREPEN + "return k;"
    vast(hlsl(m, code, [("P", p, ""), kleur, g["Streep"]], F3, 0), "", MP.MP_BASE_COLOR)
    # vingers en opgedroogd water; op aluminium ook krassen in de lengte
    code = RUIS + "float kras = s.n(P * float3(3.0, 170.0, 170.0)) - 0.5;\nreturn saturate(Ruw * lerp(%.3f, %.3f, s.n(P * 9.0) * s.n(P * 2.3) * 1.6) + Kras * kras);" % ((0.97, 1.04) if egaal else (0.86, 1.22))
    vast(hlsl(m, code, [("P", p, ""), g["Ruw"], g["Kras"]], F1, 500), "", MP.MP_ROUGHNESS)
    vast(g["Metaal"][1], "", MP.MP_METALLIC)
    vast(_korrel(m, p, g), "", MP.MP_NORMAL)
    vast(getal(m, 0.5, 700), "", MP.MP_SPECULAR)
    return bewaar(m)


def _eens(naam, maak):
    if not KLAAR.get(naam):
        KLAAR[naam] = maak()
    return KLAAR[naam]


def _variant(soort, kleur, **getallen):
    """Een variant van een van de twee materialen. De naam zegt welke getallen erin zitten, dus gelijke vakken delen er een."""
    getallen = {**GETALLEN[soort], **getallen}
    naam = REEKS + soort + "_" + "_".join("%d" % round(q * 1000) for q in (*kleur, *getallen.values()))

    def maak():
        ouder = _eens(REEKS + soort, {"lak": _lak, "mat": _mat, "huid": lambda: _mat(REEKS + "huid", egaal=True)}[soort])
        if eal.does_asset_exist(MAP + "/materialen/" + naam):
            eal.delete_asset(MAP + "/materialen/" + naam)
        v = unreal.AssetToolsHelpers.get_asset_tools().create_asset(naam, MAP + "/materialen", unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
        mel.set_material_instance_parent(v, ouder)
        mel.set_material_instance_vector_parameter_value(v, "Kleur", unreal.LinearColor(*kleur, 1.0))
        for g, w in getallen.items():
            mel.set_material_instance_scalar_parameter_value(v, g, w)
        eal.save_loaded_asset(v)
        return v
    return _eens(naam, maak)


def _keus(vak, stof, bestand):
    """Welke stof hoort bij dit vak: ("hout", naam), ("lak" of "mat", kleur, getallen), of None voor wat zo blijft."""
    q = stof.get("pbrMetallicRoughness", {})
    kleur, ruw, metaal = tuple(q.get("baseColorFactor", (1.0, 1.0, 1.0))[:3]), q.get("roughnessFactor", 1.0), q.get("metallicFactor", 1.0)
    schip = bestand.startswith("avontuur_")      # glad geverfd staal: deuken en vegen leken op de lange zijkant op schaduwbobbels (Victor, 2026-12-29)
    if metaal < 0.3 and max(kleur) > FEL:
        kleur = tuple(k * FEL / max(kleur) for k in kleur)
    for begin, hout in (("doft_", "doft"), ("vlonder_", "vlonder"), ("oregon_pine_", "oregon")):
        if vak.startswith(begin):
            return "hout", hout
    for tint, hout in HOUT.items():
        if schip and all(abs(a - b) < 0.004 for a, b in zip(kleur, tint)):
            return "hout", hout
    if vak.startswith("lak_"):
        for begin, (rgb, grens) in TWEEKLEUR.items():
            if bestand.startswith(begin):
                return "lak", rgb, {"Grens": grens}
        return None
    if "baseColorTexture" in q or stof.get("alphaMode", "OPAQUE") != "OPAQUE" or stof.get("emissiveFactor") or vak.startswith(("lijn_", "naam", "stella")):
        return None      # namen, glas, lampjes en touw
    if ruw < 0.21 and metaal < 0.5:
        return None      # ruiten en boordlichten
    if vak.startswith("alu_") and metaal > 0.0:
        blank = max(kleur) > ZWART_ALU
        return "mat", tuple(min(k * (ALU if blank else 1.0), 0.8) for k in kleur), {"Ruw": min(ruw, 0.46), "Metaal": 0.8, "Korrel": 0.05, "Maat": 60.0, "Kras": 0.22}
    if metaal >= 0.3:
        return "mat", kleur, {"Ruw": ruw * 0.8, "Metaal": min(metaal + 0.1, 1.0), "Korrel": 0.03, "Maat": 90.0, "Kras": 0.10}
    if vak.startswith("kunststof_"):      # gegoten kunststof: een beetje als sinaasappelschil, met lichte krassen
        return "mat", kleur, {"Ruw": ruw, "Korrel": 0.10, "Maat": 260.0, "Kras": 0.10}
    if vak.startswith("antislip_") or ruw >= 0.7:      # antislip, rubber, doek van kussens, ankerlijn, zwart onder water
        return "mat", kleur, {"Ruw": ruw, "Korrel": 0.30 if vak.startswith("antislip_") else 0.14, "Maat": 420.0}
    if ruw <= 0.38:
        return "lak", kleur, {"Ruw": ruw, "Golf": 0.5 if schip else 1.0}
    if schip and not bestand.endswith("_kussens"):
        return "huid", kleur, {"Ruw": ruw * 0.78 if ruw <= 0.46 else ruw, "Korrel": 0.03, "Maat": 300.0}
    if ruw <= 0.46 and not bestand.endswith("_kussens"):      # halfglans: de blanke laag is altijd even glad, dus dat gaat zonder
        return "mat", kleur, {"Ruw": ruw * 0.78, "Korrel": 0.06, "Maat": 7.0}
    return "mat", kleur, {"Ruw": ruw, "Korrel": 0.07, "Maat": 300.0}


def _doek_rib(bestand):
    platen = [a for a in (eal.load_asset(p) for p in eal.list_assets(MAP + "/" + bestand, recursive=True)) if isinstance(a, unreal.Texture2D)]
    if len(platen) != 1:
        raise RuntimeError("%s: %d plaatjes in plaats van 1" % (bestand, len(platen)))
    return _mat("M_doek_rib", platen[0], Ruw=0.46, Korrel=0.09, Maat=700.0)


def motorverf(m, bestand):
    """Geef dit model onze stoffen; bestand is de naam zonder map, zoals "thor_romp"."""
    if bestand.endswith(("_touw", "_glas")):
        return
    paden = [os.path.join(BRON, map_, bestand + ".glb") for map_ in ("", "harderhaven")]
    with open(next(p for p in paden if os.path.exists(p)), "rb") as f:
        lengte = int.from_bytes(f.read(20)[12:16], "little")
        stoffen = {x["name"]: x for x in json.loads(f.read(lengte))["materials"]}
    if SCHIP in slots(m):      # de sleper van Stella Maris ligt in haven_boten
        sleper(m)
    raak = []
    for i, vak in enumerate(slots(m)):
        if vak == "rib_doek":
            m.set_material(i, _doek_rib(bestand))
        elif bestand.startswith("thor_") and thorstof(vak):
            m.set_material(i, thorstof(vak))
        elif vak in stoffen:
            keus = _keus(vak, stoffen[vak], bestand)
            if not keus:
                continue
            m.set_material(i, bootverf(keus[1]) if keus[0] == "hout" else _variant(keus[0], keus[1], **keus[2]))
        raak.append(vak)
    zeg("%s: %d van %d vakken in de lak" % (bestand, len(raak), len(slots(m))))
