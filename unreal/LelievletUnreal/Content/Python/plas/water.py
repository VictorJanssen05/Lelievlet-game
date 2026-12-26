"""Het watermateriaal M_Water: golven, hekgolf, weerspiegeling en het gat voor de romp."""
import json
import os

import unreal

from .basis import BRON, MP, eal, mel, zeg
from .inlezen import plaatje
from .materialen import bewaar, getal, hlsl, kleur, knoop, naar_lokaal, nieuw_materiaal, vast


def water_code(assen):
    """Dezelfde golven als in de berekening: shaders/plasgolven.gdshaderinc, met alle getallen uit VletSpel::golven.

    P en Q: plek op het net zonder en met de golfslag, C: de camera, alles ten opzichte van het water.
    Plek = (x, z van het water op de kaart, sterkte van de rimpels), Tp = (eerste, laatste rij van Tabel).
    """
    kop = "float3 p = %s;\nfloat ver = length(p - %s);\n" % (assen.hlsl_naar_spel("P"), assen.hlsl_naar_spel("C"))
    kop += """float2 w = clamp((p.xz + Plek.xy + 1190.625) / 18.75, 0.0, 126.999);
int2 w0 = int2(w);
float2 wf = w - float2(w0);
float2 hstp = lerp(lerp(Veld.Load(int3(w0, 0)).xy, Veld.Load(int3(w0 + int2(1, 0), 0)).xy, wf.x),
  lerp(Veld.Load(int3(w0 + int2(0, 1), 0)).xy, Veld.Load(int3(w0 + int2(1, 1), 0)).xy, wf.x), wf.y);
float r = saturate((hstp.y - Tp.x) / max(Tp.y - Tp.x, 0.0001)) * 31.0;
int r0 = min(int(r), 30);
float rf = r - float(r0);
float amp[16];
for (int b = 0; b < 4; b++) {
  float4 t = lerp(Tabel.Load(int3(b, r0, 0)), Tabel.Load(int3(b, r0 + 1, 0)), rf) * hstp.x;
  amp[b * 4] = t.x; amp[b * 4 + 1] = t.y; amp[b * 4 + 2] = t.z; amp[b * 4 + 3] = t.w;
}
float4 rest = lerp(Tabel.Load(int3(4, r0, 0)), Tabel.Load(int3(4, r0 + 1, 0)), rf);
float lam = min(1.0, 0.95 / max(hstp.x * rest.x, 0.0001));
float3 d = float3(0.0, lam * hstp.x * hstp.x * rest.y, 0.0);
float2 h = float2(0.0, 0.0);
float xx = 1.0, zz = 1.0, xz = 0.0;
for (int i = 0; i < 48; i++) {
  float4 g = Golven.Load(int3(i, 0, 0));
  if (ver * g.w > 163.36) break;
  float2 u = lam * Golven.Load(int3(i, 1, 0)).xy;
  float a = amp[i / 3] * (1.0 - smoothstep(62.8, 163.36, ver * g.w));
  float ph = dot(g.xy, p.xz) + g.z;
  float s = a * sin(ph), c = a * cos(ph);
  d += float3(-u.x * s, c, -u.y * s);
  h -= s * g.xy;
  xx -= c * u.x * g.x;
  zz -= c * u.y * g.y;
  xz -= c * u.x * g.y;
}
// de golf achter de boot, uit VletSpel::hekgolf
float2 k = (p.xz - Hek.xy) / Hek.z;
if (all(k >= 0.0) && all(k < 287.0)) {
  int2 k0 = int2(k);
  float2 kf = k - float2(k0);
  float3 e = lerp(lerp(Hekgolf.Load(int3(k0, 0)).xyz, Hekgolf.Load(int3(k0 + int2(1, 0), 0)).xyz, kf.x),
    lerp(Hekgolf.Load(int3(k0 + int2(0, 1), 0)).xyz, Hekgolf.Load(int3(k0 + int2(1, 1), 0)).xyz, kf.x), kf.y);
  d.y += e.x;
  h += e.yz;
}
"""
    schuif = kop + "return %s;" % assen.hlsl_naar_unreal("d")
    normaal = kop + """float3 n = cross(float3(xz, h.y, zz), float3(xx, h.x, xz));
n /= max(n.y, 0.15);
float2 fijn = float2(0.0, 0.0);
for (int j = 0; j < 24; j++) {
  float4 q = Golven.Load(int3(j, 2, 0));
  fijn += cos(q.z * dot(q.xy, p.xz) + q.w) * (1.0 - smoothstep(150.0, 900.0, ver * q.z)) * q.xy;
}
n = normalize(n - float3(fijn.x, 0.0, fijn.y) * 0.02 * Plek.z);
// een golf die van je af helt zou de bodem spiegelen: dat geeft zwarte korrels. Kantel hem tot hij net de lucht spiegelt.
float3 oog = normalize(%s - p);
float3 kaats = reflect(-oog, n);
// Dichtbij ligt die grens boven de bomen, anders liggen er losse groene vlekjes op de golven; ver weg spiegelen ze wel.
kaats.y = max(kaats.y, clamp(oog.y * 0.9, 0.03, 0.13));
n = normalize(normalize(kaats) + oog);
return %s;""" % (assen.hlsl_naar_spel("C"), assen.hlsl_naar_unreal("n", False))
    # binnen de romp geen water: halve breedte van de huid per plek in de lengte en hoogte van de boot
    r = romp_maten()
    masker = "float3 v = %s - Boot;\n" % assen.hlsl_naar_spel("Q")
    masker += "float3 b = float3(dot(v, BootX), dot(v, BootY), dot(v, BootZ));\n"
    masker += "float2 uv = (b.xy - float2(%.5f, %.5f)) / float2(%.5f, %.5f);\n" % (
        r["x0"] - 0.5 * r["dx"], r["y0"] - 0.5 * r["dy"], r["nx"] * r["dx"], r["ny"] * r["dy"])
    masker += "if (any(uv < 0.0) || any(uv > 1.0)) return 1.0;\n"
    masker += "return abs(b.z) < Romp.SampleLevel(RompSampler, uv, 0).r * %.4f - 0.015 ? 0.0 : 1.0;" % r["breedte"]
    return schuif, normaal, masker


def romp_maten():
    with open(os.path.join(BRON, "vlet.json"), encoding="utf-8") as f:
        return json.load(f)["romp"]


def rompplaatje():
    t = plaatje("rompbreedte")
    t.set_editor_property("srgb", False)
    t.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP)
    t.set_editor_property("mip_gen_settings", unreal.TextureMipGenSettings.TMGS_NO_MIPMAPS)
    t.set_editor_property("address_x", unreal.TextureAddress.TA_CLAMP)
    t.set_editor_property("address_y", unreal.TextureAddress.TA_CLAMP)
    eal.save_loaded_asset(t)
    return t


def water(assen):
    m = nieuw_materiaal("M_Water")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_SINGLE_LAYER_WATER)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    m.set_editor_property("tangent_space_normal", False)
    stil = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 0,
                 world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    p = naar_lokaal(m, stil, 0)
    q = naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -900, 100), 100)
    c = naar_lokaal(m, knoop(m, unreal.MaterialExpressionCameraPositionWS, -900, 200), 200)
    romp = rompplaatje()

    def beeld(naam, y):      # de C++-code vult deze plaatjes; tot die tijd staat er iets neutraals in
        return knoop(m, unreal.MaterialExpressionTextureObjectParameter, -900, y, parameter_name=naam, texture=romp)

    def drie(naam, w, y):
        return knoop(m, unreal.MaterialExpressionVectorParameter, -900, y, parameter_name=naam, default_value=unreal.LinearColor(*w, 0.0))

    golf = [("P", p, ""), ("C", c, ""), ("Golven", beeld("Golven", 300), ""), ("Tabel", beeld("Tabel", 400), ""), ("Veld", beeld("Veld", 500), ""),
            ("Plek", drie("Plek", (0.0, 0.0, 0.0), 600), ""), ("Tp", drie("Tp", (0.5, 1.5, 0.0), 700), ""),
            ("Hekgolf", beeld("Hekgolf", 1300), ""), ("Hek", drie("Hek", (100000.0, 100000.0, 1.0), 1400), "")]
    boot = [("Q", q, ""), ("Romp", beeld("Romp", 800), ""), ("Boot", drie("Boot", (0.0, -100.0, 0.0), 900), ""), ("BootX", drie("BootX", (1.0, 0.0, 0.0), 1000), ""),
            ("BootY", drie("BootY", (0.0, 1.0, 0.0), 1100), ""), ("BootZ", drie("BootZ", (0.0, 0.0, 1.0), 1200), "")]
    schuif, normaal, masker = water_code(assen)
    float3 = unreal.CustomMaterialOutputType.CMOT_FLOAT3
    vast(hlsl(m, schuif, golf, float3, 0), "", MP.MP_WORLD_POSITION_OFFSET)
    vast(hlsl(m, normaal, golf, float3, 300), "", MP.MP_NORMAL)
    vast(hlsl(m, masker, boot, unreal.CustomMaterialOutputType.CMOT_FLOAT1, 600), "", MP.MP_OPACITY_MASK)
    vast(kleur(m, 0.0, 0.0, 0.0, 700), "", MP.MP_BASE_COLOR)
    vast(getal(m, 0.05, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.255, 900), "", MP.MP_SPECULAR)
    vast(getal(m, 0.0, 950), "", MP.MP_METALLIC)
    # zonder deze 0 telt de kleur van het water zelf niet mee en blijft het zwart
    vast(getal(m, 0.0, 975), "", MP.MP_OPACITY)
    uit = knoop(m, unreal.MaterialExpressionSingleLayerWaterMaterialOutput, 0, 1100)
    pinnen = [str(q) for q in mel.get_material_expression_input_names(uit)]
    zeg("water-ingangen: %s" % pinnen)
    waarden = {"scatter": knoop(m, unreal.MaterialExpressionVectorParameter, -300, 1100, parameter_name="Waterkleur", default_value=unreal.LinearColor(0.010, 0.024, 0.026, 0.0)), "absor": kleur(m, 0.62, 0.42, 0.34, 1200), "phase": getal(m, 0.3, 1300)}
    for pin in pinnen:
        for begin, k in waarden.items():
            if pin.lower().startswith(begin):
                if not mel.connect_material_expressions(k, "", uit, pin):
                    zeg("LET OP: water-ingang %s niet verbonden" % pin)
    return bewaar(m)
