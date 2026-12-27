"""Materialen maken: de bouwstenen, blad en de lijnen. Zeildoek staat in zeildoek.py, lak en hout van de boten in bootverf.py."""
import json
import os

import unreal

from .basis import BRON, MAP, MP, eal, mel, zeg
from .inlezen import KLAAR, slots


def nieuw_materiaal(naam):
    pad = MAP + "/materialen/" + naam
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    return unreal.AssetToolsHelpers.get_asset_tools().create_asset(naam, MAP + "/materialen", unreal.Material, unreal.MaterialFactoryNew())


def ververs_materiaal(naam):
    """Hetzelfde materiaal leeg terug: modellen en varianten die het al gebruiken, houden het ook als alleen dit onderdeel gebouwd wordt."""
    pad = MAP + "/materialen/" + naam
    if not eal.does_asset_exist(pad):
        return nieuw_materiaal(naam)
    m = eal.load_asset(pad)
    mel.delete_all_material_expressions(m)
    return m


def knoop(m, soort, x=0, y=0, **eig):
    e = mel.create_material_expression(m, soort, x, y)
    for k, w in eig.items():
        e.set_editor_property(k, w)
    return e


def getal(m, w, y=0):
    return knoop(m, unreal.MaterialExpressionConstant, -300, y, r=w)


def kleur(m, r, g, b, y=0):
    return knoop(m, unreal.MaterialExpressionConstant3Vector, -300, y, constant=unreal.LinearColor(r, g, b, 1.0))


def vast(e, uit, eigenschap):
    if not mel.connect_material_property(e, uit, eigenschap):
        zeg("LET OP: verbinding niet gelukt: %s" % eigenschap)


def hlsl(m, code, invoer, soort, y):
    """Eigen stukje code; invoer = [(naam, knoop, uitgang)]."""
    lijst = []
    for naam, _, _ in invoer:
        i = unreal.CustomInput()
        i.set_editor_property("input_name", naam)
        lijst.append(i)
    e = knoop(m, unreal.MaterialExpressionCustom, -600, y, code=code, output_type=soort, inputs=lijst)
    for naam, k, uit in invoer:
        if not mel.connect_material_expressions(k, uit, e, naam):
            zeg("LET OP: invoer %s niet verbonden" % naam)
    return e


def bewaar(m):
    fout = mel.recompile_material(m)
    if fout:
        zeg("LET OP: materiaal %s: %s" % (m.get_name(), fout))
    eal.save_loaded_asset(m)
    return m


def doorschijnend(naam, tex, tint, door, ruw, masker, wind=0.0, dubbel=True):
    """Blad: het licht van de zon schijnt erdoorheen."""
    m = nieuw_materiaal(naam)
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_TWO_SIDED_FOLIAGE)
    m.set_editor_property("two_sided", dubbel)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("used_with_instanced_static_meshes", True)
    t = knoop(m, unreal.MaterialExpressionTextureSampleParameter2D, -900, 0, texture=tex, parameter_name="Doek")
    k = knoop(m, unreal.MaterialExpressionMultiply, -500, 0)
    mel.connect_material_expressions(t, "RGB", k, "A")
    mel.connect_material_expressions(kleur(m, *tint, y=200), "", k, "B")
    vast(k, "", MP.MP_BASE_COLOR)
    s = knoop(m, unreal.MaterialExpressionMultiply, -300, 300)
    mel.connect_material_expressions(k, "", s, "A")
    mel.connect_material_expressions(kleur(m, *door, y=400), "", s, "B")
    vast(s, "", MP.MP_SUBSURFACE_COLOR)
    vast(getal(m, ruw, 500), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.2, 600), "", MP.MP_SPECULAR)
    if masker:
        m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
        m.set_editor_property("opacity_mask_clip_value", 0.4)
        vast(t, "A", MP.MP_OPACITY_MASK)
    if wind > 0.0:
        w = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 800,
                  world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
        n = naar_lokaal(m, w, 800)
        tijd = knoop(m, unreal.MaterialExpressionTime, -900, 900)
        code = ("float3 q = P * 0.01;\nfloat a = dot(floor(q * 0.7), float3(1.7, 2.9, 2.3));\n"
                "return %.3f * float3(sin(T * 1.9 + a), cos(T * 1.7 + a), 0.6 * sin(T * 2.3 + a * 1.3) + 0.5 * sin(T * 6.5 + dot(q, float3(3.1, 2.3, 4.7))));" % wind)
        vast(hlsl(m, code, [("P", n, ""), ("T", tijd, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 800), "", MP.MP_WORLD_POSITION_OFFSET)
    return bewaar(m)


def verf(naam, ouder, rgb, grens=None):
    """Een vaste kleur van M_romplak of M_bootkleur, voor de Bootjes die in de haven liggen."""
    pad = MAP + "/materialen/" + naam
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    m = unreal.AssetToolsHelpers.get_asset_tools().create_asset(naam, MAP + "/materialen", unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    mel.set_material_instance_parent(m, unreal.load_asset(MAP + "/materialen/" + ouder))
    lineair = [(q / 255.0 / 12.92) if q <= 10 else ((q / 255.0 + 0.055) / 1.055) ** 2.4 for q in ((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255)]
    mel.set_material_instance_vector_parameter_value(m, "Kleur", unreal.LinearColor(*lineair, 1.0))
    if grens is not None:
        mel.set_material_instance_scalar_parameter_value(m, "Grens", grens)
    eal.save_loaded_asset(m)
    return m


def lijn_materiaal(naam, rgb, metaal, ruw):
    """Touw en staaldraad: wordt in de verte dikker, zodat hij minstens een beeldpunt breed blijft en niet in streepjes uiteenvalt."""
    if naam in KLAAR:
        return KLAAR[naam]
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("used_with_instanced_static_meshes", True)      # de landvasten van de Avontuur
    vast(kleur(m, *rgb), "", MP.MP_BASE_COLOR)
    vast(getal(m, metaal, 200), "", MP.MP_METALLIC)
    vast(getal(m, ruw, 300), "", MP.MP_ROUGHNESS)
    plek = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 400,
                 world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    cam = knoop(m, unreal.MaterialExpressionCameraPositionWS, -900, 500)
    richting = knoop(m, unreal.MaterialExpressionVertexNormalWS, -900, 600)
    # cm; de dunste draad heeft een straal van ongeveer 0.2 cm
    code = "return N * clamp(length(P - C) * 0.0008 - 0.2, 0.0, 4.0);"
    vast(hlsl(m, code, [("P", plek, ""), ("C", cam, ""), ("N", richting, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 400), "", MP.MP_WORLD_POSITION_OFFSET)
    KLAAR[naam] = bewaar(m)
    return KLAAR[naam]


def lijnen_dikker(m, bestand):
    """Vervang op dit model de materialen van touw, staaldraad en het vaanstokje."""
    with open(os.path.join(BRON, bestand + ".glb"), "rb") as f:
        lengte = int.from_bytes(f.read(20)[12:16], "little")
        stoffen = {x["name"]: x["pbrMetallicRoughness"] for x in json.loads(f.read(lengte))["materials"]}
    namen = slots(m)
    for i, n in enumerate(namen):
        for naam, stof in stoffen.items():
            if n == naam and (naam.startswith(("lijn_", "staaldraad_")) or naam == "mat_14"):
                m.set_material(i, lijn_materiaal("M_" + naam, stof["baseColorFactor"][:3], stof["metallicFactor"], stof["roughnessFactor"]))
                zeg("%s: %s blijft zichtbaar in de verte" % (bestand, naam))


def naar_lokaal(m, plek, y):
    e = knoop(m, unreal.MaterialExpressionTransformPosition, -760, y,
              transform_source_type=unreal.MaterialPositionTransformSource.TRANSFORMPOSSOURCE_WORLD,
              transform_type=unreal.MaterialPositionTransformSource.TRANSFORMPOSSOURCE_LOCAL)
    for pin in ("", "Input"):
        if mel.connect_material_expressions(plek, "", e, pin):
            return e
    zeg("LET OP: plek niet verbonden met de omrekening")
    return e
