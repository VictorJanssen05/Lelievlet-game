"""De buitenkant van de vletten en schouwen: glanzende lak met een blanke laag erover, hout met echte nerf en metaal.

bekleed() vervangt de stoffen uit de modellen; de namen van de vakken blijven, want de C++-code zoekt daarop (VletVloot.cpp).
laag() geeft de losse kleur, ruwheid en normaal van een stof, zodat een ander materiaal er iets overheen kan leggen (schade, vuil).
De foto's komen uit gereedschap/bootfoto.py. Een kleur of glans veranderen: pas STOFFEN aan.
"""
import unreal

from .basis import MP, mel, zeg
from .inlezen import KLAAR, plaatje, slots
from .materialen import bewaar, hlsl, knoop, naar_lokaal, nieuw_materiaal, vast
from .ondergrond import instellen

F1, F2, F3 = (unreal.CustomMaterialOutputType.CMOT_FLOAT1, unreal.CustomMaterialOutputType.CMOT_FLOAT2, unreal.CustomMaterialOutputType.CMOT_FLOAT3)
WATERLIJN = {"rood": 0.5933, "rood_schouw": 0.5952}      # v op de modellen: boven deze lijn lak, eronder zwarte antifouling
# hout: (foto, maat van de foto in m, u en v per meter op het model, tint, ruwheid onder de lak); lak en metaal: (kleur, lineair, ruwheid)
STOFFEN = {
    "oregon": ("hout", "oregon", 1.0, (0.7, 7.0), (1.0, 1.0, 1.0), 0.9),
    "doft": ("hout", "doft", 0.5, (0.8, 7.0), (1.0, 1.0, 1.0), 0.8),
    "vlonder": ("hout", "vlonder", 1.0, (0.8, 7.0), (0.9, 0.9, 0.9), 1.1),
    "blok": ("hout", "doft", 0.3, (3.0, 18.0), (1.5, 1.6, 1.6), 0.9),
    # de Avontuur: daar is een eenheid van uv een meter; de tint brengt het hout op de kleur uit het model
    "binnenhout": ("hout", "doft", 0.5, (1.0, 1.0), (1.57, 2.4, 2.2), 0.9),
    "eik": ("hout", "oregon", 1.0, (1.0, 1.0), (1.06, 1.65, 3.1), 1.1),
    "loopplank": ("hout", "vlonder", 1.0, (1.9, 1.9), (1.44, 1.83, 2.0), 1.4),
    "rood": ("lak", (0.107, 0.0033, 0.0065), 0.30),
    "rood_schouw": ("lak", (0.107, 0.0033, 0.0065), 0.30),
    "binnen": ("lak", (0.507, 0.253, 0.073), 0.42),
    "geel": ("lak", (0.700, 0.350, 0.008), 0.34),
    "beslag": ("metaal", (0.56, 0.57, 0.58), 0.34),
}
# begin van de naam van een vak: stof; de laatste twee zijn de rand en de kap van de romp, in de kleur van de binnenkant
VAKKEN = {"oregon_pine_": "oregon", "doft_": "doft", "vlonder_": "vlonder", "blok_": "blok", "lak_": "rood",
          "casco_binnen_": "binnen", "berghout_geel_": "geel", "beslag_": "beslag"}
ROMP = {"mat_11": "binnen", "mat_12": "binnen"}

RUIS = ("struct S { float h(float3 p) { return frac(sin(dot(p, float3(127.1, 311.7, 74.7))) * 43758.5453); }\n"
        "float n(float3 p) { float3 i = floor(p), f = frac(p); f = f * f * (3.0 - 2.0 * f); float2 e = float2(1, 0);\n"
        "return lerp(lerp(lerp(h(i), h(i + e.xyy), f.x), lerp(h(i + e.yxy), h(i + e.xxy), f.x), f.y),\n"
        "lerp(lerp(h(i + e.yyx), h(i + e.xyx), f.x), lerp(h(i + e.yxx), h(i + 1.0), f.x), f.y), f.z); } } s;\n")

# hoogte van het hart van de stootrand, die gebogen langs de romp loopt; p is de plek in de assen van het spel
HART = "float hart = 0.1993 + p.x * (-0.0052 + p.x * (0.0377 + p.x * (0.0037 + p.x * 0.0012)));\n"


def bootfoto(naam, soort):
    pers = {"kleur": unreal.TextureCompressionSettings.TC_DEFAULT, "normaal": unreal.TextureCompressionSettings.TC_NORMALMAP, "ruw": unreal.TextureCompressionSettings.TC_MASKS}
    return instellen(plaatje("boot/%s_%s" % (naam, soort), ".jpg"), pers[soort], soort == "kleur")


def lees(m, tex, uv, soort, y):
    k = knoop(m, unreal.MaterialExpressionTextureSample, -900, y, texture=tex, sampler_type={
        "kleur": unreal.MaterialSamplerType.SAMPLERTYPE_COLOR, "normaal": unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL, "ruw": unreal.MaterialSamplerType.SAMPLERTYPE_MASKS}[soort])
    if not mel.connect_material_expressions(uv, "", k, "UVs") and not mel.connect_material_expressions(uv, "", k, "Coordinates"):
        zeg("LET OP: plek van de bootfoto niet verbonden")
    return k


def plek(m):
    """Plek op de boot in meters: de vlekken en golfjes varen mee."""
    return hlsl(m, "return P * 0.01;", [("P", naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -1500, 900), 900), "")], F3, 900)


def golfjes(m, p):
    """Gelakt staal is nooit helemaal vlak: de weerspiegeling golft een beetje. Geeft de normaal in de wereld."""
    code = ("float3 k1 = float3(11, 3, 5), k2 = float3(-6, 4, 13), k3 = float3(17, -9, 8), k4 = float3(4, 19, -7), k5 = float3(71, 43, -57);\n"
            "return 0.0045 * (normalize(k1) * cos(dot(k1, P)) + normalize(k2) * cos(dot(k2, P) + 1.7) + normalize(k3) * cos(dot(k3, P) + 4.1)\n"
            "+ normalize(k4) * cos(dot(k4, P) + 2.6)) + 0.0012 * normalize(k5) * cos(dot(k5, P));")
    helling = knoop(m, unreal.MaterialExpressionTransform, -500, 1100, transform_source_type=unreal.MaterialVectorCoordTransformSource.TRANSFORMSOURCE_LOCAL,
                    transform_type=unreal.MaterialVectorCoordTransform.TRANSFORM_WORLD)
    g = hlsl(m, code, [("P", p, "")], F3, 1100)
    if not any(mel.connect_material_expressions(g, "", helling, pin) for pin in ("", "Input")):
        zeg("LET OP: golfjes in de lak niet verbonden")
    n = knoop(m, unreal.MaterialExpressionVertexNormalWS, -500, 1200)
    return hlsl(m, "return normalize(N - G + N * dot(N, G));", [("N", n, ""), ("G", helling, "")], F3, 1200)


def glans(m, kleur, uit=""):
    """Zet lak op materiaal m met deze kleur: een blanke laag (standaard: heel glad) over verf die zelf doffer is."""
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_CLEAR_COAT)
    m.set_editor_property("tangent_space_normal", False)
    p = plek(m)
    vast(kleur, uit, MP.MP_BASE_COLOR)
    vast(hlsl(m, RUIS + "return 0.30 + 0.12 * s.n(P * 6.0) * s.n(P * 1.7);", [("P", p, "")], F1, 1000), "", MP.MP_ROUGHNESS)
    vast(golfjes(m, p), "", MP.MP_NORMAL)


def laag(m, stof):
    """De stof als losse knopen in materiaal m: kleur, ruw en normaal, elk (knoop, uitgang). wereld: de normaal staat in de assen van de wereld;
    lak: er hoort een blanke laag overheen (MSM_CLEAR_COAT); metaal: 0 of 1."""
    soort, *wat = STOFFEN[stof]
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1500, 0)
    p = plek(m)
    if soort == "hout":
        foto, maat, per_m, tint, ruw = wat
        uv = hlsl(m, "return U / float2(%.3f, %.3f);" % (per_m[0] * maat, per_m[1] * maat), [("U", uv0, "")], F2, 0)
        k, n, r = (lees(m, bootfoto(foto, q), uv, q, 250 * i) for i, q in enumerate(("kleur", "normaal", "ruw")))
        kleur = hlsl(m, RUIS + "return saturate(K * float3(%.3f, %.3f, %.3f) * lerp(0.80, 1.16, s.n(P * 2.3)));" % tint, [("K", k, "RGB"), ("P", p, "")], F3, 0)
        return {"kleur": (kleur, ""), "ruw": (hlsl(m, "return saturate(R * %.3f);" % ruw, [("R", r, "G")], F1, 500), ""),
                "normaal": (hlsl(m, "return normalize(float3(N.xy * 0.7, N.z));", [("N", n, "RGB")], F3, 250), ""), "wereld": False, "lak": True, "metaal": 0.0}
    rgb, ruw = wat
    code = RUIS + "float3 k = float3(%.4f, %.4f, %.4f) * lerp(0.93, 1.05, s.n(P * 3.1));\n" % rgb
    if stof in WATERLIJN:
        code += "k = lerp(k, float3(0.0012, 0.0015, 0.0021), smoothstep(%.5f, %.5f, U.y));\n" % (WATERLIJN[stof] - 0.0007, WATERLIJN[stof] + 0.0007)
    vlek = "0.12 * s.n(P * 6.0) * s.n(P * 1.7)" if soort == "lak" else "0.22 * s.n(P * 23.0) * s.n(P * 5.0)"      # vingers en opgedroogd water
    return {"kleur": (hlsl(m, code + "return k;", [("P", p, ""), ("U", uv0, "")], F3, 0), ""),
            "ruw": (hlsl(m, RUIS + "return %.3f + %s;" % (ruw, vlek), [("P", p, "")], F1, 500), ""),
            "normaal": (golfjes(m, p), ""), "wereld": True, "lak": soort == "lak", "metaal": 1.0 if soort == "metaal" else 0.0}


def bootkleur():
    """De verf van het beslag op mast en giek; het spel geeft elke boot zijn eigen kleur (VletVloot.cpp)."""
    m = nieuw_materiaal("M_bootkleur")
    m.set_editor_property("used_with_nanite", True)
    k = knoop(m, unreal.MaterialExpressionVectorParameter, -300, 0, parameter_name="Kleur", default_value=unreal.LinearColor(0.578, 0.005, 0.027, 1.0))
    glans(m, k)
    return bewaar(m)


def romplak(assen):
    """De romp van een Bootje van de zeilschool: gekleurd boven het berghout en zwart eronder (shaders/casco.gdshader).

    Grens: hoogte in het model waar de kleur begint; -9 = het hart van het berghout, dat loopt gebogen langs de romp.
    """
    m = nieuw_materiaal("M_romplak")
    m.set_editor_property("used_with_nanite", True)
    punt = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 100)
    rgb = knoop(m, unreal.MaterialExpressionVectorParameter, -900, 200, parameter_name="Kleur", default_value=unreal.LinearColor(0.434, 0.013, 0.021, 1.0))
    grens = knoop(m, unreal.MaterialExpressionScalarParameter, -900, 300, parameter_name="Grens", default_value=-9.0)
    code = "float3 p = %s;\n" % assen.hlsl_naar_spel("P")
    code += HART + "hart = Grens > -5.0 ? Grens : hart;\n"
    code += "return lerp(float3(0.0012, 0.0014, 0.0022), Kleur, smoothstep(hart - 0.003, hart + 0.003, p.y));"
    glans(m, hlsl(m, code, [("P", naar_lokaal(m, punt, 100), ""), ("Kleur", rgb, ""), ("Grens", grens, "")], F3, 100))
    return bewaar(m)


def bootverf(stof):
    naam = "M_boot_" + stof
    if naam in KLAAR:
        return KLAAR[naam]
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    q = laag(m, stof)
    if q["lak"]:
        m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_CLEAR_COAT)
    m.set_editor_property("tangent_space_normal", not q["wereld"])
    vast(*q["kleur"], MP.MP_BASE_COLOR)
    vast(*q["ruw"], MP.MP_ROUGHNESS)
    vast(*q["normaal"], MP.MP_NORMAL)
    vast(knoop(m, unreal.MaterialExpressionConstant, -300, 700, r=q["metaal"]), "", MP.MP_METALLIC)
    KLAAR[naam] = bewaar(m)
    return KLAAR[naam]


def bekleed(m, bestand):
    """Geef dit model onze stoffen. Wat niet in VAKKEN staat, houdt de stof uit het model."""
    raak = []
    for i, vak in enumerate(slots(m)):
        stof = next((s for begin, s in VAKKEN.items() if vak.startswith(begin)), None) or (ROMP.get(vak) if bestand == "vlet_romp" else None)
        if stof == "rood" and bestand.startswith("haven_vlet"):      # die houden hun eigen kleur; de Bootjes krijgen hem in neerzetten.py
            continue
        if stof == "rood" and bestand.startswith("schouw_"):
            stof = "rood_schouw"
        if stof:
            m.set_material(i, bootverf(stof))
            raak.append(vak)
    if raak:
        zeg("%s: %s in de lak" % (bestand, ", ".join(raak)))
