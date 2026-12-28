"""Stapelwolken boven de plas: een eigen wolkenmateriaal, met de bedekking, de hoogte en het drijven die Source/VletLucht.cpp per weer instelt.

De plaatjes komen uit gereedschap/lucht/wolkenkaart.py. Proefbeeld zonder Unreal, met dezelfde code: gereedschap/lucht/proefbeeld.py.
"""
import unreal

from .basis import MP, eal, probeer
from .inlezen import plaatje
from .materialen import bewaar, hlsl, kleur, knoop, vast, ververs_materiaal
from .ondergrond import F1, F3, instellen, plek

NAAM = "M_wolken"
# hoe het licht door de wolk gaat: vooruit (de zilveren rand), terug, en hoe vaak het in de wolk weerkaatst
LICHT = {"const_phase_g": 0.55, "const_phase_g2": -0.2, "const_phase_blend": 0.45, "multi_scattering_approximation_octave_count": 2, "const_multi_scattering_contribution": 0.6,
         "const_multi_scattering_occlusion": 0.3, "const_multi_scattering_eccentricity": 0.5, "ground_contribution": False, "gray_scale_material": True, "ray_march_volume_shadow": True}
# de zon door de wolken: vlekken licht die over het water trekken
SCHADUW = {"cast_cloud_shadows": True, "cloud_shadow_strength": 1.0, "cloud_shadow_on_surface_strength": 0.75, "cloud_shadow_on_atmosphere_strength": 0.0, "cloud_shadow_extent": 8.0}

# P: m, x oost, y omhoog, z zuid. Laag: onderkant, dikte (m), bedekking, dichtheid per m. Drijf: verschoven door de wind (m, oost en zuid), en hoe ver de wolken al veranderd zijn.
CODE = """struct S { float n(Texture2D K, SamplerState Q, float3 p) { float z = floor(p.y); float3 f = frac(p); f = f * f * (3.0 - 2.0 * f);
float2 uv = floor(p.xz) + f.xz + z * float2(37.0, 17.0) + 0.5; float2 g = K.SampleLevel(Q, uv / 256.0, 0).rg; return lerp(g.x, g.y, f.y); } } s;
float h = (P.y + dot(P.xz, P.xz) / 12720000.0 - Laag.x) / Laag.y;
if (h <= 0.0 || h >= 1.0) return 0.0;
float3 q = float3(P.x - Drijf.x, P.y, P.z - Drijf.y);
float veel = Laag.z + (Kaart.SampleLevel(KaartSampler, q.xz / 41000.0, 0).g - 0.5) * 0.5 * min(Laag.z, 1.0 - Laag.z);
if (Kaart.SampleLevel(KaartSampler, q.xz / 14000.0, 0).r + 0.30 < 1.0 - veel) return 0.0;      // ver van elke wolk: de rest kost alleen maar tijd
float2 krul = float2(s.n(Korrel, KorrelSampler, q / 610.0), s.n(Korrel, KorrelSampler, q / 610.0 + 31.7)) - 0.5;
float v = (Kaart.SampleLevel(KaartSampler, (q.xz + krul * 300.0) / 14000.0, 0).r - 1.0 + veel) / (0.22 + 0.50 * veel);
if (v <= 0.0) return 0.0;
// de onderkant hangt in bulten: hier begint de wolk wat hoger, daar wat lager
float bult = (krul.x + 0.5) * 0.6 + s.n(Korrel, KorrelSampler, float3(q.x, 0.0, q.z) / 190.0 + 5.1) * 0.4;
float o = h - bult * 0.26;
if (o <= 0.0) return 0.0;
float rand = o < 0.10 ? (1.0 - o * 10.0) * 0.12 : pow((o - 0.10) / 0.90, 1.5);      // naar boven steeds smaller
float ruw = lerp(0.35, 0.95, saturate(h * 2.5)), kern = min(v, 1.0) - rand + 0.30 * ruw;
if (kern <= 0.0) return 0.0;      // zelfs zonder ruis is hier niets
float3 r = q + float3(0.0, -Drijf.z, 0.0);
float ruis = s.n(Korrel, KorrelSampler, r / 230.0) * 0.48 + s.n(Korrel, KorrelSampler, r / 97.0) * 0.33 + s.n(Korrel, KorrelSampler, r / 47.0) * 0.19;
// een brede, zachte rand: tussen twee monsters van de grafische kaart zit 100 tot 250 m, van een scherpe rand blijft korrel over
float vol = saturate((kern - ruis * ruw) / 0.50);
// onderin ijl, dan komt er licht door
return vol * vol * (3.0 - 2.0 * vol) * Laag.w * lerp(0.22, 1.0, saturate(o * 2.6));"""


def beeld(naam):
    """Onverkort: samengeperst zie je blokjes in de lucht."""
    t = instellen(plaatje("wolken/" + naam), unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP, False)
    t.set_editor_property("never_stream", True)
    eal.save_loaded_asset(t)
    return t


def wolken(assen):
    m = ververs_materiaal(NAAM)
    for k, w in {"material_domain": unreal.MaterialDomain.MD_VOLUME, "blend_mode": unreal.BlendMode.BLEND_ADDITIVE}.items():
        m.set_editor_property(k, w)
    probeer("wolken: gebruik", m.set_editor_property, "used_with_volumetric_cloud", True)
    invoer = [("P", plek(m, assen), "")]
    for i, (naam, w) in enumerate({"Laag": (900.0, 900.0, 0.35, 0.03), "Drijf": (0.0, 0.0, 0.0, 0.0)}.items()):
        invoer.append((naam, knoop(m, unreal.MaterialExpressionVectorParameter, -1200, 200 + 200 * i, parameter_name=naam, default_value=unreal.LinearColor(*w)), "RGBA"))
    for i, (naam, bron) in enumerate({"Kaart": "kaart", "Korrel": "korrel"}.items()):
        invoer.append((naam, knoop(m, unreal.MaterialExpressionTextureObjectParameter, -1200, 600 + 200 * i, parameter_name=naam, texture=beeld(bron)), ""))
    vast(hlsl(m, "return (float3)D;", [("D", hlsl(m, CODE, invoer, F1, 0), "")], F3, 200), "", MP.MP_SUBSURFACE_COLOR)      # zo heet bij wolken wat het licht tegenhoudt
    vast(kleur(m, 0.99, 0.99, 0.99, 400), "", MP.MP_BASE_COLOR)
    knoop(m, unreal.MaterialExpressionVolumetricAdvancedMaterialOutput, -300, 600, **LICHT)
    return bewaar(m)
