"""Struiken direct naast de sluizen in Bron/struiken_route.json, zoals op de luchtfoto (PDOK) en de dronefoto van Victor.

    python3 unreal/gereedschap/sluis/heesters.py      (na groen_buiten.py en groen_gemeten.py; nog een keer draaien kan geen kwaad)
De hoogtemeting ziet de takken van de bomen over de Bergsluis voor struiken aan. In het echt is daar gemaaid gras: die struiken gaan weg.
Bij het Kralingseverlaat staat tussen de smalle kade en het hek juist een rij struiken, in het plantvak van huisjes.py.
"""
import json
import os

import numpy as np

from huisjes import PLANTVAK
from maat import BRON, sluizen

GAZON = 15.5      # m opzij van de Bergsluis
MODEL = {6: (4.2, 0.55), 7: (5.1, 0.45)}      # soort: hoogte van het model (m), en hoe vaak


def main():
    pad = os.path.join(BRON, "struiken_route.json")
    with open(pad, encoding="utf-8") as f:
        rijen = json.load(f)
    kralingen, berg = sluizen()
    rand = kralingen.half + kralingen.breed[0]
    p = np.array([(q[1], q[3]) for q in rijen])
    weg = np.zeros(len(p), bool)
    for s, d0, d1 in ((berg, -GAZON, GAZON), (kralingen, -rand, 0.0)):
        langs, dwars = (p - s.a) @ s.r, (p - s.a) @ s.q
        weg |= (langs > -s.voor) & (langs < s.lang + s.voorbij) & (dwars > d0) & (dwars < d1)
    r = np.random.default_rng(24)
    nieuw, l = [], PLANTVAK[0] + 0.8
    while l < PLANTVAK[1] - 0.6:
        soort = 6 if r.random() < MODEL[6][1] else 7
        hoog = r.uniform(1.2, 2.3)
        f = hoog / MODEL[soort][0]
        x, y, z = kralingen.plek(l, -(rand - 0.95 + r.uniform(-0.2, 0.2)), kralingen.kade - 0.05)
        nieuw.append([soort] + [round(float(q), 2) for q in (x, y, z, f, f * r.uniform(1.0, 1.25), r.uniform(0, 360))])
        l += r.uniform(1.1, 1.9)
    with open(pad, "w", encoding="utf-8") as f:
        json.dump([q for q, w in zip(rijen, weg) if not w] + nieuw, f, separators=(",", ":"))
    print("struiken bij de sluizen: %d weg, %d erbij" % (weg.sum(), len(nieuw)))


if __name__ == "__main__":
    main()
