"""Modellen in glb lezen en schrijven, zonder Godot."""
import json, struct
import numpy as np

SOORT = {'<f4': 5126, '<u4': 5125}


def lees(pad, alles=False):
    """Van elk deel: (naam van het materiaal, punten, driehoeken), of met alles: (naam, punten, normalen, uv, driehoeken)."""
    b = open(pad, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]

    def rij(i):
        a = j['accessors'][i]
        v = j['bufferViews'][a['bufferView']]
        t, k = {5126: '<f4', 5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']], {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(d, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    if alles:
        return [(j['materials'][p['material']]['name'], *(rij(p['attributes'][q]) for q in ('POSITION', 'NORMAL', 'TEXCOORD_0')), rij(p['indices']).reshape(-1, 3))
                for m in j['meshes'] for p in m['primitives']]
    return [(j['materials'][p['material']]['name'], rij(p['attributes']['POSITION']), rij(p['indices']).reshape(-1, 3))
            for m in j['meshes'] for p in m['primitives']]


def delen(pad):
    """Alles van een model in de vorm die schrijf() wil: (naam, punten, normalen, uv, driehoeken, andere uv's)."""
    b = open(pad, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]

    def uv(i):
        a = j['accessors'][i]
        return np.frombuffer(d, '<f4', a['count'] * 2, j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 2)
    meer = [[uv(p['attributes'][k]) for k in ('TEXCOORD_1', 'TEXCOORD_2', 'TEXCOORD_3') if k in p['attributes']] for m in j['meshes'] for p in m['primitives']]
    return [(*q, *u) for q, u in zip(lees(pad, True), meer)]


def _stof(s):
    if not s:
        return {}
    uit = dict(pbrMetallicRoughness=dict(baseColorFactor=[*s[0], 1.0], metallicFactor=s[1], roughnessFactor=s[2]))
    if len(s) > 3:
        uit['emissiveFactor'] = list(s[3])
    return uit


def png_rand(naam, fotos):
    """Heeft de kleurfoto van dit materiaal doorzichtige stukken? In een png staat op byte 25 de soort: 6 is met alfa."""
    q = (fotos or {}).get(naam)
    return bool(q) and q[0][25] == 6


def schrijf(pad, naam, delen, stoffen=None, fotos=None):
    """delen: [(materiaal, punten, normalen, uv, driehoeken, en misschien nog meer uv's)]. stoffen: {materiaal: ((r, g, b) lineair, metaal, ruwheid, en misschien eigen licht (r, g, b))}.
    fotos: {materiaal: (png van de kleur, png van het reliëf of None)}."""
    buf, zicht, acc, prim = bytearray(), [], [], []

    def erbij(a, t, soort, doel):
        a = np.ascontiguousarray(a, t)
        zicht.append(dict(buffer=0, byteOffset=len(buf), byteLength=a.nbytes, target=doel))
        q = dict(bufferView=len(zicht) - 1, componentType=SOORT[t], count=len(a), type=soort)
        if soort == 'VEC3':
            q.update(min=a.min(0).tolist(), max=a.max(0).tolist())
        acc.append(q)
        buf.extend(a.tobytes())
        return len(acc) - 1
    for i, (_, v, n, uv, f, *uv1) in enumerate(delen):
        prim.append(dict(attributes=dict(POSITION=erbij(v, '<f4', 'VEC3', 34962), NORMAL=erbij(n, '<f4', 'VEC3', 34962), TEXCOORD_0=erbij(uv, '<f4', 'VEC2', 34962)),
                         indices=erbij(np.asarray(f).reshape(-1, 1), '<u4', 'SCALAR', 34963), material=i))
        for nr, u in enumerate(uv1):
            prim[-1]['attributes']['TEXCOORD_%d' % (nr + 1)] = erbij(u, '<f4', 'VEC2', 34962)
    j = dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=[0])], nodes=[dict(mesh=0, name=naam)], meshes=[dict(name=naam, primitives=prim)],
             materials=[dict(name=d[0], **_stof((stoffen or {}).get(d[0]))) for d in delen], accessors=acc, bufferViews=zicht)
    for m in j['materials']:
        if png_rand(m['name'], fotos):
            m.update(alphaMode='MASK', alphaCutoff=0.45, doubleSided=True)
        for soort, png in zip(('baseColorTexture', 'normalTexture'), (fotos or {}).get(m['name'], ())):
            if png:
                zicht.append(dict(buffer=0, byteOffset=len(buf), byteLength=len(png)))
                buf.extend(png + b'\0' * (-len(png) % 4))
                j.setdefault('images', []).append(dict(bufferView=len(zicht) - 1, mimeType='image/png', name='%s_%s' % (m['name'], soort[:6])))
                j.setdefault('textures', []).append(dict(source=len(j['images']) - 1))
                (m if soort[0] == 'n' else m.setdefault('pbrMetallicRoughness', {}))[soort] = dict(index=len(j['images']) - 1)
    j['buffers'] = [dict(byteLength=len(buf))]
    k = json.dumps(j, separators=(',', ':')).encode()
    k += b' ' * (-len(k) % 4)
    with open(pad, 'wb') as f:
        f.write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(k) + len(buf), len(k), 0x4E4F534A) + k + struct.pack('<II', len(buf), 0x004E4942) + buf)
    return 28 + len(k) + len(buf)
