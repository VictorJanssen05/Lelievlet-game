"""Haalt uit Bron/stad_*.glb de lantaarns, bakken en wegwijzers die ook in straat.json staan, en de bedachte bankjes van het Godot-spel.

    python3 unreal/gereedschap/grond/stad_dubbel.py      (opnieuw draaien na gereedschap/export.gd of straat.py)
Een ding wordt alleen weggehaald als er op die plek precies zoveel driehoeken staan als het model heeft; zo blijft een huis ernaast heel.
"""
import glob, json, os, struct
import numpy as np
from scipy.spatial import cKDTree

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
MEUBELS = os.path.join(HIER, '..', '..', '..', 'data', 'omgeving', 'meubels.json')
# soort: (driehoeken in het model, straal waar het in past in m)
MODEL = {'lantaarn': (98, 0.35), 'bak': (96, 0.4), 'wijzer': (84, 1.15), 'bank': (192, 1.5)}


def weg_te_halen(q, plekken):
    """Welke driehoeken (n, 3, 3) bij een van de dingen horen."""
    weg = np.zeros(len(q), bool)
    midden = q[:, :, [0, 2]].mean(1)
    boom = cKDTree(midden)
    tel = {}
    for soort, p in plekken.items():
        n, straal = MODEL[soort]
        for x, z in p:
            i = np.array(boom.query_ball_point((x, z), straal), int)
            if len(i):
                i = i[np.hypot(q[i][:, :, 0] - x, q[i][:, :, 2] - z).max(1) < straal]
            if len(i) == n:
                weg[i] = True
                tel[soort] = tel.get(soort, 0) + 1
    return weg, tel


def main():
    with open(os.path.join(BRON, 'straat.json')) as f:
        plekken = {s: [(r[0], r[2]) for r in v] for s, v in json.load(f).items() if s in ('lantaarn', 'bak', 'wijzer')}
    with open(MEUBELS) as f:
        plekken['bank'] = [r[:2] for r in json.load(f)['bank']]
    for pad in sorted(glob.glob(os.path.join(BRON, 'stad_*.glb'))):
        b = bytearray(open(pad, 'rb').read())
        n = struct.unpack('<I', b[12:16])[0]
        j = json.loads(b[20:20 + n])
        d = 28 + n
        for p in (p for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'palet'):
            a, v = j['accessors'][p['indices']], j['accessors'][p['attributes']['POSITION']]
            soort = {5125: '<u4', 5123: '<u2'}[a['componentType']]
            begin = d + j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)
            f = np.frombuffer(b, soort, a['count'], begin).reshape(-1, 3).copy()
            punten = np.frombuffer(b, '<f4', v['count'] * 3, d + j['bufferViews'][v['bufferView']].get('byteOffset', 0) + v.get('byteOffset', 0)).reshape(-1, 3)
            weg, tel = weg_te_halen(punten[f], plekken)
            print(os.path.basename(pad), tel)
            f = f[~weg]
            b[begin:begin + f.nbytes] = f.tobytes()
            a['count'] = f.size      # wat erachter staat, leest niemand meer
        k = json.dumps(j, separators=(',', ':')).encode()
        k += b' ' * (-len(k) % 4)
        with open(pad, 'wb') as uit:
            uit.write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(k) + len(b) - d + 8, len(k), 0x4E4F534A) + k + b[d - 8:])


if __name__ == '__main__':
    main()
