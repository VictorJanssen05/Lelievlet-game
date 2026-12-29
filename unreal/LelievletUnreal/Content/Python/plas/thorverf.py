"""De buitenkant van de Thor: lak met wat gebruikssporen, antislipverf op dek en kuipvloer, zwart onder water en een stootrand van touw.

motorverf.py vraagt thorstof() per vak; None betekent dat het vak de gewone stof van de motorboten krijgt (beslag, hout, lampen).
Het model en de plaatjes komen uit gereedschap/thor.py. P is de plek op de boot in meters, met z omhoog.
"""
import unreal

from .basis import MP, mel, zeg
from .bootverf import F1, F2, F3, RUIS, bootfoto, golfjes, lees, plek
from .inlezen import KLAAR, plaatje
from .materialen import bewaar, getal, hlsl, knoop, nieuw_materiaal, vast
from .ondergrond import instellen

REEKS = "M_deel_thor1_"      # hoger maken als de code hieronder verandert: een deelbouw houdt wat er al is (plas/deel.py)
ZWART = (0.0012, 0.0015, 0.0021)      # hetzelfde als onder de vletten
WATERLIJN = 0.169      # m, hier gaat de rode lak over in zwart
DEK = (-3.35, -1.41, 7.30, 2.82)      # begin en maat in m van Bron/thor_dek.png
BIES = 0.048      # m, gladde strook langs de rand van het dek
# lak: kleur (lineair), ruwheid (None: een blanke laag, altijd even glad), vegen, vuil boven de waterlijn
LAK = {"rood": ((0.107, 0.0033, 0.0065), None, 0.45, 1.0),
       "beige": ((0.7305, 0.4910, 0.2086), 0.30, 0.30, 0.0),
       "wit": ((0.72, 0.70, 0.62), 0.26, 0.20, 0.0)}
DEKVERF = {"dek": (0.70, 0.655, 0.50), "vloer": (0.2159, 0.2016, 0.1620)}
VAKKEN = {"lak_58": "rood", "mat_51": "beige", "mat_56": "wit", "antislip_48": "dek", "antislip_59": "vloer", "mat_57": "onder", "thor_touw": "touw"}

VEEG = "float veeg = smoothstep(0.52, 0.95, s.n(float3(P.x * 7.0, P.y * 7.0, P.z * 0.5))) * s.n(P * 1.3);\n"
# stof en opgedroogde druppels blijven liggen op wat plat is
STOF = "float stof = smoothstep(0.75, 0.97, N.z) * (0.35 + 0.65 * s.n(P * 2.7) * s.n(P * 11.0) * 2.0);\n"
LAK_KLEUR = (RUIS + VEEG + STOF +
             "float3 k = Kleur * lerp(0.90, 1.05, s.n(P * 2.1)) * lerp(0.97, 1.02, s.n(P * 19.0));\n"
             "k *= lerp(1.0, float3(0.66, 0.60, 0.52), veeg * %.2f);\n"
             "k = lerp(k, k * 0.80 + float3(0.012, 0.011, 0.009), saturate(stof) * 0.5);\n"
             "float hoog = P.z - %.3f, aan = %.1f * smoothstep(0.20, 0.0, hoog + 0.10 * s.n(P * 6.0)) * step(0.0, hoog);\n"
             "aan *= 1.0 - step(-3.25, P.x) * step(P.x, 0.0) * step(abs(P.y), 1.12);\n"      # niet op de banken in de kuip
             "return lerp(k, float3(0.050, 0.043, 0.026), aan * (0.25 + 0.45 * s.n(P * float3(9.0, 9.0, 3.0))));")      # aanslag van algen en vuil net boven het water
DEK_KLEUR = (RUIS + "float ver = length(W - C) * 0.01, dicht = saturate(1.6 - ver * 0.16);\n"
             "float korrel = lerp(0.35, max(A.r, B.r * 0.8), dicht), pluk = lerp(A.g, B.g, 0.5), vlek = s.n(P * 1.9) * 0.6 + s.n(P * 6.3) * 0.4;\n"
             "float3 ruw = Kleur * lerp(0.74, 1.10, korrel) * lerp(0.80, 1.10, pluk) * lerp(0.82, 1.08, vlek);\n"
             "ruw = lerp(ruw, ruw * float3(0.70, 0.66, 0.58), smoothstep(0.45, 0.80, s.n(P * 3.3 + 7.0)) * (1.0 - korrel) * 0.7);\n"      # vuil blijft tussen de korrels zitten
             "return lerp(ruw, Kleur * 1.04 * lerp(0.95, 1.02, vlek), Bies);")
TOUW = ("float ver = length(W - C) * 0.01, dicht = saturate(1.5 - ver * 0.13), garen = step(8.5, U.y);\n"
        "float fase = 6.2831853 * lerp(14.0 * U.y + 9.0 * U.x, 260.0 * U.x, garen);\n")
TOUW_KLEUR = (RUIS + TOUW +
              "float3 k = lerp(float3(0.165, 0.082, 0.034), float3(0.23, 0.155, 0.080), garen);\n"
              "float vezel = 0.55 * s.n(float3(U.x * 34.0, U.y * 150.0 + U.x * 96.0, 1.0)) + 0.45 * s.n(float3(U.x * 110.0, U.y * 420.0 + U.x * 270.0, 5.0));\n"
              "k *= lerp(1.0, (0.88 + 0.17 * sin(fase)) * lerp(0.42, 1.62, vezel), dicht);\n"
              "k *= lerp(0.72, 1.22, s.n(P * 2.3)) * lerp(0.85, 1.12, s.n(P * 13.0));\n"
              "k = lerp(k, dot(k, float3(0.3, 0.6, 0.1)) * float3(1.35, 1.22, 1.02), 0.25 * saturate(N.z));\n"      # bovenop verbleekt door de zon
              "return k * lerp(0.22, 1.0, smoothstep(0.0, 0.75, D.x));")      # donker in de groeven


def _nieuw(naam, wereld=True):
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("tangent_space_normal", not wereld)
    vast(getal(m, 0.0, 800), "", MP.MP_METALLIC)
    return m, ("P", plek(m), "")


def _normaal(m):
    return ("N", knoop(m, unreal.MaterialExpressionVertexNormalWS, -1500, 1300), "")


def _afstand(m):
    return [("W", knoop(m, unreal.MaterialExpressionWorldPosition, -1500, 1500), ""), ("C", knoop(m, unreal.MaterialExpressionCameraPositionWS, -1500, 1600), "")]


def _tint(m, rgb):
    return ("Kleur", knoop(m, unreal.MaterialExpressionConstant3Vector, -900, 100, constant=unreal.LinearColor(*rgb, 1.0)), "")


def _lak(naam, soort):
    rgb, ruw, veeg, vuil = LAK[soort]
    m, p = _nieuw(naam)
    if ruw is None:
        m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_CLEAR_COAT)
    n = _normaal(m)
    vast(hlsl(m, LAK_KLEUR % (veeg, WATERLIJN, vuil), [p, n, _tint(m, rgb)], F3, 0), "", MP.MP_BASE_COLOR)
    code = RUIS + STOF + "return saturate(%.3f + 0.14 * s.n(P * 6.0) * s.n(P * 1.7) + 0.30 * saturate(stof));" % (ruw or 0.34)
    vast(hlsl(m, code, [p, n], F1, 500), "", MP.MP_ROUGHNESS)
    vast(golfjes(m, p[1]), "", MP.MP_NORMAL)
    return bewaar(m)


def _dekverf(naam, soort):
    """Verf met zand erin: twee lagen van dezelfde tegel, gedraaid en op een andere maat, zodat je de herhaling niet ziet."""
    m, p = _nieuw(naam)
    een = hlsl(m, "return P.xy / 0.5;", [p], F2, 0)
    twee = hlsl(m, "return float2(0.8 * P.x - 0.6 * P.y, 0.6 * P.x + 0.8 * P.y) / 0.71 + 0.37;", [p], F2, 300)
    a, b = (lees(m, bootfoto("antislip", "ruw"), uv, "ruw", 200 + 300 * i) for i, uv in enumerate((een, twee)))
    na, nb = (lees(m, bootfoto("antislip", "normaal"), uv, "normaal", 800 + 300 * i) for i, uv in enumerate((een, twee)))
    if soort == "dek":
        kaart = instellen(plaatje("thor_dek"), unreal.TextureCompressionSettings.TC_MASKS, False)
        uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1500, 0)
        rand = lees(m, kaart, hlsl(m, "return (U - float2(%.3f, %.3f)) / float2(%.3f, %.3f);" % DEK, [("U", uv0, "")], F2, 1400), "ruw", 1400)
        bies = hlsl(m, "return 1.0 - smoothstep(%.4f, %.4f, R * 0.255);" % (BIES - 0.003, BIES + 0.003), [("R", rand, "R")], F1, 1400)
    else:
        bies = getal(m, 0.0, 1400)
    vast(hlsl(m, DEK_KLEUR, [p, _tint(m, DEKVERF[soort]), ("A", a, "RGB"), ("B", b, "RGB"), ("Bies", bies, ""), *_afstand(m)], F3, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(m, "return lerp(lerp(0.94, 0.74, A.r) + 0.05 * (B.b - 0.5), 0.34, Bies);", [("A", a, "RGB"), ("B", b, "RGB"), ("Bies", bies, "")], F1, 500), "", MP.MP_ROUGHNESS)
    code = ("float2 a = A.xy / max(A.z, 0.3), b = B.xy / max(B.z, 0.3);\n"      # de tweede laag terugdraaien
            "return -(1.0 - Bies) * float3(a + 0.8 * float2(0.8 * b.x + 0.6 * b.y, 0.8 * b.y - 0.6 * b.x), 0.0);")
    g = hlsl(m, code, [("A", na, "RGB"), ("B", nb, "RGB"), ("Bies", bies, "")], F3, 1100)
    helling = knoop(m, unreal.MaterialExpressionTransform, -500, 1100, transform_source_type=unreal.MaterialVectorCoordTransformSource.TRANSFORMSOURCE_LOCAL,
                    transform_type=unreal.MaterialVectorCoordTransform.TRANSFORM_WORLD)
    if not any(mel.connect_material_expressions(g, "", helling, pin) for pin in ("", "Input")):
        zeg("LET OP: korrels van de antislipverf niet verbonden")
    vast(hlsl(m, "return normalize(N - G + N * dot(N, G));", [_normaal(m), ("G", helling, "")], F3, 1200), "", MP.MP_NORMAL)
    return bewaar(m)


def _onder(naam):
    """Zwarte antifouling: dof, met een vage grijze waas van opgedroogd water."""
    m, p = _nieuw(naam)
    vast(hlsl(m, RUIS + "return float3(%.4f, %.4f, %.4f) * lerp(0.8, 2.6, s.n(P * 2.3) * s.n(P * 9.0));" % ZWART, [p], F3, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(m, RUIS + "return 0.46 + 0.16 * s.n(P * 5.0);", [p], F1, 500), "", MP.MP_ROUGHNESS)
    vast(golfjes(m, p[1]), "", MP.MP_NORMAL)
    return bewaar(m)


def _touw(naam):
    """Bruin geslagen touw. uv 0: meters langs de streng en keren rond (vanaf 9 de takeling); uv 1: van diep in de groef (0) tot buitenop (1)."""
    m, p = _nieuw(naam, wereld=False)
    u, d = (knoop(m, unreal.MaterialExpressionTextureCoordinate, -1500, 200 * i, coordinate_index=i) for i in (0, 1))
    vaste = [("U", u, ""), *_afstand(m)]
    vast(hlsl(m, TOUW_KLEUR, [p, _normaal(m), ("D", d, ""), *vaste], F3, 0), "", MP.MP_BASE_COLOR)
    vast(getal(m, 0.92, 500), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.25, 600), "", MP.MP_SPECULAR)
    vast(hlsl(m, "return lerp(0.35, 1.0, smoothstep(0.0, 0.7, D.x));", [("D", d, "")], F1, 700), "", MP.MP_AMBIENT_OCCLUSION)
    code = TOUW + "return normalize(float3(-lerp(float2(0.05, 0.30), float2(0.8, 0.0), garen) * cos(fase) * dicht, 1.0));"
    vast(hlsl(m, code, vaste, F3, 1100), "", MP.MP_NORMAL)
    return bewaar(m)


def thorstof(vak):
    """Het materiaal voor dit vak van de Thor, of None voor de gewone stof van de motorboten."""
    soort = VAKKEN.get(vak)
    if not soort:
        return None
    naam = REEKS + soort
    if not KLAAR.get(naam):
        KLAAR[naam] = (_lak(naam, soort) if soort in LAK else _dekverf(naam, soort) if soort in DEKVERF else {"onder": _onder, "touw": _touw}[soort](naam))
    return KLAAR[naam]
