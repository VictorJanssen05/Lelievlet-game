"""Maakt Bron/harderhaven/waterkant.json: de ruige oever van Harderhaven, met hoog gras, riet, bloemen en gras dat over de planken hangt.

    python3 unreal/gereedschap/grond/waterkant_harderhaven.py      (na groen_buiten.py; leest wal.json en zeilschool.glb)
Op de luchtfoto's van 2026 ligt langs elke oever zonder muur een ruige strook van 3 tot 4 m, die niet gemaaid wordt. Verderop staan bloemen op de ruige weides.
Niet op het strand, op bestrating, bij steigers en in water dieper dan 0,3 m. Rij: [x, y, z, draai, breedte, hoogte], per soort plant, zoals in waterkant.py.
"""
import json, os
import numpy as np
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import soortkaart as K
import wal_harderhaven
from gras import pak
from oever_ver import GRAS, RIET, groeikaart
from groen_buiten import BRON, SCHOOL, bouwsels, gevels, golven, nabij, ruig
from soortkaart import NR
from waterkant import STAP, terug

STROOK = 3.6                 # m: zo breed is de ruige oever
STEIGER = 2.0                # m vrij
WEIDE_VER = 30.0             # m van het water: tot hier bloemen op de ruige weides
DICHT = {'hoog_gras': 0.50, 'riet': 0.55, 'bloem': 0.16, 'weide': 0.035}      # planten per m2
BLOEMEN = (('hoog_paars', 0.30), ('hoog_wit', 0.25), ('hoog_geel', 0.20), ('fluitenkruid', 0.15), ('kropaar', 0.10))      # hoe vaak
MATEN = {'hoog_gras': (0.55, 1.05), 'riet': (0.65, 1.0), 'hoog_paars': (0.6, 1.0), 'hoog_wit': (0.45, 0.8), 'hoog_geel': (0.45, 0.8), 'fluitenkruid': (0.5, 0.85), 'kropaar': (0.5, 0.85)}


def strooi(r, waar, per_m2, g):
    """Losse plekken in de vakjes (1 per m) waar dat mag, met per_m2 als getal of kaart."""
    j, i = np.nonzero(waar & (r.random(waar.shape) < per_m2))
    return i + r.random(len(i)) + g.x0, j + r.random(len(j)) + g.z0


def muren():
    """De muren en beschoeiing, zonder die van de zeilschool: daar is de oever in het echt begroeid."""
    a, b, c, d = SCHOOL
    return [v for v in wal_harderhaven.lijnen() if not ((v[:, 0] > a) & (v[:, 0] < b) & (v[:, 1] > c) & (v[:, 1] < d)).any()]


def dunner_riet(g):
    """Bij de zeilschool stond overal riet, dan zie je het terrein niet. In de helft wordt het gras met bloemen. Steeds dezelfde plekken, dus opnieuw draaien mag."""
    pad = os.path.join(BRON, 'harderhaven', 'groeikaart.bin')
    a = np.fromfile(pad, np.uint8).reshape(-1, 3)
    v = np.repeat(a[:, 2], a[:, 0].astype(int) | a[:, 1].astype(int) << 8).reshape(4, 2400, 2400)
    x, z = np.meshgrid(np.arange(2400) + g.x0 + 0.5, np.arange(2400) + g.z0 + 0.5)
    om = (v[0] & 3 == RIET) & (x > SCHOOL[0]) & (x < SCHOOL[1]) & (z > SCHOOL[2]) & (z < SCHOOL[3]) & (golven(x, z, 8.0) > -0.3)
    droog = om & (g.water > 0)
    v[0][om] = v[0][om] & 252 | np.where(droog[om], GRAS, 0)
    v[1][droog], v[2][droog] = 10, 128 | 30      # 0,5 m hoog; 2 pollen per m2, met bloemen
    with open(pad, 'wb') as f:
        f.write(b''.join(pak(q) for q in v))      # elke laag apart: groei.cpp leest niet over de grens van een laag heen
    return int(om.sum())


def oever(g):
    """Waar de ruige strook ligt (1 vakje per m): land tot STROOK m van het water, zonder muur, strand of bestrating."""
    x, z = np.meshgrid(np.arange(g.water.shape[1]) + g.x0 + 0.5, np.arange(g.water.shape[0]) + g.z0 + 0.5)
    kant = (g.water > 0) & (g.water < STROOK)
    muur = np.concatenate([wal_harderhaven.op_afstand(v, 0.5) for v in muren()])
    vrij = np.zeros(kant.shape, bool)
    vrij[kant] = ~nabij(muur, x[kant], z[kant], STROOK + 1.0)
    soort = g.soort[::2, ::2]
    zand = nd.binary_dilation(soort == NR['zand'], iterations=5)
    return kant & vrij & ~zand & np.isin(soort, [NR[q] for q in ('gras', 'bosgrond', 'planten', 'plein', 'sloot')])      # plein: de stenen langs de eilanden


def rijen(r, naam, x, z, y):
    a, b = MATEN[naam]
    maat = r.uniform(a, b, len(x))
    return np.column_stack([x, y, z, r.uniform(0, 360, len(x)), maat, maat * r.uniform(0.85, 1.15, len(x))]).round(2).tolist()


def over_de_planken(g, r, vast):
    """Gras achter de dekplank, dat er hier en daar overheen hangt."""
    uit = []
    for q in wal_harderhaven.lijnen(('damwand', 'walbescherming')):
        v = wal_harderhaven.op_afstand(q, STAP)[1:-1]
        if len(v) < 3 or ((v[:, 0] > SCHOOL[0]) & (v[:, 0] < SCHOOL[1]) & (v[:, 1] > SCHOOL[2]) & (v[:, 1] < SCHOOL[3])).any():
            continue
        t = np.gradient(v, axis=0)
        n = np.column_stack([-t[:, 1], t[:, 0]]) / np.maximum(np.hypot(*t.T), 1e-6)[:, None]
        water = lambda p: g.op(g.water, p[:, 0], p[:, 1], 1)
        n *= np.where(water(v + n * 1.5) > water(v - n * 1.5), -1.0, 1.0)[:, None]      # naar het water
        soort = [g.op(g.soort, *(v - n * d).T, 2) for d in (0.8, 1.5)]
        goed = np.any([np.isin(s, [NR['gras'], NR['bosgrond'], NR['planten']]) for s in soort], 0) & (np.abs(v).max(1) < 1190) & (np.abs(water(v)) < 2.2)
        goed &= ~nabij(vast, *v.T, STEIGER) & (r.random(len(v)) < 0.9)
        y = np.minimum(g.land(*(v - n * 0.6).T), 0.30)
        golf = golven(*v.T, 9.0)
        for p, w, h, a in zip(v[goed], n[goed], y[goed], golf[goed]):
            p = p - w * terug(r)
            uit.append([round(float(q), 2) for q in (p[0], max(h, 0.1) - 0.02, p[1], np.degrees(np.arctan2(-w[1], w[0])) + r.uniform(-12, 12), r.uniform(0.85, 1.2), (1.0 + 0.45 * a) * r.uniform(0.75, 1.25))])
    return uit


def main():
    g, r = K.harderhaven(), np.random.default_rng(41)
    vast = bouwsels(['harderhaven/' + q for q in ('haven', 'steigers', 'jachtboten', 'haven_boten', 'zeilschool')])
    print('riet bij de zeilschool uitgedund:', dunner_riet(g), 'm2')
    strook = oever(g)
    x, z = np.meshgrid(np.arange(2400) + g.x0 + 0.5, np.arange(2400) + g.z0 + 0.5)
    groep = golven(x, z, 11.0)
    uit = {'gras': over_de_planken(g, r, vast)}

    def zet(naam, waar, per_m2, onder=0.0):
        px, pz = strooi(r, waar, per_m2, g)
        y = g.land(px, pz)
        goed = ~nabij(vast, px, pz, STEIGER) & (y > onder)
        uit.setdefault(naam, []).extend(rijen(r, naam, px[goed], pz[goed], np.maximum(y[goed], -0.25) - 0.02))

    zet('hoog_gras', strook, DICHT['hoog_gras'] * np.clip(1.0 + 0.8 * groep, 0.2, 1.8))
    al = nd.binary_dilation(groeikaart('harderhaven')[0] == RIET, iterations=4)
    zet('riet', strook & ~al & (g.water < 2.0) & (groep < -0.35), DICHT['riet'], -0.3)      # riet in pollen, waar minder gras staat en de kaart nog geen riet heeft
    weide = ruig(g, gevels('harderhaven/stad_*.glb')) & (g.water > STROOK) & (g.water < WEIDE_VER) & (g.soort[::2, ::2] == NR['gras'])
    for k, (naam, deel) in enumerate(BLOEMEN):
        plek = golven(x + 300.0 * k, z, 7.0) > 0.25      # elke soort heeft zijn eigen plekken
        zet(naam, strook & plek, DICHT['bloem'] * deel * 5)
        if naam != 'hoog_paars':      # kattenstaart groeit alleen langs het water
            zet(naam, weide & plek, DICHT['weide'] * deel * 5)
    zet('hoog_gras', weide & (groep > 0.1), 0.10)
    with open(os.path.join(BRON, 'harderhaven', 'waterkant.json'), 'w', encoding='utf-8') as f:
        json.dump(uit, f, separators=(',', ':'))
    print('ruige oever', int(strook.sum()), 'm2, ruige weide', int(weide.sum()), 'm2:', {k: len(v) for k, v in uit.items()})


if __name__ == '__main__':
    main()
