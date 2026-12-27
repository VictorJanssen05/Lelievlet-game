"""Het doek van de zeilen: weefsel, naden en kreukels, en zonlicht dat erdoorheen schijnt.

De tekening en het reliëf komen uit gereedschap/zeildoek.py, het weefsel uit gereedschap/bootfoto.py.
"""
import unreal

from .basis import MP, zeg
from .bootverf import F1, F2, F3, RUIS, bootfoto, lees
from .inlezen import plaatje
from .materialen import bewaar, getal, hlsl, knoop, nieuw_materiaal, vast
from .ondergrond import instellen

MAAT = {"zeil_groot": 4.580, "zeil_fok": 4.081, "schouw_zeil_groot": 5.436, "schouw_zeil_fok": 4.505}      # m, zoals in gereedschap/zeildoek.py
WEEFSEL = 0.266                 # m: zo groot is de foto van het weefsel
SCHUIF = 7.0                    # cm: zo ver schuift het doek in de schaduwkaart van de zon af
DOOR = (0.36, 0.29, 0.24)       # hoeveel licht er door een enkele laag komt


def zeildoek(naam):
    """Een kant van een zeil, "<zeil>_bb" of "<zeil>_sb". Het spel kan het plaatje wisselen (Doek) en de druk als kleur laten zien (Druk van 0 tot 1,
    de kleuren zitten in de punten van het zeil). Voor- en achterkant liggen op dezelfde plek en zijn elk maar van een kant te zien,
    anders schijnt het nummer er in spiegelbeeld doorheen."""
    zeil, kant = naam.rsplit("_", 1)
    m = nieuw_materiaal("M_" + naam)
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_TWO_SIDED_FOLIAGE)
    m.set_editor_property("two_sided", False)
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1500, 0)
    doek = knoop(m, unreal.MaterialExpressionTextureSampleParameter2D, -900, 0, texture=plaatje(naam), parameter_name="Doek")
    fijn = hlsl(m, "return U * %.3f;" % (MAAT[zeil] / WEEFSEL), [("U", uv0, "")], F2, 300)
    kaart = hlsl(m, "return %s;" % ("U" if kant == "bb" else "float2(1.0 - U.x, U.y)"), [("U", uv0, "")], F2, 600)
    relief = lees(m, instellen(plaatje(zeil + "_relief", ".jpg"), unreal.TextureCompressionSettings.TC_NORMALMAP, False), kaart, "normaal", 600)
    draad, weef = lees(m, bootfoto("doek", "normaal"), fijn, "normaal", 300), lees(m, bootfoto("doek", "ruw"), fijn, "ruw", 450)
    druk = knoop(m, unreal.MaterialExpressionScalarParameter, -700, 700, parameter_name="Druk", default_value=0.0)
    punt = knoop(m, unreal.MaterialExpressionVertexColor, -900, 700)
    # het doek is hier en daar wat verbleekt en vuil
    code = RUIS + ("float3 q = float3(U * %.2f, 0.5);\nfloat vlek = s.n(q * 1.3) * 0.6 + s.n(q * 4.1) * 0.4;\n"
                   "float3 k = K * lerp(0.86, 1.10, vlek) * lerp(0.86, 1.0, W.r);\n"
                   "k *= lerp(1.0, 0.78, saturate(dot(k, float3(0.21, 0.72, 0.07)) * 1.2));\n"      # wit doek kaatst in het echt zo'n 70% terug; meer licht te fel op
                   "return lerp(k, V, D);" % MAAT[zeil])
    kleur = hlsl(m, code, [("U", uv0, ""), ("K", doek, "RGB"), ("W", weef, "RGB"), ("V", punt, ""), ("D", druk, "")], F3, 0)
    vast(kleur, "", MP.MP_BASE_COLOR)
    vast(hlsl(m, "return K * L * float3(%.3f, %.3f, %.3f);" % DOOR, [("K", kleur, ""), ("L", doek, "A")], F3, 300), "", MP.MP_SUBSURFACE_COLOR)
    spiegel = "" if kant == "bb" else "R.x = -R.x;\n"      # de kaart hoort bij de bakboordkant
    vast(hlsl(m, spiegel + "return normalize(float3(R.xy * 1.4 + W.xy * 0.6, R.z));", [("R", relief, "RGB"), ("W", draad, "RGB")], F3, 600), "", MP.MP_NORMAL)
    vast(hlsl(m, "return lerp(0.42, 0.66, W.g);", [("W", weef, "RGB")], F1, 500), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.35, 650), "", MP.MP_SPECULAR)
    # In de schaduwkaart ligt het doek iets verder van de zon. Anders ligt het precies op het zichtbare doek en werpt het vlekken op zichzelf,
    # want op doorschijnend materiaal gebruikt Unreal geen marge. De schuif loopt met de zonnestralen mee: de schaduw op de rest blijft op zijn plek.
    zon = knoop(m, unreal.MaterialExpressionSkyAtmosphereLightDirection, -900, 900)
    weg = hlsl(m, "return -L * %.1f;" % SCHUIF, [("L", zon, "")], F3, 900)
    alleen = knoop(m, unreal.MaterialExpressionShadowReplace, -300, 900)      # "Shadow Pass Switch"
    for bron, ingang in ((knoop(m, unreal.MaterialExpressionConstant3Vector, -600, 1000), "Default"), (weg, "Shadow")):
        if not unreal.MaterialEditingLibrary.connect_material_expressions(bron, "", alleen, ingang):
            zeg("LET OP: schaduw van het zeil niet verbonden: %s" % ingang)
    vast(alleen, "", MP.MP_WORLD_POSITION_OFFSET)
    return bewaar(m)
