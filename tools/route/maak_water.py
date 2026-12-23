"""Stap 2: het vaarwater -> data/route/water.bin (afstand tot de oever) en data/route/route.json (bruggen, sluizen, steigers, afzettingen)."""
import json, math, os
import numpy as np, shapely
from shapely.geometry import LineString, Point, Polygon
import lijn, plek, pak
import gedeeld as G
import raster as R
from lijn import CEL, X0, Z0, X1, Z1, ROUTE_SPEL, UIT

MAST = 5.6                # m, lager dan dit moet de mast plat
ZIJ = 185.0               # m vanaf de route: hier ligt een drijflijn over zijwateren


def r1(q):
    return [round(float(v), 2) for v in q]


GOLF = 20.0      # m, cel van de golven


def bruggen(W, dsm):
    """Vaste bruggen: [vlak, bovenkant, doorvaart, lijnen over het water waar een staande mast tegenaan komt]"""
    uit = []
    zone = ROUTE_SPEL.buffer(260)
    for g, p in R.lees_bgt('overbruggingsdeel'):
        if p.get('type_overbruggingsdeel') in ('pijler', 'sloof', 'landhoofd') or int(p.get('relatieve_hoogteligging') or 0) < 1:
            continue
        for q in G.delen(g.buffer(0).intersection(zone)):
            nat = q.intersection(W)
            if q.geom_type != 'Polygon' or nat.area < 4.0 or q.bounds[0] > -838:
                continue
            m = nat.representative_point()
            x, z = np.meshgrid(np.arange(nat.bounds[0], nat.bounds[2], 0.5), np.arange(nat.bounds[1], nat.bounds[3], 0.5))
            k = shapely.contains_xy(nat, x.ravel(), z.ravel())
            h = dsm.lees(x.ravel()[k], z.ravel()[k])
            h = h[~np.isnan(h)]
            pl = float(G.peil([m.x], [m.y])[0]) if m.x < -1200 else lijn.PEIL_ROTTE      # in de kaart van de plas ligt de Boezem ook op 0
            boven = float(np.median(h)) - pl if len(h) > 4 else 3.0
            dik = 0.6 if q.area < 500 else 0.9
            boven = max(boven, 1.9 + dik)
            onder = boven - dik
            rand = []
            if onder < MAST:
                for l in G.delen(q.simplify(0.4).exterior.intersection(W)):
                    c = np.array(l.coords)[:, :2]
                    rand += [r1([*a, *b]) for a, b in zip(c[:-1], c[1:]) if math.dist(a, b) > 0.6]
            uit.append(dict(vlak=[r1(c[:2]) for c in q.simplify(0.15).exterior.coords[:-1]], boven=round(boven, 2), onder=round(onder, 2), rand=rand,
                            s=round(ROUTE_SPEL.project(m)), op_route=bool(q.intersects(ROUTE_SPEL))))
    return sorted(uit, key=lambda b: b['s'])


def delen_van(s):
    """Wat het spel naast de afstand tot de wal nodig heeft: de cellen van 20 m met water (het diepste punt van de cel) voor de golven, en
    een klein kaartje (cel 5 m) voor de minimap."""
    from PIL import Image
    import io
    n = int(GOLF / CEL)
    nz, nx = s.shape
    b = s[:nz // n * n, :nx // n * n].reshape(nz // n, n, nx // n, n).swapaxes(1, 2).reshape(nz // n, nx // n, n * n)
    k = b.argmin(2)
    j, i = np.nonzero(b.min(2) < 0)
    q = k[j, i]
    cel = np.stack([i, j, X0 + (i * n + q % n + 0.5) * CEL, Z0 + (j * n + q // n + 0.5) * CEL], 1).astype('<f4')
    m = s[:nz // 2 * 2, :nx // 2 * 2].reshape(nz // 2, 2, nx // 2, 2).mean((1, 3))
    rgb = np.where((m < 0)[..., None], [58, 104, 140], [112, 116, 98]).astype('u1')
    f = io.BytesIO()
    Image.fromarray(rgb).save(f, 'png')
    return dict(cellen=cel.ravel(), kaart=np.frombuffer(f.getvalue(), 'u1'))


def main():
    os.makedirs(UIT, exist_ok=True)
    W = G.water()
    zone = G.vak_vlak(40)
    print('water', round(W.area), 'm2; op het water', round(ROUTE_SPEL.intersection(W).length), 'van', round(ROUTE_SPEL.length))
    o = G.Oever(W, zone)
    nx, nz = int((X1 - X0) / CEL), int((Z1 - Z0) / CEL)
    x, z = np.meshgrid(X0 + (np.arange(nx) + 0.5) * CEL, Z0 + (np.arange(nz) + 0.5) * CEL)
    s = np.full(x.shape, 60.0, np.float32)
    k = shapely.contains_xy(zone, x.ravel(), z.ravel()).reshape(x.shape)
    s[k] = np.clip(o.sdf(x[k], z[k]), -60, 60)
    # sluiskolk van de Bergsluis: diep genoeg om in te varen, de muren zijn aparte obstakels
    a, b = (np.array(lijn.spel(p)) for p in ((91550.0, 439308.0), (91473.5, 439263.0)))
    as_ = LineString([a, b])
    m = as_.interpolate(0.5, normalized=True)
    r = (b - a) / np.hypot(*(b - a))
    q = np.array([-r[1], r[0]])
    snee = min(G.delen(LineString([np.array(m.coords[0]) - q * 30, np.array(m.coords[0]) + q * 30]).intersection(W)), key=lambda g: g.distance(m))
    half = snee.length / 2
    mid = np.array(snee.interpolate(0.5, normalized=True).coords[0])
    a, b = (p + q * np.dot(mid - p, q) for p in (a, b))
    print('Bergsluis: kolk %.1f x %.1f m' % (np.hypot(*(b - a)), 2 * half))
    d = shapely.distance(LineString([a - r * 4, b + r * 4]), shapely.points(x.ravel(), z.ravel())).reshape(x.shape)
    s = np.where(d < half + 1.5, np.minimum(s, -4.0), s)
    s = (np.round(s * 16) / 16).astype('<f4')
    n = pak.schrijf(os.path.join(UIT, 'water.bin'), dict(bron='BGT (CC0)', x0=X0, z0=Z0, cel=CEL, nx=nx, nz=nz, golf=GOLF), [dict(sdf=s.ravel(), **delen_van(s))])
    print('water.bin', nx, nz, n // 1024, 'kB')
    xs = [i for i, _ in lijn.vakken()]
    dsm = G.Raster('dsm_05m', X0, -1500, -500, Z1 + 200)
    br = bruggen(W, dsm)
    for b_ in br:
        if b_['op_route']:
            print('  brug op %5d m: onderkant %.1f m boven het water, %d randen' % (b_['s'], b_['onder'], len(b_['rand'])))
    # pijlers en steigers in het vaarwater
    from maak_bouwwerken import capsules, recht
    nat = W.intersection(ROUTE_SPEL.buffer(ZIJ + 20))
    pijler, steiger = [], []
    for g, p in R.lees_bgt('overbruggingsdeel'):
        if p.get('type_overbruggingsdeel') in ('pijler', 'sloof', 'landhoofd') and g.intersects(nat) and g.bounds[0] < -1200 and g.area < 600:
            for d_ in recht(g):
                capsules(d_, 0.0, pijler, 3.0)
    for g, p in R.lees_bgt('kunstwerkdeel_vlak'):
        if p.get('type') == 'steiger' and g.intersects(nat.buffer(2)) and g.bounds[2] < -1195:
            for d_ in recht(g):
                capsules(d_, 0.55, steiger)
    # niets in de weg op de route zelf
    vrij = lambda c: LineString([c[:2], [c[2] + 0.01, c[3]]]).distance(ROUTE_SPEL) > c[4] / 2 + 1.2
    print(sum(not vrij(c) for c in pijler), 'pijlerstukken en', sum(not vrij(c) for c in steiger), 'steigers op het hart van de route weggelaten')
    pijler, steiger = [c for c in pijler if vrij(c)], [c for c in steiger if vrij(c)]
    # drijflijnen over zijwateren
    balken = []
    for l in G.delen(ROUTE_SPEL.buffer(ZIJ).boundary.intersection(W)):
        c = np.array(l.coords)
        if l.length > 3 and c[:, 0].max() < -838:
            balken.append([r1(c[0]), r1(c[-1])])
    print(len(br), 'bruggen', len(pijler), 'pijlers', len(steiger), 'steigers', len(balken), 'drijflijnen', balken)
    json.dump(dict(bron='BGT en AHN (CC0)', vak=lijn.VAK, vak_x=lijn.VAK_X, vakken=lijn.vakken(), lijn=[r1(c) for c in ROUTE_SPEL.coords], bruggen=br, pijlers=pijler, steigers=steiger, balken=balken,
                   sluizen=[dict(naam='Bergsluis', **{'as': [r1(a), r1(b)]}, half=round(half, 2))]), open(os.path.join(UIT, 'route.json'), 'w'), separators=(',', ':'))
    print('route.json', os.path.getsize(os.path.join(UIT, 'route.json')) // 1024, 'kB', len(lijn.vakken()), 'vakken')


if __name__ == '__main__':
    main()
