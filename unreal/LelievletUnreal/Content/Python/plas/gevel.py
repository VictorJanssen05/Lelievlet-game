"""Huizen: baksteen of pleister, ramen die echt in de muur liggen met kamers erachter, deuren, dakpannen. Een materiaal voor alle gevels (M_gevel) en een
voor al het andere van de stad (M_palet): daken, muren zonder ramen, bruggen en steigers.

Wat het materiaal van een gevel weet, staat in de uv's: zie gereedschap/grond/gevels.py. Maten van ramen zoals in shaders/omgeving/gevel.gdshader van Godot;
de losse kozijnen langs de plas (sier.py) passen er precies op.
"""
import unreal

from .basis import MAP, MP, eal, probeer, zeg
from .inlezen import slots
from .materialen import bewaar, getal, hlsl, knoop, vast, ververs_materiaal
from .ondergrond import F1, F2, F3, foto, monster, plek

STEEN, PAN, PLEISTER, KLINKER = 1.0, 2.5, 2.0, 2.4      # m per foto

HULP = """struct H {
float h(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }
float n(float2 p) { float2 i = floor(p), f = frac(p); f = f * f * (3.0 - 2.0 * f);
return lerp(lerp(h(i), h(i + float2(1.0, 0.0)), f.x), lerp(h(i + float2(0.0, 1.0)), h(i + float2(1.0, 1.0)), f.x), f.y); }
float in1(float x, float half_, float w) { return saturate((half_ - abs(x)) / w + 0.5) * min(1.0, 2.0 * half_ / w); }
float in2(float2 p, float2 half_, float w) { return in1(p.x, half_.x, w) * in1(p.y, half_.y, w); }
} s;
"""

# P plek in m, N normaal, O oog in m; Q welk raam, B maat van het vak, C kleur en stijl, L hoeveel ramen en lagen
RAAM = HULP + """
float3 kijk = O - P; float ver = length(kijk); kijk /= max(ver, 0.01);
float2 M = abs(B);
float kl = round(C.x), stijl = floor((C.y + 0.5) / 200.0), pand = round(C.y) - stijl * 200.0;
float3 verf = pow(float3(floor(kl / 100.0), floor(frac(kl / 100.0) * 10.0 + 0.01), floor(frac(kl / 10.0) * 10.0 + 0.5)) / 9.0, float3(2.2, 2.2, 2.2));
bool steen = stijl < 3.5 && verf.x > verf.z * 1.25;
if (!steen) verf = lerp(verf, dot(verf, float3(0.3, 0.5, 0.2)) * float3(1.0, 1.0, 1.0), 0.45);
float2 dwars = normalize(float2(N.z, -N.x) + float2(0.00001, 0.0)) * (B.x < 0.0 ? -1.0 : 1.0);
float3 zicht = float3(dot(kijk.xz, dwars), kijk.y, max(dot(kijk, N), 0.12));
float w = max(ver * 0.0008 / max(zicht.z, 0.3), 0.004);
float2 vak = floor(Q);
float2 r = (Q - vak - float2(0.5, 0.0)) * M;
float eigen = s.h(vak + pand * 1.37), lang = L.x * M.x;
float3 m = stijl < 0.5 ? float3(1.02, 1.95, 0.62) : stijl < 1.5 ? float3(2.05, 1.45, 0.85) : stijl < 2.5 ? float3(1.45, 1.35, 0.9)
 : stijl < 3.5 ? float3(2.0, 2.15, 0.25) : stijl < 4.5 ? float3(2.3, 1.5, 0.85) : float3(1.46, M.y - 0.42, 0.24);
bool deur = vak.y < 0.5 && stijl < 3.5 && lang > 3.0 && s.h(float2(vak.x, pand * 3.11)) < (stijl < 0.5 ? 0.3 : 0.2);
if (deur) m = float3(1.05, 2.45, 0.0);
m.x = min(m.x, M.x - 0.35); m.y = min(m.y, M.y - m.z - 0.25);
r.y -= m.z + m.y * 0.5;
float2 half_ = m.xy * 0.5;
float mag = (vak.x > -0.5 && vak.x < L.x - 0.5 && vak.y > -0.5 && vak.y < L.y - 0.5) ? 1.0 : 0.0;
float gat = s.in2(r, half_, w) * mag;
float diep = 0.09 * saturate(1.5 - ver / 120.0);
float2 r2 = r - zicht.xy / max(zicht.z, 0.3) * diep;
float binnen = s.in2(r2, half_, w);
float dik = stijl > 6.5 ? 0.035 : 0.075;
float ruit = s.in2(r2, half_ - dik, w) * gat;
if (stijl < 0.5) ruit *= 1.0 - s.in1(r2.y - m.y * 0.24, 0.035, w);
else if (m.x > 1.6) ruit *= 1.0 - s.in1(r2.x - m.x * (eigen < 0.5 ? 0.18 : -0.18), 0.035, w);
float paneel = 0.0;
if (deur) { paneel = s.in2(r2 + float2(0.0, 0.18), half_ - float2(0.09, 0.24), w) * gat; ruit = s.in2(r2 - float2(0.0, half_.y - 0.22), float2(half_.x - 0.09, 0.13), w) * gat; }
float latei = stijl < 2.5 ? s.in2(r - float2(0.0, half_.y + 0.09), float2(half_.x + 0.1, 0.09), w) * mag : 0.0;
float dorpel = stijl < 2.5 && !deur ? s.in2(r + float2(0.0, half_.y + 0.045), float2(half_.x + 0.06, 0.045), w) * mag : 0.0;
"""

KLEUR = RAAM + """
float grof = s.n(Q * M * 0.55 + pand * 9.1), fijn = s.n(Q * M * float2(2.6, 1.7) + pand * 3.7);
float3 muur = steen ? lerp(verf, dot(verf, float3(0.35, 0.45, 0.20)) * float3(1.55, 0.98, 0.72), 0.5) * Bk * 2.0 : verf * lerp(float3(1.0, 1.0, 1.0), Pk * 2.0, 0.6);
muur *= lerp(0.80, 1.16, grof) * lerp(0.90, 1.08, fijn);
float hoogte = Q.y * M.y, goot = L.y * M.y;
muur *= lerp(1.0, 0.62, smoothstep(goot - 0.75, goot - 0.05, hoogte) * step(hoogte, goot + 0.05));
muur = lerp(muur, muur * float3(0.52, 0.58, 0.42), (1.0 - smoothstep(0.0, 1.1, hoogte + 0.5 * fijn)) * 0.75);
muur = lerp(muur, float3(0.10, 0.09, 0.085), (1.0 - smoothstep(0.28, 0.34, hoogte)) * 0.6);
// hoge torens: van ver vloeien de ramen samen, dan zie je nog de lagen met installaties, de kolommen en de kroon
float toren = smoothstep(11.5, 14.5, L.y), ritme = 9.0 + floor(s.h(float2(kl, 21.0)) * 6.0), breed = 4.0 + floor(s.h(float2(kl, 22.0)) * 4.0);
float laag = max(s.in1(vak.y + 0.5 - ritme * (floor(vak.y / ritme) + 0.5), 0.5, 0.01), step(L.y - 1.5, vak.y) * step(vak.y, L.y - 0.5)) * toren;
float kolom = s.in1(frac(Q.x / breed + 0.5) - 0.5, 0.45 / (breed * M.x), max(w / (breed * M.x), 0.001)) * toren * (1.0 - gat);
muur = lerp(muur, muur * 0.30, laag);
muur = lerp(muur, muur * (s.h(float2(kl, 23.0)) < 0.5 ? 1.45 : 0.6), kolom * 0.8);
muur = lerp(muur, stijl < 0.5 ? float3(0.42, 0.39, 0.33) : muur * 0.75, latei * 0.8);
muur = lerp(muur, float3(0.38, 0.37, 0.34), dorpel);
float3 hout = stijl > 6.5 ? float3(0.10, 0.11, 0.12) : (stijl < 0.5 || s.h(float2(pand, 2.0)) < 0.78) ? float3(0.62, 0.61, 0.57) : float3(0.05, 0.055, 0.06);
float dk = s.h(float2(pand, vak.x + 5.0));
float3 deurkleur = dk < 0.3 ? float3(0.012, 0.05, 0.03) : dk < 0.55 ? float3(0.015, 0.03, 0.09) : dk < 0.75 ? float3(0.13, 0.015, 0.012) : float3(0.28, 0.27, 0.24);
float3 door = -zicht;
float3 kamer = float3(M.x * 0.5, 1.25, 3.4);
float3 stuk = abs(float3((door.x > 0.0 ? kamer.x : -kamer.x) - r2.x, (door.y > 0.0 ? kamer.y : -kamer.y) - r2.y, kamer.z)) / max(abs(door), float3(0.001, 0.001, 0.001));
float raak = min(min(stuk.x, stuk.y), stuk.z);
float3 daar = float3(r2, 0.0) + door * raak;
float3 wand = lerp(float3(0.20, 0.17, 0.13), float3(0.16, 0.18, 0.19), s.h(vak * 1.3 + pand));
float3 binnenkleur = raak == stuk.y ? (door.y > 0.0 ? float3(0.24, 0.23, 0.21) : float3(0.10, 0.07, 0.045)) : wand * (raak == stuk.z ? 0.9 : 0.7);
if (raak == stuk.z) binnenkleur = lerp(binnenkleur, float3(0.06, 0.045, 0.035), s.in2(daar.xy - float2(kamer.x * (eigen - 0.5), -0.55), float2(0.55, 0.5), 0.03));
binnenkleur *= 0.42 * exp(daar.z * 0.35);
float gordijn = eigen < 0.45 ? smoothstep(0.30, 0.34, abs(r2.x) / m.x) : eigen < 0.62 ? 0.75 : 0.0;
float3 stof = lerp(float3(0.34, 0.33, 0.30), float3(0.22, 0.17, 0.13), s.h(vak + 3.0 + pand)) * (0.75 + 0.25 * sin(r2.x * 42.0));
binnenkleur = lerp(binnenkleur, stof * 0.6, stijl > 4.5 ? 0.0 : gordijn) * lerp(1.0, 0.45, smoothstep(half_.y - 0.40, half_.y - 0.05, r2.y));
float3 k = lerp(muur, muur * 0.55, gat);
k = lerp(k, hout, gat * binnen);
k = lerp(k, deurkleur, paneel);
return lerp(k, binnenkleur, ruit * (1.0 - 0.7 * laag));
"""

NORMAAL = RAAM + """
float3 op = float3(0.0, 1.0, 0.0), zij = float3(N.z, 0.0, -N.x);
float3 d = (steen ? Bn : Pn * float3(0.6, 0.6, 1.0)) * (1.0 - gat) * (1.0 - max(dorpel, stijl < 0.5 ? latei : 0.0));
float3 schuin = float3(s.h(vak + 11.0 + pand) - 0.5, s.h(vak + 17.0 + pand) - 0.5, 0.0) * 0.012 * ruit;
return normalize(N + zij * (d.x + schuin.x) - op * (d.y + schuin.y));
"""

# overdag niet te zien; bij schemering is niet overal iemand thuis
LICHT = RAAM + """
float aan = step(s.h(vak * 1.7 + pand * 0.97), 0.34) * mag;
return ruit * aan * 0.10 * lerp(float3(1.0, 0.56, 0.22), float3(1.0, 0.80, 0.55), s.h(vak + 7.0 + pand)) * (0.55 + 0.6 * eigen);
"""

# U plek op het palet van gereedschap/export/basis.gd: 16 x 16 x 16 kleuren
PALET = HULP + """
float2 c = floor(frac(U) * 64.0); float nr = c.x + c.y * 64.0;
float3 verf = pow(float3(fmod(nr, 16.0), fmod(floor(nr / 16.0), 16.0), floor(nr / 256.0)) / 15.0, float3(2.2, 2.2, 2.2));
float3 vakje = float3(fmod(nr, 16.0), fmod(floor(nr / 16.0), 16.0), floor(nr / 256.0));
float nat = P.y - (P.x > -850.0 ? 0.0 : P.x < -3440.0 ? 1.95 : 1.35);      // m boven het water: plas, Boezem, Schie
bool warm = verf.x > verf.z * 1.25 && vakje.x > vakje.y + 0.5 && vakje.x > vakje.z + 1.5;      // baksteen; beton is lichtgeel
// beschoeiing, steigers en leuningen (tools/route/maak_vakken.py en tools/omgeving/maak_bouwwerken.py), en de klinkers achter de kade
bool hout = nat < 3.6 && vakje.x > vakje.z && (vakje.x < 5.5 ? vakje.y > vakje.x - 1.5 : vakje.x < 7.5 && vakje.y > 4.5 && vakje.x - vakje.z > 2.5);
bool straat = N.y >= 0.96 && nat < 3.6 && abs(vakje.x - 7.0) + abs(vakje.y - 6.0) + abs(vakje.z - 6.0) < 0.5;
// de romp en de kap van De Ster en De Lelie zijn van riet (scripts/world/omgeving/molen.gd)
bool riet = P.y > 4.0 && abs(vakje.x - 7.0) + abs(vakje.y - 6.0) + abs(vakje.z - 6.0) < 0.5 && min(length(P.xz - float2(398.9, 456.7)), length(P.xz - float2(431.5, 369.1))) < 7.0;
bool dak = !riet && !hout && N.y > 0.3 && N.y < 0.96, muur = !riet && !hout && abs(N.y) <= 0.3;
float3 zij = normalize(float3(N.z, 0.0, -N.x) + float3(0.00001, 0.0, 0.0));
"""
PALET_UV = PALET + "return (dak || abs(N.y) <= 0.7 ? float2(dot(P, zij), -P.y / sqrt(max(1.0 - N.y * N.y, 0.05))) : P.xz) / %.2f;"
PALET_KLEUR = PALET + """
float grof = s.n(P.xz * 0.5 + P.y * 0.3);
float alg = (1.0 - smoothstep(0.05, 0.75, nat + 0.35 * grof)) * step(N.y, 0.9) * step(-3.0, nat);
if (riet) {
float u = dot(P, zij), halm = s.n(float2(u * 70.0, P.y * 3.0)), bos = s.n(float2(u * 9.0, P.y * 1.2)), vlek = s.n(float2(u * 0.7 + 3.0, P.y * 0.35));
halm = lerp(halm, 0.5, smoothstep(25.0, 90.0, length(O - P)));
float3 k = lerp(float3(0.105, 0.085, 0.058), float3(0.29, 0.245, 0.17), 0.45 * halm + 0.35 * bos + 0.2 * vlek);
k = lerp(k, float3(0.09, 0.105, 0.05), smoothstep(0.62, 0.85, vlek) * 0.45);
return k * (0.72 + 0.28 * smoothstep(0.0, 0.14, frac(P.y / 0.42 + 0.15 * bos)));
}
if (hout) return lerp(verf * lerp(float3(1.0, 1.0, 1.0), Hk / float3(0.27, 0.22, 0.16), 0.8) * lerp(0.75, 1.25, grof), float3(0.022, 0.030, 0.014), alg * 0.75);
if (straat) return Kk * lerp(0.84, 1.14, grof);
if (dak) { float3 k = verf * lerp(float3(1.0, 1.0, 1.0), Dk * 2.0, 0.9) * lerp(0.78, 1.12, grof); return lerp(k, float3(0.075, 0.090, 0.030), smoothstep(0.62, 0.9, grof) * 0.4); }
if (muur && warm) return lerp(lerp(verf, dot(verf, float3(0.35, 0.45, 0.20)) * float3(1.55, 0.98, 0.72), 0.5) * Bk * 2.0 * lerp(0.80, 1.16, grof), float3(0.026, 0.034, 0.017), alg * 0.7);
if (muur) {
float plaat = dot(P, zij) / 1.2, ver = length(O - P);
float naad = s.in1(frac(plaat) - 0.5, 0.008, max(ver * 0.0012, 0.004));
return max(verf, float3(0.055, 0.057, 0.060)) * lerp(float3(1.0, 1.0, 1.0), Pk * 2.0, 0.6) * lerp(0.94, 1.06, s.h(floor(float2(plaat, 1.0)))) * (1.0 - 0.6 * naad) * lerp(0.85, 1.12, grof);
}
return verf * lerp(float3(1.0, 1.0, 1.0), Pk * 2.0, 0.8) * lerp(0.85, 1.10, grof);
"""
PALET_NORMAAL = PALET + """
float3 d = straat ? Kn : hout ? Hn : dak ? Dn : muur ? (warm ? Bn : Pn * float3(0.6, 0.6, 1.0)) : float3(0.0, 0.0, 1.0);
float3 op = normalize(cross(N, zij));
return normalize(N + zij * d.x - op * d.y * (op.y < 0.0 ? -1.0 : 1.0));
"""


def _uv(m, nr, y):
    return knoop(m, unreal.MaterialExpressionTextureCoordinate, -1800, y, coordinate_index=nr)


def _normaal(m, assen):
    n = knoop(m, unreal.MaterialExpressionVertexNormalWS, -2000, 900)
    return hlsl(m, "return normalize(%s);" % assen.hlsl_naar_spel("N"), [("N", n, "")], F3, 900)


def _oog(m, assen):
    return hlsl(m, "return %s;" % assen.hlsl_naar_spel("C"), [("C", knoop(m, unreal.MaterialExpressionCameraPositionWS, -2000, 1100), "")], F3, 1100)


def _begin(naam):
    m = ververs_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("tangent_space_normal", False)
    return m


def _uit(m, code, invoer, eigenschap, y, assen=None):
    """assen: de uitkomst is een richting in de assen van het spel."""
    k = hlsl(m, code, invoer, F3, y)
    vast(hlsl(m, "return %s;" % assen.hlsl_naar_unreal("D", False), [("D", k, "")], F3, y + 100) if assen else k, "", eigenschap)


def _gevel(assen):
    m = _begin("M_gevel")
    p, n = plek(m, assen), _normaal(m, assen)
    vaste = [("P", p, ""), ("N", n, ""), ("O", _oog(m, assen), "")] + [(q, _uv(m, i, 200 * i), "") for i, q in enumerate("QBCL")]
    uv = hlsl(m, "return float2(dot(P.xz, float2(N.z, -N.x)), -P.y) / %.2f;" % STEEN, [("P", p, ""), ("N", n, "")], F2, 1300)
    uvp = hlsl(m, "return float2(dot(P.xz, float2(N.z, -N.x)), -P.y) / %.2f;" % PLEISTER, [("P", p, ""), ("N", n, "")], F2, 1400)
    foto_ = lambda naam, soort, waar, y: monster(m, foto(naam, soort), waar, soort, y)
    _uit(m, KLEUR, vaste + [("Bk", foto_("baksteen", "kleur", uv, 0), "RGB"), ("Pk", foto_("pleister", "kleur", uvp, 200), "RGB")], MP.MP_BASE_COLOR, 0)
    _uit(m, NORMAAL, vaste + [("Bn", foto_("baksteen", "normaal", uv, 400), "RGB"), ("Pn", foto_("pleister", "normaal", uvp, 600), "RGB")], MP.MP_NORMAL, 300, assen)
    _uit(m, LICHT, vaste, MP.MP_EMISSIVE_COLOR, 600)
    vast(hlsl(m, RAAM + "return lerp(lerp(0.88, 0.45, gat), 0.06, ruit);", vaste, F1, 800), "", MP.MP_ROUGHNESS)
    vast(hlsl(m, RAAM + "return lerp(0.35, 0.75, ruit);", vaste, F1, 1000), "", MP.MP_SPECULAR)
    bewaar(m)


def _palet(assen):
    m = _begin("M_palet")
    vaste = [("P", plek(m, assen), ""), ("N", _normaal(m, assen), ""), ("U", _uv(m, 0, 0), "")]
    uvs = [hlsl(m, PALET_UV % maat, vaste, F2, 1300 + 100 * i) for i, maat in enumerate((STEEN, PAN, PLEISTER, KLINKER))]
    foto_ = lambda naam, soort, i, y: (monster(m, foto(naam, soort), uvs[i], soort, y), "RGB")
    _uit(m, PALET_KLEUR, vaste + [("O", _oog(m, assen), ""), ("Bk", *foto_("baksteen", "kleur", 0, 0)), ("Dk", *foto_("dakpan", "kleur", 1, 200)), ("Pk", *foto_("pleister", "kleur", 2, 400)),
                                  ("Hk", *foto_("steigerhout", "kleur", 2, 500)), ("Kk", *foto_("klinkers", "kleur", 3, 550))], MP.MP_BASE_COLOR, 0)
    _uit(m, PALET_NORMAAL, vaste + [("Bn", *foto_("baksteen", "normaal", 0, 600)), ("Dn", *foto_("dakpan", "normaal", 1, 800)), ("Pn", *foto_("pleister", "normaal", 2, 1000)),
                          ("Hn", *foto_("steigerhout", "normaal", 2, 1100)), ("Kn", *foto_("klinkers", "normaal", 3, 1150))],
         MP.MP_NORMAL, 300, assen)
    vast(getal(m, 0.85, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.35, 900), "", MP.MP_SPECULAR)
    bewaar(m)


def gevels(assen):
    """Het onderdeel "gevels": de twee materialen, voor de modellen van de stad en de route."""
    _gevel(assen)
    _palet(assen)


def verf_stad(m):
    """De materialen op een model van de stad of de route zetten."""
    n = 0
    for i, slot in enumerate(slots(m)):
        if slot in ("gevel", "palet"):
            m.set_material(i, eal.load_asset(MAP + "/materialen/M_" + slot))
            n += 1
        elif slot.startswith("gevel_g"):
            zeg("LET OP: %s is nog niet omgezet, draai gereedschap/grond/gevels.py" % slot)
    if n:
        probeer("uv van de gevels", _precies, m)


def _precies(m):
    """Het nummer van het raam loopt bij lange gevels ver op; met gewone uv's schuiven de ramen dan een paar cm."""
    sub = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    b = sub.get_lod_build_settings(m, 0)
    b.set_editor_property("use_full_precision_u_vs", True)
    sub.set_lod_build_settings(m, 0, b)
