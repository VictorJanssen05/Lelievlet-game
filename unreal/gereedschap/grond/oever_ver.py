"""Maakt Bron/oever_ver.json en Bron/harderhaven/oever_ver.json: riet en hoog oevergras dat er altijd staat, ook ver weg.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/oever_ver.py      (na export.gd; leest groeikaart.bin en scene.json)
Het spel zet riet en gras alleen in een straal van hooguit 260 m neer (Source/VletGroei.cpp). Daarbuiten was de oever kaal. Hier staat op dezelfde plekken
een dunnere, bredere pol per vakje. Rij: [x, y, z, draai, breedte, hoogte]. Python/plas/waterkant.py zet ze neer.
"""
import json, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely

import soortkaart as K
from hoogte import Hoogte
from soortkaart import BRON

N = 2400
RIET, GRAS = 1, 2                    # de onderste twee bits van de groeikaart, zoals in zeilkern/wal/groei.cpp
DICHT = {RIET: 0.85, GRAS: 0.45}     # pollen per m2; het spel zet er dichtbij 5 riet
BREED = {RIET: 1.7, GRAS: 1.6}
NAT = -0.25                          # m: riet staat hooguit zo diep, ook waar de bodem lager ligt; gras staat nooit in het water


def groeikaart(gebied):
    """Wat er groeit en hoe hoog (m), per vierkante meter."""
    a = np.fromfile(os.path.join(BRON, gebied, 'groeikaart.bin'), np.uint8).reshape(-1, 3)
    v = np.repeat(a[:, 2], a[:, 0].astype(int) | a[:, 1].astype(int) << 8).reshape(4, N, N)
    return v[0] & 3, v[1] * 0.05


def pollen(gebied, land):
    wat, hoog = groeikaart(gebied)
    r, uit = np.random.default_rng(31), {}
    for soort, naam in ((RIET, 'riet'), (GRAS, 'gras')):
        j, i = np.nonzero((wat == soort) & (r.random(wat.shape) < DICHT[soort]))
        x, z = i - N / 2 + r.random(len(i)), j - N / 2 + r.random(len(i))
        y, h = land(x, z), hoog[j, i]
        rij = np.column_stack([x, np.maximum(y, NAT) - 0.03, z, r.uniform(0, 360, len(i)), BREED[soort] * r.uniform(0.8, 1.2, len(i)), h * r.uniform(0.75, 1.1, len(i))])
        uit[naam] = [[round(float(q), 2) for q in t] for t in rij[(y > 0) | (soort == RIET)]]
    return uit


def main():
    H = Hoogte(shapely.box(-9999, -9999, -9998, -9998))
    for gebied, land in (('', lambda x, z: Hoogte.op(H.land, np.column_stack([x, z]))[0]), ('harderhaven', K.harderhaven().land)):
        uit = pollen(gebied, land)
        with open(os.path.join(BRON, gebied, 'oever_ver.json'), 'w', encoding='utf-8') as f:
            json.dump(uit, f, separators=(',', ':'))
        print(gebied or 'plas', {k: len(v) for k, v in uit.items()})


if __name__ == '__main__':
    main()
