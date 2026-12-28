"""De stoffen van mensen: huid, haar, ogen en kleren van Joe, met zijn eigen plaatjes op volle grootte (Bron/joe_*.jpg, uit gereedschap/mensen/maak_mens.py).

Het spel kleurt ze met de parameter BaseColorFactor (VletEigenVerf.cpp); die heet zoals Unreal hem noemt in materialen uit een glb.
"""
import unreal

from .basis import MP, eal, mel, probeer, zeg
from .inlezen import plaatje
from .materialen import bewaar, getal, hlsl, knoop, nieuw_materiaal, vast

DELEN = 12      # eigen::MENSDELEN in zeilkern/eigen/zeiler.h: hand, armen, ogen, gezicht, haar, voeten, benen, mond, schoenen, broek, shirt, mouwen
HUID, HAAR = (0, 1, 3, 5, 6), 4
GEZICHT = 3
ZONDER_KLEUR, ZONDER_RELIEF = (10, 11), (2, 7)
BENEN, LICHTER = 6, 1.25      # op het plaatje van Joe zijn zijn benen donkerder dan zijn armen
SHIRT = (0.588, 0.588, 0.588, 1.0)
RUW_HUID, RUW = 0.52, {2: 0.08, 4: 0.62, 7: 0.45, 8: 0.55, 9: 0.85, 10: 0.88, 11: 0.88}      # natte ogen, doffe kleren
GAATJES = 0.42
HUIDKLEUR = 0.76                          # hoeveel er van de kleur van zijn huid overblijft; gekozen op beelden van VERSIE 51 en 52
DOOR_HUID = (0.50, 0.27, 0.20)            # het licht dat door zijn huid heen komt
HAARTINT = (0.12, 0.066, 0.036, 1.0)      # donkerblond, tot het spel de gekozen kleur geeft
RUW_KRUIN, KRUIN_SPIEGELT = 0.90, 0.10      # een geschilderde kruin heeft geen losse haren die het licht breken
HAAR_SPIEGELT, HAAR_LICHTST = 0.28, 0.78      # een haar glimt minder dan een gladde bol, en wit haar kaatst nooit meer licht terug dan er op valt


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


def verfstof(naam, tex, ruw, masker=False, tint=(1.0, 1.0, 1.0, 1.0), relief=None, huid=False, skelet=False, licht=1.0, haarkaart=None):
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
    if huid:      # in beeld worden de kleuren sterker dan op het plaatje; zonder dit is hij oranje
        maal = hlsl(m, "return lerp(dot(K, float3(0.2126, 0.7152, 0.0722)).xxx, K, %.2f);" % HUIDKLEUR, [("K", maal, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 100)
    if haarkaart:      # het haar dat op de hoofdhuid is geschilderd en de wenkbrauwen, in de kleur van zijn haar (eigen::tint van HAARDOS)
        haar = knoop(m, unreal.MaterialExpressionVectorParameter, -1000, 300, parameter_name="Haarkleur", default_value=unreal.LinearColor(*HAARTINT))
        waar = knoop(m, unreal.MaterialExpressionTextureSample, -1000, 500, texture=haarkaart, sampler_type=unreal.MaterialSamplerType.SAMPLERTYPE_MASKS)
        maal = hlsl(m, "return lerp(Huid, min(Haar * pow(Waar.g, 2.2), %.2f), Waar.r);" % HAAR_LICHTST, [("Huid", maal, ""), ("Haar", haar, ""), ("Waar", waar, "RGB")],
                    unreal.CustomMaterialOutputType.CMOT_FLOAT3, 300)
        # onder zijn haar glimt zijn hoofd als haar en niet als huid, anders krijgt zijn kruin een witte vlek
        ruw = hlsl(m, "return lerp(%.2f, %.2f, Waar.r);" % (ruw, RUW_KRUIN), [("Waar", waar, "RGB")], unreal.CustomMaterialOutputType.CMOT_FLOAT1, 400)
        vast(hlsl(m, "return lerp(0.5, %.2f, Waar.r);" % KRUIN_SPIEGELT, [("Waar", waar, "RGB")], unreal.CustomMaterialOutputType.CMOT_FLOAT1, 500), "", MP.MP_SPECULAR)
    if masker:
        maal = hlsl(m, "return min(K, %.2f);" % HAAR_LICHTST, [("K", maal, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 300)
        vast(getal(m, HAAR_SPIEGELT, 500), "", MP.MP_SPECULAR)
    vast(maal, "", MP.MP_BASE_COLOR)
    vast(ruw if haarkaart else getal(m, ruw, 400), "", MP.MP_ROUGHNESS)
    if relief:
        plaat = knoop(m, unreal.MaterialExpressionTextureSample, -700, 600, texture=relief, sampler_type=unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL)
        vast(plaat, "RGB", MP.MP_NORMAL)
    if huid:      # licht dringt een stukje in de huid door: de rand van de schaduw wordt warm in plaats van grijs
        m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_PREINTEGRATED_SKIN)
        onder = hlsl(m, "return saturate(K) * float3(%.2f, %.2f, %.2f);" % DOOR_HUID, [("K", maal, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 800)
        vast(onder, "", MP.MP_SUBSURFACE_COLOR)
        vast(getal(m, 0.70, 1000), "", MP.MP_OPACITY)
    if masker:
        m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
        m.set_editor_property("two_sided", True)
        m.set_editor_property("opacity_mask_clip_value", GAATJES)
        vast(beeld, "A", MP.MP_OPACITY_MASK)
    if skelet:      # zonder dit vinkje is hij in de losse versie grijs op een mens met skelet
        mel.set_material_usage(m, unreal.MaterialUsage.MATUSAGE_SKELETAL_MESH)
    return bewaar(m)


def verf():
    """M_zeiler_0 tot en met 11, in de volgorde van eigen::MensDeel. Een deel zonder kleurplaatje (het shirt) is wit: de kleur komt uit het spel."""
    wit = unreal.load_asset("/Engine/EngineResources/WhiteSquareTexture")
    for i in range(DELEN):
        beeld = relief = haarkaart = None
        if i not in ZONDER_KLEUR:
            beeld = plaatje("joe_%d" % i, ".png" if i == HAAR else ".jpg")
        if i not in ZONDER_RELIEF:
            relief = plaatje("joe_%d_relief" % i, ".jpg")
            reliefplaat(relief)
        if i == HAAR:
            probeer("haar van ver", houd_haar_dik, beeld)
        if i == GEZICHT:
            haarkaart = plaatje("joe_%d_haar" % i, ".jpg")
            haarkaart.set_editor_property("srgb", False)
            haarkaart.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_MASKS)
            eal.save_loaded_asset(haarkaart)
        tint = SHIRT if i in ZONDER_KLEUR else HAARTINT if i == HAAR else (1.0, 1.0, 1.0, 1.0)
        verfstof("M_zeiler_%d" % i, beeld or wit, RUW.get(i, RUW_HUID), i == HAAR, tint, relief, i in HUID, True, LICHTER if i == BENEN else 1.0, haarkaart)
    zeg("verf voor mensen: %d delen" % DELEN)
