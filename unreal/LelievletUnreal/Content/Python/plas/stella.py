"""De vletten van scouting Stella Maris, de buren van Maasgroep 18: donkerblauwe band met de naam, rode randen, grijze romp en binnenkant.

Nagemaakt naar een foto van Victor. Het model is dezelfde afgemeerde vlet als de Bootjes in Harderhaven; hier krijgt elke boot andere stoffen.
De vakken stootrand en dolboord en het plaatje met de naam maakt gereedschap/stella_maris.py.
Hun sleper en kajuitboot krijgen dezelfde kleuren uit een plaatje van gereedschap/stella_schepen.py; de kajuitboot deint in plas/haven.py.
"""
import unreal

from .bootverf import F2, F3, HART, RUIS, glans
from .inlezen import KLAAR, plaatje, slots
from .materialen import bewaar, hlsl, knoop, naar_lokaal, nieuw_materiaal
from .ondergrond import instellen

# lineair, van de foto maar iets schoner: die is op een grijze dag gemaakt
BLAUW, GRIJS, BINNEN, ROOD = (0.020, 0.032, 0.066), (0.215, 0.230, 0.245), (0.290, 0.306, 0.322), (0.560, 0.030, 0.026)
NAAM = (-0.90, 0.26, 0.045, 0.165)      # m: van achter tot voor, hoe ver boven de stootrand, en hoe hoog
SCHIP = "stella_schip"                    # het vak van de sleper en de kajuitboot
WATER = -0.10                            # m: hier ligt het water tegen de romp


def _lak(naam, code, assen, met_naam=False):
    """Gladde lak; code geeft de kleur K op plek p, in de assen van het spel."""
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    plek = naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -1500, 100), 100)
    begin = "float3 p = %s;\n" % assen.hlsl_naar_spel("P")
    invoer = [("P", plek, "")]
    if met_naam:      # aan elke kant van links naar rechts te lezen
        achter, voor, op, hoog = NAAM
        uv = hlsl(m, begin + HART + "float langs = (p.x - %.3f) / %.3f;\nreturn float2(p.z < 0.0 ? 1.0 - langs : langs, 1.0 - (p.y - hart - %.3f) / %.3f);"
                  % (achter, voor - achter, op, hoog), invoer, F2, 300)
        t = knoop(m, unreal.MaterialExpressionTextureSample, -900, 300, texture=instellen(plaatje("stella_maris"), unreal.TextureCompressionSettings.TC_MASKS, False),
                  sampler_type=unreal.MaterialSamplerType.SAMPLERTYPE_MASKS)
        if not any(unreal.MaterialEditingLibrary.connect_material_expressions(uv, "", t, pin) for pin in ("UVs", "Coordinates")):
            raise RuntimeError("de naam van Stella Maris is niet verbonden")
        invoer += [("U", uv, ""), ("T", t, "RGB")]
    glans(m, hlsl(m, RUIS + begin + code + "return K * lerp(0.92, 1.05, s.n(p * 3.1));", invoer, F3, 100))
    return bewaar(m)


def _kleur(k):
    return "float3(%.3f, %.3f, %.3f)" % k


def stoffen(assen):
    """De vier lakken, elk los in KLAAR: plas/stand.py onthoudt ze zo als Unreal tussendoor opnieuw start."""
    romp = HART + ("float3 K = lerp(%s, %s, smoothstep(hart - 0.003, hart + 0.003, p.y));\n" % (_kleur(GRIJS), _kleur(BLAUW))
                   + "float alg = smoothstep(%.3f, %.3f, p.y - 0.03 * s.n(p * 7.0));\n" % (WATER + 0.05, WATER)      # een vaal randje waar het water staat
                   + "K = lerp(K, float3(0.150, 0.150, 0.085), 0.7 * alg);\n"
                   + "bool hier = abs(p.z) > 0.5 && all(U > 0.0) && all(U < 1.0);\nK = lerp(K, 0.72, hier ? T.r : 0.0);\n")
    effen = "float3 K = %s;\n"
    code = {"romp": romp, "roer": "float3 K = lerp(%s, %s, smoothstep(0.371, 0.377, p.y));\n" % (_kleur(GRIJS), _kleur(BLAUW)),
            "binnen": effen % _kleur(BINNEN), "rood": effen % _kleur(ROOD)}
    for vak, tekst in code.items():
        naam = "M_stella_" + vak
        if not KLAAR.get(naam):
            KLAAR[naam] = _lak(naam, tekst, assen, vak == "romp")
    return {vak: KLAAR["M_stella_" + vak] for vak in code}


def schepen_plaat():
    return instellen(plaatje("stella_schepen"), unreal.TextureCompressionSettings.TC_DEFAULT, True)


def sleper(m):
    """Verf wat in haven_boten bij de sleper van Stella Maris hoort."""
    s = nieuw_materiaal("M_stella_schip")
    s.set_editor_property("used_with_nanite", True)
    plek = naar_lokaal(s, knoop(s, unreal.MaterialExpressionWorldPosition, -1500, 100), 100)
    t = knoop(s, unreal.MaterialExpressionTextureSample, -900, 300, texture=schepen_plaat())
    glans(s, hlsl(s, RUIS + "return T * lerp(0.92, 1.05, s.n(P * 0.031));", [("P", plek, ""), ("T", t, "RGB")], F3, 100))
    m.set_material(slots(m).index(SCHIP), bewaar(s))


def stella_maris(c, m, assen):
    """Schilder deze afgemeerde vlet; de volgorde van de vakken zonder naam is die van _bootje in neerzetten.py."""
    q = stoffen(assen)
    namen = slots(m)
    lak, effen = [n for n in namen if n.startswith("lak_")], [n for n in namen if n.startswith("mat_")]
    kleed = {lak[0]: "romp", lak[1]: "roer", effen[0]: "binnen", effen[1]: "rood", "stootrand": "rood", "dolboord": "rood"}
    for i, naam in enumerate(namen):
        if naam in kleed:
            c.set_material(i, q[kleed[naam]])
