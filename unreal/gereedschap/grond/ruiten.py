"""Zet in Bron/sier_*.glb op elke ruit waar je bent: uv 0 is de plek in m vanaf het midden, uv 1 de maat van de ruit. Daarmee tekent Python/plas/ruit.py de kamer erachter.

    python3 unreal/gereedschap/grond/ruiten.py      (na export.gd; nog een keer draaien kan geen kwaad)
"""
import glob
import os

import numpy as np

import glb

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')


def main():
    tel = 0
    for pad in sorted(glob.glob(os.path.join(BRON, 'sier_*.glb'))):
        nieuw = []
        for naam, v, n, uv, f, *_ in glb.delen(pad):
            if naam.startswith('sier_glas'):
                uv = v[:, :2] - (v[:, :2].min(0) + v[:, :2].max(0)) / 2
                nieuw.append((naam, v, n, uv, f, np.broadcast_to(np.ptp(v[:, :2], axis=0), uv.shape)))
                tel += 1
            else:
                nieuw.append((naam, v, n, uv, f))
        if any(len(d) > 5 for d in nieuw):
            glb.schrijf(pad, os.path.basename(pad)[:-4], nieuw)
    print(tel, 'ruiten')


if __name__ == '__main__':
    main()
