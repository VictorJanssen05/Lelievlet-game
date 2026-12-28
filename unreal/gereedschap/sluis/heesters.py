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
from tuin import grond

HAAG = 7.5        # m opzij van het Kralingseverlaat
# struiken in de tuin van het sluishuis: langs en dwars in de assen van tuin.py, en hoe hoog (m)
TUIN = ((-1.6, 13.4, 1.9), (-3.0, 15.4, 2.2), (0.0, 16.4, 1.7), (-2.0, 9.2, 1.6), (-3.6, 8.3, 1.4), (0.8, 8.5, 1.5), (2.6, 8.6, 1.3), (4.6, 8.7, 1.2),
        (5.8, 19.2, 1.8), (7.4, 19.0, 2.0), (8.9, 19.2, 1.7), (-4.4, 12.9, 1.5), (-3.8, 17.4, 2.0), (15.0, 18.0, 2.1), (17.0, 16.6, 1.9), (19.4, 15.6, 1.6))
# het ruige groen op de oever achter de wachtsteiger, uit de hoogtemeting (AHN); zelfde assen
OEVER = ((-23.1, 7.0, 2.4), (-21.4, 7.8, 3.5), (-19.8, 7.2, 4.2), (-18.7, 9.0, 3.4), (-17.3, 7.6, 3.0), (-17.9, 10.9, 3.3), (-15.5, 8.0, 1.7), (-13.7, 8.6, 1.7), (-12.1, 8.4, 1.4),
         (-13.3, 17.0, 4.2), (-10.9, 17.6, 3.8), (-8.7, 17.2, 2.8), (-5.7, 17.6, 2.3), (-7.5, 19.4, 4.5))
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
    for s, d0, d1 in ((berg, -GAZON, GAZON), (kralingen, -rand, 0.0), (kralingen, HAAG - 0.7, HAAG + 0.7), (kralingen, HAAG, 20.0)):
        langs, dwars = (p - s.a) @ s.r, (p - s.a) @ s.q
        weg |= (langs > -s.voor) & (langs < s.lang + s.voorbij) & (dwars > d0) & (dwars < d1)
    huis = kralingen.godot()
    for l, d, _ in OEVER:
        weg |= np.hypot((p - huis.a) @ huis.r - l, (p - huis.a) @ huis.q - d) < 0.7
    r = np.random.default_rng(24)
    nieuw, l = [], PLANTVAK[0] + 0.8
    while l < PLANTVAK[1] - 0.6:
        soort = 6 if r.random() < MODEL[6][1] else 7
        hoog = r.uniform(1.2, 2.3)
        f = hoog / MODEL[soort][0]
        x, y, z = kralingen.plek(l, -(rand - 0.95 + r.uniform(-0.2, 0.2)), kralingen.kade - 0.05)
        nieuw.append([soort] + [round(float(q), 2) for q in (x, y, z, f, f * r.uniform(1.0, 1.25), r.uniform(0, 360))])
        l += r.uniform(1.1, 1.9)
    # de haag naast de oprit van het sluishuis: dicht op elkaar en even hoog
    for l in np.arange(23.0, 29.2, 0.6):
        f = r.uniform(1.6, 1.75) / MODEL[6][0]
        x, y, z = kralingen.plek(l, HAAG + r.uniform(-0.05, 0.05), kralingen.kade - 0.1)
        nieuw.append([6] + [round(float(q), 2) for q in (x, y, z, f, f * 0.95, r.uniform(0, 360))])
    for l, d, hoog in TUIN + OEVER:
        soort = 7 if r.random() < 0.6 else 6
        f = hoog / MODEL[soort][0]
        x, y, z = huis.plek(l, d, float(grond(huis, (l, l + 0.01), (d, d + 0.01))[2][0, 0]) - 0.05)
        nieuw.append([soort] + [round(float(q), 2) for q in (x, y, z, f, f * r.uniform(1.0, 1.25), r.uniform(0, 360))])
    with open(pad, "w", encoding="utf-8") as f:
        json.dump([q for q, w in zip(rijen, weg) if not w] + nieuw, f, separators=(",", ":"))
    print("struiken bij de sluizen: %d weg, %d erbij" % (weg.sum(), len(nieuw)))


if __name__ == "__main__":
    main()
