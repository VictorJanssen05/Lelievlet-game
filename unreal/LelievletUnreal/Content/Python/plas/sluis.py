"""De stoffen van de sluizen: metselwerk, dekstenen, deurhout, beschoeiing en dakpannen, met aangroei en een natte rand die met het water meegaat.

De modellen komen uit gereedschap/sluis, de foto's uit gereedschap/grond/texturen.py. uv 0 = meters op de foto, uv 1 = (eigen getal, welk water).
De C++-code (VletSluis.cpp) vult Peil van de deuren en de kolk; op de vaste modellen staan de waterstanden van de route.
"""
import json
import os

import unreal

from .basis import BRON, MAP, MP, eal, probeer, zeg
from .gevel import _normaal
from .inlezen import bewaar_als, mesh, nanite, slots
from .materialen import bewaar, hlsl, knoop, naar_lokaal, vast
from .neerzetten import groep, schaduw_vast, zet_model
from .ondergrond import F1, F2, F3, RUIS, foto, hard, monster, nieuw, plek, sluisgras
from .waterkant import vast_materiaal

# stof: (foto, maat van de foto in m, tint, hoeveel contrast van de foto blijft, hoe sterk de kleur per stuk verschilt, aangroei)
STOFFEN = {
    "sluis_muur": ("sluismuur", 2.0, (0.95, 0.93, 0.90), 1.0, 0.0, 1.0),
    "sluis_deksteen": ("beton", 1.7, (1.15, 1.12, 1.05), 0.7, 0.25, 0.6),
    "sluis_tegel": ("stoep", 1.8, (0.92, 0.88, 0.80), 1.0, 0.0, 0.7),
    "sluis_baksteen": ("sluissteen", 2.0, (0.80, 0.78, 0.76), 1.0, 0.0, 0.8),
    "sluis_deurhout": ("steigerhout", 0.85, (0.40, 0.34, 0.28), 1.0, 0.45, 1.0),
    "sluis_paalhout": ("steigerhout", 0.85, (0.52, 0.47, 0.41), 1.0, 0.45, 1.0),
    "sluis_steigerhout": ("steigerhout", 0.85, (0.95, 0.93, 0.90), 1.0, 0.45, 0.0),
    "sluis_gevel": ("pleister", 2.0, (0.60, 0.62, 0.66), 1.0, 0.0, 0.0),
    "sluis_dakpannen": ("dakpannen", 1.5, (1.0, 1.0, 1.0), 1.0, 0.0, 0.0),
    "sluis_dakpannen_oud": ("dakpannen", 1.5, (0.38, 0.54, 0.68), 0.85, 0.0, 0.8),      # het huisje bij de Bergsluis: bruinrood en vuil (luchtfoto)
}
WEG = ("stoep", "asfalt", "fietspad")
# Peil = (kolk, buiten voor de eerste deur, buiten voorbij de tweede deur, tot hier is de muur van de kolk nat), in m boven de plas
PEIL = {"route_kade_1": (1.35, 1.35, 1.95, 1.35), "sluis_kolk_1": (1.35, 1.35, 1.95, 1.35)}
GEWOON = (0.0, 1.35, 0.0, 0.0)
LIJN = (RUIS + "float w = E.y < 0.5 ? Peil.x : E.y < 1.5 ? Peil.y : Peil.z;\n"
        "bool boven = %(boven)s;\n"
        "float2 q = boven ? P.xz : float2(%(langs)s, P.y);\n"
        "float rand = s.n(q * float2(1.3, 0.8)) * 0.6 + s.n(q * float2(9.0, 3.0)) * 0.3 + s.n(q * 31.0) * 0.1;\n"
        "float natlijn = E.y < 0.5 ? max(Peil.x, Peil.w) : w;\n"
        "float nat = smoothstep(natlijn + 0.16, natlijn + 0.02, P.y + 0.10 * rand);\n")
# waar je bent langs de muur, welke kant hij ook op staat; een deur draait, dus daar op het blad zelf, anders schuiven de vlekken mee
VAST = {"langs": "N.x * N.z > 0.0 ? P.x - P.z : P.x + P.z", "boven": "abs(N.y) > 0.7"}      # boven: je kijkt erop, daar druipt niets
DRAAIT = {"langs": "N.x", "boven": "false"}
KLEUR = (LIJN + "float3 k = lerp((float3)0.23, K, %(vlak).2f) * float3(%(r).3f, %(g).3f, %(b).3f);\n"
         "k *= lerp(1.0 - %(eigen).2f, 1.0 + %(eigen).2f, E.x) * lerp(0.82, 1.12, s.n(q * 0.45));\n"
         # vuile strepen die van de rand omlaag lopen, en mos in de donkere voegen
         "float drup = s.n(float2(q.x * 7.0, q.y * 0.35)) * 0.7 + s.n(float2(q.x * 23.0, q.y * 0.9)) * 0.3;\n"
         "float a = %(alg).2f;\n"
         "k *= boven ? lerp(1.0 - 0.30 * a, 1.0, smoothstep(0.25, 0.60, s.n(q * 1.1) * 0.6 + s.n(q * 5.0) * 0.4)) : 1.0 - 0.40 * a * smoothstep(0.50, 0.78, drup);\n"
         # de hoogste stand waar het water ooit komt: daaronder hangt een groene baard van algen, naar onderen donkerder, en erboven zit een bleke kalkrand
         "float hoog = E.y < 0.5 ? max(Peil.y, Peil.z) : w;\n"
         "float diep = hoog - P.y + 0.24 * (drup - 0.5) + 0.12 * (rand - 0.5);\n"
         "float alg = a * smoothstep(-0.05, 0.05, diep);\n"
         "float kalk = a * smoothstep(-0.02, -0.12, diep) * smoothstep(-0.38, -0.14, diep) * rand;\n"
         "k = lerp(k, k * 1.35 + 0.02, 0.6 * kalk);\n"
         "float mos = a * (1.0 - alg) * smoothstep(boven ? 0.23 : 0.17, 0.07, dot(K, float3(0.3, 0.6, 0.1))) * smoothstep(0.40, 0.62, s.n(q * 1.3));\n"
         "k = lerp(k, float3(0.050, 0.068, 0.014) * lerp(0.6, 1.4, s.n(q * 40.0)), 0.85 * mos);\n"
         "float draad = lerp(0.55, 1.45, s.n(float2(q.x * 42.0, q.y * 2.4)));\n"
         "float vlek = smoothstep(0.30, 0.70, s.n(q * float2(3.1, 2.2)) * 0.6 + s.n(q * 13.0) * 0.4);\n"      # hier en daar is de steen kaler
         "float3 slijm = lerp(float3(0.026, 0.032, 0.010), float3(0.009, 0.010, 0.006), smoothstep(0.0, 0.6, diep + 0.35 * (s.n(q * 2.3) - 0.5))) * draad * lerp(0.35, 1.25, vlek);\n"
         "k = lerp(k, k * lerp(float3(0.42, 0.42, 0.28), float3(0.20, 0.22, 0.13), vlek) + slijm, 0.95 * alg);\n"
         "return k * lerp(1.0, 0.42, nat);")
# Kades en terras: geen twee tegels zijn even licht (dronefoto van Victor). U = plek op de foto; daarop liggen 6 rijen van 3 tegels, om en om een halve verschoven.
TEGELS = ("float rij = floor(U.y * 6.0);\n"
          "float2 nr = float2(floor(U.x * 3.0 + 0.5 * (1.0 - abs(fmod(rij, 2.0)))), rij);\n"
          "float2 lot = frac(sin(float2(dot(nr, float2(12.99, 78.23)), dot(nr, float2(39.35, 11.14)))) * 4375.85);\n"
          "K *= lerp(0.72, 1.16, lot.x) * lerp(float3(0.95, 0.99, 1.06), float3(1.05, 1.0, 0.93), lot.y);\n")
RUW = LIJN + "return lerp(clamp(R * 0.9 + 0.12, 0.45, 1.0), 0.16 + 0.12 * rand, nat);"


# Verf en zink van de kolk (zelfde kleuren als STOF in gereedschap/sluis/bouw.py): kleur, metaal, ruw
VERF = {"zink": ((0.34, 0.36, 0.37), 0.85, 0.42), "wit": ((0.70, 0.70, 0.67), 0.0, 0.45), "zwart": ((0.010, 0.010, 0.011), 0.0, 0.5), "rood": ((0.46, 0.014, 0.012), 0.0, 0.42)}
AANSLAG = LIJN + ("float vuil = smoothstep(0.10, -0.15, P.y - (E.y < 0.5 ? max(Peil.y, Peil.z) : w) + 0.3 * (rand - 0.5));\n"
                  "vuil = max(0.12 * s.n(q * 5.0), vuil * lerp(0.55, 1.0, s.n(q * 6.0)));\n")


def groen(assen):
    """Varens en gras in de voegen van de kolk (gereedschap/sluis/muurgroen.py). Ze groeien schuin uit de muur naar het licht."""
    with open(os.path.join(BRON, "sluisgroen.json"), encoding="utf-8") as f:
        d = json.load(f)
    for soort, rijen in d.items():
        model = bewaar_als(eal.load_asset(MAP + "/vlet/groei_" + soort), "sluisgroen_" + soort)
        model.set_material(0, vast_materiaal(soort, "", "sluisgroen", 0.0))
        nanite(model, True, True)
        eal.save_loaded_asset(model)
        comp = groep("Sluisgroen " + soort, model, unreal.HierarchicalInstancedStaticMeshComponent)
        comp.set_editor_property("world_position_offset_disable_distance", 3000)
        probeer("schaduw sluisgroen", schaduw_vast, comp)
        plekken = []
        for t in rijen:      # plek, omhoog, opzij, breedte, hoogte
            draai = unreal.MathLibrary.make_rot_from_zx(assen.richting(t[3:6]), assen.richting(t[6:9]))
            plekken.append(unreal.Transform(assen.punt(t[:3]), draai, unreal.Vector(t[9], t[9], t[10])))
        comp.add_instances(plekken, False, True)
        zeg("sluisgroen: %d %s" % (len(rijen), soort))


def _invoer(m, model, assen):
    """Waar je bent, hoe ver langs de muur, uv 1 en de waterstanden: de vaste invoer van KLEUR, RUW en AANSLAG. En de code voor waar dat is."""
    p = plek(m, assen)
    draait = model.startswith(("sluis_deur_", "sluis_schuif_"))
    if draait:
        op_blad = naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -1200, 1100), 1100)
        n = hlsl(m, "return %s;" % assen.hlsl_naar_spel("P"), [("P", op_blad, "")], F3, 1100)
    else:
        n = _normaal(m, assen)
    stuk = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 500, coordinate_index=1)
    peil = knoop(m, unreal.MaterialExpressionVectorParameter, -900, 900, parameter_name="Peil", default_value=unreal.LinearColor(*PEIL.get(model, GEWOON)))
    return [("P", p, ""), ("N", n, ""), ("E", stuk, ""), ("Peil", peil, "RGBA")], DRAAIT if draait else VAST


def stof(naam, model, assen):
    bron, maat, tint, contrast, eigen, alg = STOFFEN[naam]
    m = nieuw("M_%s_%s" % (naam, model))
    uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 200)
    uv = hlsl(m, "return U / %s;" % ("float2(0.9, 1.8)" if naam == "sluis_tegel" else "%.3f" % maat), [("U", uv0, "")], F2, 200)
    k, n, r = (monster(m, foto(bron, q), uv, q, 200 + 200 * i) for i, q in enumerate(("kleur", "normaal", "ruw")))
    vaste, langs = _invoer(m, model, assen)
    code = KLEUR % dict(vlak=contrast, r=tint[0], g=tint[1], b=tint[2], eigen=eigen, alg=alg, **langs)
    tegel = naam == "sluis_tegel"
    vast(hlsl(m, (TEGELS if tegel else "") + code, [("K", k, "RGB")] + ([("U", uv, "")] if tegel else []) + vaste, F3, 0), "", MP.MP_BASE_COLOR)
    vast(n, "RGB", MP.MP_NORMAL)
    vast(hlsl(m, RUW % langs, [("R", r, "G")] + vaste, F1, 800), "", MP.MP_ROUGHNESS)
    vast(r, "R", MP.MP_AMBIENT_OCCLUSION)
    return bewaar(m)


def aanslag(naam, model, assen):
    """Verf en zink dat onder water hangt, zoals ladders en peilschalen: onder de hoogste waterstand een vuile groene laag."""
    (r, g, b), metaal, ruw = VERF[naam]
    m = nieuw("M_sluisverf_%s_%s" % (naam, model))
    vaste, langs = _invoer(m, model, assen)
    code = AANSLAG % langs
    groen = "float3(0.030, 0.034, 0.013) * lerp(0.5, 1.4, s.n(q * 17.0))"
    vast(hlsl(m, code + "return lerp(float3(%.3f, %.3f, %.3f), %s, 0.85 * vuil) * lerp(1.0, 0.6, nat);" % (r, g, b, groen), vaste, F3, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(m, code + "return lerp(%.2f, 0.0, vuil);" % metaal, vaste, F1, 400), "", MP.MP_METALLIC)
    vast(hlsl(m, code + "return lerp(%.2f, lerp(0.8, 0.2, nat), vuil);" % ruw, vaste, F1, 800), "", MP.MP_ROUGHNESS)
    return bewaar(m)


def bekleed(m, model, assen):
    """Elke stof van het model krijgt zijn foto. Verf en metaal komen al goed uit het glb-bestand, behalve wat in de kolk nat en groen wordt."""
    for i, n in enumerate(slots(m)):
        if n in STOFFEN:
            q = probeer("sluis " + n, stof, n, model, assen)
        elif n in VERF and model.startswith("sluis_kolk_"):
            q = probeer("aanslag " + n, aanslag, n, model, assen)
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
