"""Het doek van de vlaggen en van de vaantjes op de masten.

Vlaggen: hun vorm komt elk beeld uit zeilkern/spel/vlaggen.cpp (VletVlaggen.cpp tekent ze); de plaatjes maakt gereedschap/vlaggen.py.
Vaantjes: die draaien als model met de mast mee en rimpelen hier, in hun materiaal.
"""
import unreal

from .basis import MP
from .bootverf import F2, F3, bootfoto, lees
from .inlezen import KLAAR, plaatje, slots
from .materialen import bewaar, getal, hlsl, kleur, knoop, nieuw_materiaal, vast
from .zeildoek import doekbeweging

VLAGGEN = {"nederland": 1.7, "scouting": 1.5, "blauwwit": 1.8}      # m, de lengte
WEEFSEL = 0.266      # m: zo groot is de foto van het weefsel


def _doek(naam):
    m = nieuw_materiaal(naam)
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_TWO_SIDED_FOLIAGE)
    m.set_editor_property("two_sided", True)
    vast(getal(m, 0.75, 500), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.2, 600), "", MP.MP_SPECULAR)
    return m


def vlaggen():
    for naam, lang in VLAGGEN.items():
        m = _doek("M_vlag_" + naam)
        t = knoop(m, unreal.MaterialExpressionTextureSample, -900, 0, texture=plaatje("vlag_" + naam))
        vast(hlsl(m, "return K * 0.78;", [("K", t, "RGB")], F3, 0), "", MP.MP_BASE_COLOR)      # wit doek kaatst zo'n 70% terug, niet alles
        vast(hlsl(m, "return K * L * 0.33;", [("K", t, "RGB"), ("L", t, "A")], F3, 200), "", MP.MP_SUBSURFACE_COLOR)
        uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1500, 0)
        fijn = hlsl(m, "return U * float2(%.3f, %.3f);" % (lang / WEEFSEL, lang * 0.62 / WEEFSEL), [("U", uv0, "")], F2, 300)
        vast(hlsl(m, "return normalize(float3(W.xy * 0.5, W.z));", [("W", lees(m, bootfoto("doek", "normaal"), fijn, "normaal", 300), "RGB")], F3, 300), "", MP.MP_NORMAL)
        doekbeweging(m, 3.0)
        bewaar(m)


def vaandoek():
    """Het rode lapje: golven lopen van het stokje (u = 0) naar het eind, dat het verst uitslaat."""
    if "M_boot_vaandoek" in KLAAR:
        return KLAAR["M_boot_vaandoek"]
    m = _doek("M_boot_vaandoek")
    m.set_editor_property("used_with_nanite", True)
    vast(kleur(m, 0.70, 0.022, 0.010), "", MP.MP_BASE_COLOR)
    vast(kleur(m, 0.30, 0.012, 0.006, 200), "", MP.MP_SUBSURFACE_COLOR)
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -900, 700)
    tijd = knoop(m, unreal.MaterialExpressionTime, -900, 800)
    normaal = knoop(m, unreal.MaterialExpressionVertexNormalWS, -900, 900)
    hier = knoop(m, unreal.MaterialExpressionObjectPositionWS, -900, 1000)
    code = ("float f = dot(P, float3(0.013, 0.017, 0.011)), t = T + 0.35 * sin(T * 0.7 + f);\n"      # elk bootje op zijn eigen moment
            "float g = sin(U.x * 8.5 - t * 17.0 + U.y * 1.1 + f) + 0.4 * sin(U.x * 17.0 - t * 29.0 - U.y * 1.9);\n"
            "return N * (1.2 * U.x * g);")      # cm
    vast(hlsl(m, code, [("U", uv0, ""), ("T", tijd, ""), ("N", normaal, ""), ("P", hier, "")], F3, 700), "", MP.MP_WORLD_POSITION_OFFSET)
    KLAAR["M_boot_vaandoek"] = bewaar(m)
    return KLAAR["M_boot_vaandoek"]


def vaantje(m):
    for i, vak in enumerate(slots(m)):
        if vak == "vaandoek":
            m.set_material(i, vaandoek())
