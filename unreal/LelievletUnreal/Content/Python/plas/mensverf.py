"""De stoffen van mensen: huid, haar, ogen, kleren en zwemvest. Alle mensen delen ze, alleen gezicht en haar verschillen (Bron/mensen.json).

Het spel kleurt ze met de parameter BaseColorFactor (VletEigenVerf.cpp); die heet zoals Unreal hem noemt in materialen uit een glb.
"""
import json
import os

import unreal

from .basis import BRON, MP, PROJECT, eal, mel, probeer, zeg
from .inlezen import plaatje
from .materialen import bewaar, getal, hlsl, knoop, nieuw_materiaal, vast

MODEL = "vlet_te_voet"      # hier zitten de plaatjes van Joe in: kleur en reliëf per deel, in de volgorde van zeilkern/eigen/zeiler.h
HUID, GEZICHT, HAAR, VEST = (0, 1, 3, 5, 6), 3, 4, 12
BENEN, LICHTER = 6, 1.25      # op het plaatje van Joe zijn zijn benen donkerder dan zijn armen
RUW_HUID, RUW_HAAR, RUW_VEST = 0.52, 0.46, 0.72
GAATJES = 0.42


def reliefplaat(tex):
    """Een plaat met reliëf uit een glb: groen wijst daar de andere kant op dan in Unreal."""
    tex.set_editor_property("srgb", False)
    tex.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_NORMALMAP)
    tex.set_editor_property("flip_green_channel", True)
    eal.save_loaded_asset(tex)


def houd_haar_dik(tex):
    """Anders wordt haar van ver steeds dunner."""
    tex.set_editor_property("do_scale_mips_for_alpha_coverage", True)
    tex.set_editor_property("alpha_coverage_thresholds", unreal.Vector4(0.0, 0.0, 0.0, GAATJES))
    eal.save_loaded_asset(tex)


def verfstof(naam, tex, ruw, masker=False, tint=(1.0, 1.0, 1.0, 1.0), relief=None, huid=False, skelet=False, licht=1.0):
    m = nieuw_materiaal(naam)
    kleur = knoop(m, unreal.MaterialExpressionVectorParameter, -700, 200, parameter_name="BaseColorFactor", default_value=unreal.LinearColor(*tint))
    beeld = knoop(m, unreal.MaterialExpressionTextureSampleParameter2D, -700, 0, texture=tex, parameter_name="BaseColorTexture")
    maal = knoop(m, unreal.MaterialExpressionMultiply, -400, 0)
    mel.connect_material_expressions(beeld, "RGB", maal, "A")
    mel.connect_material_expressions(kleur, "", maal, "B")
    if licht != 1.0:
        feller = knoop(m, unreal.MaterialExpressionMultiply, -200, 0, const_b=licht)
        mel.connect_material_expressions(maal, "", feller, "A")
        maal = feller
    vast(maal, "", MP.MP_BASE_COLOR)
    vast(getal(m, ruw, 400), "", MP.MP_ROUGHNESS)
    if relief:
        plaat = knoop(m, unreal.MaterialExpressionTextureSample, -700, 600, texture=relief, sampler_type=unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
        vast(plaat, "RGB", MP.MP_NORMAL)
    if huid:      # licht dringt een stukje in de huid door: de rand van de schaduw wordt warm in plaats van grijs
        m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_PREINTEGRATED_SKIN)
        onder = hlsl(m, "return saturate(K) * float3(0.62, 0.20, 0.13);", [("K", maal, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 800)
        vast(onder, "", MP.MP_SUBSURFACE_COLOR)
        vast(getal(m, 0.55, 1000), "", MP.MP_OPACITY)
    if masker:
        m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
        m.set_editor_property("two_sided", True)
        m.set_editor_property("opacity_mask_clip_value", GAATJES)
        vast(beeld, "A", MP.MP_OPACITY_MASK)
    if skelet:      # zonder dit vinkje is hij in de losse versie grijs op een mens met skelet
        mel.set_material_usage(m, unreal.MaterialUsage.MATUSAGE_SKELETAL_MESH)
    return bewaar(m)


def delen_uit_glb():
    """Per deel van de mens: kleurplaatje, reliëf (None als het er niet is), ruwheid, of er gaatjes in zitten, en de kleur eroverheen."""
    with open(os.path.join(BRON, MODEL + ".glb"), "rb") as f:
        ruw = f.read()
    lengte = int.from_bytes(ruw[12:16], "little")
    g = json.loads(ruw[20:20 + lengte])
    inhoud = ruw[28 + lengte:]
    map_ = os.path.join(PROJECT, "Saved", "Zeiler")
    os.makedirs(map_, exist_ok=True)

    def pak(tex, naam):
        if tex is None:
            return None
        stuk = g["bufferViews"][g["images"][g["textures"][tex["index"]]["source"]]["bufferView"]]
        pad = os.path.join(map_, naam)
        with open(pad + ".png", "wb") as f:
            f.write(inhoud[stuk.get("byteOffset", 0):stuk.get("byteOffset", 0) + stuk["byteLength"]])
        return plaatje(pad)

    uit = []
    for i, stof in enumerate(g["materials"]):
        pbr = stof["pbrMetallicRoughness"]
        relief = pak(stof.get("normalTexture"), "zeiler_%d_relief" % i)
        if relief:
            reliefplaat(relief)
        uit.append((pak(pbr.get("baseColorTexture"), "zeiler_%d" % i), relief, pbr.get("roughnessFactor", 0.8), stof.get("alphaMode") == "MASK", pbr.get("baseColorFactor", (1.0, 1.0, 1.0, 1.0))))
    return uit


def verf():
    """M_zeiler_0 tot en met 11 (iedereen, en Joe zelf), een gezicht en een kapsel per soort, en het zwemvest."""
    wit = unreal.load_asset("/Engine/EngineResources/WhiteSquareTexture")
    with open(os.path.join(BRON, "mensen.json")) as f:
        mensen = json.load(f)
    delen = delen_uit_glb()
    for i, (beeld, relief, ruw, masker, tint) in enumerate(delen):
        if beeld and i == HAAR:
            probeer("haar van ver", houd_haar_dik, beeld)
        verfstof("M_zeiler_%d" % i, beeld or wit, RUW_HUID if i in HUID else RUW_HAAR if i == HAAR else ruw, masker, tint, relief, i in HUID, True, LICHTER if i == BENEN else 1.0)
    for soort in sorted({m["gezicht"] for m in mensen} - {"man"}):
        verfstof("M_gezicht_" + soort, plaatje("mens_gezicht_" + soort), RUW_HUID, relief=delen[GEZICHT][1], huid=True, skelet=True)
    for soort in sorted({m["haar"] for m in mensen} - {"joe"}):
        beeld = plaatje("mens_haar_" + soort)
        probeer("haar van ver", houd_haar_dik, beeld)
        verfstof("M_haar_" + soort, beeld, RUW_HAAR, True, delen[HAAR][4], skelet=True)
    verfstof("M_zwemvest", plaatje("mens_zwemvest"), RUW_VEST, skelet=True)
    zeg("verf voor mensen: %d delen, %d mensen" % (len(delen), len(mensen)))


def stof_van(mens, deel):
    """De naam van het materiaal voor dit deel van deze mens uit mensen.json."""
    if deel == GEZICHT and mens["gezicht"] != "man":
        return "M_gezicht_" + mens["gezicht"]
    if deel == HAAR and mens["haar"] != "joe":
        return "M_haar_" + mens["haar"]
    return "M_zwemvest" if deel == VEST else "M_zeiler_%d" % deel
