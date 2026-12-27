"""De stoffen van de sluizen: metselwerk, dekstenen, deurhout, beschoeiing en dakpannen, met aangroei en een natte rand die met het water meegaat.

De modellen komen uit gereedschap/sluis, de foto's uit gereedschap/grond/texturen.py. uv 0 = meters op de foto, uv 1 = (eigen getal, welk water).
De C++-code (VletSluis.cpp) vult Peil van de deuren en de kolk; op de vaste modellen staan de waterstanden van de route.
"""
import unreal

from .basis import MAP, MP, probeer
from .inlezen import mesh, nanite, slots
from .materialen import bewaar, getal, hlsl, knoop, vast
from .neerzetten import zet_model
from .ondergrond import F1, F2, F3, RUIS, foto, hard, monster, nieuw, plek, sluisgras

# stof: (foto, maat van de foto in m, tint, hoeveel contrast van de foto blijft, hoe sterk de kleur per stuk verschilt, aangroei)
STOFFEN = {
    "sluis_muur": ("sluismuur", 2.0, (0.95, 0.93, 0.90), 1.0, 0.0, 1.0),
    "sluis_deksteen": ("beton", 1.7, (1.15, 1.12, 1.05), 0.7, 0.25, 0.6),
    "sluis_tegel": ("stoep", 1.8, (0.92, 0.88, 0.80), 1.0, 0.0, 0.0),
    "sluis_baksteen": ("sluissteen", 2.0, (0.80, 0.78, 0.76), 1.0, 0.0, 0.8),
    "sluis_deurhout": ("steigerhout", 0.85, (0.40, 0.34, 0.28), 1.0, 0.45, 1.0),
    "sluis_paalhout": ("steigerhout", 0.85, (0.52, 0.47, 0.41), 1.0, 0.45, 1.0),
    "sluis_steigerhout": ("steigerhout", 0.85, (0.95, 0.93, 0.90), 1.0, 0.45, 0.0),
    "sluis_gevel": ("pleister", 2.0, (0.60, 0.64, 0.71), 1.0, 0.0, 0.0),
    "sluis_dakpannen": ("dakpannen", 1.5, (1.0, 1.0, 1.0), 1.0, 0.0, 0.0),
}
WEG = ("stoep", "asfalt", "fietspad")
# Peil = (kolk, buiten voor de eerste deur, buiten voorbij de tweede deur, tot hier is de muur van de kolk nat), in m boven de plas
PEIL = {"route_kade_1": (1.35, 1.35, 1.95, 1.35)}
GEWOON = (0.0, 1.35, 0.0, 0.0)
LIJN = (RUIS + "float w = E.y < 0.5 ? Peil.x : E.y < 1.5 ? Peil.y : Peil.z;\n"
        "float2 q = float2(P.x + P.z, P.y);\n"
        "float rand = s.n(q * float2(1.3, 0.8)) * 0.6 + s.n(q * float2(9.0, 3.0)) * 0.3 + s.n(q * 31.0) * 0.1;\n"
        "float natlijn = E.y < 0.5 ? max(Peil.x, Peil.w) : w;\n"
        "float nat = smoothstep(natlijn + 0.16, natlijn + 0.02, P.y + 0.10 * rand);\n")
KLEUR = (LIJN + "float3 k = lerp((float3)0.23, K, %(vlak).2f) * float3(%(r).3f, %(g).3f, %(b).3f);\n"
         "k *= lerp(1.0 - %(eigen).2f, 1.0 + %(eigen).2f, E.x) * lerp(0.82, 1.12, s.n(q * 0.45));\n"
         # de hoogste stand waar het water ooit komt: daaronder groeien algen, erboven zit een bleke kalkrand
         "float hoog = E.y < 0.5 ? max(Peil.y, Peil.z) : w;\n"
         "float alg = %(alg).2f * smoothstep(hoog + 0.10, hoog - 0.35, P.y + 0.5 * (rand - 0.5));\n"
         "float kalk = %(alg).2f * smoothstep(hoog + 0.02, hoog + 0.10, P.y) * smoothstep(hoog + 0.34, hoog + 0.12, P.y) * rand;\n"
         "k = lerp(k, k * 1.35 + 0.02, 0.6 * kalk);\n"
         "float3 slijm = lerp(float3(0.030, 0.042, 0.012), float3(0.012, 0.014, 0.008), s.n(q * 2.3));\n"
         "k = lerp(k, k * float3(0.45, 0.52, 0.30) + slijm, alg);\n"
         "return k * lerp(1.0, 0.42, nat);")
RUW = LIJN + "return lerp(clamp(R * 0.9 + 0.12, 0.45, 1.0), 0.16 + 0.12 * rand, nat);"


def stof(naam, model, assen):
    bron, maat, tint, contrast, eigen, alg = STOFFEN[naam]
    m = nieuw("M_%s_%s" % (naam, model))
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 200)
    stuk = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 500, coordinate_index=1)
    uv = hlsl(m, "return U / %s;" % ("float2(0.9, 1.8)" if naam == "sluis_tegel" else "%.3f" % maat), [("U", uv0, "")], F2, 200)
    k, n, r = (monster(m, foto(bron, q), uv, q, 200 + 200 * i) for i, q in enumerate(("kleur", "normaal", "ruw")))
    p = plek(m, assen)
    peil = knoop(m, unreal.MaterialExpressionVectorParameter, -900, 900, parameter_name="Peil", default_value=unreal.LinearColor(*PEIL.get(model, GEWOON)))
    code = KLEUR % dict(vlak=contrast, r=tint[0], g=tint[1], b=tint[2], eigen=eigen, alg=alg)
    vast(hlsl(m, code, [("K", k, "RGB"), ("P", p, ""), ("E", stuk, ""), ("Peil", peil, "RGBA")], F3, 0), "", MP.MP_BASE_COLOR)
    vast(n, "RGB", MP.MP_NORMAL)
    vast(hlsl(m, RUW, [("R", r, "G"), ("P", p, ""), ("E", stuk, ""), ("Peil", peil, "RGBA")], F1, 800), "", MP.MP_ROUGHNESS)
    vast(r, "R", MP.MP_AMBIENT_OCCLUSION)
    return bewaar(m)


def bekleed(m, model, assen):
    """Elke stof van het model krijgt zijn foto. Verf en metaal komen al goed uit het glb-bestand."""
    for i, n in enumerate(slots(m)):
        if n in STOFFEN:
            q = probeer("sluis " + n, stof, n, model, assen)
        elif n in WEG:      # de weg over de brug loopt door in de weg ernaast
            q = unreal.EditorAssetLibrary.load_asset(MAP + "/materialen/M_grond_" + n) or hard(n, assen)
        else:
            continue
        if q:
            m.set_material(i, q)


def kade(n, assen):
    """De vaste delen: de kades met alles erop, de brug en de oever."""
    m = mesh(n)
    bekleed(m, n, assen)
    if n == "route_sluis":
        sluisgras(m)
    probeer("nanite " + n, nanite, m)
    zet_model(m, n)


def beweegt(n, assen):
    """Deuren, schuiven en kolkmuren: de C++-code zet ze neer."""
    m = mesh(n)
    bekleed(m, n, assen)
    probeer("nanite " + n, nanite, m)
    return m
