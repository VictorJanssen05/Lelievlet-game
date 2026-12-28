"""Maakt Bron/zwemlijn.json, Bron/straat_zwembal.glb en straat_ankerbal.glb: de lijn met witte ballen om het zwemwater bij het strand van de Kralingse Plas.

    python3 unreal/gereedschap/grond/zwemlijn.py
Overgetekend van de luchtfoto (PDOK): een bal om de 2,45 m, met een touw ertussen, van de lange steiger naar de twee eindjes strand en bij het paviljoen.
De ankerballen zijn de vijf grotere naast het eiland daar. Rij: [x, y, z, draai], neergezet door Python/plas/straat.py. Je vaart er gewoon tegenaan of overheen.
"""
import json, os
import numpy as np

from straat_vormen import BRON, STOF, Vorm

TUSSEN = 2.45      # m
# (x, z) in m
LIJNEN = [[(-394.6, -382.9), (-387.7, -401.0), (-377.9, -426.7), (-365.7, -441.3), (-352.2, -453.6), (-340.8, -463.8), (-312.2, -488.9), (-278.4, -515.6), (-249.0, -540.2), (-202.2, -578.3),
           (-198.7, -587.8)],
          [(-264.2, -577.6), (-260.0, -565.0), (-255.0, -552.5), (-249.0, -540.2)], [(-525.0, -156.0), (-493.6, -146.6)]]
ANKERS = [(-365.5, -220.7), (-367.0, -216.0), (-368.6, -211.5), (-370.1, -206.2), (-371.6, -201.6)]


def bol(v, stof, midden, straal, n=12, m=8):
    h, b = np.linspace(0, 2 * np.pi, n + 1), np.linspace(-np.pi / 2, np.pi / 2, m + 1)
    p = lambda i, j: np.array([np.cos(b[j]) * np.cos(h[i]), np.sin(b[j]), np.cos(b[j]) * np.sin(h[i])])
    for i in range(n):
        for j in range(m):
            hoeken = [p(i, j), p(i, j + 1), p(i + 1, j + 1), p(i + 1, j)]
            if j == 0:
                hoeken = hoeken[:3]
            elif j == m - 1:
                hoeken = [hoeken[0], hoeken[1], hoeken[3]]
            q = np.array(hoeken)
            v.delen.setdefault(stof, []).append((q * straal + midden, q))


def modellen():
    STOF['touw'] = ((0.20, 0.19, 0.16), 0.0, 0.9)
    v = Vorm()
    bol(v, 'wit', (0, 0.05, 0), 0.15)
    v.buis('touw', (0, 0.0, 0), (TUSSEN / 2, -0.03, 0), 0.008, 0.008, 5, False)      # het touw hangt tussen de ballen net onder water
    v.buis('touw', (TUSSEN / 2, -0.03, 0), (TUSSEN, 0.0, 0), 0.008, 0.008, 5, False)
    v.bewaar('zwembal')
    v = Vorm()
    bol(v, 'wit', (0, 0.12, 0), 0.27, 18, 12)
    v.buis('zink', (0, 0.36, 0), (0, 0.44, 0), 0.03, 0.03)
    v.bewaar('ankerbal')


def main():
    ballen = []
    for lijn in LIJNEN:
        p = np.array(lijn)
        s = np.append(0, np.cumsum(np.hypot(*np.diff(p, axis=0).T)))
        k = np.linspace(0, s[-1], round(s[-1] / TUSSEN) + 1)
        q = np.column_stack([np.interp(k, s, p[:, i]) for i in (0, 1)])
        for a, b in zip(q[:-1], q[1:]):
            ballen.append([round(float(a[0]), 3), 0.0, round(float(a[1]), 3), round(float(np.degrees(np.arctan2(-(b - a)[1], (b - a)[0]))), 2)])
    with open(os.path.join(BRON, 'zwemlijn.json'), 'w') as f:
        json.dump({'zwembal': ballen, 'ankerbal': [[x, 0.0, z, 0.0] for x, z in ANKERS]}, f, separators=(',', ':'))
    modellen()
    print(len(ballen), 'ballen')


if __name__ == '__main__':
    main()
