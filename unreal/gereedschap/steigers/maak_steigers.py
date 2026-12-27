"""Bouwt alle steigers opnieuw, recht en van losse planken: Bron/steigers.glb en Bron/harderhaven/steigers.glb.

    python3 unreal/gereedschap/steigers/maak_steigers.py      (nodig: numpy, scipy, shapely)
Opnieuw draaien na gereedschap/export.gd met haven, stad, lopen of les: dan staan de oude steigers er weer in. Vaker draaien kan geen kwaad.
Haalt ook de oude steigers uit haven*.glb en stad_*.glb, en past scene.json (botsen) en loopkaart.bin (lopen) aan.
"""
import glob, math, multiprocessing, os, sys
import numpy as np
from shapely.geometry import Point, box
from shapely.ops import unary_union

import bronnen, kaart, oud_weg, planken, recht
sys.path.insert(0, os.path.join(bronnen.HIER, '..', 'grond'))
import glb

BOXPAAL = {'': (0.11,), 'harderhaven': (0.2, 0.11)}      # straal van de meerpalen bij de boxen in "obstakels"


def capsules(stuk, breed=1.6):
    """Een recht stuk als stroken met ronde koppen, zoals het spel botst."""
    m = np.array(stuk.minimum_rotated_rectangle.exterior.coords)[:4]
    e, f = m[1] - m[0], m[3] - m[0]
    if np.hypot(*e) < np.hypot(*f):
        e, f = f, e
    l, b = np.hypot(*e), np.hypot(*f)
    n = max(1, math.ceil(b / breed))
    r = min(b / n, l) / 2
    return [[*(m[0] + f * (i + 0.5) / n + e / l * r), *(m[0] + f * (i + 0.5) / n + e / l * (l - r)), b / n / 2] for i in range(n)]


def meerpalen(obstakels, stralen):
    return [np.array(c[:2]) for c in obstakels if c[:2] == c[2:4] and c[4] in stralen]


def main():
    with multiprocessing.Pool(2) as p:
        p.map(maak, ('', 'harderhaven'), chunksize=1)
    lessteiger()


def lessteiger():
    """De steiger van een les of parkoers: een stuk dek van 3 m, dat VletLessen.cpp achter elkaar legt, en een paal."""
    dek, paal = planken.Hout(), planken.Hout()
    vorm = box(-1.5, -0.9, 1.5, 0.9)
    dek.dek(vorm, 0.695, (1, 0))
    for z in (-0.85, 0.85):
        dek.balk((-1.5, z), (1.5, z), planken.RAND, 0.695 - planken.DIK - planken.RANDHOOG, 0.695 - planken.DIK)
    paal.paal((0, 0), 0.10, -2.0, 1.2)
    for h, naam in ((dek, 'les_dek'), (paal, 'les_paal')):
        glb.schrijf(os.path.join(bronnen.BRON, naam + '.glb'), naam, [h.deel('steigerhout')])


def maak(gebied):
    map_ = os.path.join(bronnen.BRON, gebied)
    print(gebied or 'plas')
    hout = planken.Hout()
    groepen = bronnen.eigen(gebied)
    ruil, vloer = [], []
    for groep in groepen:
        for s in groep:
            s.a0, s.b0 = s.a.copy(), s.b.copy()
        recht.zet_haaks(groep)
    alles = [s for g in groepen for s in g]
    for s in alles:
        if s.soort != 'haven':
            nieuw = s.capsule()
        else:
            e = (s.b - s.a) / s.lang * min(s.breed / 2, 0.6)
            nieuw = [*(s.a + e), *(s.b - e), s.breed / 2]
        ruil.append((s.oud, nieuw))
    gedraaid = sum(math.dist(o[:4], n[:4]) > 0.005 for o, n in ruil)
    # de langste eerst; een zijsteiger houdt op waar het dek van de lange begint
    dek = []
    for s in sorted(alles, key=lambda q: (q.breed < 1.0, -q.lang)):
        vorm = planken.rechthoek(s)
        al = unary_union([d for d, _ in dek if d.intersects(vorm)])
        rest = vorm.difference(al) if not al.is_empty else vorm
        for g in getattr(rest, 'geoms', [rest]):
            if g.area > 0.03:
                hout.dek(g, s.hoog, s.b - s.a)
        dek.append((vorm, s))
        vloer.append((vorm, round(s.hoog * 1000)))
    for soort, om, straal, boven in (('groep', 3.2, 0.10, 0.35), ('haven', 5.0, 0.11, 0.45), ('school', 0, 0, 0)):
        vlak = unary_union([v.buffer(0.004, join_style='mitre') for v, s in dek if s.soort == soort])
        for g in getattr(vlak, 'geoms', [vlak]):
            if g.is_empty:
                continue
            hout.rand(g, bronnen.DEK)
            if om:      # langs de smalle vingers van de jachthaven alleen een paal aan het eind
                breed = unary_union([v.buffer(0.004, join_style='mitre') for v, s in dek if s.soort == soort and (s.breed > 0.8 or soort == 'groep') and v.intersects(g)])
                for q in getattr(breed, 'geoms', [breed]):
                    if not q.is_empty:
                        _palen(hout, q, g, straal, om, boven)
    # ingemeten steigers
    _, oud = bronnen.bgt(gebied)
    nieuw = []
    for p in bronnen.omtrekken(gebied):
        q = recht.omtrek_recht(p)
        for g in getattr(q, 'geoms', [q]):
            delen = recht.stukken(g)
            for d in delen:
                hout.dek(d, bronnen.DEK_BGT)
                nieuw += capsules(d)
            hout.rand(g, bronnen.DEK_BGT)
            hout.palen_langs(g, bronnen.DEK_BGT, 0.09, 4.0, 0.12)
            vloer.append((g, round(bronnen.DEK_BGT * 1000)))
    # losse palen
    s = kaart.obstakels(map_, ruil, [[*c[:4], c[4] / 2] for c in bronnen.bgt_oud(gebied)], nieuw)
    los, box_palen = bronnen.losse_palen(gebied), meerpalen(s['obstakels'], BOXPAAL[gebied])
    for p in los:
        hout.paal(p, 0.15 if gebied else 0.12, -2.6, bronnen.DEK + 1.0 if gebied else 1.35)
    for p in box_palen:
        hout.paal(p, 0.11, -2.6, 1.69)
    naam = os.path.join(map_, 'steigers.glb')
    n = glb.schrijf(naam, 'steigers', [hout.deel('steigerhout')])
    print('  %d planken, %d palen, %d stukken rechtgezet, %d driehoeken, %d kB' % (hout.planken, hout.palen, gedraaid, sum(map(len, hout.f)), n // 1024))
    kaart.loopkaart(map_, [(o, 690) for o, _ in ruil] + [([*c[:4], c[4] / 2], round(c[5] * 1000)) for c in bronnen.bgt_oud(gebied)], vloer)
    punten = oud_weg.dozen(alles)
    for pad in sorted(glob.glob(os.path.join(map_, 'haven.glb' if gebied else 'haven_[0-9].glb'))):
        print('  ', os.path.basename(pad), oud_weg.knip(pad, punten, oude_palen(gebied, alles) + los + box_palen, stoffen=('mat_0', 'mat_1', 'mat_2', 'mat_3') if gebied else None))
    for pad in sorted(glob.glob(os.path.join(map_, 'stad_*.glb'))):
        print('  ', os.path.basename(pad), oud_weg.knip(pad, oud))


def _palen(hout, vlak, alles, straal, om, boven):
    """Palen langs vlak, maar niet op de plek waar een ander dek aansluit."""
    proef = planken.Hout()
    uit = [p for p in proef.palen_langs(vlak, bronnen.DEK, straal, om, boven) if alles.distance(Point(p)) > straal * 0.9]
    for p in uit:
        hout.paal(p, straal, -2.6, bronnen.DEK + boven)


def oude_palen(gebied, alles):
    """Waar Godot palen langs de steigers zette (_build_jetties en havens_builder.gd)."""
    uit = []
    if gebied:
        return uit
    for s in alles:
        a, b, r = s.a0, s.b0, s.breed / 2
        e = (b - a) / math.dist(a, b)
        n = np.array([-e[1], e[0]])
        if s.soort == 'haven':
            if r <= 0.4:
                continue
            a, b = a + e * min(r, 0.6), b - e * min(r, 0.6)
            om, af = 5.0, r + 0.10
        else:
            om, af = 3.0, r + 0.08
        k = max(1, int(math.dist(a, b) / om + 1e-9))
        uit += [a + (b - a) * i / k + n * z * af for i in range(k + 1) for z in (-1, 1)]
    return uit


if __name__ == '__main__':
    main()
