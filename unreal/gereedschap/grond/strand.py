"""Laat het zand van het strand en de oever van de eilanden vlak het water in lopen, in Bron/ondergrond.glb. Zonder dit houdt het land op met een rechte
rand van 24 cm en is het daarnaast meteen 1,3 m diep.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/strand.py
Strand: de hoogte komt uit Bron/loopkaart.bin, dus wie pootjebaadt staat precies op het zand. Eilanden: schuin vanaf de waterlijn, en ondiep tot aan de rij
boomstammen (boomstammen.py). De ondiepe bodem krijgt het materiaal van het land; masker.py kleurt hem daar als zand of modder (ondiep).
Draai dit na maak_ondergrond.py, haven_nat.py en na elke nieuwe loopkaart. Nog een keer draaien kan geen kwaad.
"""
import os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely
from scipy import ndimage as nd

import boomstammen
import glb
import raster as R

PAD = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron', 'ondergrond.glb')
GROOT = 800.0      # m2, kleiner is een zandbak
HEEL, UIT = 9.0, 15.0      # m van het zand: tot hier de echte helling, en hier weer de gewone bodem
N = 1201


def zand():
    """Het strand op de gemeentekaart."""
    return shapely.union_all([g for g, p in R.lees_bgt('onbegroeidterreindeel', 0) if p.get('fysiek_voorkomen') == 'zand' and g.area > GROOT])


def ondiep(soort):
    """Waar masker.py ook onder water zand of modder tekent."""
    return shapely.buffer(zand(), UIT) if soort == 'zand' else shapely.buffer(boomstammen.eilanden(), 3.0)


def bij_strand(z, xz, y, naam):
    """Nieuwe hoogte van de punten xz bij het strand."""
    w = np.clip((UIT - shapely.distance(z, shapely.points(xz))) / (UIT - HEEL), 0.0, 1.0)
    return y + (hoogte(xz) - y) * w * w * (3.0 - 2.0 * w)


def bij_eiland(z, xz, y, naam):
    if naam == 'natuur':
        return np.minimum(y, boomstammen.hoogste(xz))
    q = shapely.points(xz)
    diep = 0.02 - 0.10 * np.minimum(shapely.distance(boomstammen.land(), q), 4.0)      # aan de rand gelijk met het land
    w = np.clip(shapely.distance(z, q) / 3.0, 0.0, 1.0)      # voorbij de stammen zakt de bodem weg
    return diep + (y - diep) * w * w * (3.0 - 2.0 * w)


def hoogte(xz):
    with open(os.path.join(os.path.dirname(PAD), 'loopkaart.bin'), 'rb') as f:
        h = (np.frombuffer(f.read(N * N * 2), '<i2') & ~1).reshape(N, N) / 1000.0
    return nd.map_coordinates(h, ((xz[:, ::-1] + 1200.0) / 2.0).T, order=1, mode='nearest')


def normalen(v, f, n, waar):
    """Nieuwe normalen op de plekken die van hoogte veranderd zijn."""
    q = v[f].astype(float)
    k = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
    k[k[:, 1] < 0] *= -1.0
    som = np.zeros_like(v, float)
    for i in range(3):
        np.add.at(som, f[:, i], k)
    n[waar] = (som / (np.linalg.norm(som, axis=1)[:, None] + 1e-12))[waar]


def main():
    delen = {q[0]: [np.array(a) for a in q[1:]] for q in glb.delen(PAD)}
    tel = {}
    for naam in ('natuur', 'bodem'):
        v, n, uv, f = delen[naam][:4]
        waar = np.zeros(len(v), bool)
        for z, reik, nieuw in ((zand(), UIT, bij_strand), (boomstammen.eilanden(), 3.0, bij_eiland)):
            shapely.prepare(z)
            k = np.nonzero(np.abs(v[:, 1]) < 2.5)[0]
            k = k[shapely.dwithin(z, shapely.points(v[k][:, [0, 2]].astype(float)), reik)]
            doel = nieuw(z, v[k][:, [0, 2]].astype(float), v[k, 1].astype(float), naam)
            wis = (v[k, 1] > 0.0) & (doel < v[k, 1] - 1e-4) if naam == 'natuur' else doel > v[k, 1] + 1e-4      # land alleen omlaag, bodem alleen omhoog
            v[k[wis], 1] = doel[wis]
            waar[k[wis]] = True
        p = v[f][:, :, [0, 2]].astype(float)
        a, b = p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]
        steil = np.abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) < 1e-6      # een wand houdt zijn eigen normaal
        normalen(v, f[~steil], n, waar & np.isin(np.arange(len(v)), f[~steil]))
        tel[naam] = int(waar.sum())
        if naam == 'bodem':
            over = waar[f].any(1)
            nr, g = np.unique(f[over], return_inverse=True)
            a = delen['natuur']
            a[3] = np.concatenate([a[3], g.reshape(-1, 3) + len(a[0])])
            for i, q in enumerate((v, n, v[:, [0, 2]])):
                a[i] = np.concatenate([a[i], q[nr]])
            f = f[~over]
            nr, g = np.unique(f, return_inverse=True)
            delen[naam] = [v[nr], n[nr], uv[nr], g.reshape(-1, 3)]
            tel['driehoeken'] = int(over.sum())
    if any(tel.values()):
        glb.schrijf(PAD, 'ondergrond', [(naam, *q) for naam, q in delen.items()])
    print('strand en eilanden', tel)


if __name__ == '__main__':
    main()
