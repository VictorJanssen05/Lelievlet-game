"""Maakt de wieken van De Ster en De Lelie los van Bron/stad_zo.glb, zodat ze draaien: Bron/wieken_ster.glb en wieken_lelie.glb.

    python3 unreal/gereedschap/grond/molens.py      (na export.gd en gevels.py)
Maten en bouw uit scripts/world/omgeving/molen.gd. Het hekwerk zit hier aan de achterkant van de draairichting, zoals in het echt: van voren gezien draait een
Hollandse molen linksom. Het midden van het model is de as; Source/VletEffect.cpp draait het. Wat al uit stad_zo.glb weg is, blijft weg.
"""
import json, os
import numpy as np
from scipy.spatial import cKDTree

import glb

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')
# naam: (x, hoogte van de as, z van de as, lengte van een wiek), m
MOLENS = {'ster': (398.9, 0.6935 + 19.6 + 3.6 * 0.42, 456.7 - 2.35 - 1.45, 11.0), 'lelie': (431.5, 0.6121 + 14.9 + 3.1 * 0.42, 369.1 - 1.95 - 1.45, 8.8)}
# de wieken van De Ster gingen in molen.gd door de vloer van de stelling: as zoveel m hoger, en zo lang wordt een wiek
VRIJ = {'ster': (0.5, 10.7)}
STOF = {'hout': ((0.012, 0.010, 0.008), 0.0, 0.6), 'wit': ((0.62, 0.61, 0.56), 0.0, 0.6), 'goud': ((0.48, 0.21, 0.013), 0.7, 0.5), 'doek': ((0.17, 0.015, 0.007), 0.0, 0.8)}


def balk(p, q, breed, hoog):
    p, q = np.asarray(p, float), np.asarray(q, float)
    x = (q - p) / np.linalg.norm(q - p)
    z = np.cross(x, [0.0, 1.0, 0.0])
    z = z / np.linalg.norm(z) if np.linalg.norm(z) > 0.02 else np.array([1.0, 0.0, 0.0])
    return (p + q) / 2, np.array([q - p, np.cross(z, x) * hoog, z * breed])


def wieken(lang, hek=-1.0):
    """[(stof, midden, assen)]; hek: aan welke kant van de roede het hekwerk zit (in molen.gd 1)."""
    A = np.array
    uit = [('hout', *balk((0, 0, 0.5), (0, 0, -0.35), 0.62, 0.62)), ('goud', *balk((0, 0, -0.34), (0, 0, -0.42), 0.3, 0.3))]
    for k in range(4):
        a = k * np.pi / 2
        op, zij, z = A([-np.sin(a), np.cos(a), 0]), A([np.cos(a), np.sin(a), 0]) * hek, A([0, 0, -0.16 if k % 2 == 0 else 0.14])
        uit += [('hout', *balk(z, z + op * lang * 0.5, 0.30, 0.34)), ('hout', *balk(z + op * lang * 0.5, z + op * lang, 0.19, 0.22))]
        n, vorig = int((lang - 1.9) / 0.42), {}
        for i in range(n + 1):
            zeeg = np.radians(22.0 - 20.0 * i / n)
            kant, p = zij * np.cos(zeeg) + A([0, 0, 1]) * np.sin(zeeg), z + op * (1.8 + i * 0.42)
            uit.append(('wit', *balk(p - zij * 0.1, p + kant * 1.95, 0.035, 0.05)))
            for w in (0.68, 1.32, 1.93):
                if w in vorig:
                    uit.append(('wit', *balk(vorig[w], p + kant * w, 0.03, 0.045)))
                vorig[w] = p + kant * w
        uit.append(('wit', z + op * (lang * 0.56 + 0.7) - zij * 0.26, A([zij * 0.36, op * (lang - 2.2), A([0, 0, 0.04])])))
        uit.append(('doek', *balk(z + op * 1.7 + zij * 0.22 - [0, 0, 0.14], z + op * (lang - 0.3) + zij * 0.16 - [0, 0, 0.1], 0.17, 0.15)))
    return uit


def hoeken(midden, b):
    return np.array([midden + b[0] * i + b[1] * j + b[2] * k for i in (-0.5, 0.5) for j in (-0.5, 0.5) for k in (-0.5, 0.5)])


def maak(naam, lang):
    per = {}
    for stof, m, b in wieken(lang):
        V, N = per.setdefault(stof, ([], []))
        for as_ in range(3):
            for kant in (-1, 1):
                n, u, v = b[as_] * 0.5 * kant, b[(as_ + 1) % 3] * 0.5, b[(as_ + 2) % 3] * 0.5
                p = np.array([m + n - u - v, m + n + u - v, m + n + u + v, m + n - u + v])
                if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), n) < 0:
                    p = p[::-1]
                V.append(p)
                N.append(np.tile(n / np.linalg.norm(n), (4, 1)))
    delen = []
    for stof, (V, N) in per.items():
        q = np.arange(len(V))[:, None] * 4
        delen.append((stof, np.concatenate(V), np.concatenate(N), np.concatenate(V)[:, :2], np.concatenate([q + [0, 1, 2], q + [0, 2, 3]])))
    print(naam, sum(len(d[4]) for d in delen), 'driehoeken', glb.schrijf(os.path.join(BRON, 'wieken_%s.glb' % naam), 'wieken_' + naam, delen, STOF) // 1024, 'kB')


def haal_weg():
    pad, uit = os.path.join(BRON, 'stad_zo.glb'), []
    punten = [hoeken(m, b) + (x, y, z) for x, y, z, lang in MOLENS.values() for _, m, b in wieken(lang, 1.0)]
    boom, nr = cKDTree(np.concatenate(punten)), np.repeat(np.arange(len(punten)), 8)
    for d in glb.delen(pad):
        if d[0] == 'palet':
            v, f = d[1], d[4]
            buren = boom.query_ball_point(v[np.unique(f)], 0.004)
            bij = dict(zip(np.unique(f).tolist(), ({nr[i] for i in b} for b in buren)))
            weg = np.array([bool(bij[a] & bij[b] & bij[c]) for a, b, c in f.tolist()])      # drie hoeken van dezelfde balk
            print(weg.sum(), 'van', len(punten) * 12, 'driehoeken van de wieken uit stad_zo.glb')
            d = (*d[:4], f[~weg], *d[5:])
        uit.append(d)
    glb.schrijf(pad, 'stad_zo', uit)


def main():
    haal_weg()
    assen = {}
    for naam, (x, y, z, lang) in MOLENS.items():
        hoger, lang = VRIJ.get(naam, (0.0, lang))
        maak(naam, lang)
        assen[naam] = [round(q, 3) for q in (x, y + hoger, z)]
    with open(os.path.join(BRON, 'wieken.json'), 'w') as f:
        json.dump(assen, f)


if __name__ == '__main__':
    main()
