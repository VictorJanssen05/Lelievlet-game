"""De ruiten van de losse kozijnen (sier.py): een kamer erachter die meeschuift als je langsvaart, met gordijnen, vitrage, een rolgordijn, lamellen of planten; bij schemering brandt er licht.

De uv's komen uit gereedschap/grond/ruiten.py. R is per raam een ander getal, dus de ramen van een huis verschillen. Zelfde kamer als in gevel.py.
"""
import unreal

from .basis import MP
from .gevel import HULP, _normaal, _oog, _uv
from .materialen import getal, hlsl, knoop, vast
from .ondergrond import F3, plek

# P plek in m, N normaal, O oog in m; U plek op de ruit in m vanaf het midden, M maat van de ruit in m
RUIT = HULP + """
float3 kijk = normalize(O - P);
float2 dwars = normalize(float2(N.z, -N.x) + float2(0.00001, 0.0));
float3 door = -float3(dot(kijk.xz, dwars), kijk.y, max(dot(kijk, N), 0.12));
float soort = frac(R * 13.7), a = frac(R * 37.1), b = frac(R * 71.9);
"""
KLEUR = RUIT + """
float3 kamer = float3(M.x * 0.5 + 0.4 + a, 1.25, 3.4);
float3 stuk = float3(((door.x > 0.0 ? kamer.x : -kamer.x) - U.x) / (abs(door.x) + 0.001) * (door.x > 0.0 ? 1.0 : -1.0), ((door.y > 0.0 ? kamer.y : -kamer.y) - U.y) / (abs(door.y) + 0.001) * (door.y > 0.0 ? 1.0 : -1.0), kamer.z / abs(door.z));
float raak = min(min(stuk.x, stuk.y), stuk.z);
float3 daar = float3(U, 0.0) + door * raak;
float3 wand = lerp(float3(0.30, 0.26, 0.20), float3(0.24, 0.27, 0.28), b);
float3 k = raak == stuk.y ? (door.y > 0.0 ? float3(0.36, 0.35, 0.32) : float3(0.14, 0.10, 0.065)) : wand * (raak == stuk.z ? 0.9 : 0.7);
if (raak == stuk.z) {
k = lerp(k, float3(0.07, 0.05, 0.04), s.in2(daar.xy - float2(kamer.x * (a - 0.5), -0.70), float2(0.70, 0.45), 0.03));
k = lerp(k, lerp(float3(0.30, 0.12, 0.06), float3(0.06, 0.14, 0.22), a), s.in2(daar.xy - float2(kamer.x * (b - 0.5), 0.35), float2(0.32, 0.24), 0.02));
}
k *= 0.40 * exp(daar.z * 0.30);
float3 doek = lerp(float3(0.44, 0.42, 0.37), a < 0.5 ? float3(0.24, 0.19, 0.14) : float3(0.17, 0.21, 0.24), step(0.55, b));
float plooi = 0.78 + 0.22 * sin(U.x * 46.0 + 1.5 * sin(U.y * 1.3 + a * 6.0));
if (soort < 0.38) k = lerp(k, doek * plooi * 0.7, smoothstep(0.29 + 0.08 * a, 0.31 + 0.08 * a, abs(U.x) / M.x));      // gordijnen open
else if (soort < 0.52) k = lerp(k, float3(0.50, 0.50, 0.47) * lerp(0.85, 1.0, plooi), 0.55);      // vitrage
else if (soort < 0.62) k = lerp(k, float3(0.46, 0.47, 0.46), 0.75 * step(U.y, M.y * (a * 0.2 - 0.10)));      // melkglas tot halverwege
else if (soort < 0.74) k = lerp(k, doek * 0.85, step(M.y * (0.35 - 0.55 * a), U.y));      // rolgordijn
else if (soort < 0.82) k = lerp(k, float3(0.45, 0.44, 0.41), 0.85 * lerp(smoothstep(0.35, 0.65, abs(frac(U.y / 0.05) - 0.5) * 2.0), 0.5, smoothstep(12.0, 30.0, length(O - P))));      // lamellen, van ver een vlak
// de vensterbank met een plant of twee
if (b < 0.40 && M.y > 0.8) {
float2 q = U - float2(M.x * (a - 0.5) * 0.6, -M.y * 0.5 + 0.20);
float blad = 0.13 + 0.09 * s.n(U * 24.0 + R * 90.0);
float plant = 1.0 - smoothstep(blad - 0.03, blad, length(q * float2(1.0, 0.75) - float2(0.0, 0.06)));
k = lerp(k, float3(0.045, 0.085, 0.025) * lerp(0.5, 1.5, s.n(U * 40.0)), plant);
k = lerp(k, lerp(float3(0.30, 0.13, 0.07), float3(0.40, 0.39, 0.36), step(0.5, a)), s.in2(q + float2(0.0, 0.13), float2(0.07, 0.07), 0.01));
}
return 0.8 * k * lerp(0.55, 1.0, smoothstep(0.0, 0.22, M.y * 0.5 - U.y)) * lerp(0.75, 1.0, smoothstep(0.0, 0.10, M.x * 0.5 - abs(U.x)));      // onder de rand van het kozijn is het donkerder
"""
# overdag niet te zien; 's avonds is niet overal iemand thuis (zelfde sterkte als in gevel.py)
LICHT = "float aan = step(frac(R * 23.3), 0.34), b = frac(R * 71.9);\nreturn K * aan * 0.45 * lerp(float3(1.0, 0.56, 0.22), float3(1.0, 0.80, 0.55), b);"
# geen enkele ruit staat precies recht: dan spiegelt elk raam net een ander stuk lucht
STAND = "return normalize(N + float3(N.z, 0.0, -N.x) * (frac(R * 17.0) - 0.5) * 0.014 + float3(0.0, 1.0, 0.0) * (frac(R * 29.0) - 0.5) * 0.014);"


def ruit(m, assen):
    """Vult het materiaal voor het glas."""
    m.set_editor_property("tangent_space_normal", False)
    n, r = _normaal(m, assen), knoop(m, unreal.MaterialExpressionPerInstanceRandom, -1200, 700)
    k = hlsl(m, KLEUR, [("P", plek(m, assen), ""), ("N", n, ""), ("O", _oog(m, assen), ""), ("U", _uv(m, 0, 0), ""), ("M", _uv(m, 1, 200), ""), ("R", r, "")], F3, 0)
    vast(k, "", MP.MP_BASE_COLOR)
    vast(hlsl(m, LICHT, [("K", k, ""), ("R", r, "")], F3, 300), "", MP.MP_EMISSIVE_COLOR)
    d = hlsl(m, STAND, [("N", n, ""), ("R", r, "")], F3, 500)
    vast(hlsl(m, "return %s;" % assen.hlsl_naar_unreal("D", False), [("D", d, "")], F3, 600), "", MP.MP_NORMAL)
    vast(getal(m, 0.06, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.8, 900), "", MP.MP_SPECULAR)
