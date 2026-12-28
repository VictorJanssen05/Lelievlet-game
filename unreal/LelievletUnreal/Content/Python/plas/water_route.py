"""Het water van de vaarroute: achter de sluis staat het hoger, en op het land is geen water. Dezelfde regels als zeilkern/route/sluizen.cpp."""
import json
import math
import os

from .basis import BRON

# Route = (1 als er een vaarroute is, hoek x en z van de kaart Oever), Peilen = m boven de plas: (Boezem, Schie, kolk 1, kolk 2)
INVOER = (("Route", (0.0, 0.0, 0.0)), ("Peilen", (1.35, 1.95, 0.0, 1.35)))
OEVER_OOST = -780.0      # m: tot hier loopt de kaart; zeilkern/route/sluizen.h (BRUG_OOST)
PLANK = 0.063            # m van de lijn waar het peil verspringt tot het midden van de planken van een dichte deur, naar het hoge water toe (gereedschap/sluis/deuren.py)
VER = 25.0               # m land achter de oever: daarbinnen ligt de grond hoger dan het water


def gebied_code(net=False):
    """HLSL: tilt p op naar hoe hoog het water daar staat. p in meters ten opzichte van het net.

    net: voor de hoekpunten van het net. Die schuiven bij de deuren naar de planken toe, de ene kant net ervoor en de andere net erachter.
    Anders zakt het water over een heel vak van het net en steekt die helling door de deur. s = hoe ver de hoekpunten daar hooguit uit elkaar liggen."""
    with open(os.path.join(BRON, "route.json"), encoding="utf-8") as f:
        sluizen = json.load(f)["sluizen"]
    code = "if (Route.x > 0.5 && p.x + Plek.x <= %.1f) {\n  float peil = Peilen.x, dwars, langs;\n  float2 m = p.xz + Plek.xy, d;\n" % OEVER_OOST
    if net:
        code += "  float e, s = clamp(0.05 * length(p.xz) - 0.1, 0.42, 5.0);\n"
    for nr, s in reversed(list(enumerate(sluizen))):      # de eerste sluis telt het zwaarst
        (ax, az), (bx, bz), half = s["a"], s["b"], s["half"]
        lang = math.hypot(bx - ax, bz - az)
        rx, rz = (bx - ax) / lang, (bz - az) / lang
        code += "  d = m - float2(%.4f, %.4f);\n" % (ax, az)
        code += "  dwars = abs(dot(d, float2(%.6f, %.6f)));\n" % (rz, -rx)
        code += "  langs = dot(d, float2(%.6f, %.6f)) %s max(%.4f - dwars, 0.0) * 0.331;\n" % (rx, rz, "+" if nr == 0 else "-", half)
        if net:
            hoog = -PLANK if nr == 0 else PLANK
            for deur in (0.0, lang):
                code += "  e = langs - %.4f;\n  if (abs(e) < s && dwars < %.4f) p.xz += float2(%.6f, %.6f) * ((e %s 0.0 ? %.4f : %.4f) - e);\n" % (
                    deur, half + 1.0, rx, rz, ">" if deur else ">=", hoog + 0.02, hoog - 0.02)
        kolk = "langs >= 0.0 && langs <= %.4f && dwars < %.4f" % (lang, half + 0.6)
        if nr == 0:
            code += "  if (langs >= 0.0) peil = (%s) ? Peilen.z : 0.0;\n" % kolk
        else:
            code += "  if (langs > %.4f) peil = Peilen.y;\n  else if (%s) peil = Peilen.w;\n" % (lang, kolk)
    return code + "  p.y += peil;\n}\n"


def masker_code():
    """HLSL: geen water op het land. Oever is de afstand tot de oever, 0..1 voor -32..32 m; OeverMaat = 1 / breedte en hoogte van die kaart (m)."""
    return """if (Route.x > 0.5) {
  float2 m = q.xz + Plek.xy;
  float2 uv = (m - Route.yz) * OeverMaat.xy;
  if (m.x < %.1f && (any(uv < 0.0) || any(uv > 1.0) || Oever.SampleLevel(OeverSampler, uv, 0).r > %.4f)) return 0.0;
}
""" % (OEVER_OOST, (VER + 32.0) / 64.0)
