"""Tekent het water met de code uit plas/water.py in een browser zonder venster (WebGL), om het te bekijken zonder Unreal. De lucht, het zeil en de spiegeling
zijn een benadering; golven, rimpels, vlagen en schuim komen uit het echte materiaal en de echte berekening.

    python3 unreal/gereedschap/water/proefwater.py <getallen.json> <uit.jpg> [water=<andere water.py>] [breed=1280] [ruw=0.1] [hoog=2.6] [ver=11] [kijk=90] [neer=8] [zon=25] [snel=1]
snel=1 tekent het lichte water van de stand Snel (plas/water_snel.py).
De getallen komen uit watergetallen.cpp: bouw dat met de objecten van spel/test.sh, zonder die van de tests:
    g++ -std=c++20 -O2 unreal/gereedschap/water/watergetallen.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/watergetallen
    /tmp/watergetallen . /tmp/bft4.json 4
"""
import base64
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
import types
from unittest.mock import MagicMock

HIER = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.join(HIER, "../../LelievletUnreal/")

KOP = """#version 300 es
precision highp float; precision highp sampler2D; precision highp int;
uniform sampler2D Golven, Tabel, Veld, Hekgolf, Hekgolf2, Rimpel;
uniform vec3 Plek, Tp, Hek, Hek2, Veldplek, oogpunt, voor, zon, zeilplek, zeilas;
uniform vec4 Waterkleur, Slikt; uniform vec2 maat; uniform float ruw, T, bedekt;
const vec3 Route = vec3(0.0); const vec4 Peilen = vec4(0.0);
float sat(float x) { return clamp(x, 0.0, 1.0); }
float ruis_h(vec2 p) { vec3 q = fract(p.xyx * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }
float ruis_v(vec2 p) { vec2 i = floor(p), f = p - i, u = f * f * (3.0 - 2.0 * f);
  return mix(mix(ruis_h(i), ruis_h(i + vec2(1, 0)), u.x), mix(ruis_h(i + vec2(0, 1)), ruis_h(i + vec2(1, 1)), u.x), u.y); }
"""

BEELD = """
float wolk(vec2 p) { float s = 0.0, a = 0.5; for (int i = 0; i < 5; i++) { s += a * ruis_v(p); p = p * 2.03 + 7.1; a *= 0.5; } return s; }
vec3 lucht(vec3 d) {
  float y = max(d.y, 0.0), c = max(dot(d, zon), 0.0);
  vec3 k = mix(vec3(0.62, 0.72, 0.84), vec3(0.16, 0.32, 0.62), pow(y, 0.55)) * 0.8 + vec3(1.0, 0.85, 0.6) * (0.35 * pow(c, 8.0) + 40.0 * smoothstep(0.9990, 0.9996, c));
  float w = smoothstep(1.0 - bedekt - 0.12, 1.0 - bedekt + 0.12, wolk(d.xz / (y + 0.12) * 1.1 + 3.0) * 1.15);
  k = mix(k, mix(vec3(0.95, 0.93, 0.90), vec3(0.50, 0.53, 0.60), smoothstep(0.45, 0.85, wolk(d.xz / (y + 0.12) * 2.3 + 9.0))), w * 0.9);
  float boom = 0.030 + 0.022 * ruis_v(vec2(atan(d.z, d.x) * 40.0, 1.0));
  return d.y < boom ? mix(vec3(0.05, 0.09, 0.035), vec3(0.12, 0.17, 0.06), ruis_v(vec2(atan(d.z, d.x) * 160.0, d.y * 300.0))) : k;
}
vec4 zeil(vec3 o, vec3 d) {      // een rood zeil en een bruine romp, als plat vlak
  vec3 n = normalize(vec3(-zeilas.z, 0.0, zeilas.x)); float t = dot(zeilplek - o, n) / dot(d, n); if (t <= 0.0) return vec4(0.0);
  vec3 q = o + d * t - zeilplek; float a = dot(q, zeilas), h = q.y;
  if (h > -0.2 && h < 0.75 && abs(a) < 2.7 - 0.5 * (0.75 - h)) return vec4(0.16, 0.045, 0.02, 1.0);
  if (h > 1.1 && h < 6.2 && a < 0.9 && a > -2.3 * (1.0 - (h - 1.1) / 9.0) && a > -2.3) return vec4(0.42, 0.025, 0.02, 1.0);
  if (h > 1.0 && h < 5.2 && a > 0.95 && a < 2.6 * (1.0 - (h - 1.0) / 4.4) + 0.3) return vec4(0.36, 0.02, 0.018, 1.0);
  return vec4(0.0);
}
out vec4 uit;
vec3 terug(vec3 q) { q.y = 0.0; vec3 s = schuif(q, oogpunt); return vec3(2.0 * q.x - s.x, 0.0, 2.0 * q.z - s.z); }      // welk punt van het net hier terechtkomt
bool onder_water(vec3 q) { return q.y < schuif(terug(q), oogpunt).y; }
vec3 kleur(vec2 plek) {
  vec2 u = (plek * 2.0 - maat) / maat.x; vec3 r = normalize(cross(voor, vec3(0, 1, 0))), op = cross(r, voor), d = normalize(voor * 1.2 + r * u.x + op * u.y);
  vec4 z = zeil(oogpunt, d);
  if (d.y > -0.004) return z.a > 0.0 ? z.rgb : lucht(d);
  float t0 = (0.45 - oogpunt.y) / d.y, t1 = (-0.35 - oogpunt.y) / d.y; vec3 P = oogpunt - d * (oogpunt.y / d.y), raak = P;
  if (-oogpunt.y / d.y < 160.0) {      // eerst stappen tot onder het water, dan halveren
    float a = t0, b = t1; for (int i = 1; i <= 14; i++) { float t = mix(t0, t1, float(i) / 14.0); if (onder_water(oogpunt + d * t)) { b = t; break; } a = t; }
    for (int i = 0; i < 6; i++) { float t = 0.5 * (a + b); if (onder_water(oogpunt + d * t)) b = t; else a = t; }
    raak = oogpunt + d * b; P = terug(raak); }
  if (z.a > 0.0 && dot(zeilplek - oogpunt, normalize(voor * vec3(1, 0, 1))) < dot(raak - oogpunt, normalize(voor * vec3(1, 0, 1)))) return z.rgb;
  vec4 v = normaal(P, oogpunt); vec3 n = v.xyz, som = vec3(0.0);
  float a2 = ruw * ruw * ruw * ruw;
  for (int i = 0; i < 12; i++) {      // GGX, zoals Unreal met Roughness
    float e = (float(i) + ruis_h(plek + 0.37)) / 12.0, f = 6.2832 * ruis_h(plek * 1.7 + float(i) * 3.1), c = sqrt((1.0 - e) / (1.0 + (a2 - 1.0) * e)), s = sqrt(max(0.0, 1.0 - c * c));
    vec3 t = normalize(cross(n, vec3(1, 0, 0))), b = cross(n, t), k = reflect(d, normalize(n * c + (t * cos(f) + b * sin(f)) * s)); k.y = max(k.y, 0.002);
    vec4 q = zeil(raak, k); som += min(q.a > 0.0 ? q.rgb : lucht(k), vec3(6.0)); }
  float F = 0.0204 + 0.9796 * pow(1.0 - max(dot(-d, n), 0.0), 5.0);
  vec3 onder = Waterkleur.rgb / (Waterkleur.rgb + Slikt.rgb) * 0.55;
  return mix(mix(onder, som / 12.0, F), vec3(0.78), v.w);
}
void main() { vec3 k = kleur(gl_FragCoord.xy) * 1.15; uit = vec4(pow(clamp(k * (2.51 * k + 0.03) / (k * (2.43 * k + 0.59) + 0.14), 0.0, 1.0), vec3(1.0 / 2.2)), 1.0); }
"""

JS = """const {chromium}=require('playwright'),fs=require('fs');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage();
p.on('console',m=>console.log(m.text()));const uit=await p.evaluate(async([w,g,frag])=>{const B=w.breed*2,H=Math.round(B*9/16),c=document.createElement('canvas');c.width=B;c.height=H;const l=c.getContext('webgl2',{preserveDrawingBuffer:true});
const s=(t,q)=>{const x=l.createShader(t);l.shaderSource(x,q);l.compileShader(x);if(!l.getShaderParameter(x,l.COMPILE_STATUS))console.log(l.getShaderInfoLog(x));return x},P=l.createProgram();
l.attachShader(P,s(l.VERTEX_SHADER,'#version 300 es\\nvoid main(){vec2 p=vec2(gl_VertexID%2*4-1,gl_VertexID/2*4-1);gl_Position=vec4(p,0,1);}'));l.attachShader(P,s(l.FRAGMENT_SHADER,frag));l.linkProgram(P);l.useProgram(P);
const U=n=>l.getUniformLocation(P,n);let i=0;for(const [n,b_] of [['Golven',48],['Tabel',5],['Veld',128],['Hekgolf',288]]){l.activeTexture(l.TEXTURE0+i);l.bindTexture(l.TEXTURE_2D,l.createTexture());
l.texImage2D(l.TEXTURE_2D,0,l.RGBA32F,b_,g[n].length/4/b_,0,l.RGBA,l.FLOAT,new Float32Array(g[n]));l.texParameteri(l.TEXTURE_2D,l.TEXTURE_MIN_FILTER,l.NEAREST);l.texParameteri(l.TEXTURE_2D,l.TEXTURE_MAG_FILTER,l.NEAREST);l.uniform1i(U(n),i++);}
l.activeTexture(l.TEXTURE0+i);l.bindTexture(l.TEXTURE_2D,l.createTexture());const im=new Image();im.src=w.rimpel;await im.decode();l.pixelStorei(l.UNPACK_PREMULTIPLY_ALPHA_WEBGL,false);
l.texImage2D(l.TEXTURE_2D,0,l.RGBA8,l.RGBA,l.UNSIGNED_BYTE,await createImageBitmap(im,{premultiplyAlpha:'none',colorSpaceConversion:'none'}));l.generateMipmap(l.TEXTURE_2D);l.uniform1i(U('Rimpel'),i);
for(const [n,v] of Object.entries(w.uniform))l['uniform'+v.length+'fv'](U(n),v);l.uniform2f(U('maat'),B,H);l.enable(l.SCISSOR_TEST);
for(let y=0;y<H;y+=20){l.scissor(0,y,B,20);l.drawArrays(l.TRIANGLES,0,3);l.finish();}
const k=document.createElement('canvas');k.width=B/2;k.height=H/2;const x=k.getContext('2d');x.imageSmoothingQuality='high';x.drawImage(c,0,0,B/2,H/2);return k.toDataURL('image/jpeg',0.93)},JSON.parse(fs.readFileSync(process.argv[2])));
fs.writeFileSync(process.argv[3],Buffer.from(uit.split(',')[1],'base64'));await b.close()})().catch(e=>{console.error(e);process.exit(1)})"""


class Assen:
    """In het proefbeeld zijn de assen die van het spel."""
    def hlsl_naar_spel(self, v):
        return v

    def hlsl_naar_unreal(self, v, schaal=True):
        return v


def lees_water(bestand):
    """Laadt water.py met een nagemaakte unreal-module."""
    unreal = MagicMock()
    unreal.Paths.convert_relative_path_to_full.return_value = PROJECT
    sys.modules["unreal"] = unreal
    map_ = os.path.join(PROJECT, "Content/Python/plas")
    plas = types.ModuleType("plas")
    plas.__path__ = [map_]
    sys.modules["plas"] = plas
    spec = importlib.util.spec_from_file_location("plas.water", bestand or os.path.join(map_, "water.py"))
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    return m


def glsl(m, snel=False):
    schuif, normaal, _ = m.water_code(Assen(), True) if snel else m.water_code(Assen())
    normaal = normaal.replace(sys.modules["plas.water_snel"].RUIS if snel else m.RUIS, "").replace("Korrel, KorrelSampler, ", "")
    normaal = normaal.replace("Rimpel.SampleLevel(RimpelSampler, ", "textureLod(Rimpel, ")
    code = "vec3 schuif(vec3 P, vec3 C) {\n" + schuif + "}\nvec4 normaal(vec3 P, vec3 C) {\n" + normaal + "\n}\n"
    code = re.sub(r"^#define SW_.*\n", "", code, flags=re.M)
    code = re.sub(r"SW_LEES\(p\.xz(?: \+ float2\([^)]*\))?\)", "float3(0.0, 0.0, 0.0)", code)      # hier vaart geen schroef
    code = re.sub(r"(\w+)\.Load\(int3\(", r"texelFetch(\1, int3_2(", code)
    # texelFetch(X, int3_2(a, b, 0)) en int3_2(w0 + int2(..), 0): de laatste 0 is het niveau
    kop = "ivec2 int3_2(int a, int b, int c) { return ivec2(a, b); }\nivec2 int3_2(ivec2 a, int c) { return a; }\n"
    uit, i = "", 0
    while True:
        j = code.find("texelFetch(", i)
        if j < 0:
            break
        diep, k = 0, j + len("texelFetch")
        while True:
            diep += {"(": 1, ")": -1}.get(code[k], 0)
            k += 1
            if diep == 0:
                break
        uit += code[i:k - 1] + ", 0)"
        i = k
    code = uit + code[i:]
    for a, b in ((r"\bint([23])\(", r"ivec\1("), (r"\bint([23])\b", r"ivec\1"), (r"\bfloat([234])\b", r"vec\1"), (r"\blerp\(", "mix("), (r"\bfrac\(", "fract("), (r"\bsaturate\(", "sat("), (r"\bruis\.v\(", "ruis_v("),
                 (r"all\(k >= 0\.0\) && all\(k < 287\.0\)", "min(k.x, k.y) >= 0.0 && max(k.x, k.y) < 287.0"), (r"1\.0 - smoothstep\(vec3", "vec3(1.0) - smoothstep(vec3")):
        code = re.sub(a, b, code)
    return KOP + kop + code + BEELD


def main():
    import math
    w = dict(breed=1280, ruw=0.0, hoog=2.6, ver=11.0, kijk=90.0, neer=8.0, zon=25.0, zonkant=40.0, bedekt=0.45, snel=0.0, water="")
    w.update({a.split("=")[0]: a.split("=")[1] if a.startswith("water=") else float(a.split("=")[1]) for a in sys.argv[3:]})
    with open(sys.argv[1], encoding="utf-8") as f:
        g = json.load(f)
    m = lees_water(w["water"])
    bron = open(m.__file__, encoding="utf-8").read()
    ruw = w["ruw"] or float(re.search(r'parameter_name="Waterruw", default_value=([\d.]+)', bron).group(1))
    water = [float(x) for x in re.search(r'"Waterkleur", \(([^)]*)\)', bron).group(1).split(",")]
    slikt = [float(x) for x in re.search(r'"absor": kleur\(m, ([\d.]+), ([\d.]+), ([\d.]+)', bron).groups()]
    b = math.atan2(g["boeg"][1], g["boeg"][0])
    a, z, h, n = b + math.radians(w["kijk"]), b + math.radians(w["kijk"] + 180 + w["zonkant"]), math.radians(w["zon"]), math.radians(w["neer"])
    w["uniform"] = dict(Plek=g["Plek"], Tp=g["Tp"], Hek=g["Hek"][:2] + [0.0 if "Hek2" in bron else 0.25], Veldplek=g["Veldplek"], oogpunt=[w["ver"] * math.cos(a), w["hoog"], w["ver"] * math.sin(a)],
                        voor=[-math.cos(a) * math.cos(n), -math.sin(n), -math.sin(a) * math.cos(n)], zon=[math.cos(z) * math.cos(h), math.sin(h), math.sin(z) * math.cos(h)],
                        zeilplek=[0, 0, 0], zeilas=[g["boeg"][0], 0, g["boeg"][1]], Waterkleur=water + [0], Slikt=slikt + [0], ruw=[ruw], T=[g["tijd"]], bedekt=[w["bedekt"]])
    w["breed"] = int(w["breed"])
    with open(PROJECT + "Bron/water/rimpel.png", "rb") as f:
        w["rimpel"] = "data:image/png;base64," + base64.b64encode(f.read()).decode()
    with tempfile.TemporaryDirectory() as d:
        with open(d + "/in.json", "w") as f:
            json.dump([w, g, glsl(m, w["snel"] > 0)], f)
        with open(d + "/t.js", "w") as f:
            f.write(JS)
        subprocess.run(["node", d + "/t.js", d + "/in.json", os.path.abspath(sys.argv[2])], check=True, timeout=600)


if __name__ == "__main__":
    main()
