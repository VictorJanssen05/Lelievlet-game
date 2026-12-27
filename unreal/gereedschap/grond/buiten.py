"""Maakt Bron/grond_ver.glb: de grove grond uit Godot (grond.glb) zonder het stuk dat ondergrond.glb nu vult.

    python3 unreal/gereedschap/grond/buiten.py      (opnieuw draaien na gereedschap/export.gd)
"""
import json, os, struct, sys
import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')
HALF = 1200.0      # m: zo groot is de gemeentekaart die we gebruiken (vlakken.py)


def main():
    b = open(os.path.join(BRON, 'grond.glb'), 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]
    prim, = [p for m in j['meshes'] for p in m['primitives']]

    def stuk(i):
        v = j['bufferViews'][j['accessors'][i]['bufferView']]
        return np.frombuffer(d, 'u1', v['byteLength'], v.get('byteOffset', 0))
    acc = j['accessors'][prim['indices']]
    f = stuk(prim['indices']).view({5125: '<u4', 5123: '<u2'}[acc['componentType']]).reshape(-1, 3)
    plek = stuk(prim['attributes']['POSITION']).view('<f4').reshape(-1, 3)
    f = f[(np.abs(plek[f][:, :, [0, 2]]) > HALF + 0.01).any((1, 2))]
    nodig, los = np.unique(f, return_inverse=True)
    nieuw = {prim['indices']: los.astype('<u4').tobytes()}
    acc.update(componentType=5125, count=f.size)
    for i in prim['attributes'].values():
        a = j['accessors'][i]
        deel = stuk(i).reshape(a['count'], -1)[nodig]
        nieuw[i] = deel.tobytes()
        a['count'] = len(nodig)
        if 'min' in a:
            q = np.frombuffer(nieuw[i], '<f4').reshape(len(nodig), -1)
            a.update(min=q.min(0).tolist(), max=q.max(0).tolist())
    per_view = {j['accessors'][i]['bufferView']: w for i, w in nieuw.items()}
    buf = bytearray()
    for i, v in enumerate(j['bufferViews']):
        w = per_view.get(i, d[v.get('byteOffset', 0):v.get('byteOffset', 0) + v['byteLength']])
        v.update(byteOffset=len(buf), byteLength=len(w))
        buf += w + b'\0' * (-len(w) % 4)
    j['buffers'][0]['byteLength'] = len(buf)
    k = json.dumps(j, separators=(',', ':')).encode()
    k += b' ' * (-len(k) % 4)
    with open(os.path.join(BRON, 'grond_ver.glb'), 'wb') as uit:
        uit.write(struct.pack('<4sIIII', b'glTF', 2, 28 + len(k) + len(buf), len(k), 0x4E4F534A) + k + struct.pack('<II', len(buf), 0x004E4942) + buf)
    print('grond_ver.glb %.1f MB, %d driehoeken' % ((28 + len(k) + len(buf)) / 1e6, len(f)))


if __name__ == '__main__':
    sys.exit(main())
