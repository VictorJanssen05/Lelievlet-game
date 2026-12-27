"""Het hout van de steigers: verweerde planken met elk hun eigen tint, en palen die bij het water nat en groen zijn.

Het model komt uit gereedschap/steigers, de foto uit gereedschap/grond/texturen.py. uv 1 = (eigen getal per plank, soort: 0 dek, 1 balk, 2 paal).
"""
import unreal

from .basis import MP, probeer
from .inlezen import mesh, nanite
from .materialen import bewaar, hlsl, knoop, vast
from .neerzetten import zet_model
from .ondergrond import F1, F3, RUIS, foto, monster, nieuw, plek

HOUT = "steigerhout"      # zo heet het materiaal in de glb
WATER = "float w = P.y;\n"      # hoogte boven het water (m)
KLEUR = ("float2 p = P.xz;\n"
         "float3 k = K * lerp(0.72, 1.22, E.x) * lerp(float3(1.05, 1.0, 0.93), float3(0.95, 1.0, 1.05), frac(E.x * 7.3));\n"      # licht, donker, warm en koel
         "k *= lerp(0.82, 1.08, s.n(p * 0.7));\n"      # vlekken over meer planken heen
         "k *= E.y > 1.5 ? 0.62 : E.y > 0.5 ? 0.55 : 1.0;\n"      # palen en balken zijn donkerder
         "float nat = smoothstep(NAT, NAT * 0.28, w + 0.10 * s.n(float2(p.x + p.y, P.y) * 9.0));\n"
         "return lerp(k, k * float3(0.34, 0.42, 0.26), nat);")      # aangroei vlak boven het water
RUW = "return lerp(clamp(R + 0.12, 0.6, 1.0), 0.32, smoothstep(NAT * 0.86, NAT * 0.2, w));"


def hout(naam, assen, water=WATER, nat=0.42):
    """Elk model krijgt zijn eigen materiaal, dan kan een deel van het level opnieuw gebouwd worden. nat: tot hoe hoog (m) het hout nat en groen is."""
    m = nieuw("M_steiger_" + naam.replace("/", "_"))
    uv = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 200)
    stuk = knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, 500, coordinate_index=1)
    k, n, r = (monster(m, foto(HOUT, q), uv, q, 200 + 200 * i) for i, q in enumerate(("kleur", "normaal", "ruw")))
    p = plek(m, assen)
    kleur, ruw = ((RUIS if c is KLEUR else "") + water + c.replace("NAT", "%.2f" % nat) for c in (KLEUR, RUW))
    vast(hlsl(m, kleur, [("K", k, "RGB"), ("P", p, ""), ("E", stuk, "")], F3, 0), "", MP.MP_BASE_COLOR)
    vast(n, "RGB", MP.MP_NORMAL)
    vast(hlsl(m, ruw, [("R", r, "G"), ("P", p, "")], F1, 800), "", MP.MP_ROUGHNESS)
    return bewaar(m)


def lessteiger(m, naam, assen):
    """Dek en paal van een les of parkoers: hetzelfde hout."""
    m.set_material(0, hout(naam, assen))


def steigers(naam, assen):
    m = mesh(naam)
    m.set_material(0, hout(naam, assen))
    probeer("nanite " + naam, nanite, m)
    zet_model(m, naam)
