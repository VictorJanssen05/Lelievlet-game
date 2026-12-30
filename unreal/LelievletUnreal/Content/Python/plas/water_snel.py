"""Het lichte water van de stand Snel (M_Water_Snel): dezelfde golven, vlagen, hekgolven en hetzelfde schuim als plas/water.py, met minder rekenwerk per beeldpunt.

De vorm van het water (de hoekpunten) is precies gelijk, dus de boot ligt er net zo in. Alleen de normaal is anders: de 24 langste golven worden uitgerekend, de korte golfjes en
de 24 rimpels komen uit een plaatje (gereedschap/water/rimpelkaart.py) en de ruis ook. Bekijken: gereedschap/water/proefwater.py met snel=1.
"""
import unreal

from .basis import eal
from .inlezen import plaatje

GOLVEN = 24                                   # van de 48; ze staan op volgorde, de langste eerst
TEGEL_GOLF, TEGEL_RIMPEL = 16.0, 9.0          # m, zoals in rimpelkaart.py
STERK_RIMPEL = 2.2          # zo groot als de 24 rimpels samen

# Dezelfde ruis, maar de vier hoeken komen in een keer uit het plaatje met korrels van de wolken (256 bij 256, een korrel per vakje)
RUIS = """struct Ruis {
  float v(Texture2D K, SamplerState S, float2 p) {
    float2 i = floor(p), f = p - i;
    return K.SampleLevel(S, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0).r;
  }
};
Ruis ruis;
"""

# Twee keer hetzelfde plaatje, dat elk een andere kant op drijft: dan zie je de tegels niet en leeft het water. G: verder weg een kleinere versie van het plaatje,
# anders korrelt het. m2: hoeveel meter water er in een beeldpunt past.
LEES = """float2 wind = normalize(Golven.Load(int3(0, 1, 0)).zw + float2(0.0001, 0.0)), dwarsop = float2(-wind.y, wind.x);
float2 rug = float2(dot(wp, wind), dot(wp, dwarsop)), rug2 = float2(dot(rug, float2(0.956, 0.292)), dot(rug, float2(-0.292, 0.956)));
float m2 = 0.0013 * ver * sqrt(ver / max(abs((%s).y - p.y), 0.3));
float g1 = max(log2(m2 * %.4f), 0.0), g2 = max(log2(m2 * %.4f), 0.0);
float2 k1 = Rimpel.SampleLevel(RimpelSampler, (rug - float2(1.15 * T, 0.0)) / %.1f, g1).rg - 0.5, k2 = Rimpel.SampleLevel(RimpelSampler, (rug2 - float2(0.85 * T, 0.1 * T)) / %.1f + 0.37, g1).rg - 0.5;
float2 r1 = Rimpel.SampleLevel(RimpelSampler, (rug - float2(0.60 * T, 0.0)) / %.1f, g2).ba - 0.5, r2 = Rimpel.SampleLevel(RimpelSampler, (rug2 - float2(0.42 * T, -0.05 * T)) / %.1f + 0.61, g2).ba - 0.5;
k2 = float2(dot(k2, float2(0.956, -0.292)), dot(k2, float2(0.292, 0.956)));
r2 = float2(dot(r2, float2(0.956, -0.292)), dot(r2, float2(0.292, 0.956)));
float2 kort = (k1 + k2) * 4.3 * hstp.x * min(3.0, 1.28 / pow(max(hstp.y, 0.3), 1.6)) * (1.0 - smoothstep(8.0, 34.0, ver)), klein = (r1 + r2) * 5.66;
h += wind * kort.x + dwarsop * kort.y;
"""


def beeldplaatje(bron):
    """Onverkort en herhalend, met kleinere versies voor verderop."""
    t = plaatje(bron)
    t.set_editor_property("srgb", False)
    t.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP)
    t.set_editor_property("never_stream", True)
    eal.save_loaded_asset(t)
    return t


def _ruil(code, van, tot, nieuw):
    """Vervangt het stuk van 'van' tot (niet met) 'tot'; zonder 'tot' alleen 'van' zelf. Past het niet meer, dan is water.py veranderd en moet dit bestand mee."""
    i = code.find(van)
    j = code.find(tot, i + len(van)) if tot else i + len(van)
    if i < 0 or j < 0 or code.count(van) != 1:
        raise RuntimeError("water_snel.py past niet meer bij water.py: " + van[:60])
    return code[:i] + nieuw + code[j:]


def normaal_snel(normaal, ruis, camera):
    """De lichte versie van de code voor de normaal en het schuim uit water_code. ruis: RUIS uit water.py, camera: de plek van de camera in de assen van het spel."""
    code = _ruil(normaal, ruis, "", RUIS)
    code = _ruil(code, "i < 48;", "", "i < %d;" % GOLVEN)
    code = _ruil(code, "float2 wind = normalize(", "float2 langs", "")
    code = _ruil(code, "float2 fijn = float2(0.0, 0.0);", "// een vlaag maakt", "float2 fijn = (wind * klein.x + dwarsop * klein.y) * STERK_RIMPEL;\n".replace("STERK_RIMPEL", str(STERK_RIMPEL)))
    code = _ruil(code, "float2 dwarsop = float2(-wind.y, wind.x), rug", "n = normalize(n - float3(bult.x", "fijn *= 1.0 + 1.1 * vlaag;\n")
    lees = LEES % (camera, 512 / TEGEL_GOLF, 512 / TEGEL_RIMPEL, TEGEL_GOLF, TEGEL_GOLF, TEGEL_RIMPEL, TEGEL_RIMPEL)
    code = _ruil(code, "float3 n = cross(", "", lees + "float3 n = cross(")
    return code.replace("ruis.v(", "ruis.v(Korrel, KorrelSampler, ")
