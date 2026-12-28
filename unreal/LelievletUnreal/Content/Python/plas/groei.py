"""Riet, gras, bloemen, varens en gazon: de modellen met hun materiaal. Waar ze staan, bepaalt het spel zelf (Source/LelievletUnreal/VletGroei.cpp)."""
import os
import re

import unreal

from .basis import MAP, MP, PROJECT, eal, mel, zeg
from .inlezen import KLAAR, bewaar_als, mesh, nanite, plaatje
from .kaartgrond import TINT, kaart
from .kaartgrond import plaat as kaartplaat
from .materialen import VLAAG, bewaar, getal, hlsl, kleur, knoop, vast, ververs_materiaal, windknoop
from .ondergrond import RUIS, instellen, plek

KORT = ("kort", "kort_b", "kort_c")      # gemaaid gras: drie verschillende pollen door elkaar
LOS = (*KORT, "gazon")      # elke spriet een eigen kleur, uit gereedschap/grond/gras.py
STRUIKEN = ("hazelaar", "vlier")      # dezelfde modellen als in het bos (neerzetten.py)
# hoogte van een gewone plant (m) en hoe ver de top meegaat met de wind (m); de rest is een kruid
MATEN = {"riet": (2.0, 0.16), "gras": (0.6, 0.12), "paars": (0.8, 0.10), "geel": (0.5, 0.08), "wit": (0.5, 0.08), "lelie": (0.1, 0.0),
         "gazon": (0.09, 0.006), "madelief": (0.09, 0.006), "weide": (0.8, 0.045), **{k: (0.8, 0.012) for k in KORT}}
KRUID = (0.7, 0.07)
# gras krijgt op de plas de kleur van de grond waar het op staat; het getal is zijn eigen kleur (gereedschap/export/groei.gd), die valt dan weg
GRAS = {"gras": (0.170, 0.285, 0.055), "gazon": (0.074, 0.111, 0.025), "madelief": (0.125, 0.172, 0.042), "weide": (0.074, 0.111, 0.025), **{k: (0.074, 0.111, 0.025) for k in KORT}}
GROND = "float3(0.074, 0.111, 0.025)"      # gemiddelde van ondergrond/gras_kleur.jpg


# Bloemen: groene stelen, een geel hart en bloemblaadjes in hun eigen kleur. D = welk deel van de plant (gereedschap/grond/bloemen.py).
BLOEM = {"paars": (0.300, 0.075, 0.270), "wit": (0.660, 0.660, 0.610), "geel": (0.720, 0.500, 0.025)}
BLOEM_CODE = ("float3 k = D < 0.25 ? float3(0.070, 0.125, 0.035) * lerp(0.45, 1.15, smoothstep(0.0, 0.6, H)) : D < 0.75 ? float3(0.600, 0.380, 0.030) : float3(%.3f, %.3f, %.3f);\n"
              "return k * lerp(float3(0.82, 0.86, 0.80), float3(1.16, 1.10, 1.18), R);")


def soorten():
    with open(os.path.join(PROJECT, "..", "zeilkern", "wal", "groei.cpp"), encoding="utf-8") as f:
        return re.findall(r'"(\w+)"', re.search(r"GROEI_NAAM\[GROEI_SOORTEN\] = \{(.*?)\};", f.read(), re.S).group(1))


def planten(naam, assen):
    """Een plant: model en materiaal. Elke plant is een eigen onderdeel (plant_riet, plant_gras, ...), want samen vragen ze te veel geheugen."""
    if naam in STRUIKEN:
        bewaar_als(KLAAR["boom_" + naam], "groei_" + naam)
        return
    m = mesh("groei_" + naam)
    eigen = naam in MATEN      # kleuren uit het palet, geen foto met doorzichtige randen
    if naam in ("weide", "riet", *LOS) or naam in BLOEM:      # geen plaatje in het model: het materiaal weet de kleur
        plaat = None
    elif eigen:
        plaat = [a for a in (eal.load_asset(p) for p in eal.list_assets(MAP + "/groei_" + naam, recursive=True)) if isinstance(a, unreal.Texture2D)][0]
    else:
        plaat = plaatje("groei_" + naam)
    m.set_material(0, _materiaal("M_groei_" + naam, plaat, not eigen, *MATEN.get(naam, KRUID), assen))
    nanite(m, True, True)
    bewaar_als(m, "groei_" + naam)
    zeg("plant staat klaar: " + naam)


def buig_code(hoog, zwaai, assen):
    """Buigen in de wind, en bij de rand van het zicht in de grond zakken in plaats van opeens verdwijnen. H = hoogte in de plant, 0 tot 1."""
    return ("float2 p = P.xy * 0.01;\n"
            "float weg = smoothstep(Ver * 0.78, Ver, distance(P.xy, C.xy) * 0.01);\n"
            + VLAAG +
            "float tril = 0.25 * sin(T * 4.2 + p.x * 5.0 + p.y * 3.0);\n"
            "float duw = (0.35 + vlaag + tril) * %.3f * W.z * H * H;\n"
            "float3 d = float3(W.x * duw, -0.3 * duw - weg * H * %.2f, W.y * duw);\n"
            "return %s;" % (zwaai, hoog * 1.4, assen.hlsl_naar_unreal("d")))


KLEUR_CODE = ("float3 k = K * lerp(float3(0.80, 0.86, 0.75), float3(1.22, 1.10, 1.20), R);\n"      # elke plant net een andere kleur
              "return k * lerp(0.50, 1.0, smoothstep(0.0, 0.55, H + 0.55 * Plat));")                # onderin is het donker

# Riet: grijsgroen zoals in de zomer, met bruine pluimen; hier en daar gele halmen van vorig jaar. D = welk deel van de plant (gereedschap/grond/riet.py).
RIET_CODE = ("float3 oud = float3(0.235, 0.190, 0.085);\n"
             "float3 halm = D < 0.25 ? lerp(float3(0.150, 0.165, 0.060), oud, 0.3) : D < 0.75 ? float3(0.095, 0.158, 0.046) : float3(0.165, 0.118, 0.078);\n"
             "if (D < 0.75) halm = lerp(halm, oud, step(frac(R * 5.17), 0.12) * 0.8);\n"
             "halm *= lerp(float3(0.82, 0.86, 0.80), float3(1.20, 1.12, 1.15), R);\n"
             "return halm * lerp(0.62, 1.0, smoothstep(0.0, 0.55, H));")

# Gras: onderaan de kleur van de grond (zelfde sommen als zacht() in ondergrond.py), naar de punt lichter, en golven als er een vlaag overheen trekt.
GRAS_CODE = (RUIS + "float2 p = P.xy * 0.01;\n" + VLAAG +
             "float3 tint = 1.0 + (Tint - 0.5) * 1.3;\n"
             "if (Kaart > 1.5) tint = pow(max(Tint, 0.05) * 2.0, 1.6);\n"                       # Harderhaven en de vaarroute: zoals in kaartgrond.py
             "if (S.x < -1200.0) tint = pow(max(Route, 0.05) * 2.0, 1.6);\n"
             "float3 grond = %s * tint * lerp(0.85, 1.12, s.n(S.xz * 0.23));\n"
             "float3 k = lerp(K, K / float3(%.3f, %.3f, %.3f) * grond, saturate(Kaart)) * lerp(0.80, 1.25, R) * lerp((float3)1.0, float3(1.30, 1.08, 0.85), frac(R * 7.31) * 0.6);\n"      # hier en daar een gele pol
             "return k * lerp(float3(0.62, 0.66, 0.60), float3(1.95, 1.75, 1.40), saturate(H * 1.6)) * lerp(0.92, 1.0 + 0.12 * W.z, vlaag * H);")


def gras_kleur(m, soort, k, toeval, h, assen):
    """Kaart is 1 op de plas en 2 in Harderhaven, met een andere Tint (Source/VletGroei.cpp zet ze); 0 houdt de kleur van het model."""
    s = plek(m, assen)
    uv = hlsl(m, "return (S.xz + 1200.0) / 2400.0;", [("S", s, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT2, 1500)
    tint = kaart(m, "Tint", instellen(plaatje("ondergrond_tint"), unreal.TextureCompressionSettings.TC_MASKS, False), uv, 1500)
    x0, z0, breed, hoog = TINT["route"]
    ruv = hlsl(m, "return (S.xz - float2(%.1f, %.1f)) / float2(%.1f, %.1f);" % (x0, z0, breed, hoog), [("S", s, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT2, 1600)
    route = kaart(m, "Route", kaartplaat("route_tint", ".jpg"), ruv, 1600)
    invoer = [("K", k[0], k[1]), ("R", toeval, ""), ("H", h, ""), ("Tint", tint, "RGB"), ("Route", route, "RGB"), ("S", s, ""), ("P", knoop(m, unreal.MaterialExpressionWorldPosition, -1200, 1700), ""),
              ("W", windknoop(m, 1800), "RGBA"),
              ("Kaart", knoop(m, unreal.MaterialExpressionScalarParameter, -1200, 1900, parameter_name="Kaart", default_value=0.0), "")]
    return hlsl(m, GRAS_CODE % ((GROND,) + GRAS[soort]), invoer, unreal.CustomMaterialOutputType.CMOT_FLOAT3, 0)


def deel_kleur(m, code, uv, toeval, h):
    deel = knoop(m, unreal.MaterialExpressionComponentMask, -1000, 500, r=False, g=True, b=False, a=False)
    mel.connect_material_expressions(uv, "", deel, "")
    return hlsl(m, code, [("R", toeval, ""), ("H", h, ""), ("D", deel, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 0)


def _materiaal(naam, plaat, masker, hoog, zwaai, assen):
    m = ververs_materiaal(naam)      # de waterkant en het haventerrein gebruiken het ook
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_TWO_SIDED_FOLIAGE)
    m.set_editor_property("two_sided", True)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("used_with_instanced_static_meshes", True)
    soort = naam[len("M_groei_"):]
    t = knoop(m, unreal.MaterialExpressionTextureSample, -1200, 0, texture=plaat) if plaat else kleur(m, *GRAS.get(soort, (0.0, 0.0, 0.0)))
    uv = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1200, 300, coordinate_index=1 if plaat else 0)
    h = knoop(m, unreal.MaterialExpressionComponentMask, -1000, 300, r=True, g=False, b=False, a=False)
    mel.connect_material_expressions(uv, "", h, "")
    toeval = knoop(m, unreal.MaterialExpressionPerInstanceRandom, -1200, 400)
    if soort in LOS:      # een kleur per pol geeft vlekken
        toeval = hlsl(m, "return lerp(U.y, R, 0.2);", [("U", uv, ""), ("R", toeval, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT1, 420)
    plat = getal(m, 1.0 if hoog < 0.2 else 0.0, 450)      # een waterlelie heeft geen donkere voet
    code = RIET_CODE if soort == "riet" else BLOEM_CODE % BLOEM[soort] if soort in BLOEM else ""
    k = gras_kleur(m, soort, (t, "RGB" if plaat else ""), toeval, h, assen) if soort in GRAS else deel_kleur(m, code, uv, toeval, h) if code else hlsl(m, KLEUR_CODE, [("K", t, "RGB"), ("R", toeval, ""), ("H", h, ""), ("Plat", plat, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 0)
    vast(k, "", MP.MP_BASE_COLOR)
    door = knoop(m, unreal.MaterialExpressionMultiply, -300, 600)
    mel.connect_material_expressions(k, "", door, "A")
    mel.connect_material_expressions(kleur(m, 0.7, 0.75, 0.38, 700), "", door, "B")
    vast(door, "", MP.MP_SUBSURFACE_COLOR)
    vast(getal(m, 0.8, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.12, 900), "", MP.MP_SPECULAR)
    if soort in ("weide", *LOS):      # naar boven gericht, ook de achterkant van een spriet: even licht als de grond
        m.set_editor_property("tangent_space_normal", False)
        vast(knoop(m, unreal.MaterialExpressionConstant3Vector, -300, 1400, constant=unreal.LinearColor(0.0, 0.0, 1.0, 1.0)), "", MP.MP_NORMAL)
    if soort == "riet":      # voor meer dan de helft naar boven gericht: een rechte halm in de schaduw van een huis was bijna zwart
        m.set_editor_property("tangent_space_normal", False)
        eigen = knoop(m, unreal.MaterialExpressionVertexNormalWS, -600, 1400)
        vast(hlsl(m, "return normalize(lerp(N, float3(0.0, 0.0, 1.0), 0.6));", [("N", eigen, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 1400), "", MP.MP_NORMAL)
    if masker:
        m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
        m.set_editor_property("opacity_mask_clip_value", 0.4)
        vast(t, "A", MP.MP_OPACITY_MASK)
    plek = knoop(m, unreal.MaterialExpressionWorldPosition, -1200, 1000,
                 world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    cam = knoop(m, unreal.MaterialExpressionCameraPositionWS, -1200, 1100)
    tijd = knoop(m, unreal.MaterialExpressionTime, -1200, 1200)
    ver = knoop(m, unreal.MaterialExpressionScalarParameter, -1200, 1300, parameter_name="Ver", default_value=100.0)
    vast(hlsl(m, buig_code(hoog, zwaai, assen), [("P", plek, ""), ("C", cam, ""), ("T", tijd, ""), ("H", h, ""), ("Ver", ver, ""), ("W", windknoop(m, 1400), "RGBA")],
              unreal.CustomMaterialOutputType.CMOT_FLOAT3, 1000), "", MP.MP_WORLD_POSITION_OFFSET)
    return bewaar(m)
