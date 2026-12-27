"""Krassen, kapotte lak en vuil op je eigen vlet: de materialen M_schade, M_vuil en M_vlam (VletSchade.cpp en VletKlus.cpp).

Krassen en vuil zijn dunne lagen die vlak boven de romp getekend worden. Ze zijn niet doorschijnend maar gestippeld: elk beeld andere stippels,
die het gladmaken van het beeld (TSR) mengt. Zo krijgen ze gewoon licht en schaduw. Zelfde rekenwerk als shaders/schade_plek.gdshader,
schade_lak.gdshaderinc en het vuil in casco.gdshader.
"""
import unreal

from .basis import MP
from .materialen import bewaar, getal, hlsl, knoop, naar_lokaal, nieuw_materiaal, vast
from .water import rompatlas

# een Custom-knoop kent geen losse functies, wel een struct; z = zaad van de plek
RUIS = """struct Ruis {
  float z;
  float h(float2 p) { return frac(sin(dot(p, float2(127.1, 311.7)) + z) * 43758.5453); }
  float v(float2 p) {
    float2 i = floor(p), f = p - i, u = f * f * (3.0 - 2.0 * f);
    return lerp(lerp(h(i), h(i + float2(1.0, 0.0)), u.x), lerp(h(i + float2(0.0, 1.0)), h(i + float2(1.0, 1.0)), u.x), u.y);
  }
  float belletjes(float2 p) {
    float2 i = floor(p), f = p - i;
    float d = 1.0;
    for (int k = 0; k < 9; k++) {
      float2 g = float2(k % 3 - 1, k / 3 - 1);
      float ox = h(i + g), oy = h(i + g + 17.0);
      d = min(d, length(g + float2(ox, oy) - f));
    }
    return d;
  }
};
Ruis ruis;
"""

# A = schade, fijn, vuil, sop; B = nat, verf, vorm. Eig: een kolom per plek, zie SchadeBeeld::eig in zeilkern/eigen/boot_schade.h
PLEK = RUIS + """int2 vak = clamp(int2(floor(U * 8.0)), 0, 7);
int nr = vak.y * 8 + vak.x;
float4 e0 = Eig.Load(int3(nr, 0, 0)), e1 = Eig.Load(int3(nr, 1, 0)), e2 = Eig.Load(int3(nr, 2, 0));
float4 a = A.SampleLevel(ASampler, U, 0);
float3 b = B.SampleLevel(BSampler, U, 0).xyz;
float3 lak = lerp(e0.xyz / 12.92, pow((e0.xyz + 0.055) / 1.055, 2.4), step(0.04045, e0.xyz));
float hout = e0.w, ernst = e1.x, droog = e1.w, wijs = e2.x, gaaf = e2.y, hitte = e2.z, gronden = e2.w;
ruis.z = floor(e1.z * 255.0 + 0.5);
float2 m = (U * 8.0 - float2(vak)) * e1.y * 0.6;
float korrel = ruis.v(m * 900.0), grof = ruis.v(m * float2(60.0, 130.0));
float nerf = 0.65 * ruis.v(m * float2(7.0, 260.0)) + 0.35 * ruis.v(m * float2(22.0, 700.0));
float streep = ruis.v(m * float2(28.0, 620.0));
float diep = smoothstep(0.22, 0.46, ernst);
float hart = b.z + 0.30 * (grof - 0.5);
float staal = smoothstep(0.62, 0.80, ernst) * smoothstep(0.50, 0.66, hart);
float roest = staal * (1.0 - smoothstep(0.66, 0.86, hart));
float dekt = smoothstep(0.10, 0.75, b.y + 0.35 * (ruis.v(m * float2(14.0, 330.0)) - 0.5));
float schuim = a.w * smoothstep(0.62, 0.30, ruis.belletjes(m * 150.0) + 0.30 * (1.0 - a.w) + 0.25 * grof);
float nat = max(b.x * smoothstep(0.0, 0.25, 1.0 - droog * 1.25 + 0.30 * (ruis.v(m * 26.0) - 0.35)), a.w * 0.8);
float lijn = smoothstep(0.02, 0.08, b.z) * (1.0 - smoothstep(0.10, 0.22, b.z));
float stuk = smoothstep(0.05, 0.55, a.x);
"""

KLEUR = """float schram = smoothstep(0.62, 0.80, streep);
float3 grond = lerp(float3(0.38, 0.39, 0.39), float3(0.24, 0.23, 0.22), grof);
float bladder = smoothstep(0.30, 0.42, b.z + 0.45 * (grof - 0.5));
float3 onder = lerp(lerp(lak * 0.45, float3(0.50, 0.46, 0.40), 0.18 + 0.4 * schram), lerp(grond, float3(0.085, 0.060, 0.045), schram * 0.85), bladder);
float3 kapot = lerp(lerp(lak * 0.82, lak * 0.55 + 0.17, smoothstep(0.35, 0.75, streep)), onder, diep);
kapot = lerp(kapot, lerp(float3(0.46, 0.47, 0.49), float3(0.30, 0.30, 0.31), streep), staal);
kapot = lerp(kapot, float3(0.20, 0.10, 0.05), roest * 0.55);
float ruw = 1.0 - a.y;
float3 dof = lerp(lak * 0.80 + 0.075, float3(0.42, 0.42, 0.41), smoothstep(0.45, 0.95, b.z + 0.10 * (grof - 0.5)));
dof *= 1.0 + 0.9 * (ruis.v(m * float2(70.0, lerp(1300.0, 420.0, ruw))) - 0.5) * ruw;
if (hout > 0.5) {
  float3 grijs = lerp(float3(0.33, 0.29, 0.24), float3(0.13, 0.11, 0.09), smoothstep(0.35, 0.75, nerf));
  kapot = lerp(lerp(lak * 0.55, float3(0.62, 0.50, 0.34), 0.35), grijs, bladder);
  dof = lerp(lak * 0.85 + 0.06, lerp(lak, float3(0.80, 0.63, 0.41), 0.72), smoothstep(0.10, 0.45, b.z)) * lerp(1.10, 0.78, nerf);
  float2 s1 = float2(m.x * 0.80 + m.y * 0.60, m.y * 0.80 - m.x * 0.60), s2 = float2(m.x * 0.62 - m.y * 0.78, m.y * 0.62 + m.x * 0.78);
  float krassen = max(smoothstep(0.66, 0.78, ruis.v(s1 * float2(24.0, 520.0))), smoothstep(0.68, 0.80, ruis.v(s2 * float2(30.0, 480.0) + 9.0)));
  dof = lerp(dof, float3(0.16, 0.09, 0.04), krassen * smoothstep(0.28, 0.55, ruw) * 0.85);
}
float3 c = lerp(dof, kapot, stuk);
c = lerp(c, lerp(lak, float3(0.86, 0.80, 0.76), 0.72 - 0.2 * hout), a.z * (1.0 - a.x) * (0.30 + 0.34 * korrel));
c = lerp(c * (1.0 - 0.42 * nat), float3(0.90, 0.95, 0.95), schuim * 0.85);
return lerp(c, lerp(lak * lerp(1.0, lerp(1.12, 0.82, nerf), hout), float3(0.55, 0.56, 0.55), gronden), dekt);"""

RUW = """float r = lerp(0.86, lerp(lerp(0.70, 0.93, diep), 0.42 + 0.25 * streep, staal), a.x);
return lerp(lerp(r, 0.10, nat * (1.0 - schuim)), lerp(0.12, 0.34, gaaf), dekt);"""
METAAL = "return staal * (1.0 - roest) * 0.75 * stuk * (1.0 - dekt) * step(hout, 0.5);"
BLANK = "return max(dekt * 0.7, nat * 0.5);"
GLOED = """float gloei = smoothstep(0.25, 1.0, hitte) * smoothstep(0.35, 0.95, b.z + 0.25 * (grof - 0.5));
return (float3(1.0, 0.85, 0.45) * lijn * wijs * 0.8 + lerp(float3(0.55, 0.02, 0.0), float3(0.95, 0.17, 0.015), gloei) * gloei * 0.75) * Licht;"""
STIP = "InterleavedGradientNoise(Parameters.SvPosition.xy, View.StateFrameIndexMod8)"
DEKKING = """float open = lerp(0.80 * smoothstep(0.10, 0.60, b.z), smoothstep(0.04, 0.30, b.z), diep);
float d = max(lerp(smoothstep(0.04, 0.30, b.z), open, a.x), lijn * wijs * 0.7) * (1.0 - gaaf);
return d - %s * 0.98 + 0.49;""" % STIP

# P = plek in de boot in cm (x voor, y stuurboord, z op). Een groene waterlijn, een dof vlies en strepen onder het berghout.
VUIL = RUIS + """ruis.z = 0.0;
float3 p = P * 0.01;
float golf = ruis.v(p.xz * float2(1.9, 5.0) + 3.7) - 0.5;
float rand = 1.0 - smoothstep(0.03, 0.17 + 0.07 * golf, p.z);
float loop = smoothstep(0.50, 0.72, 0.7 * ruis.v(float2(p.x * 26.0 + sign(p.y) * 40.0, p.z * 1.3)) + 0.3 * ruis.v(float2(p.x * 71.0, p.z * 2.1))) * smoothstep(0.10, 0.42, p.z);
"""
VUIL_KLEUR = "return lerp(float3(0.10, 0.095, 0.075), float3(0.055, 0.075, 0.030), rand);"
VUIL_DEKKING = """if (p.z < 0.019) return -1.0;
return Vuil * clamp(0.18 + 0.62 * rand + 0.42 * loop, 0.0, 0.8) - %s * 0.98 + 0.49;""" % STIP

EEN, DRIE = unreal.CustomMaterialOutputType.CMOT_FLOAT1, unreal.CustomMaterialOutputType.CMOT_FLOAT3


def _gestippeld(naam):
    m = nieuw_materiaal(naam)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    m.set_editor_property("opacity_mask_clip_value", 0.5)
    return m


def _getal(m, naam, w, y):
    return knoop(m, unreal.MaterialExpressionScalarParameter, -900, y, parameter_name=naam, default_value=w)


def schade_verf():
    m = _gestippeld("M_schade")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_CLEAR_COAT)
    leeg = rompatlas()      # de C++-code vult de plaatjes; tot die tijd staat er iets neutraals in
    invoer = [("U", knoop(m, unreal.MaterialExpressionTextureCoordinate, -900, 0), "")]
    invoer += [(naam, knoop(m, unreal.MaterialExpressionTextureObjectParameter, -900, 100 + 100 * i, parameter_name=naam, texture=leeg), "") for i, naam in enumerate(("A", "B", "Eig"))]
    licht = [("Licht", _getal(m, "Licht", 1.0, 500), "")]
    for i, (code, soort, naar) in enumerate(((KLEUR, DRIE, MP.MP_BASE_COLOR), (RUW, EEN, MP.MP_ROUGHNESS), (METAAL, EEN, MP.MP_METALLIC), (BLANK, EEN, MP.MP_CUSTOM_DATA0),
                                             (GLOED, DRIE, MP.MP_EMISSIVE_COLOR), (DEKKING, EEN, MP.MP_OPACITY_MASK))):
        vast(hlsl(m, PLEK + code, invoer + (licht if code == GLOED else []), soort, 150 * i), "", naar)
    vast(getal(m, 0.1, 1000), "", MP.MP_CUSTOM_DATA1)
    return bewaar(m)


def vuil():
    """Vuil: 0 (schoon) tot 1, uit het profiel."""
    m = _gestippeld("M_vuil")
    plek = naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -900, 0), 0)
    vast(hlsl(m, VUIL + VUIL_KLEUR, [("P", plek, "")], DRIE, 0), "", MP.MP_BASE_COLOR)
    vast(hlsl(m, VUIL + VUIL_DEKKING, [("P", plek, ""), ("Vuil", _getal(m, "Vuil", 0.0, 200), "")], EEN, 200), "", MP.MP_OPACITY_MASK)
    vast(getal(m, 0.78, 400), "", MP.MP_ROUGHNESS)
    return bewaar(m)


def vlam():
    """Licht dat erbij komt: de vlam van de gasbrander, en wat oplicht als je ernaar kijkt."""
    m = nieuw_materiaal("M_vlam")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_UNLIT)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_ADDITIVE)
    vast(knoop(m, unreal.MaterialExpressionVectorParameter, -300, 0, parameter_name="Kleur", default_value=unreal.LinearColor(0.1, 0.3, 1.0, 1.0)), "", MP.MP_EMISSIVE_COLOR)
    return bewaar(m)


def schade():
    schade_verf()
    vuil()
    vlam()
