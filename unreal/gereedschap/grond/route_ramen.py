"""Ramen in de huizen langs de vaarroute: Bron/sier_route.bin (losse kozijnen, deuren en goten) en grote muren zonder ramen in route_<n>.glb.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/route_ramen.py      (na gevels.py, voor achterland.py)
De huizen vlak langs het water kregen in Godot losse ramen (tools/route/maak_vakken.py, data/route, deel "sier"); de export neemt die niet mee.
sier_route.bin is net zo opgebouwd als sier.bin (gereedschap/export/sier.gd). Loodsen en flats hadden een effen muur: is die groot en zit er geen los raam
in, dan gaat hij naar het onderdeel "gevel", met dezelfde uv's als in gevels.py. Een tweede keer draaien verandert niets.
"""
import glob, os, re, struct
import numpy as np
import shapely
from scipy.spatial import cKDTree

import glb
from achterhuizen import lees
from soortkaart import BRON, lees_bak

HIER = os.path.dirname(os.path.abspath(__file__))
ROUTE = os.path.join(HIER, '..', '..', '..', 'data', 'route')
EXPORT = os.path.join(HIER, '..', 'export', 'sier.gd')
BREED, HOOG, TOREN = 12.0, 4.5, 13.0      # m: zo groot moet een muur zijn; een smalle toren telt ook
ZIJGEVEL = 10.0                           # m: lager en smaller dan dit is vaak echt een blinde zijgevel


def maten():
    """MODELLEN, MATEN_B en MATEN_H uit de export, zodat die maar op een plek staan."""
    with open(EXPORT, encoding='utf-8') as f:
        t = f.read()
    return [np.array([float(q) for q in re.search(r'const %s := \[(.*?)\]' % n, t).group(1).split(',')]) for n in ('MODELLEN', 'MATEN_B', 'MATEN_H')]


def losse_ramen():
    raam, balk = [], []
    for pad in sorted(glob.glob(os.path.join(ROUTE, 'vak_*.bin'))):
        for d in lees_bak(pad):
            if d.get('deel') == 'sier':
                raam.append(d['raam'].reshape(-1, 9))
                balk.append(d['balk'].reshape(-1, 9))
    raam, balk = np.concatenate(raam), np.concatenate(balk)
    model, b, h = maten()
    model = model.astype(int)
    mb, mh = b[model // 10 % 10], h[model % 10]
    rek = np.abs(np.log(mb / raam[:, 4:5])) + np.abs(np.log(mh / raam[:, 5:6])) + 1e6 * (model // 100 != raam[:, 6:7].astype(int))
    k = rek.argmin(1)
    uit = np.column_stack([raam[:, :4], raam[:, 4] / mb[k], raam[:, 5] / mh[k], model[k], raam[:, 8]])
    with open(os.path.join(BRON, 'sier_route.bin'), 'wb') as f:
        f.write(struct.pack('<2i', len(uit), len(balk)) + uit.astype('<f4').tobytes() + balk.astype('<f4').tobytes())
    print(len(uit), 'losse ramen en', len(balk), 'balken')
    return raam[:, :3]


def muren(q):
    """Groepjes driehoeken (n, 3, 3) die samen een muur zijn: [(nummers, richting naar buiten, begin, eind)]; begin en eind langs de muur in m."""
    c = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
    a = np.linalg.norm(c, axis=1)
    staat = np.nonzero((np.abs(c[:, 1]) < 0.05 * a) & (a > 0.1))[0]
    n = c[staat][:, [0, 2]] / a[staat][:, None]
    n /= np.linalg.norm(n, axis=1)[:, None]
    vlak = (q[staat].mean(1)[:, [0, 2]] * n).sum(1)
    _, groep = np.unique(np.round(np.column_stack([np.arctan2(n[:, 1], n[:, 0]) * 30, vlak * 5])).astype(int), axis=0, return_inverse=True)
    groep = groep.ravel()
    orde = np.argsort(groep, kind='stable')
    for rij in np.split(orde, np.nonzero(np.diff(groep[orde]))[0] + 1):
        r = n[rij[0]]
        langs = q[staat[rij]][:, :, [0, 2]] @ np.array([r[1], -r[0]])
        o = np.argsort(langs.min(1))
        rij, x0, x1 = rij[o], langs.min(1)[o], np.maximum.accumulate(langs.max(1)[o])
        for stuk in np.split(np.arange(len(rij)), np.nonzero(x0[1:] > x1[:-1] + 0.3)[0] + 1):
            yield staat[rij[stuk]], r, x0[stuk[0]], x1[stuk[-1]]


def raam_in(v, uv, f, ramen, panden):
    """Welke driehoeken een gevel met ramen worden, met hun uv's."""
    q, kies, rijen = v[f].astype(float), [], []
    boom = cKDTree(ramen)
    for i, r, x0, x1 in muren(q):
        w = q[i]
        y0, y1, breed = w[:, :, 1].min() + 0.6, w[:, :, 1].max(), x1 - x0
        hoog = y1 - y0
        if hoog < HOOG or breed < BREED and (hoog < TOREN or breed < 4.0) or breed < ZIJGEVEL * 1.6 and hoog < ZIJGEVEL:
            continue
        langs = np.array([r[1], -r[0]])
        m = w.mean(1)
        bij = panden.query(shapely.points(m[:, 0] - r[0] * 0.5, m[:, 2] - r[1] * 0.5), predicate='within')
        if len(np.unique(bij[0])) < 0.6 * len(i):      # geen huis: een kade, brug of hek
            continue
        midden = np.array([langs[0], 0, langs[1]]) * (x0 + x1) / 2 + np.array([r[0], 0, r[1]]) * (m[0, [0, 2]] @ r) + [0, (y0 + y1) / 2, 0]
        j = boom.query_ball_point(midden, np.hypot(breed, hoog) / 2)
        if j:
            d = ramen[j]
            a = d[:, [0, 2]] @ langs
            if ((np.abs((d - midden)[:, [0, 2]] @ r) < 0.45) & (a > x0) & (a < x1)).any():
                continue
        opp = np.linalg.norm(np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]), axis=1).sum() / 2
        goot = min(hoog, max(opp / breed, 3.0))
        nr = int(bij[1][0])
        stijl = 4 if hoog > 16 else 3 if hoog < 9 and breed > 25 else 1 + nr % 2
        n, lagen = max(1, round(breed / 2.7)), max(1, round(goot / 3.1))
        vb, vh = breed / n, goot / lagen
        nummer = np.round(uv[f[i[0], 0]] * 64 - 0.5)
        nummer = int(nummer[0] + 64 * nummer[1])
        kleur = np.round(np.array([nummer % 16, nummer // 16 % 16, nummer // 256]) * 9 / 15) @ [100, 10, 1]
        u = np.stack([(w[:, :, [0, 2]] @ langs - x0) / vb, (w[:, :, 1] - y0) / vh], -1)
        kies.append(i)
        rijen.append(np.concatenate([u, np.broadcast_to([vb, vh, kleur, stijl * 200 + nr % 200, n, lagen], (*u.shape[:2], 6))], -1))
    return np.concatenate(kies) if kies else np.zeros(0, int), np.concatenate(rijen) if rijen else None


def main():
    ramen = losse_ramen()
    panden = shapely.STRtree([g.buffer(0.3) for g in lees() if g.area > 40])
    for pad in sorted(glob.glob(os.path.join(BRON, 'route_[0-9]*.glb'))):
        delen = glb.delen(pad)
        k = [i for i, d in enumerate(delen) if d[0] == 'palet']
        if not k:
            continue
        naam, v, n, uv, f, *_ = delen[k[0]]
        weg, nieuw = raam_in(v, uv, f, ramen, panden)
        if not len(weg):
            continue
        p, w = v[f[weg]].reshape(-1, 3), n[f[weg]].reshape(-1, 3)
        rij, F = np.unique(np.column_stack([p, w, nieuw.reshape(-1, 8)]).astype('<f4'), axis=0, return_inverse=True)
        F = F.reshape(-1, 3)
        delen[k[0]] = (naam, v, n, uv, np.delete(f, weg, axis=0))
        g = [i for i, d in enumerate(delen) if d[0] == 'gevel']
        erbij = [rij[:, :3], rij[:, 3:6], rij[:, 6:8], rij[:, 8:10], rij[:, 10:12], rij[:, 12:14]]
        if g:
            _, gv, gn, gu, gf, *meer = delen[g[0]]
            erbij = [np.concatenate(q) for q in zip((gv, gn, gu, *meer), erbij)]
            F = np.concatenate([gf, F + len(gv)])
        deel = ('gevel', *erbij[:3], F, *erbij[3:])
        if g:
            delen[g[0]] = deel
        else:
            delen.append(deel)
        glb.schrijf(pad, os.path.basename(pad)[:-4], delen)
        print(os.path.basename(pad), len(weg), 'driehoeken kregen ramen')


if __name__ == '__main__':
    main()
