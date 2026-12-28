"""Tekent de wolken met de code uit plas/wolken.py in een browser zonder venster (WebGL), om ze te bekijken zonder Unreal. Licht en lucht zijn hier maar een benadering.

    python3 unreal/gereedschap/lucht/proefbeeld.py <uit.jpg> bedekking=0.35 onder=900 dik=900 dicht=0.03 zonhoogte=40 zonkant=218 kijk=218 [breed=960] [stappen=58] [meter=5000]
Zonder stappen heel fijn; met stappen neemt hij er zo weinig als Unreal (dat aantal vanaf zoveel meter door de laag, minder op een korter stuk), dan zie je ook de korrel.
"""
import base64, os, re, subprocess, sys, tempfile

HIER = os.path.dirname(os.path.abspath(__file__))
WORTEL = os.path.join(HIER, '../../LelievletUnreal')

BEELD = """
uniform vec4 Laag, Drijf; uniform vec2 maat; uniform vec3 zon; uniform float kijk, stappen, meter;
float fase(float c, float g) { return (1.0 - g*g) / (12.566 * pow(1.0 + g*g - 2.0*g*c, 1.5)); }
vec3 hemel(vec3 d) { float laag = clamp(1.0 - zon.y * 3.0, 0.0, 1.0); float o = pow(1.0 - max(d.y, 0.0), 4.0);
  vec3 k = mix(vec3(0.10, 0.25, 0.62), vec3(0.50, 0.68, 0.92), o) * mix(1.0, 0.5, laag);
  float c = max(dot(d, zon), 0.0); return k + vec3(1.0, 0.55, 0.22) * laag * (0.7 * pow(c, 3.0) * o) + vec3(1.0, 0.9, 0.7) * (0.25 * pow(c, 60.0) + 6.0 * step(0.99996, c)); }
out vec4 uit;
void main() {
  vec2 u = (gl_FragCoord.xy * 2.0 - maat) / maat.x; float a = radians(kijk);
  vec3 voor = normalize(vec3(sin(a), 0.22, -cos(a))), rechts = normalize(cross(voor, vec3(0,1,0))), op = cross(rechts, voor);
  vec3 d = normalize(voor * 1.25 + rechts * u.x + op * u.y); vec3 k = hemel(d); vec3 zonkleur = mix(vec3(1.0, 0.45, 0.16), vec3(1.0, 0.95, 0.88), clamp(zon.y * 2.2, 0.0, 1.0)) * 3.6;
  if (d.y > 0.004) {
    float R = 6360000.0, b = d.y * R, t0 = -b + sqrt(b*b + 2.0*R*Laag.x), t1 = min(-b + sqrt(b*b + 2.0*R*(Laag.x+Laag.y)), t0 + 20000.0);
    float T = 1.0, n = stappen > 0.0 ? clamp((t1 - t0) / meter, 0.0, 1.0) * stappen + 2.0 : 110.0, s = (t1 - t0) / n; vec3 L = vec3(0); float schud = fract(sin(dot(gl_FragCoord.xy, vec2(12.9, 78.2))) * 43758.5), ver = 0.0, w = 0.0; float c = dot(d, zon);
    for (float i = 0.0; i < n && T > 0.02; i += 1.0) { vec3 p = d * (t0 + s * (i + schud)); float e = dicht(p); if (e <= 0.0) continue;
      float diep = 0.0, l = 25.0; vec3 q = p; for (int j = 0; j < 6; j++) { q += zon * l; diep += dicht(q) * l; l *= 1.6; }
      float f = 0.0, am = 1.0, oc = 1.0, g = 1.0; for (int o = 0; o < 3; o++) { f += am * exp(-diep * oc) * mix(fase(c, 0.55*g), fase(c, -0.2*g), 0.45); am *= 0.6; oc *= 0.3; g *= 0.5; }
      vec3 S = zonkleur * f * 3.14 + vec3(0.30, 0.38, 0.50) * mix(0.5, 1.0, clamp((p.y - Laag.x) / Laag.y, 0.0, 1.0)) * mix(0.35, 1.0, clamp(zon.y * 2.5, 0.0, 1.0));
      float st = exp(-e * s); L += T * S * (1.0 - st); ver += T * (1.0 - st) * (t0 + s * i); w += T * (1.0 - st); T *= st; }
    if (w > 0.0) k = mix(k * T + L, hemel(d), w * (1.0 - exp(-ver / w / 45000.0))); }
  uit = vec4(pow(1.0 - exp(-k * 1.25), vec3(1.0 / 2.2)), 1.0); }
"""


def glsl():
    code = re.search(r'CODE = """(.*?)"""', open(WORTEL + '/Content/Python/plas/wolken.py').read(), re.S).group(1)
    kop, rest = code.split('} s;\n', 1)
    kop = kop.replace('struct S {', '').replace('Texture2D K, SamplerState Q, ', '').replace('K.SampleLevel(Q, uv / 256.0, 0)', 'texture(Korrel, uv / 256.0)').replace('float n(', 'float ruisje(')
    rest = rest.replace('s.n(Korrel, KorrelSampler, ', 'ruisje(').replace('Kaart.SampleLevel(KaartSampler, ', 'texture(Kaart, ').replace(', 0).', ').')
    alles = kop + 'float dicht(vec3 P) {\n' + rest + '}\n'
    for a, b in (('float2', 'vec2'), ('float3', 'vec3'), ('lerp', 'mix'), ('frac(', 'fract('), ('saturate(', 'sat(')):
        alles = alles.replace(a, b)
    return '#version 300 es\nprecision highp float; precision highp sampler2D;\nuniform sampler2D Kaart, Korrel; uniform vec4 Laag, Drijf;\nfloat sat(float x) { return clamp(x, 0.0, 1.0); }\n' + alles + BEELD.replace('uniform vec4 Laag, Drijf; ', '')


def main():
    w = dict(bedekking=0.35, onder=900, dik=900, dicht=0.03, zonhoogte=40, zonkant=218, kijk=218, breed=960)
    w.update({a.split('=')[0]: float(a.split('=')[1]) for a in sys.argv[2:]})
    plaat = {n: base64.b64encode(open(WORTEL + '/Bron/wolken/%s.png' % n, 'rb').read()).decode() for n in ('kaart', 'korrel')}
    js = """const {chromium}=require('playwright');(async()=>{const b=await chromium.launch({args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage();
p.on('console',m=>console.log(m.text()));const [w,plaat,frag]=JSON.parse(require('fs').readFileSync(process.argv[2]));
const uit=await p.evaluate(async([w,plaat,frag])=>{const B=w.breed,H=Math.round(B*9/16);const c=document.createElement('canvas');c.width=B;c.height=H;const g=c.getContext('webgl2',{preserveDrawingBuffer:true});
const s=(t,q)=>{const x=g.createShader(t);g.shaderSource(x,q);g.compileShader(x);if(!g.getShaderParameter(x,g.COMPILE_STATUS))console.log(g.getShaderInfoLog(x));return x};
const P=g.createProgram();g.attachShader(P,s(g.VERTEX_SHADER,'#version 300 es\\nvoid main(){vec2 p=vec2(gl_VertexID%2*4-1,gl_VertexID/2*4-1);gl_Position=vec4(p,0,1);}'));g.attachShader(P,s(g.FRAGMENT_SHADER,frag));g.linkProgram(P);g.useProgram(P);
let i=0;for(const [n,u] of [['Kaart','kaart'],['Korrel','korrel']]){const im=new Image();im.src='data:image/png;base64,'+plaat[u];await im.decode();g.activeTexture(g.TEXTURE0+i);g.bindTexture(g.TEXTURE_2D,g.createTexture());g.pixelStorei(g.UNPACK_COLORSPACE_CONVERSION_WEBGL,g.NONE);
g.texImage2D(g.TEXTURE_2D,0,g.RGBA,g.RGBA,g.UNSIGNED_BYTE,im);g.texParameteri(g.TEXTURE_2D,g.TEXTURE_MIN_FILTER,g.LINEAR);g.uniform1i(g.getUniformLocation(P,n),i++);}
const U=n=>g.getUniformLocation(P,n),h=w.zonhoogte*Math.PI/180,a=w.zonkant*Math.PI/180;g.uniform4f(U('Laag'),w.onder,w.dik,w.bedekking,w.dicht);g.uniform4f(U('Drijf'),w.x||0,w.z||0,0,0);g.uniform2f(U('maat'),B,H);
g.uniform3f(U('zon'),Math.sin(a)*Math.cos(h),Math.sin(h),-Math.cos(a)*Math.cos(h));g.uniform1f(U('kijk'),w.kijk);g.uniform1f(U('stappen'),w.stappen||0);g.uniform1f(U('meter'),w.meter||15000);g.enable(g.SCISSOR_TEST);
for(let y=0;y<H;y+=30){g.scissor(0,y,B,30);g.drawArrays(g.TRIANGLES,0,3);g.finish();}return c.toDataURL('image/jpeg',0.92)},[w,plaat,frag]);
require('fs').writeFileSync(process.argv[3],Buffer.from(uit.split(',')[1],'base64'));await b.close()})()"""
    import json
    with tempfile.TemporaryDirectory() as d:
        open(d + '/in.json', 'w').write(json.dumps([w, plaat, glsl()]))
        open(d + '/t.js', 'w').write(js)
        subprocess.run(['node', d + '/t.js', d + '/in.json', os.path.abspath(sys.argv[1])], check=True, timeout=300)


if __name__ == '__main__':
    main()
