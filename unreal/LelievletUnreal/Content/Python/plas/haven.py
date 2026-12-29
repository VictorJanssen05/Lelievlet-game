"""Wat er in de haven beweegt: de boten van de jachthavens, de zeeschouw Aphrodite, en het materiaal van de spetters."""
import json
import os

import unreal

from .basis import BRON, MP, eal, mel, zeg
from .bootverf import F1, F3, RUIS, plek
from .inlezen import bewaar_als, mesh, nanite, plaatje, slots
from .materialen import bewaar, getal, hlsl, knoop, lijnen_dikker, nieuw_materiaal, vast
from .motorverf import motorverf
from .neerzetten import schaduw_vast, zet_model
from .ondergrond import instellen
from .stella import SCHIP, schepen_plaat


# Hoe elke rij van het palet eruitziet; de volgorde staat in gereedschap/jachten/kleuren.py: lak, dek, doek, glas, hout, metaal, rubber, onder water.
# P = plek in meters (z omhoog), W = plek op de boot (langs, en dwars of hoog), D = afstand tot de camera in cm, F = getal van de boot.
KLEUR = """int s0 = int(U.y * 8.0);
float n = s.n(P * 2.3 + F * 40.0), fijn = s.n(P * 9.0);
float3 K = T;
if (s0 == 0) K *= lerp(0.93, 1.03, n) * lerp(float3(1, 1, 1), float3(0.70, 0.68, 0.58), smoothstep(0.42, 0.06, P.z + 0.12 * fijn) * 0.55);
else if (s0 == 1) K *= lerp(0.84, 1.04, n) * lerp(0.94, 1.04, fijn);
else if (s0 == 2) K *= lerp(0.80, 1.10, s.n(P * float3(4.0, 4.0, 1.6) + F * 17.0)) * lerp(0.95, 1.04, fijn);
else if (s0 == 4) {
    float lat = W.y * 14.0, naad = smoothstep(0.42, 0.48, abs(frac(lat) - 0.5));
    K *= lerp(0.78, 1.15, frac(sin(floor(lat) * 12.99 + F * 78.2) * 43758.5)) * lerp(0.82, 1.10, s.n(float3(W.x * 2.5, W.y * 70.0, F * 9.0)));
    K *= 1.0 - 0.60 * naad * smoothstep(3500.0, 900.0, D);
}
else if (s0 == 6) K *= lerp(0.80, 1.05, fijn);
else if (s0 == 7) K = lerp(K, float3(0.045, 0.055, 0.025), 0.55 * n);
return K;"""
RUW = """int s0 = int(U.y * 8.0);
float n = s.n(P * 2.1 + F * 40.0);
if (s0 == 0) return 0.20 + 0.16 * n;
if (s0 == 1) return 0.60 + 0.10 * n;
if (s0 == 2) return 0.86;
if (s0 == 3) return 0.07;
if (s0 == 4) return 0.40 + 0.18 * n;
if (s0 == 5) return 0.26 + 0.12 * n;
if (s0 == 6) return 0.55;
return 0.75;"""


def jachtboten(m, naam, assen):
    """Ruim honderd boten in een model, van gereedschap/jachten. Elk punt heeft in uv 1 en 2 waar het heen gaat als zijn boot rolt (m per rad) en
    waar in de golf die boot begint; zie gereedschap/export/haven.gd en shaders/terrein/havenboot.gdshader. uv 3 is de plek op de boot."""
    vakken = slots(m)
    if "jachten" not in vakken:
        raise RuntimeError("%s heeft nog de boten van Godot: draai gereedschap/jachten/maak_jachten.py" % naam)
    for i, vak in enumerate(vakken):      # in de haven van de Maasgroep ligt ook de kajuitboot van Stella Maris, met zijn eigen plaatje
        m.set_material(i, _deinend("M_stella_kajuit", schepen_plaat(), assen, False) if vak == SCHIP else _deinend("M_" + naam.replace("/", "_"), palet(), assen, True))
    nanite(m)
    c = zet_model(m, naam)
    c.set_editor_property("world_position_offset_disable_distance", 20000)      # verder dan 200 m zie je het niet
    schaduw_vast(c)
    eal.save_loaded_asset(m)


def walboten(m, naam, assen):
    """De boten op de kant (gereedschap/jachten/maak_wal.py): dezelfde stoffen, maar ze deinen niet."""
    m.set_material(0, _deinend("M_" + naam, palet(), assen, True, False))
    nanite(m)
    schaduw_vast(zet_model(m, naam))
    eal.save_loaded_asset(m)


def aphrodite(assen):
    """De zeeschouw aan de kade (gereedschap/aphrodite/maak_aphrodite.py). Ze deint: VletEffect.cpp vindt haar aan haar tag, met haar nummer in haven_vletten."""
    naam = "haven_aphrodite"
    m = mesh(naam)
    motorverf(m, naam)
    lijnen_dikker(m, naam)
    nanite(m)
    with open(os.path.join(BRON, "scene.json"), encoding="utf-8") as f:
        nr, p = next((i, q) for i, q in enumerate(json.load(f)["haven_vletten"]) if q[0] == naam)
    c = zet_model(m, naam)
    c.set_mobility(unreal.ComponentMobility.MOVABLE)
    c.get_owner().set_editor_property("tags", ["ligt_%d" % nr])
    c.get_owner().set_actor_location_and_rotation(assen.punt(p[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-p[4]), False, True)
    eal.save_loaded_asset(m)


def sloepen(assen):
    """De sloepen van andere mensen (gereedschap/jachten/maak_sloepen.py). Ze staan niet in het level: Source/VletSloepen.cpp laat ze varen."""
    stof = _deinend("M_sloep", palet(), assen, True, False)
    for i in range(3):
        m = mesh("sloep_%d" % i)
        m.set_material(0, stof)
        nanite(m)
        bewaar_als(m, "sloep_%d" % i)


def palet():
    return instellen(plaatje("jachten_palet"), unreal.TextureCompressionSettings.TC_DEFAULT, True)


def _uv(m, nr, y):
    return knoop(m, unreal.MaterialExpressionTextureCoordinate, -900, y, coordinate_index=nr)


def _deinend(naam, plaat, assen, soorten, deint=True):
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("two_sided", True)      # de boten zijn van losse vlakken: anders zie je door de helft van de kuip en het dek heen het water
    t = knoop(m, unreal.MaterialExpressionTextureSample, -600, 0, texture=plaat)
    p, a, b = plek(m), _uv(m, 1, 400), _uv(m, 2, 500)
    if soorten:
        f = hlsl(m, "return B.y;", [("B", b, "")], F1, 550)
        u = _uv(m, 0, 250)
        vast(hlsl(m, RUIS + KLEUR, [("P", p, ""), ("T", t, "RGB"), ("U", u, ""), ("W", _uv(m, 3, 350), ""), ("F", f, ""), ("D", knoop(m, unreal.MaterialExpressionPixelDepth, -900, 150), "")], F3, 100),
             "", MP.MP_BASE_COLOR)
        vast(hlsl(m, RUIS + RUW, [("P", p, ""), ("U", u, ""), ("F", f, "")], F1, 300), "", MP.MP_ROUGHNESS)
        vast(hlsl(m, "return int(U.y * 8.0) == 5 ? 0.9 : 0.0;", [("U", u, "")], F1, 350), "", MP.MP_METALLIC)
    else:
        vast(hlsl(m, RUIS + "return T * lerp(0.90, 1.04, s.n(P * 0.9)) * lerp(0.95, 1.03, s.n(P * 7.0));", [("P", p, ""), ("T", t, "RGB")], F3, 100), "", MP.MP_BASE_COLOR)
        vast(hlsl(m, RUIS + "return 0.24 + 0.20 * s.n(P * 2.1);", [("P", p, "")], F1, 300), "", MP.MP_ROUGHNESS)
    if not deint:
        return bewaar(m)
    tijd = knoop(m, unreal.MaterialExpressionTime, -900, 600)
    code = ("float f = B.y * 6.2832;\nfloat rol = 0.012 * sin(T * 1.35 + f) + 0.006 * sin(T * 2.1 + f * 3.0);\n"
            "float3 d = float3(A.x, A.y, B.x) * rol + float3(0.0, 0.018 * sin(T * 1.05 + f * 2.0), 0.0);\nreturn %s;" % assen.hlsl_naar_unreal("d"))
    vast(hlsl(m, code, [("A", a, ""), ("B", b, ""), ("T", tijd, "")], F3, 400), "", MP.MP_WORLD_POSITION_OFFSET)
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
