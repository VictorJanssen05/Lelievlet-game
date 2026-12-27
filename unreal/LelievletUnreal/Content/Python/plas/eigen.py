"""Verf voor je eigen vlet en je zeiler, die het spel zelf een kleur of een plaatje geeft (VletEigenVerf.cpp).

De parameters heten zoals Unreal ze noemt in materialen die uit een glb komen: het spel neemt die van het model zelf als dat kan, en anders deze.
"""
import json
import os

import unreal

from .basis import BRON, MAP, MP, PROJECT, eal, mel, zeg
from .inlezen import plaatje
from .materialen import bewaar, getal, knoop, nieuw_materiaal, vast
from .mensen import mensen
from .schade import schade

MODEL = "vlet_te_voet"      # alle mensen hebben dezelfde delen in dezelfde volgorde (zeilkern/eigen/zeiler.h)


def verfstof(naam, tex, ruw, masker, tint=(1.0, 1.0, 1.0, 1.0)):
    m = nieuw_materiaal(naam)
    kleur = knoop(m, unreal.MaterialExpressionVectorParameter, -700, 200, parameter_name="BaseColorFactor", default_value=unreal.LinearColor(*tint))
    beeld = knoop(m, unreal.MaterialExpressionTextureSampleParameter2D, -700, 0, texture=tex, parameter_name="BaseColorTexture")
    maal = knoop(m, unreal.MaterialExpressionMultiply, -400, 0)
    mel.connect_material_expressions(beeld, "RGB", maal, "A")
    mel.connect_material_expressions(kleur, "", maal, "B")
    vast(maal, "", MP.MP_BASE_COLOR)
    vast(getal(m, ruw, 400), "", MP.MP_ROUGHNESS)
    if masker:
        m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
        m.set_editor_property("opacity_mask_clip_value", 0.42)
        vast(beeld, "A", MP.MP_OPACITY_MASK)
    return bewaar(m)


def plaatjes_uit_glb():
    """De kleurplaatjes van de mens, een per deel (None als dat deel alleen een kleur heeft), en welke delen gaatjes hebben, en de kleur eroverheen."""
    with open(os.path.join(BRON, MODEL + ".glb"), "rb") as f:
        ruw = f.read()
    lengte = int.from_bytes(ruw[12:16], "little")
    g = json.loads(ruw[20:20 + lengte])
    inhoud = ruw[28 + lengte:]
    map_ = os.path.join(PROJECT, "Saved", "Zeiler")
    os.makedirs(map_, exist_ok=True)
    uit = []
    for i, stof in enumerate(g["materials"]):
        tex = stof["pbrMetallicRoughness"].get("baseColorTexture")
        if tex is None:
            uit.append(None)
            continue
        beeld = g["images"][g["textures"][tex["index"]]["source"]]
        stuk = g["bufferViews"][beeld["bufferView"]]
        pad = os.path.join(map_, "zeiler_%d" % i)
        with open(pad + ".png", "wb") as f:
            f.write(inhoud[stuk.get("byteOffset", 0):stuk.get("byteOffset", 0) + stuk["byteLength"]])
        uit.append(plaatje(pad))
    return uit, [s.get("alphaMode") == "MASK" for s in g["materials"]], [s["pbrMetallicRoughness"].get("baseColorFactor", (1.0, 1.0, 1.0, 1.0)) for s in g["materials"]]


def eigen():
    wit = unreal.load_asset("/Engine/EngineResources/WhiteSquareTexture")
    verfstof("M_rompnaam", wit, 0.35, True)
    beelden, maskers, tinten = plaatjes_uit_glb()
    for i, (beeld, masker, tint) in enumerate(zip(beelden, maskers, tinten)):
        verfstof("M_zeiler_%d" % i, beeld or wit, 0.75, masker, tint)
    schade()
    mensen()
    zeg("verf voor je eigen vlet en je zeiler: %d delen in %s" % (len(beelden), MAP))
    return eal.does_asset_exist(MAP + "/materialen/M_rompnaam")
