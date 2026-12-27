"""Wat er in de haven beweegt: de boten van de jachthavens, en het materiaal van de spetters."""
import unreal

from .basis import MAP, MP, eal, mel, zeg
from .bootverf import F1, F3, RUIS, plek
from .inlezen import nanite, slots
from .materialen import bewaar, getal, hlsl, knoop, nieuw_materiaal, vast
from .neerzetten import schaduw_vast, zet_model
from .stella import SCHIP, schepen_plaat


def jachtboten(m, naam, assen):
    """Ruim honderd boten in een model. Elk punt heeft in uv 1 en 2 waar het heen gaat als zijn boot rolt (m per rad) en
    waar in de golf die boot begint; zie gereedschap/export/haven.gd en shaders/terrein/havenboot.gdshader."""
    platen = [a for a in (eal.load_asset(p) for p in eal.list_assets(MAP + "/" + naam, recursive=True)) if isinstance(a, unreal.Texture2D)]
    if len(platen) != 1:
        raise RuntimeError("%s: %d plaatjes in plaats van 1" % (naam, len(platen)))
    for i, vak in enumerate(slots(m)):      # in de haven van de Maasgroep ligt ook de kajuitboot van Stella Maris, met zijn eigen plaatje
        stella = vak == SCHIP
        m.set_material(i, _deinend("M_stella_kajuit" if stella else "M_" + naam.replace("/", "_"), schepen_plaat() if stella else platen[0], assen))
    nanite(m)
    c = zet_model(m, naam)
    c.set_editor_property("world_position_offset_disable_distance", 20000)      # verder dan 200 m zie je het niet
    schaduw_vast(c)
    eal.save_loaded_asset(m)


def _deinend(naam, plaat, assen):
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("two_sided", True)      # de boten zijn van losse vlakken: anders zie je door de helft van de kuip en het dek heen het water
    t = knoop(m, unreal.MaterialExpressionTextureSample, -600, 0, texture=plaat)
    # ruiten zijn blauwzwart in het plaatje en spiegelen; de rest is gelakt polyester, de ene plek doffer dan de andere
    p = plek(m)
    vast(hlsl(m, RUIS + "return T * lerp(0.90, 1.04, s.n(P * 0.9)) * lerp(0.95, 1.03, s.n(P * 7.0));", [("P", p, ""), ("T", t, "RGB")], F3, 100), "", MP.MP_BASE_COLOR)
    code = "bool ruit = T.b < 0.015 && T.b > 1.4 * T.r;\nreturn ruit ? 0.07 : 0.24 + 0.20 * s.n(P * 2.1);"
    vast(hlsl(m, RUIS + code, [("P", p, ""), ("T", t, "RGB")], F1, 300), "", MP.MP_ROUGHNESS)
    a = knoop(m, unreal.MaterialExpressionTextureCoordinate, -900, 400, coordinate_index=1)
    b = knoop(m, unreal.MaterialExpressionTextureCoordinate, -900, 500, coordinate_index=2)
    tijd = knoop(m, unreal.MaterialExpressionTime, -900, 600)
    code = ("float f = B.y * 6.2832;\nfloat rol = 0.012 * sin(T * 1.35 + f) + 0.006 * sin(T * 2.1 + f * 3.0);\n"
            "float3 d = float3(A.x, A.y, B.x) * rol + float3(0.0, 0.018 * sin(T * 1.05 + f * 2.0), 0.0);\nreturn %s;" % assen.hlsl_naar_unreal("d"))
    vast(hlsl(m, code, [("A", a, ""), ("B", b, ""), ("T", tijd, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 400), "", MP.MP_WORLD_POSITION_OFFSET)
    return bewaar(m)


def spetters():
    """Druppels en windstrepen: vlakjes met hun kleur en dekking in de hoekpunten, rond doordat het naar de rand toe vervaagt (VletEffect.cpp)."""
    m = nieuw_materiaal("M_spetters")
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    m.set_editor_property("two_sided", True)
    punt = knoop(m, unreal.MaterialExpressionVertexColor, -900, 0)
    uv = knoop(m, unreal.MaterialExpressionTextureCoordinate, -900, 200)
    vast(punt, "", MP.MP_BASE_COLOR)
    vast(getal(m, 0.5, 300), "", MP.MP_ROUGHNESS)
    vast(hlsl(m, "return A * smoothstep(0.5, 0.1, length(U - 0.5));", [("A", punt, "A"), ("U", uv, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT1, 200), "", MP.MP_OPACITY)
    if not mel.get_material_property_input_node(m, MP.MP_OPACITY):
        zeg("LET OP: de spetters zijn niet doorzichtig")
    return bewaar(m)
