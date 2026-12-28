"""De stoffen van de botenloods en de helling van Maasgroep 18: gestorte vloer, gepleisterde wanden, staal, hout, roest, glas en licht.

De modellen komen uit gereedschap/loods, de foto's uit gereedschap/grond/texturen.py. uv 0 = meters op de foto, uv 1 = (eigen getal, nummer van de verf).
Alle verf staat in Bron/loods_verf.json, zodat het hele gebouw met een handvol stoffen toe kan: elke stof meer is een keer extra tekenen.
"""
import json
import os

import unreal

from .basis import BRON, MP, probeer
from .inlezen import KLAAR, bewaar_als, mesh, nanite, plaatje, slots
from .materialen import bewaar, getal, hlsl, kleur, knoop, vast
from .neerzetten import zet_model
from .ondergrond import F1, F2, F3, RUIS, foto, instellen, monster, nieuw, plek

REEKS = "M_loods1_"      # hoger maken als de code hieronder verandert: een deelbouw houdt wat er al is (plas/deel.py)
# stof: (foto, maat van de foto in m, houdt de foto zijn eigen kleur, hoeveel de kleur per stuk verschilt, waar hij vuil van wordt)
STOFFEN = {
    "loods_vloer": ("loodsvloer", 2.4, True, 0.05, "vloer"),
    "loods_wand": ("pleister", 1.6, False, 0.0, "wand"),
    "loods_beton": ("hellingbeton", 2.6, True, 0.07, "water"),
    "loods_roest": ("roest", 1.0, True, 0.15, "water"),
    "loods_staal": ("staalverf", 1.0, False, 0.06, ""),
    "loods_hout": ("fijnhout", 1.0, False, 0.12, ""),
    "loods_delen": ("steigerhout", 0.85, False, 0.28, ""),
    "loods_verf": (None, 1.0, False, 0.08, ""),
    "loods_doek": (None, 1.0, False, 0.05, ""),
}
# gemiddelde kleur (lineair) en ruwheid van de foto's die hun kleur van de verf krijgen, zodat de verf precies uitkomt
GEMIDDELD = {"pleister": (0.491, 0.492, 0.490, 0.907), "staalverf": (0.501, 0.501, 0.502, 0.503), "fijnhout": (0.491, 0.491, 0.486, 0.723), "steigerhout": (0.261, 0.206, 0.149, 0.509)}
VUIL = {
    # olievlekken en looppaden
    "vloer": "float vlek = smoothstep(0.70, 0.86, s.n(P.xz * 0.9) * 0.7 + s.n(P.xz * 5.0) * 0.3);\nk *= lerp(0.86, 1.08, s.n(P.xz * 0.35)) * lerp(1.0, 0.45, vlek);\n",
    # opspattend vuil vlak boven de vloer; P.y telt vanaf het water, de vloer ligt op 0,75
    "wand": "float hoog = P.y - 0.75;\nfloat rand = s.n(float2(P.x + P.z, hoog) * float2(2.3, 5.0));\nk *= lerp(0.72, 1.0, smoothstep(0.0, 0.30, hoog - 0.18 * rand)) * lerp(0.94, 1.04, s.n(float2(P.x + P.z, hoog * 0.6) * 0.7));\n",
    # algen tot waar de golven komen, en een natte rand
    "water": "float rand = s.n(P.xz * 1.7) * 0.6 + s.n(P.xz * 9.0) * 0.4;\nfloat alg = smoothstep(0.30, 0.02, P.y + 0.22 * (rand - 0.5));\n"
             "k = lerp(k, k * float3(0.42, 0.50, 0.26) + float3(0.012, 0.018, 0.006), 0.85 * alg);\nk *= lerp(1.0, 0.5, smoothstep(0.14, 0.05, P.y + 0.06 * rand));\n",
    "": "",
}


def _verf():
    with open(os.path.join(BRON, "loods_verf.json"), encoding="utf-8") as f:
        return json.load(f)


def _tabel(waarden, soort):
    """Een rij verfkleuren of getallen in de code, op te zoeken met het nummer in uv 1."""
    n = len(waarden)
    regel = ", ".join("float3(%.4f, %.4f, %.4f)" % tuple(w) if soort == "float3" else "float2(%.3f, %.3f)" % tuple(w) for w in waarden)
    return "static const %s Verf[%d] = { %s };\nint nr = clamp((int)(E.y + 0.5), 0, %d);\n" % (soort, n, regel, n - 1)


def stof(naam, assen):
    if REEKS + naam in KLAAR:
        return KLAAR[REEKS + naam]
    bron, maat, eigen_kleur, verschil, vuil = STOFFEN[naam]
    verf = _verf()
    m = nieuw(REEKS + naam)
    stuk = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 500, coordinate_index=1)
    p = plek(m, assen)
    invoer, code = [("P", p, ""), ("E", stuk, "")], RUIS + _tabel([v[:3] for v in verf], "float3") + "float3 k = Verf[nr];\n"
    ruw_in, ruw = [("E", stuk, "")], _tabel([v[3:5] for v in verf], "float2") + "float r = Verf[nr].y;\n"
    if bron:
        uv0 = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 200)
        uv = hlsl(m, "return U / %.3f;" % maat, [("U", uv0, "")], F2, 200)
        k, n, r = (monster(m, foto(bron, q), uv, q, 200 + 200 * i) for i, q in enumerate(("kleur", "normaal", "ruw")))
        invoer.append(("K", k, "RGB"))
        code += "k *= K;\n" if eigen_kleur else "k *= K / float3(%.3f, %.3f, %.3f);\n" % GEMIDDELD[bron][:3]
        ruw_in.append(("R", r, "G"))
        ruw += "r = clamp(R, 0.35, 1.0);\n" if eigen_kleur else "r = clamp(r + 0.7 * (R - %.3f), 0.12, 1.0);\n" % GEMIDDELD[bron][3]
        vast(n, "RGB", MP.MP_NORMAL)
        vast(r, "R", MP.MP_AMBIENT_OCCLUSION)
    code += VUIL[vuil] + "return saturate(k * lerp(%.2f, %.2f, E.x));" % (1 - verschil, 1 + verschil)
    if vuil == "water":
        ruw_in.append(("P", p, ""))
        ruw += "r = lerp(r, 0.18, smoothstep(0.14, 0.04, P.y));\n"
    vast(hlsl(m, code, invoer, F3, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(m, ruw + "return r;", ruw_in, F1, 800), "", MP.MP_ROUGHNESS)
    vast(hlsl(m, _tabel([v[3:5] for v in verf], "float2") + "return Verf[nr].x;", [("E", stuk, "")], F1, 1000), "", MP.MP_METALLIC)
    KLAAR[REEKS + naam] = bewaar(m)
    return KLAAR[REEKS + naam]


def beeld():
    """Foto's, het schoolbord en de bordjes: een verzamelplaat."""
    if REEKS + "beeld" in KLAAR:
        return KLAAR[REEKS + "beeld"]
    m = nieuw(REEKS + "beeld")
    t = instellen(plaatje("loods_beeld", ".jpg"), unreal.TextureCompressionSettings.TC_DEFAULT, True)
    vast(knoop(m, unreal.MaterialExpressionTextureSample, -900, 0, texture=t), "RGB", MP.MP_BASE_COLOR)
    vast(getal(m, 0.45, 500), "", MP.MP_ROUGHNESS)
    KLAAR[REEKS + "beeld"] = bewaar(m)
    return KLAAR[REEKS + "beeld"]


def licht():
    """Tl-buizen en de stallamp: ze lijken aan; het echte licht zet VletHelling.cpp neer."""
    if REEKS + "licht" in KLAAR:
        return KLAAR[REEKS + "licht"]
    m = nieuw(REEKS + "licht")
    vast(kleur(m, 0.8, 0.8, 0.78), "", MP.MP_BASE_COLOR)
    vast(kleur(m, 9.0, 8.7, 7.9, y=200), "", MP.MP_EMISSIVE_COLOR)
    KLAAR[REEKS + "licht"] = bewaar(m)
    return KLAAR[REEKS + "licht"]


def glas():
    """Dun, helder glas: bijna alles gaat erdoor, en schuin erlangs spiegelt het."""
    if REEKS + "glas" in KLAAR:
        return KLAAR[REEKS + "glas"]
    m = nieuw(REEKS + "glas")
    m.set_editor_property("used_with_nanite", False)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_TRANSLUCENT)
    m.set_editor_property("translucency_lighting_mode", unreal.TranslucencyLightingMode.TLM_SURFACE_PER_PIXEL_LIGHTING)
    m.set_editor_property("two_sided", True)
    vast(kleur(m, 0.02, 0.03, 0.03), "", MP.MP_BASE_COLOR)
    vast(getal(m, 0.05, 500), "", MP.MP_ROUGHNESS)
    schuin = knoop(m, unreal.MaterialExpressionFresnel, -600, 700, exponent=4.0, base_reflect_fraction=0.10)
    vast(hlsl(m, "return lerp(0.08, 0.6, saturate(F));", [("F", schuin, "")], F1, 700), "", MP.MP_OPACITY)
    KLAAR[REEKS + "glas"] = bewaar(m)
    return KLAAR[REEKS + "glas"]


def bekleed(m, assen):
    for i, n in enumerate(slots(m)):
        q = probeer("loods " + n, stof, n, assen) if n in STOFFEN else probeer("loods licht", licht) if n == "loods_licht" else probeer("loods beeld", beeld) if n == "loods_beeld" else None
        if q:
            m.set_material(i, q)


def stap(n, assen):
    return gebouw(n, assen) if n.startswith("haven_") else beweegt(n, assen)


def gebouw(n, assen):
    """Wat vaststaat: het gebouw met de helling, het glas en de losse spullen (die hebben hun eigen foto's in het bestand)."""
    m = mesh(n)
    if n.endswith("_glas"):
        q = probeer("loods glas", glas)
        if q:
            m.set_material(0, q)
        probeer("nanite uit " + n, nanite, m, False)      # Nanite kan geen doorzichtige stof tekenen
        return zet_model(m, n, schaduw=False)      # anders komt er geen daglicht door de ramen
    bekleed(m, assen)
    probeer("nanite " + n, nanite, m)
    return zet_model(m, n)


def beweegt(n, assen):
    """Deuren, kar, wielen en bokken: de C++-code zet ze neer."""
    m = mesh(n)
    if any(q.startswith("loods_") for q in slots(m)):
        bekleed(m, assen)
        probeer("nanite " + n, nanite, m)
    elif n.endswith("_vlam"):
        probeer("nanite uit " + n, nanite, m, False)
    bewaar_als(m, n)
