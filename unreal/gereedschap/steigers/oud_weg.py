"""Haalt de oude steigers uit de modellen van de haven en de stad. Een driehoek gaat alleen weg als hij helemaal bij een oude steiger hoort."""
import json, math, struct
import numpy as np
from scipy.spatial import cKDTree


def dozen(steigers):
    """Hoekpunten van de oude dekken en balken: het dek van de groep (_build_jetties) en van de jachthavens (havens_builder.gd)."""
    uit = []
    for s in steigers:
        e = (s.b0 - s.a0) / math.dist(s.a0, s.b0)
        n = np.array([-e[1], e[0]])
        r = s.breed / 2
        vlak = [(0.0, r, (s.hoog - 0.14, s.hoog))]      # (inspringen aan de kop, dwars, hoogtes)
        if s.soort == 'haven':
            vlak = [(0.0, r, (s.hoog - 0.10, s.hoog))]
            vlak += [(min(r, 0.6), z * r * 0.8 + q, (s.hoog - 0.28, s.hoog - 0.10)) for z in (-1, 1) for q in (-0.045, 0.045)]
        for kop, d, hs in vlak:
            for p in (s.a0 + e * kop, s.b0 - e * kop):
                for z in ((-d, d) if kop == 0.0 else (d,)):
                    uit += [(p[0] + n[0] * z, y, p[1] + n[1] * z) for y in hs]
    return np.array(uit)


def knip(pad, punten=None, palen=(), straal=0.13, laag=3.0, stoffen=None, waar=None):
    """punten: hoekpunten van wat weg moet; palen: (x, z) van ronde palen; stoffen: materialen die helemaal weg mogen;
    waar: functie (punten, materiaal) die zegt welke punten weg mogen. Geeft het aantal driehoeken."""
    b = bytearray(open(pad, 'rb').read())
    n = struct.unpack('<I', b[12:16])[0]
    j, d = json.loads(b[20:20 + n]), 28 + n
    boom = cKDTree(punten) if punten is not None and len(punten) else None
    bomen = cKDTree(np.array(palen)) if len(palen) else None
    tel = 0
    for m in j['meshes']:
        blijft = []
        for p in m['primitives']:
            a, v = j['accessors'][p['indices']], j['accessors'][p['attributes']['POSITION']]
            naam = j['materials'][p['material']]['name']
            begin = d + j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)
            f = np.frombuffer(b, {5125: '<u4', 5123: '<u2', 5121: 'u1'}[a['componentType']], a['count'], begin).reshape(-1, 3).copy()
            q = np.frombuffer(b, '<f4', v['count'] * 3, d + j['bufferViews'][v['bufferView']].get('byteOffset', 0) + v.get('byteOffset', 0)).reshape(-1, 3)
            oud = np.zeros(len(q), bool)
            if stoffen and naam in stoffen:
                oud[:] = True
            if boom is not None:
                oud |= boom.query(q, distance_upper_bound=0.004)[0] < 0.004
            if waar is not None:
                oud |= waar(q, naam)
            weg = oud[f].all(1)
            if bomen is not None and naam.startswith(('wand', 'hout', 'mat')):
                af, wie = bomen.query(q[:, [0, 2]], distance_upper_bound=straal)
                bij = (af < straal) & (q[:, 1] < laag)
                kap = q[f][:, :, 1].min(1) > 1.6      # de witte kapjes op de meerpalen blijven
                weg |= ~kap & bij[f].all(1) & (wie[f[:, 0]] == wie[f[:, 1]]) & (wie[f[:, 0]] == wie[f[:, 2]])
            tel += int(weg.sum())
            f = f[~weg]
            if len(f):
                b[begin:begin + f.nbytes] = f.tobytes()
                a['count'] = f.size      # wat erachter staat, leest niemand meer
                blijft.append(p)
        m['primitives'] = blijft
    if tel:
        k = json.dumps(j, separators=(',', ':'), ensure_ascii=False).encode()
        k += b' ' * (-len(k) % 4)
        with open(pad, 'wb') as uit:
            uit.write(struct.pack('<4sIIII', b'glTF', 2, 20 + len(k) + len(b) - d + 8, len(k), 0x4E4F534A) + k + b[d - 8:])
    return tel
