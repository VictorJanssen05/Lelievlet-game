"""Het watermateriaal M_Water: golven, hekgolf, weerspiegeling en het gat voor de romp."""
import json
import os
import re

import unreal

from .basis import MP, PROJECT, eal, mel, zeg
from .inlezen import plaatje
from .materialen import bewaar, getal, hlsl, kleur, knoop, naar_lokaal, nieuw_materiaal, vast
from .schroef import HELLING, LEES, SCHUIM, bellen_code, kleur_code
from .water_snel import beeldplaatje, normaal_snel
from .water_route import INVOER, gebied_code, masker_code


# gladde ruis; een Custom-knoop kent geen losse functies, wel een struct
RUIS = """struct Ruis {
  float h(float2 p) { float3 q = frac(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return frac((q.x + q.y) * q.z); }
  float v(float2 p) {
    float2 i = floor(p), f = p - i, u = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(h(i), h(i + float2(1.0, 0.0)), u.x), lerp(h(i + float2(0.0, 1.0)), h(i + float2(1.0, 1.0)), u.x), u.y);
  }
};
Ruis ruis;
"""


def plek_code(assen):
    return "float3 p = %s;\nfloat ver = length(p - %s);\n" % (assen.hlsl_naar_spel("P"), assen.hlsl_naar_spel("C"))


# De vlaag op plek w van het plaatje Veld, over 4 x 4 vakken (B-spline): met gewoon mengen tussen vier punten zie je de vakken van 19 m als
# rechte randen in het water. De plek schuift eerst met ruis die met de wind meedrijft, dan volgt de rand ook die vakken niet.
VLAAG = """// de echte windrichting, voor elk punt gelijk: de som van de golven hangt van de afstand af, en dan verspringen de rimpels in ringen om de camera
float2 wind = normalize(Golven.Load(int3(0, 1, 0)).zw + float2(0.0001, 0.0));
float2 langs = float2(dot(vp, wind), dot(vp, float2(-wind.y, wind.x)));
float2 vw = clamp(w + 1.5 * (float2(ruis.v(vp * 0.021 + 3.0), ruis.v(vp * 0.021 + 31.0)) - 0.5) + 0.5 * (float2(ruis.v(vp * 0.075 + 8.0), ruis.v(vp * 0.075 + 47.0)) - 0.5), 1.0, 125.0);
int2 v0 = int2(vw);
float2 vf = vw - float2(v0), v2 = vf * vf, v3 = v2 * vf;
float4 bx = float4(1.0 - 3.0 * vf.x + 3.0 * v2.x - v3.x, 4.0 - 6.0 * v2.x + 3.0 * v3.x, 1.0 + 3.0 * vf.x + 3.0 * v2.x - 3.0 * v3.x, v3.x) / 6.0;
float4 bz = float4(1.0 - 3.0 * vf.y + 3.0 * v2.y - v3.y, 4.0 - 6.0 * v2.y + 3.0 * v3.y, 1.0 + 3.0 * vf.y + 3.0 * v2.y - 3.0 * v3.y, v3.y) / 6.0;
float2 vl = float2(0.0, 0.0);      // de vlaag zelf en de luwte van de wal
for (int vj = 0; vj < 4; vj++) {
  vl += bz[vj] * (bx.x * Veld.Load(int3(v0 + int2(-1, vj - 1), 0)).zw + bx.y * Veld.Load(int3(v0 + int2(0, vj - 1), 0)).zw
    + bx.z * Veld.Load(int3(v0 + int2(1, vj - 1), 0)).zw + bx.w * Veld.Load(int3(v0 + int2(2, vj - 1), 0)).zw);
}
float kracht = vl.x * vl.y;
"""


# Hoe ver twee punten van het net daar uit elkaar liggen, m (gereedschap/export/water.gd: x = 55 t + 5000 t^6, in 220 stappen). Een golf die korter
# is dan een paar vakken kan het net niet volgen: dan springt het water op en neer als het net met de boot meeglijdt. De spiegeling houdt hem wel.
MAAS = """float2 ver2 = abs(p.xz), nt = min(ver2 / 55.0, pow(ver2 / 5000.0, float2(0.1667, 0.1667)));
for (int ns = 0; ns < 3; ns++) {
  float2 n5 = nt * nt * nt * nt * nt;
  nt -= (55.0 * nt + 5000.0 * n5 * nt - ver2) / (55.0 + 30000.0 * n5);
}
float grof = max(nt.x, nt.y), maas = 0.25 + 136.4 * grof * grof * grof * grof * grof;
"""


def hek_code(plaat, hoek, deel):
    """Telt een veld met de golven achter de boten op bij e: hoogte, helling en hoe glad het is; een punt per 0,25 m (Hekgolf::TEXEL)."""
    return """{
  float2 k = (p.xz - %(hoek)s) * 4.0;
  if (all(k >= 0.0) && all(k < 287.0) && %(deel)s != 0.0) {
    int2 k0 = int2(k);
    float2 kf = k - float2(k0);
    e += %(deel)s * lerp(lerp(%(plaat)s.Load(int3(k0, 0)), %(plaat)s.Load(int3(k0 + int2(1, 0), 0)), kf.x),
      lerp(%(plaat)s.Load(int3(k0 + int2(0, 1), 0)), %(plaat)s.Load(int3(k0 + int2(1, 1), 0)), kf.x), kf.y);
  }
}
""" % dict(plaat=plaat, hoek=hoek, deel=deel)


def water_code(assen, snel=False):
    """Dezelfde golven als in de berekening: shaders/plasgolven.gdshaderinc, met alle getallen uit VletSpel::golven.

    P en Q: plek op het net zonder en met de golfslag, C: de camera, alles ten opzichte van het midden van het net.
    Veldplek = hoek van het plaatje Veld ten opzichte van het net. Plek = (x, z van het water op de kaart, sterkte van de rimpels), Tp = (eerste, laatste rij van Tabel, hoe steil een top moet zijn om wit te worden).
    snel: de normaal met minder rekenwerk, voor de stand Snel (water_snel.py).
    """
    golven = """float2 w = clamp((p.xz - Veldplek.xy) / 18.75, 0.0, 126.999);
int2 w0 = int2(w);
float2 wf = w - float2(w0);
float3 veld = lerp(lerp(Veld.Load(int3(w0, 0)).xyz, Veld.Load(int3(w0 + int2(1, 0), 0)).xyz, wf.x),
  lerp(Veld.Load(int3(w0 + int2(0, 1), 0)).xyz, Veld.Load(int3(w0 + int2(1, 1), 0)).xyz, wf.x), wf.y);
float2 hstp = veld.xy;
float r = saturate((hstp.y - Tp.x) / max(Tp.y - Tp.x, 0.0001)) * 31.0;
int r0 = min(int(r), 30);
float rf = r - float(r0);
float4 rest = lerp(Tabel.Load(int3(4, r0, 0)), Tabel.Load(int3(4, r0 + 1, 0)), rf);
float lam = min(1.0, 0.95 / max(hstp.x * rest.x, 0.0001));
float3 d = float3(p.x - stil.x, p.y + lam * hstp.x * hstp.x * rest.y, p.z - stil.z);
float2 h = float2(0.0, 0.0);
float xx = 1.0, zz = 1.0, xz = 0.0;
float4 t = float4(0.0, 0.0, 0.0, 0.0);      // hoogte van vier keer drie golven tegelijk; geen lijst met een wisselend nummer, dat is traag op een videokaart
for (int i = 0; i < 48; i++) {
  if (i % 12 == 0) t = lerp(Tabel.Load(int3(i / 12, r0, 0)), Tabel.Load(int3(i / 12, r0 + 1, 0)), rf) * hstp.x;
  float4 g = Golven.Load(int3(i, 0, 0));
  if (ver * g.w > 163.36) break;
  int q4 = (i / 3) % 4;
  float a = (q4 == 0 ? t.x : q4 == 1 ? t.y : q4 == 2 ? t.z : t.w) * (1.0 - smoothstep(62.8, 163.36, ver * g.w));
  if (a <= 0.0) continue;
  float2 u = lam * Golven.Load(int3(i, 1, 0)).xy;
  float ph = dot(g.xy, p.xz) + g.z;
  float s = a * sin(ph), c = a * cos(ph);
  d += float3(-u.x * s, c, -u.y * s);
  h -= s * g.xy;
  xx -= c * u.x * g.x;
  zz -= c * u.y * g.y;
  xz -= c * u.x * g.y;
}
// de golven achter de boten: twee velden, elk voor een eigen tijd, en het beeld zit daar tussenin (zeilkern/spel/hekbeeld.h)
float4 e = float4(0.0, 0.0, 0.0, 0.0);
""" + hek_code("Hekgolf", "Hek.xy", "(1.0 - Hek.z)") + hek_code("Hekgolf2", "Hek2.xy", "Hek.z") + """d.y += e.x;
h += e.yz;
"""
    kop = plek_code(assen) + "float3 stil = p;\n" + gebied_code() + golven
    kort = "  if (a <= 0.0) continue;\n"
    schuif = plek_code(assen) + "float3 stil = p;\n" + MAAS + gebied_code(True) + golven.replace(kort, "  a *= 1.0 - smoothstep(1.5, 3.0, maas * g.w);\n" + kort) + "return %s;" % assen.hlsl_naar_unreal("d")
    # xyz: normaal, w: wit schuim
    normaal = RUIS + kop + LEES + """float2 wp = p.xz + Plek.xy;
""" + HELLING + """float3 n = cross(float3(xz, h.y, zz), float3(xx, h.x, xz));
n /= max(n.y, 0.15);
// rimpels: in vlekken die met de wind meedrijven, en nergens in rechte rijen (rimpels() in shaders/plasgolven.gdshaderinc)
float2 vp = wp - Golven.Load(int3(0, 1, 0)).zw;
float vlek = 0.35 + 0.65 * smoothstep(0.25, 0.8, 0.65 * ruis.v(vp * 0.045) + 0.35 * ruis.v(vp * 0.13));
float2 fijn = float2(0.0, 0.0);
if (ver < 430.0) {      // verder weg is ook de langste rimpel (3 m) te klein om te zien
  float2 krom = p.xz + 1.5 * float2(ruis.v(wp * 0.21), ruis.v(wp * 0.21 + 17.0)) - 0.75;
  float4 deel = float4(ruis.v(wp * 0.09), ruis.v(wp * 0.14 + 9.3), ruis.v(wp * 0.20 + 21.7), ruis.v(wp * 0.28 + 40.3)) * 0.6 + 0.4;
  for (int j = 0; j < 24; j++) {
    float4 q = Golven.Load(int3(j, 2, 0));
    if (ver * q.z < 900.0) fijn += cos(q.z * dot(q.xy, krom) + q.w) * deel[j & 3] * (1.0 - smoothstep(150.0, 900.0, ver * q.z)) * q.xy;
  }
}
// een vlaag maakt het water ruw, in de luwte is het glad; dezelfde vlagen als waar de boot in vaart. In het spoor van de romp is het ook glad
// en even snel; de rand is rafelig en ligt in slierten met de wind mee
""" + VLAAG + """float vlaag = smoothstep(0.84, 1.30, kracht + 0.16 * (0.6 * ruis.v(langs * float2(0.035, 0.11)) + 0.4 * ruis.v(langs * float2(0.12, 0.33) + 5.0) - 0.5));
vlek *= smoothstep(0.3, 0.9, kracht) * (1.0 + 0.9 * vlaag);
// kleine rimpels, met hun rug dwars op de wind, vooral in een vlaag: daar is het water ruw. Daarbuiten blijven ze laag, anders krassen ze de
// ronde golven kapot en spiegelt het water niet meer (zo was het in versie 52 tot 60, en dat vond Victor lelijk)
// ze lopen zelf langzaam met de wind mee; de vlaag gaat er veel sneller overheen
float2 dwarsop = float2(-wind.y, wind.x), rug = float2(dot(wp, wind), dot(wp, dwarsop));
float2 k1 = (rug - float2(0.55 * T, 0.0)) * float2(2.6, 0.9), k2 = (rug - float2(0.40 * T, 0.0)) * float2(6.1, 2.3) + 13.0;
float2 stap = float2(0.35, 0.0), weg = float2(1.0 - smoothstep(60.0, 220.0, ver), 1.0 - smoothstep(25.0, 90.0, ver));
float2 kopje = float2(0.0, 0.0);
if (weg.x > 0.0) kopje.x = (ruis.v(k1 + stap) - ruis.v(k1 - stap)) * weg.x;
if (weg.y > 0.0) kopje += weg.y * float2(ruis.v(k2 + stap) - ruis.v(k2 - stap), 0.5 * (ruis.v(k2 + stap.yx) - ruis.v(k2 - stap.yx)));
fijn += (wind * kopje.x + dwarsop * kopje.y) * (1.3 + 3.2 * vlaag);
n = normalize(n - float3(bult.x, 0.0, bult.y) - float3(fijn.x, 0.0, fijn.y) * 0.05 * vlek * Plek.z * (1.0 - 0.85 * max(e.w, sw.g)));
// wit: toppen die omslaan, met een rafelige rand langs de top, en de boeggolf waar hij te steil wordt (shaders/water.gdshader)
float dichtbij = 1.0 - smoothstep(150.0, 400.0, ver);
float omslag = 1.0 - lam * hstp.x * rest.z * Tp.z - (xx * zz - xz * xz), schuim = 0.0, steil = e.x > 0.0 ? length(e.yz) : 0.0;
if ((dichtbij > 0.0 && omslag > -0.22) || steil > 0.25) {      // op de rest van het water kan geen wit komen, dus ook niet uitrekenen
  float rafel = 0.45 * ruis.v(float2(dot(wp, wind) * 7.0, dot(wp, dwarsop) * 2.2)) + 0.30 * ruis.v(wp * 4.2) + 0.25 * ruis.v(wp * 19.0);
  schuim = smoothstep(-0.10, 0.12, omslag - (rafel - 0.40) * 0.30) * smoothstep(0.30, 0.75, rafel) * lerp(0.35, 1.0, ruis.v(wp * 31.0)) * 0.7 * smoothstep(0.04, 0.09, hstp.x) * dichtbij;
  float boeg = smoothstep(0.40, 0.62, steil + 0.30 * (0.6 * ruis.v(wp * 5.0) + 0.4 * ruis.v(wp * 14.0 + 7.0) - 0.5)) * smoothstep(0.0, 0.05, e.x) * 0.58;
  schuim = max(schuim, boeg * smoothstep(0.26, 0.62, rafel + boeg * 0.22));
}
""" + SCHUIM + """// een golf die van je af helt zou de bodem spiegelen: dat geeft zwarte korrels. Kantel hem tot hij net de lucht spiegelt.
float3 oog = normalize(%s - p);
// van opzij zie je van ruw water vooral de kant die naar je toe helt: die spiegelt hoger in de lucht, en daarom is een vlaag donker. Ver weg
// zijn de rimpels zelf te klein om te tekenen, dus daar telt dit voor al het water waar wind staat; anders blijft het tot de horizon wit
n = normalize(n + float3(oog.x, 0.0, oog.z) * Plek.z * (0.17 * vlaag * lerp(0.35, 1.0, smoothstep(10.0, 110.0, ver)) + 0.035 * smoothstep(0.4, 0.9, kracht) * smoothstep(20.0, 160.0, ver)));
float3 kaats = reflect(-oog, n);
// Dichtbij ligt die grens boven de bomen, anders liggen er losse groene vlekjes op de golven; ver weg spiegelen ze wel.
kaats.y = max(kaats.y, clamp(oog.y * 0.9, 0.03, 0.13));
n = normalize(normalize(kaats) + oog);
return float4(%s, schuim);""" % (assen.hlsl_naar_spel("C"), assen.hlsl_naar_unreal("n", False))
    masker = "float3 q = %s;\n" % assen.hlsl_naar_spel("Q") + romp_code()
    masker += masker_code() + droog_code() + "return 1.0;"
    return schuif, normaal_snel(normaal, RUIS, assen.hlsl_naar_spel("C")) if snel else normaal, masker


def romp_code():
    """Binnen een romp geen water: RompAtlas heeft per soort boot de halve breedte van de huid, per plek in de lengte en hoogte. Rompen zegt
    welke boten er liggen en hoe (zeilkern/spel/rompen.h). Ligt een boot vrij recht, dan telt ook een strook boven het boord mee (groen in het plaatje)."""
    with open(os.path.join(PROJECT, "..", "zeilkern", "spel", "rompen.h"), encoding="utf-8") as f:
        kop = f.read()
    maat = {n: int(re.search(r"\b%s = (\d+)" % n, kop).group(1)) for n in ("MAX", "ATLAS_B", "ATLAS_H", "ATLAS_RIJEN")}
    maat["BOVEN"] = float(re.search(r"\bBOVEN_BOORD = ([\d.]+)", kop).group(1))
    return """for (int i = 0; i < %(MAX)d; i++) {
  float4 a = Rompen.Load(int3(i, 0, 0));
  if (a.w < 0.5) break;
  float3 v = q - a.xyz;
  if (dot(v.xz, v.xz) > 200.0) continue;
  float4 ax = Rompen.Load(int3(i, 1, 0)), ay = Rompen.Load(int3(i, 2, 0)), k = Rompen.Load(int3(i, 4, 0));
  float2 uv = (float2(dot(v, ax.xyz), dot(v, ay.xyz)) - k.xy) * k.zw;
  bool recht = ay.y > 0.85;
  if (recht) uv.y = min(uv.y, max(1.0, uv.y - %(BOVEN).2f * k.w));
  if (any(uv < 0.0) || any(uv > 1.0)) continue;
  float2 vak = float2(uv.x * %(ATLAS_B)d.0 - uv.x + 0.5, ax.w * %(ATLAS_H)d.0 + uv.y * %(ATLAS_H)d.0 - uv.y + 0.5) / float2(%(ATLAS_B)d.0, %(ATLAS_H)d.0 * %(ATLAS_RIJEN)d.0);
  float2 b = RompAtlas.SampleLevel(RompAtlasSampler, vak, 0).rg;
  if (abs(dot(v, Rompen.Load(int3(i, 3, 0)).xyz)) < (recht ? b.g : b.r) * ay.w - 0.015) return 0.0;
}
""" % maat


def droog_code():
    """Harderhaven: de weg van het aquaduct ligt lager dan het water ernaast, daar tekenen we geen water (shaders/route/droog.gdshaderinc)."""
    code = "if (Droog.x > 0.5) {\n  float2 m = q.xz + Plek.xy, d;\n"
    with open(os.path.join(PROJECT, "..", "..", "data", "harderhaven", "kaart.json"), encoding="utf-8") as f:
        for x, z, lx, lz, dx, dz, lang, breed in json.load(f)["droog"]:
            det = lx * dz - lz * dx
            code += "  d = m - float2(%.4f, %.4f);\n" % (x, z)
            code += "  if (abs(d.x * %.4f - d.y * %.4f) < %.4f && abs(%.4f * d.y - %.4f * d.x) < %.4f) return 0.0;\n" % (dz, dx, lang * abs(det), lx, lz, breed * abs(det))
    return code + "}\n"


def rompatlas():
    t = plaatje("rompatlas")
    t.set_editor_property("srgb", False)
    t.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP)
    t.set_editor_property("mip_gen_settings", unreal.TextureMipGenSettings.TMGS_NO_MIPMAPS)
    t.set_editor_property("address_x", unreal.TextureAddress.TA_CLAMP)
    t.set_editor_property("address_y", unreal.TextureAddress.TA_CLAMP)
    eal.save_loaded_asset(t)
    return t


def water(assen, snel=False):
    m = nieuw_materiaal("M_Water_Snel" if snel else "M_Water")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_SINGLE_LAYER_WATER)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    m.set_editor_property("tangent_space_normal", False)
    stil = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 0,
                 world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    p = naar_lokaal(m, stil, 0)
    # Net: hoe ver het net van zijn model af ligt (VletWater.cpp). Het glijdt hiermee met de boot mee. Het model zelf verplaatsen mag niet elk beeld:
    # dan denkt Unreal dat het water stroomt, en trekt het gladstrijken van de randen (TSR) het beeld een stukje mee
    net = knoop(m, unreal.MaterialExpressionVectorParameter, -900, 50, parameter_name="Net", default_value=unreal.LinearColor(0.0, 0.0, 0.0, 0.0))

    def met_net(soort, k, y):
        uit = knoop(m, soort, -700, y)
        if not (mel.connect_material_expressions(k, "", uit, "A") and mel.connect_material_expressions(net, "", uit, "B")):
            zeg("LET OP: het net van het water is niet verbonden")
        return uit

    q = met_net(unreal.MaterialExpressionSubtract, naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -900, 100), 100), 100)
    c = met_net(unreal.MaterialExpressionSubtract, naar_lokaal(m, knoop(m, unreal.MaterialExpressionCameraPositionWS, -900, 200), 200), 200)
    romp = rompatlas()

    def beeld(naam, y):      # de C++-code vult deze plaatjes; tot die tijd staat er iets neutraals in
        return knoop(m, unreal.MaterialExpressionTextureObjectParameter, -900, y, parameter_name=naam, texture=romp)

    def drie(naam, w, y):
        return knoop(m, unreal.MaterialExpressionVectorParameter, -900, y, parameter_name=naam, default_value=unreal.LinearColor(*w[:3], w[3] if len(w) > 3 else 0.0))

    golf = [("P", p, ""), ("C", c, ""), ("Golven", beeld("Golven", 300), ""), ("Tabel", beeld("Tabel", 400), ""), ("Veld", beeld("Veld", 500), ""),
            ("Plek", drie("Plek", (0.0, 0.0, 0.0), 600), ""), ("Tp", drie("Tp", (0.5, 1.5, 10.0), 700), ""),
            ("Hekgolf", beeld("Hekgolf", 1300), ""), ("Hek", drie("Hek", (100000.0, 100000.0, 0.0), 1400), ""),
            ("Veldplek", drie("Veldplek", (-1190.625, -1190.625, 0.0), 1450), "")]
    golf += [(naam, drie(naam, w, 1500 + 50 * i), "RGBA" if len(w) == 4 else "") for i, (naam, w) in enumerate(INVOER)]
    golf += [("Hekgolf2", beeld("Hekgolf2", 1350), ""), ("Hek2", drie("Hek2", (100000.0, 100000.0, 0.0), 1425), "")]
    boot = [("Q", q, ""), ("Plek", golf[5][1], ""), ("Droog", drie("Droog", (0.0, 0.0, 0.0), 1700), ""),
            ("Route", golf[9][1], ""), ("Oever", beeld("Oever", 1650), ""), ("OeverMaat", drie("OeverMaat", (0.0, 0.0, 0.0), 1750), "")]
    boot += [("Rompen", beeld("Rompen", 800), ""), ("RompAtlas", beeld("RompAtlas", 900), "")]
    schuif, normaal, masker = water_code(assen, snel)
    float3 = unreal.CustomMaterialOutputType.CMOT_FLOAT3
    vast(met_net(unreal.MaterialExpressionAdd, hlsl(m, schuif, golf, float3, 0), 0), "", MP.MP_WORLD_POSITION_OFFSET)
    schroef = [("P", p, ""), ("C", c, ""), ("Plek", golf[5][1], ""), ("T", knoop(m, unreal.MaterialExpressionTime, -900, 1800), ""),
               ("Schroef", beeld("Schroef", 1850), ""), ("SchroefMaat", drie("SchroefMaat", (0.0, 0.0, 1.0, 0.0), 1900), "RGBA")]
    extra = [(naam, knoop(m, unreal.MaterialExpressionTextureObjectParameter, -900, 2000 + 50 * i, parameter_name=naam, texture=beeldplaatje(bron)), "")
             for i, (naam, bron) in enumerate({"Korrel": "wolken/korrel", "Rimpel": "water/rimpel"}.items())] if snel else []
    vlak = hlsl(m, normaal, golf + schroef[3:] + extra, unreal.CustomMaterialOutputType.CMOT_FLOAT4, 300)

    def kanaal(y, **welke):
        k = knoop(m, unreal.MaterialExpressionComponentMask, -350, y, **{**dict(r=False, g=False, b=False, a=False), **welke})
        mel.connect_material_expressions(vlak, "", k, "")
        return k

    vast(kanaal(300, r=True, g=True, b=True), "", MP.MP_NORMAL)
    schuim = kanaal(400, a=True)
    vast(hlsl(m, masker, boot, unreal.CustomMaterialOutputType.CMOT_FLOAT1, 600), "", MP.MP_OPACITY_MASK)
    vast(hlsl(m, kleur_code(plek_code(assen), RUIS), schroef, float3, 700), "", MP.MP_BASE_COLOR)      # van het schuim
    # wind maakt ook rimpeltjes die te klein zijn om te tekenen; bij 0.05 spiegelt een wolk in harde vlekken met een rand, bij 0.22 wordt het water dof
    ruw = knoop(m, unreal.MaterialExpressionLinearInterpolate, -200, 800, const_b=0.7)
    mel.connect_material_expressions(knoop(m, unreal.MaterialExpressionScalarParameter, -400, 800, parameter_name="Waterruw", default_value=0.09), "", ruw, "A")
    mel.connect_material_expressions(schuim, "", ruw, "Alpha")
    vast(ruw, "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.255, 900), "", MP.MP_SPECULAR)
    vast(getal(m, 0.0, 950), "", MP.MP_METALLIC)
    # 0 = water, 1 = dekkend schuim. Bij 1 telt de kleur van het water zelf niet mee
    vast(schuim, "", MP.MP_OPACITY)
    uit = knoop(m, unreal.MaterialExpressionSingleLayerWaterMaterialOutput, 0, 1100)
    pinnen = [str(q) for q in mel.get_material_expression_input_names(uit)]
    zeg("water-ingangen: %s" % pinnen)
    # donker blauwgroen. Slikt het water meer blauw of strooit het meer licht terug, dan wordt het bruingroen en melkachtig (versie 56 tot 60)
    # fase 0.7: zonlicht gaat vooral rechtdoor, zodat water in de zon niet veel groener is dan in de schaduw
    grond = drie("Waterkleur", (0.013, 0.031, 0.032), 1950)
    waarden = {"scatter": hlsl(m, bellen_code(plek_code(assen)), schroef + [("Waterkleur", grond, "")], float3, 1100), "absor": kleur(m, 0.62, 0.42, 0.42, 1200),
               "phase": knoop(m, unreal.MaterialExpressionScalarParameter, -200, 1300, parameter_name="Waterfase", default_value=0.7)}
    for pin in pinnen:
        for begin, k in waarden.items():
            if pin.lower().startswith(begin):
                if not mel.connect_material_expressions(k, "", uit, pin):
                    zeg("LET OP: water-ingang %s niet verbonden" % pin)
    return bewaar(m)
