"""Schroefwater in het watermateriaal: leest de kaart van zeilkern/spel/schroefkaart.cpp (shaders/schroefwater.gdshaderinc).

Schroef: r = wit schuim, g = glad gewoeld water, b = kolken. SchroefMaat = (hoek x, hoek z ten opzichte van het net, grootte in m, 1 = staat aan).
"""

# de kaart loopt aan de rand af naar niets; een Custom-knoop kent geen losse functies, vandaar de define
LEES = """#define SW_UV(q) (((q) - SchroefMaat.xy) / SchroefMaat.z)
#define SW_RAND(u) (SchroefMaat.w * smoothstep(0.0, 0.05, min(min((u).x, 1.0 - (u).x), min((u).y, 1.0 - (u).y))))
#define SW_LEES(q) (Schroef.SampleLevel(SchroefSampler, SW_UV(q), 0).rgb * SW_RAND(SW_UV(q)))
float3 sw = SW_LEES(p.xz);
"""

# de wolken in het schroefwater zijn bulten, met fijn gewoel erop; levert float2 bult; ruis is de struct uit water.py
HELLING = """float2 bult = float2(0.0, 0.0);
if (sw.b > 0.01) {
  float2 g = float2(SW_LEES(p.xz + float2(0.24, 0.0)).b - sw.b,
    SW_LEES(p.xz + float2(0.0, 0.24)).b - sw.b) / 0.24;
  float2 q = wp * 3.6 + float2(T * 0.5, -T * 0.4);
  float h0 = ruis.v(q);
  float2 gewoel = float2(ruis.v(q + float2(0.35, 0.0)) - h0, ruis.v(q + float2(0.0, 0.35)) - h0) * 1.6;
  bult = clamp(g * 0.34, -0.5, 0.5) + gewoel * sw.b * (1.0 - smoothstep(25.0, 90.0, ver));
}
"""

# hoeveel van dit punt wit is: vol waar het vers is, daarna gaten, dan alleen nog draden
SCHUIM = """if (sw.r > 0.01) {
  float2 b = float2(ruis.v(wp * 1.7 + 3.1), ruis.v(wp * 1.7 + float2(8.3, 1.9))) - 0.5, q = wp + b * 0.5;
  float d1 = 1.0 - abs(2.0 * ruis.v(q * 2.6 + float2(T * 0.06, 0.0)) - 1.0), d2 = 1.0 - abs(2.0 * ruis.v(q * 6.1 - float2(0.0, T * 0.10)) - 1.0);
  float patroon = lerp(0.50 * d1 + 0.32 * d2 + 0.18 * ruis.v(wp * 19.0 + float2(T * 0.7, -T * 0.5)), 0.62, smoothstep(45.0, 140.0, ver));
  schuim = max(schuim, smoothstep(0.88 - sw.r, 1.30 - sw.r, patroon) * smoothstep(0.01, 0.12, sw.r));
}
"""


def kleur_code(kop, ruis):
    """Vers schuim is geen witte verf: bulten vangen licht, in de kuilen schemert groen water door."""
    return ruis + kop + LEES + """float2 wp = p.xz + Plek.xy;
float3 wit = float3(0.80, 0.82, 0.80);
float dichtbij = (1.0 - smoothstep(20.0, 80.0, ver)) * smoothstep(0.02, 0.25, sw.r);
if (dichtbij <= 0.0) return wit;
float b = 0.6 * ruis.v(wp * 4.3 + float2(T * 0.9, -T * 0.7)) + 0.4 * ruis.v(wp * 11.0 - float2(T * 1.3, T * 0.8));
return lerp(wit, lerp(wit * float3(0.50, 0.70, 0.72), wit * 1.06, smoothstep(0.22, 0.68, b)), dichtbij);"""


def bellen_code(kop):
    """Luchtbellen onder water kaatsen het licht groen terug, ook waar het schuim al open is."""
    return kop + LEES + "return Waterkleur + float3(0.045, 0.150, 0.130) * 0.6 * saturate(sw.r * 0.9 + sw.b * 0.35);"
