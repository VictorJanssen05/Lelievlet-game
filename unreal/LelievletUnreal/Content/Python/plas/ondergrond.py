"""De grond van de Kralingse Plas: gras, bosgrond, schelpenpaden, asfalt, klinkers en tegels, elk op zijn echte plek.

Het model (ondergrond.glb) en de kaart voor zachte grond komen uit gereedschap/grond; de foto's uit gereedschap/grond/texturen.py.
Buiten de kaart, verder dan 1200 m, ligt de grove grond (grond_ver.glb, een eigen onderdeel in plas_bouw.py).
"""
import unreal

from .basis import MAP, MP, mel, probeer, zeg
from .inlezen import mesh, nanite, plaatje, slots
from .materialen import bewaar, getal, hlsl, kleur, knoop, nieuw_materiaal, vast
from .neerzetten import zet_model

F1, F2, F3 = (unreal.CustomMaterialOutputType.CMOT_FLOAT1, unreal.CustomMaterialOutputType.CMOT_FLOAT2, unreal.CustomMaterialOutputType.CMOT_FLOAT3)
# materiaal in het model: (foto, maat van de foto in m langs en dwars op de weg, tint)
HARD = {
    "asfalt": ("asfalt", (4.0, 4.0), (1.0, 1.0, 1.0)),
    "fietspad": ("asfalt", (4.0, 4.0), (1.35, 0.56, 0.45)),
    "klinkers": ("klinkers", (2.4, 2.4), (1.0, 1.0, 1.0)),
    "stoep": ("stoep", (0.9, 1.8), (1.0, 1.0, 1.0)),      # de foto heeft tegels van 60 x 30: half zo breed zijn het onze 30 x 30
    "parkeren": ("parkeren", (2.0, 2.0), (1.0, 1.0, 1.0)),
    "plein": ("stoep", (1.8, 1.8), (0.95, 0.90, 0.84)),
    "kunststof": ("asfalt", (4.0, 4.0), (0.45, 0.95, 0.66)),
}
ZACHT = {"gras": 2.0, "bos": 2.3, "schelpen": 3.0, "zand": 3.0}      # maat van de foto in m
RUIS = ("struct S { float h(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }\n"
        "float n(float2 p) { float2 i = floor(p), f = frac(p); f = f * f * (3.0 - 2.0 * f);\n"
        "return lerp(lerp(h(i), h(i + float2(1, 0)), f.x), lerp(h(i + float2(0, 1)), h(i + 1.0), f.x), f.y); } } s;\n")
MENG = ("float r = s.n(p * 0.9) * 0.5 + s.n(p * 3.7) * 0.3 + s.n(p * 11.0) * 0.2 - 0.5;\n"      # grillige randen
        "float3 w = smoothstep((float3)0.40, (float3)0.60, M + r * 0.55);\n"
        "float wand = smoothstep(0.75, 0.45, abs(N.%s));\n"      # de rechte kant onder het gras is aarde
        "w.g = max(w.g, wand);\n")


def foto(naam, soort):
    t = plaatje("ondergrond/%s_%s" % (naam, soort), ".jpg")
    return instellen(t, {"kleur": unreal.TextureCompressionSettings.TC_DEFAULT, "normaal": unreal.TextureCompressionSettings.TC_NORMALMAP,
                         "ruw": unreal.TextureCompressionSettings.TC_MASKS}[soort], soort == "kleur")


def instellen(t, pers, srgb):
    t.set_editor_property("compression_settings", pers)
    t.set_editor_property("srgb", srgb)
    unreal.EditorAssetLibrary.save_loaded_asset(t)
    return t


def monster(m, tex, uv, soort, y):
    """Een foto lezen op een eigen plek. De foto's delen hun instellingen, anders zijn er te veel voor een materiaal."""
    k = knoop(m, unreal.MaterialExpressionTextureSample, -900, y, texture=tex, sampler_type={
        "kleur": unreal.MaterialSamplerType.SAMPLERTYPE_COLOR, "normaal": unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL,
        "ruw": unreal.MaterialSamplerType.SAMPLERTYPE_MASKS}[soort], sampler_source=unreal.SamplerSourceMode.SSM_WRAP_WORLD_GROUP_SETTINGS)
    if not mel.connect_material_expressions(uv, "", k, "UVs") and not mel.connect_material_expressions(uv, "", k, "Coordinates"):
        zeg("LET OP: plek van de foto niet verbonden")
    return k


def plek(m, assen):
    """Oost en zuid in meters, zoals in het spel."""
    w = knoop(m, unreal.MaterialExpressionWorldPosition, -1800, 0)
    return hlsl(m, "return %s;" % assen.hlsl_naar_spel("P"), [("P", w, "")], F3, 0)


def nieuw(naam):
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    vast(getal(m, 0.35, 900), "", MP.MP_SPECULAR)
    return m


def hard(naam, assen):
    """Asfalt en stenen, met grote lichte en donkere vlekken zodat je de herhaling niet ziet."""
    bron, maat, tint = HARD[naam]
    m = nieuw("M_grond_" + naam)
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 200)
    uv = hlsl(m, "return U / float2(%.3f, %.3f);" % maat, [("U", uv0, "")], F2, 200)
    k, n, r = (monster(m, foto(bron, q), uv, q, 200 + 200 * i) for i, q in enumerate(("kleur", "normaal", "ruw")))
    code = RUIS + ("float2 p = P.xz;\nfloat v = s.n(p * 0.45) * 0.5 + s.n(p * 0.11) * 0.5;\n"
                   "return K * float3(%.3f, %.3f, %.3f) * lerp(0.80, 1.18, v);" % tint)
    vast(hlsl(m, code, [("K", k, "RGB"), ("P", plek(m, assen), "")], F3, 0), "", MP.MP_BASE_COLOR)
    vast(n, "RGB", MP.MP_NORMAL)
    vast(r, "G", MP.MP_ROUGHNESS)
    vast(r, "R", MP.MP_AMBIENT_OCCLUSION)
    return bewaar(m)


def zacht(assen):
    """Gras, bosgrond, schelpen en zand lopen in elkaar over volgens ondergrond_masker.png; het gras krijgt de tint van de luchtfoto."""
    m = nieuw("M_grond_natuur")
    p = plek(m, assen)
    kaart = hlsl(m, "return (P.xz + 1200.0) / 2400.0;", [("P", p, "")], F2, 100)
    masker = monster(m, instellen(plaatje("ondergrond_masker"), unreal.TextureCompressionSettings.TC_MASKS, False), kaart, "ruw", 0)
    tint = monster(m, instellen(plaatje("ondergrond_tint"), unreal.TextureCompressionSettings.TC_MASKS, False), kaart, "ruw", 200)
    normaal = knoop(m, unreal.MaterialExpressionVertexNormalWS, -1800, 400)
    kl, no = [], []
    for i, (naam, maat) in enumerate(ZACHT.items()):
        uv = hlsl(m, "return P.xz / %.2f;" % maat, [("P", p, "")], F2, 400 + 300 * i)
        kl.append((naam[0].upper() + "k", monster(m, foto(naam, "kleur"), uv, "kleur", 400 + 300 * i), "RGB"))
        no.append((naam[0].upper() + "n", monster(m, foto(naam, "normaal"), uv, "normaal", 550 + 300 * i), "RGB"))
    ver = hlsl(m, "return P.zx / 17.0;", [("P", p, "")], F2, 1700)
    groot = monster(m, foto("gras", "kleur"), ver, "kleur", 1700)      # dezelfde foto, veel groter: verschil tussen plekken gras
    omhoog = "xyz"[[a for a, _ in assen.rij].index(1)]      # welke as in Unreal omhoog is
    begin = RUIS + "float2 p = P.xz;\n" + MENG % omhoog
    vaste = [("P", p, ""), ("M", masker, "RGB"), ("N", normaal, "")]
    code = begin + ("float3 gras = Gk * (1.0 + (T - 0.5) * 1.3) * lerp(0.72, 1.28, saturate(V.g * 7.0 - 0.3)) * lerp(0.85, 1.12, s.n(p * 0.23));\n"
                    "float3 k = lerp(gras, Bk * lerp(0.8, 1.2, s.n(p * 0.6)), w.g);\n"
                    "k = lerp(k, Zk, w.b);\nk = lerp(k, Sk * lerp(0.85, 1.1, s.n(p * 0.35)), w.r);\n"
                    "return k * lerp(lerp(0.5, 0.62, w.b), 1.0, smoothstep(0.02, lerp(0.40, 0.13, w.b), P.y));")      # vlak boven het water is de grond nat en donker; op het strand een smalle rand
    vast(hlsl(m, code, vaste + kl + [("T", tint, "RGB"), ("V", groot, "RGB")], F3, 0), "", MP.MP_BASE_COLOR)
    code = begin + "return normalize(lerp(lerp(lerp(Gn, Bn, w.g), Zn, w.b), Sn, w.r));"
    vast(hlsl(m, code, vaste + no, F3, 400), "", MP.MP_NORMAL)
    vast(hlsl(m, "return lerp(0.55, 0.92, smoothstep(0.02, lerp(0.40, 0.13, M.b), P.y));", [("P", p, ""), ("M", masker, "RGB")], F1, 800), "", MP.MP_ROUGHNESS)
    return bewaar(m)


def effen(naam, rgb, ruw):
    m = nieuw("M_grond_" + naam)
    vast(kleur(m, *rgb), "", MP.MP_BASE_COLOR)
    vast(getal(m, ruw, 300), "", MP.MP_ROUGHNESS)
    return bewaar(m)


def ondergrond(assen):
    m = mesh("ondergrond")
    stof = {n: (lambda n=n: hard(n, assen)) for n in HARD}
    stof.update(natuur=lambda: zacht(assen), bodem=lambda: effen("bodem", (0.055, 0.048, 0.030), 0.9),
                water=lambda: effen("sloot", (0.010, 0.014, 0.008), 0.06))
    for i, n in enumerate(slots(m)):
        q = probeer("grond " + n, stof[n]) if n in stof else zeg("LET OP: onbekende grond: " + n)
        if q:
            m.set_material(i, q)
    probeer("nanite ondergrond", nanite, m)
    zet_model(m, "ondergrond")


def sluisgras(m):
    """De randen naast de kades van de sluis krijgen hetzelfde gras als de grond eromheen (gereedschap/grond/sluis.py)."""
    gras = unreal.EditorAssetLibrary.load_asset(MAP + "/materialen/M_grond_natuur")
    if "gras_sluis" in slots(m) and gras:
        m.set_material(slots(m).index("gras_sluis"), gras)
    else:
        zeg("LET OP: het gras bij de sluis blijft effen groen")
