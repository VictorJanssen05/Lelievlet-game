"""Stap 3: alles wat je langs de route ziet, per vak van 250 m -> data/route/vak_<i>_<j>.bin. Het spel laadt een vak pas als je er bijna bent.

    python tools/route/maak_vakken.py [i,j ...]      # zonder vakken: allemaal

Per vak: grond (hoogte om de 2 m, soort ondergrond 0,5 m, kleur 1 m), kademuren, bruggen, steigers, gebouwen (3D BAG LoD2.2) met ramen en goten, bomen.
"""
import hashlib, io, json, math, multiprocessing as mp, os, pickle, glob, sys
import numpy as np, shapely
from PIL import Image, ImageDraw
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from shapely import STRtree
from shapely.geometry import LineString, Point, Polygon, box
import lijn, plek, pak
import gedeeld as G
import raster as R
import maak_grond as MG
import sier as S
from maak_bouwwerken import Bouw, HOUT, BETON, STAAL
from maak_gebouwen import Bak, STEEN, STIJL, kies_stijl, normaal
from maak_groen import NR as BOOM, SOORT as BOOMSOORT
from lijn import VAK, UIT, CACHE, ROUTE_SPEL

AAN_WATER, HOOG, VER = 85.0, 13.0, 190.0       # m: dichterbij alle panden, daarachter alleen wat erboven uitsteekt, voorbij VER niets
LUXE = 32.0                                    # m van het water: kozijnen, goten en balkons in 3D
HARD = [MG.NR[k] for k in ('asfalt', 'klinkers', 'stoep', 'fietspad', 'erf', 'parkeren', 'ballast', 'plein', 'vloer')]
N = int(VAK / 2) + 1
D = {}


def laad():
    """Alles wat elk vak nodig heeft; wordt gedeeld door de processen."""
    W = G.water()
    D['W'], D['oever'] = W, G.Oever(W, G.vak_vlak(60))
    zone = G.vak_vlak(30)
    shapely.prepare(zone)
    for naam in ('onbegroeidterreindeel', 'begroeidterreindeel', 'ondersteunendwegdeel', 'ondersteunendwaterdeel', 'wegdeel', 'pand', 'waterdeel',
                 'overbruggingsdeel', 'vegetatieobject_punt'):
        v = [(g, p) for g, p in R.lees_bgt(naam) if g.intersects(zone)]
        D[naam] = (v, STRtree([g for g, _ in v]))
    pd = {}
    for f in glob.glob(os.path.join(CACHE, 'panden', '*.pkl')):
        for p in pickle.load(open(f, 'rb')):
            pd.setdefault(p['identificatie'], p)
    pd = list(pd.values())
    x, z = np.array([plek.naar_spel(p['x'], p['y']) for p in pd]).T
    pl, af = G.peil(x, z), D['oever'].sdf(x, z)
    for p, a, b, c, d in zip(pd, x, z, pl, af):
        p.update(sp=(a, b), peil=float(c), af=float(d))
    D['panden'] = pd
    D['route'] = json.load(open(os.path.join(UIT, 'route.json')))
    # gebouwen die het spel altijd al toont (skyline, en huizen die je vanaf de plas ziet)
    import struct, zlib
    b = open(os.path.join(plek.UIT, 'gebouwen.bin'), 'rb').read()
    n = struct.unpack('<I', b[4:8])[0]
    kop, ruw = json.loads(b[8:8 + n]), zlib.decompress(b[8 + n:])
    pt = []
    for d in kop['delen']:
        q = np.frombuffer(ruw, '<f4', d['pos'][2] // 4, d['pos'][1]).reshape(-1, 3) + np.array([d['x'], 0, d['z']], '<f4')
        pt.append(q[(q[:, 0] < -1150) & (q[:, 0] > lijn.X0 - 300) & (q[:, 2] < lijn.Z1 + 300)])
    D['al'] = cKDTree(np.concatenate(pt)[:, [0, 2]])


def bgt(naam, vlak, hoogte=None):
    v, boom = D[naam]
    uit = [v[k] for k in boom.query(vlak)]
    return [(g, p) for g, p in uit if hoogte is None or int(p.get('relatieve_hoogteligging') or 0) == hoogte]


def grond(i, j, x0, z0, vlak, dtm, dsm):
    """Hoogte, soort en kleur. Geeft ook een functie voor de landhoogte boven het water."""
    def teken(m, vormen, waarde):
        d = ImageDraw.Draw(m)
        for g in vormen:
            for p in G.delen(g):
                if p.geom_type != 'Polygon':
                    continue
                px = lambda r: [((c[0] - x0) * 2 - 0.5, (c[1] - z0) * 2 - 0.5) for c in r.coords]
                if p.interiors:
                    k = Image.new('1', m.size)
                    dk = ImageDraw.Draw(k)
                    dk.polygon(px(p.exterior), fill=1)
                    for r in p.interiors:
                        dk.polygon(px(r), fill=0)
                    m.paste(waarde, (0, 0), k)
                else:
                    d.polygon(px(p.exterior), fill=waarde)
    n2 = int(VAK * 2)
    soort = MG.grond_soort(Image.new('L', (n2, n2), MG.NR['gras']), lambda naam, h: bgt(naam, vlak, h), teken)
    # kleur uit de luchtfoto, onder daken en bomen de kleur van de soort
    xx, zz = np.meshgrid(x0 + (np.arange(n2) + 0.5) / 2, z0 + (np.arange(n2) + 0.5) / 2)
    hoog = nd.binary_dilation(np.nan_to_num(dsm.lees(xx, zz), nan=-99) - dtm.lees(xx, zz) > 1.0, iterations=4)
    m = int(VAK)
    lut = MG.KLEUR[soort].reshape(m, 2, m, 2, 3).mean((1, 3))
    dicht = nd.gaussian_filter(hoog.reshape(m, 2, m, 2).mean((1, 3)).astype(np.float32), 1.5)[..., None]
    f = np.clip(np.asarray(G.foto(x0, z0, x0 + VAK, z0 + VAK), np.float32) * 1.12, 0, 255)
    kleur = lut * (0.35 + 0.65 * dicht) + f * (0.65 - 0.65 * dicht)
    return soort, kleur


def kades(b, vlak, land, soort_op):
    """Langs de hele waterlijn: een kademuur met deksteen waar de kant bestraat is, anders houten beschoeiing. Geeft de harde stukken terug."""
    W = D['W']
    hard, zacht = [], []
    for l in G.delen(W.boundary.intersection(vlak)):
        if l.length < 0.5:
            continue
        n = max(1, round(l.length / 5.0))
        l = l.simplify(0.2)
        pt = sorted(set([0.0, l.length] + [l.project(Point(c)) for c in l.coords] + list(np.linspace(0, l.length, n + 1))))
        pt = [pt[0]] + [b_ for a_, b_ in zip(pt[:-1], pt[1:]) if b_ - a_ > 0.3]
        q = np.array([l.interpolate(s).coords[0][:2] for s in pt])
        if len(q) < 2:
            continue
        m, r = (q[:-1] + q[1:]) / 2, np.diff(q, axis=0)
        r /= np.maximum(np.hypot(*r.T), 1e-6)[:, None]
        w = np.column_stack([-r[:, 1], r[:, 0]])
        nat = shapely.contains_xy(W, *(m + w * 0.3).T)
        w[nat] *= -1                                       # naar het land
        k = np.isin(soort_op(*(m + w * 3.0).T), HARD) | np.isin(soort_op(*(m + w * 1.2).T), HARD)
        h = np.clip(np.nanmax([land(*(m + w * a).T) for a in (3.0, 4.5)], axis=0), 0.4, 3.2)
        h = nd.median_filter(h, 5, mode='nearest') if len(h) > 4 else h
        kn = np.concatenate([[h[0]], (h[:-1] + h[1:]) / 2, [h[-1]]])
        wn = np.concatenate([[w[0]], w[:-1] + w[1:], [w[-1]]])
        wn /= np.maximum(np.hypot(*wn.T), 0.7)[:, None]
        for i in range(len(m)):
            if not k[i]:
                b.balk(q[i], q[i + 1], 0.14, -0.9, 0.30, (92, 78, 62))
                b.paal(m[i], 0.17, -0.9, 0.38, (80, 68, 56))
                zacht.append(LineString([q[i], q[i + 1]]))
                continue
            hard.append(LineString([q[i], q[i + 1]]))
            strook(b, q[i], q[i + 1], wn[i], wn[i + 1], kn[i], kn[i + 1])
    return hard


def strook(b, a, c, wa, wc, ha, hc):
    """Een stuk kademuur (baksteen) met een betonnen deksteen en daarachter bestrating tot 3,6 m."""
    o, p = plek.OORSPRONG, plek.PEIL_NAP
    rd = lambda q, h: [q[0] + o[0], o[1] - q[1], h + p]
    bak = b.bak(*((np.asarray(a) + c) / 2))
    k1 = [b.rnd.integers(256), 1, STIJL['herenhuis'] * 16, 0]
    k2 = [b.rnd.integers(256), 1, STIJL['hal'] * 16, 0]
    a, c = np.asarray(a), np.asarray(c)

    def vlak(r, naar, kleur, kk):
        r = np.array(r)
        n, op = normaal(r)
        if n is None or op < 0.02:
            return
        if n @ naar < 0:
            r, n = r[::-1], -n
        n = n / np.linalg.norm(n)
        bak.vlak([r], n, (lambda q, t: np.column_stack([q @ t % 64, q[:, 2] - p + 1.0])) if abs(n[2]) < 0.5 else (lambda q, t: np.column_stack([q[:, 1] % 64, q[:, 0] % 64 + 1.0])),
                 [0.0, 0.0], [*kleur, 0], kk)
    w = (wa + wc) / 2
    water = np.array([-w[0], w[1], 0.0])
    vlak([rd(a, -1.6), rd(c, -1.6), rd(c, hc - 0.25), rd(a, ha - 0.25)], water, (112, 84, 70), k1)
    av, cv = a - wa * 0.08, c - wc * 0.08                      # deksteen steekt iets uit
    vlak([rd(av, ha - 0.25), rd(cv, hc - 0.25), rd(cv, hc + 0.03), rd(av, ha + 0.03)], water, (172, 168, 158), k2)
    a5, c5, a9, c9 = a + wa * 0.5, c + wc * 0.5, a + wa * 3.6, c + wc * 3.6
    vlak([rd(av, ha + 0.03), rd(cv, hc + 0.03), rd(c5, hc + 0.03), rd(a5, ha + 0.03)], np.array([0, 0, 1.0]), (172, 168, 158), k2)
    vlak([rd(a5, ha + 0.025), rd(c5, hc + 0.025), rd(c9, hc + 0.025), rd(a9, ha + 0.025)], np.array([0, 0, 1.0]), (128, 116, 106), k1)


def bruggen(b, vak):
    for q in D['route']['bruggen']:
        v = np.array(q['vlak'])
        g = Polygon(v).buffer(0)
        m = g.representative_point()
        if lijn.vak_van(m.x, m.y) != vak:
            continue
        for d in G.delen(g):
            for uitknip in (d.exterior,):
                e = np.array(uitknip.coords)[:-1]
                b.blok(e, q['onder'], q['boven'], BETON, False)
                # leuning langs de lange kanten boven het water
                for a, c in zip(e, np.roll(e, -1, 0)):
                    if math.dist(a, c) > 5.0 and LineString([a, c]).distance(D['W']) < 6 and q['boven'] < 7:
                        b.balk(a, c, 0.06, q['boven'] + 0.98, q['boven'] + 1.06, STAAL, False)
                        b.balk(a, c, 0.05, q['boven'] + 0.5, q['boven'] + 0.55, STAAL, False)
                        l = math.dist(a, c)
                        for t in np.arange(0, l, 2.5):
                            b.paal(a + (c - a) * t / l, 0.07, q['boven'], q['boven'] + 1.04, STAAL, False)
    for c in D['route']['pijlers']:
        if lijn.vak_van(c[0], c[1]) == vak:
            p = Point(c[:2]).buffer(9)
            op = [q['onder'] for q in D['route']['bruggen'] if Polygon(q['vlak']).buffer(0).intersects(p)]
            if op:
                a, e = np.array(c[:2]), np.array(c[2:4])
                r = (e - a) / max(math.dist(a, e), 1e-6) if math.dist(a, e) > 0.01 else np.array([1.0, 0.0])
                b.balk(a - r * c[4] / 2, e + r * c[4] / 2, c[4], -1.8, min(op) + 0.05, BETON, False)
    for c in D['route']['steigers']:
        if lijn.vak_van(c[0], c[1]) == vak:
            a, e = np.array(c[:2]), np.array(c[2:4])
            l = math.dist(a, e)
            r = (e - a) / l if l > 0.01 else np.array([1.0, 0.0])
            b.balk(a - r * c[4] / 2, e + r * c[4] / 2, c[4], 0.38, 0.55, HOUT)
            for t in np.arange(0, l + 0.1, 5.0):
                b.paal(a + r * t, 0.16, -1.6, 0.62, (84, 70, 56))


def gebouwen(vak, foto, x0, z0, land):
    """Huizen met echte daken, zoals tools/omgeving/maak_gebouwen.py; het waterpeil verschilt per plek."""
    pd = [p for p in D['panden'] if lijn.vak_van(p['sp'][0], p['sp'][1]) == vak]
    buur = [p for p in D['panden'] if x0 - 40 < p['sp'][0] < x0 + VAK + 40 and z0 - 40 < p['sp'][1] < z0 + VAK + 40]
    vorm, hoog, nr = [], [], []
    for p in buur:
        for t, r in p['vlakken']:
            if t == 'R' and r:
                g = Polygon(r[0][:, :2]).buffer(0)
                if g.area > 0.5:
                    vorm.append(g); hoog.append(r[0][:, 2].min()); nr.append(p['identificatie'])
    b, mooi = Bak(), S.Sier(None)
    if not vorm:
        return b, mooi, 0
    boom = STRtree(vorm)
    tel = 0
    for p in pd:
        x, zz = p['sp']
        voet, top = p['b3_z_maaiveld'], p['b3_z_max']
        h = top - voet
        opp = p['b3_opp_grond'] or 60.0
        rv = Point(x, zz).distance(ROUTE_SPEL)
        if p['af'] > AAN_WATER and (h < HOOG or p['af'] > VER) or rv > lijn.BREED + 60 or h < 2.2 or p['af'] < -2:
            continue
        plek.PEIL_NAP = p['peil']
        rnd = np.random.default_rng(int(hashlib.md5(str(p['identificatie']).encode()).hexdigest()[:8], 16))
        stijl = kies_stijl(p, h, opp)
        buurt = np.random.default_rng([int(p['x'] // 45), int(p['y'] // 45), int(p['oorspronkelijkbouwjaar'] or 0)])
        st = STEEN[STIJL[stijl]]
        k = np.array(st[buurt.integers(len(st))], float) * (0.93 + 0.14 * rnd.random())
        plat = p['b3_dak_type'] != 'slanted'
        dakk = np.array([70, 70, 72] if plat else [(118, 62, 46), (74, 70, 70), (132, 74, 52)][buurt.integers(3)], float)
        c, r = int(np.clip(x - x0, 0, VAK - 1)), int(np.clip(zz - z0, 0, VAK - 1))
        m = max(2, int(math.sqrt(opp) / 4))
        f = np.median(foto[max(r - m, 0):r + m + 1, max(c - m, 0):c + m + 1].reshape(-1, 3), 0)
        dakk = 0.45 * dakk + 0.55 * np.clip(f * 0.95, 30, 215)
        k1 = [rnd.integers(256), min(255, p['b3_bouwlagen'] or max(1, round(h / 3.1))), STIJL[stijl] * 16 + (8 if plat else 0), 255 * (0 if stijl in ('schuur', 'hal') else 1)]
        # staat dit pand al in de skyline? die is op het peil van de plas gezet en zweeft hier: alleen een sokkel eronder
        q_al = D['al'].query_ball_point([x, zz], max(6.0, math.sqrt(opp) * 0.8))
        al = False
        if len(q_al) > 3:
            om = max((Polygon(r_[0][:, :2]) for t, r_ in p['vlakken'] if t == 'R' and r_), key=lambda g: g.area).buffer(0.6)
            pt = D['al'].data[q_al]
            al = shapely.contains_xy(om, pt[:, 0] + plek.OORSPRONG[0], plek.OORSPRONG[1] - pt[:, 1]).sum() > 3
        luxe = not al and stijl in S.MAAT and opp > 18 and p['af'] < LUXE
        if luxe:
            k = k * 0.72 + k.mean() * 0.28 + 6
            wit = buurt.random() < 0.75
            jaar = p['oorspronkelijkbouwjaar'] or 1960
            p.update(wit=wit, hout=S.WIT if wit or stijl == 'herenhuis' else (52, 56, 60), luiken=False, banden=buurt.random() < 0.5, luik=S.GROEN,
                     deurkleur=[S.GROEN, (28, 40, 74), (110, 26, 24), (54, 56, 60)][rnd.integers(4)],
                     balkon=h > 8.5 and stijl in ('wederopbouw', 'nieuwbouw', 'modern', 'toren'))
            k1[3] = 0
        bezet = lambda q, zq: any(hoog[j] > zq for j in boom.query(Point(q[:2]), predicate='intersects'))
        dakvl = []
        tel += 1
        for t, rs in p['vlakken']:
            if not rs:
                continue
            n, a = normaal(rs[0])
            if n is None or a < 0.15:
                continue
            if t == 'W' and abs(n[2]) < 0.35:
                q = rs[0]
                m = q.mean(0) + n * 0.35
                if any(nr[j] != p['identificatie'] and hoog[j] > q[:, 2].max() - 0.6 for j in boom.query(Point(m[:2]), predicate='intersects')):
                    continue
                tg = np.cross([0, 0, 1.0], n)
                tg /= np.linalg.norm(tg)
                u = q @ tg
                br = u.max() - u.min()
                if br < 0.3:
                    continue
                if q[:, 2].min() < voet + 0.4:          # tot onder de grond, dan zit er nergens een kier
                    rs = [np.column_stack([r_[:, :2], np.where(r_[:, 2] < voet + 0.4, r_[:, 2] - 0.7, r_[:, 2])]) for r_ in rs]
                if al:
                    if q[:, 2].min() > voet + 0.5:
                        continue
                    d2 = plek.PEIL_NAP - lijn.PEIL_PLAS + 0.3
                    rs = [np.column_stack([r_[:, :2], np.minimum(r_[:, 2], voet + d2)]) for r_ in rs]
                    n2, a2 = normaal(rs[0])
                    if n2 is None or a2 < 0.1:
                        continue
                    b.vlak(rs, n, lambda a_, t_, u0=u.min(), tg=tg: np.column_stack([a_ @ tg - u0, a_[:, 2] - voet]), [br, 0.0], [*k, 0], [*k1[:3], 0])
                    continue
                bov = q[q[:, 2] > voet + 0.5 * (q[:, 2].max() - voet)]
                goot = bov[:, 2].min() - voet if len(bov) else h
                if luxe:
                    mm = q.mean(0)
                    gx, gz = plek.naar_spel(mm[0], mm[1])
                    s0, s1 = D['oever'].sdf(np.array([gx, gx + n[0] * 12]), np.array([gz, gz - n[1] * 12]))
                    mooi.gevel([q], n, p, stijl, voet, rnd, bezet, s1 < s0 - 5.0)
                b.vlak(rs, n, lambda a_, t_, u0=u.min(), tg=tg: np.column_stack([a_ @ tg - u0, a_[:, 2] - voet]), [br, max(goot, 0.0)], [*k, 0], k1)
            elif not al:
                if n[2] < 0 and t == 'R':
                    rs, n = [q[::-1] for q in rs], -n
                schuin = n[2] < 0.985
                if luxe and t == 'R':
                    dakvl.append((n, rs[0]))
                b.vlak(rs, n, (lambda a_, t_, n=n: np.column_stack([a_ @ t_, a_ @ np.cross(n, t_)]) % 512) if schuin else
                       (lambda a_, t_: a_[:, :2] - [p['x'], p['y']]), [1.0 if schuin else 0.0, h], [*dakk, 255], k1)
        if luxe:
            mooi.dak(p, dakvl, stijl, dakk, bezet)
    return b, mooi, tel


def bomen(vak, x0, z0, dtm, dsm, soort):
    """Toppen in de kroonhoogte (AHN), aangevuld met bomen van de gemeente (BGT)."""
    rnd = np.random.default_rng([18, vak[0] + 100, vak[1] + 100])
    R_ = 12.0
    n = int((VAK + 2 * R_) * 2)
    xx, zz = np.meshgrid(x0 - R_ + (np.arange(n) + 0.5) / 2, z0 - R_ + (np.arange(n) + 0.5) / 2)
    kroon = np.nan_to_num(dsm.lees(xx, zz) - dtm.lees(xx, zz)).astype(np.float32)
    weg = Image.new('1', (n, n))
    d = ImageDraw.Draw(weg)
    vlak = box(x0 - R_, z0 - R_, x0 + VAK + R_, z0 + VAK + R_)
    for naam in ('pand', 'overbruggingsdeel'):
        for g, _ in bgt(naam, vlak):
            for p in G.delen(g):
                d.polygon([((c[0] - x0 + R_) * 2, (c[1] - z0 + R_) * 2) for c in p.exterior.coords], fill=1)
    nat = shapely.contains_xy(D['W'], xx.ravel(), zz.ravel()).reshape(xx.shape)
    kroon[nd.binary_dilation(np.array(weg), iterations=3) | nat | (kroon > 32.0)] = 0.0
    dicht = nd.grey_closing(kroon, 5)
    glad = nd.gaussian_filter(dicht, 1.6)
    bedekt = nd.uniform_filter((kroon > 1.5).astype(np.float32), 9)
    bezet = np.zeros(kroon.shape, bool)
    uit = []
    for laag, hoog, v in ((16.0, 38.0, 17), (9.0, 16.0, 12), (4.5, 9.0, 9)):
        top = (glad == nd.maximum_filter(glad, v)) & (glad >= laag) & (glad < hoog) & ~bezet & (bedekt > 0.3)
        for r, c in zip(*np.nonzero(top)):
            h = float(dicht[max(r - 2, 0):r + 3, max(c - 2, 0):c + 3].max())
            opp = (glad[max(r - 16, 0):r + 17, max(c - 16, 0):c + 17] > 0.55 * glad[r, c]).sum() / 4.0
            uit.append((xx[r, c], zz[r, c], h, min(2 * math.sqrt(opp / math.pi), h * 0.95)))
        bezet |= nd.maximum_filter(top, max(5, v - 3))
    boom = cKDTree([u[:2] for u in uit]) if uit else None
    for g, _ in bgt('vegetatieobject_punt', vlak):
        if boom is None or boom.query([g.x, g.y])[0] > 3.0:
            r, c = int((g.y - z0 + R_) * 2), int((g.x - x0 + R_) * 2)
            if 4 < r < n - 4 and 4 < c < n - 4 and not nat[r, c]:
                h = float(dicht[r - 4:r + 5, c - 4:c + 5].max())
                if h > 2.5:
                    uit.append((g.x, g.y, max(h, 4.0), max(h, 4.0) * 0.6))
    uit = [u for u in uit if x0 <= u[0] < x0 + VAK and z0 <= u[1] < z0 + VAK]
    if not uit:
        return np.zeros((0, 5), '<f4'), np.zeros((0, 4), 'u1')
    a = np.array(uit)
    af = D['oever'].sdf(a[:, 0], a[:, 1])
    k = (af > 1.0) & (af < 150) & ((af < 70) | (a[:, 2] > 9))
    a, af = a[k], af[k]
    g = soort[((a[:, 1] - z0) * 2).astype(int), ((a[:, 0] - x0) * 2).astype(int)]
    u, h, slank = rnd.random(len(a)), a[:, 2], a[:, 3] / a[:, 2]
    s = np.select([u < 0.32, u < 0.52, u < 0.72, u < 0.86], [BOOM['eik'], BOOM['beuk'], BOOM['linde'], BOOM['els']], BOOM['berk'])
    zacht = np.isin(g, (0, 1, 2)) & (af < 10) & (h < 15)
    s[zacht] = np.where(u[zacht] < 0.45, BOOM['wilg'], BOOM['els'])
    s[(slank < 0.38) & (h > 9)] = BOOM['berk']
    straat = np.isin(g, HARD)
    s[straat] = np.where(u[straat] < 0.7, BOOM['linde'], BOOM['eik'])
    pos = np.column_stack([a[:, 0], np.zeros(len(a)), a[:, 1], h, np.clip(a[:, 3], 1.5, 18.0)]).astype('<f4')
    return np.round(pos, 1), np.column_stack([s, np.clip(af, 0, 255), rnd.integers(0, 256, len(a)), rnd.integers(0, 256, len(a))]).astype('u1')


def netjes(d, mx, mz):
    """Van het water ter plekke naar het water van de plas. Afronden scheelt de helft van het bestand."""
    d['pos'] = d['pos'].copy()
    q = d['pos'].reshape(-1, 3)
    q[:, 1] += G.hoog(q[:, 0] + mx, q[:, 2] + mz)
    for k, st in (('pos', 100), ('nor', 100), ('uv', 50), ('uv2', 20)):
        d[k] = (np.round(d[k] * st) / st).astype('<f4')
    return d


def vak(v):
    i, j = v
    x0, z0 = lijn.hoek(i, j)
    vlak = box(x0, z0, x0 + VAK, z0 + VAK)
    rand = 16.0
    dtm, dsm = (G.Raster(s, x0 - rand, z0 - rand, x0 + VAK + rand, z0 + VAK + rand) for s in ('dtm_05m', 'dsm_05m'))
    dtm.a = nd.uniform_filter(R.vul(dtm.a), 4)
    soort, kleur = grond(i, j, x0, z0, vlak, dtm, dsm)
    land = lambda x, z: dtm.lees(x, z) - G.peil(x, z)
    soort_op = lambda x, z: soort[np.clip(((z - z0) * 2).astype(int), 0, soort.shape[0] - 1), np.clip(((x - x0) * 2).astype(int), 0, soort.shape[1] - 1)]
    b = Bouw()
    b.rnd = np.random.default_rng([4, i + 100, j + 100])
    plek.PEIL_NAP = -1.0
    hard = kades(b, vlak, land, soort_op)
    bruggen(b, v)
    # hoogte om de 2 m, met dezelfde punten op de rand als het vak ernaast
    x, z = np.meshgrid(x0 + np.arange(N) * 2.0, z0 + np.arange(N) * 2.0)
    s = D['oever'].sdf(x, z)
    h = land(x, z)
    r0 = 0.12 + 0.045 * np.clip(s, 0, 6)
    t = np.clip(s / 5.0, 0, 1)
    zacht = r0 + (np.maximum(h, r0) - r0) * t * t * (3 - 2 * t)
    zacht = np.where(s > 25, np.maximum(h, 0.15), zacht)
    if hard:
        dh = STRtree(hard).query_nearest(shapely.points(x.ravel(), z.ravel()), return_distance=True, all_matches=False)[1].reshape(x.shape)
        kade = np.where(s < 1.5, -1.0, np.maximum(h, 0.4))
        zacht = np.where((dh <= np.abs(s) + 0.6) & (s < 5.0), kade, zacht)
    hoogte = np.where(s < 0, np.maximum(-2.6, 0.12 + s * 0.11), zacht)
    hoogte = hoogte + G.hoog(x.ravel(), z.ravel()).reshape(x.shape)
    foto = np.asarray(G.foto(x0, z0, x0 + VAK, z0 + VAK), np.float32)
    g, mooi, n_p = gebouwen(v, foto, x0, z0, land)
    mx, mz = x0 + VAK / 2, z0 + VAK / 2
    delen = []
    png, web = io.BytesIO(), io.BytesIO()
    Image.fromarray(soort).save(png, 'PNG', optimize=True)
    Image.fromarray(np.clip(kleur, 0, 255).astype(np.uint8)).save(web, 'WEBP', quality=78, method=6)
    delen.append(dict(deel='grond', hoogte=(np.round(hoogte * 50) / 50).astype('<f4').ravel(), soort=np.frombuffer(png.getvalue(), 'u1'), kleur=np.frombuffer(web.getvalue(), 'u1')))
    plek.PEIL_NAP = -1.0
    for bk in b.vak.values():
        if bk.n:
            delen.append(dict(netjes(bk.deel(mx, mz, 0), mx, mz), deel='vast'))
    if g.n:
        # Bak.deel rekent niets meer om: de hoogtes zijn per pand al boven het water ter plekke
        delen.append(dict(netjes(g.deel(mx, mz, 0), mx, mz), deel='panden'))
    for (a, c), w in mooi.vak.items():
        raam, balk = (np.array(w[k], '<f4').reshape(-1, 9) for k in ('raam', 'balk'))
        for q, o in ((raam, 0), (balk, 0), (balk, 3)):
            if len(q):
                q[:, o + 1] += G.hoog(q[:, o], q[:, o + 2])
        delen.append(dict(deel='sier', x=(a + 0.5) * S.VAK, z=(c + 0.5) * S.VAK, raam=np.round(raam, 2).astype('<f4'), balk=np.round(balk, 2).astype('<f4')))
    pos, k = bomen(v, x0, z0, dtm, dsm, soort)
    if len(pos):
        pos[:, 1] = land(pos[:, 0], pos[:, 2]) + G.hoog(pos[:, 0], pos[:, 2])
        delen.append(dict(deel='bomen', pos=pos, k=k))
    n = pak.schrijf(os.path.join(UIT, 'vak_%d_%d.bin' % (i, j)), dict(bron='3D BAG (3dbag.nl), CC BY 4.0; AHN en BGT (CC0); luchtfoto Beeldmateriaal Nederland, CC BY 4.0', panden=n_p), delen)
    return i, j, n, n_p, len(pos), g.n, sum(len(w['raam']) for w in mooi.vak.values())


def main():
    wil = [tuple(int(q) for q in a.split(',')) for a in sys.argv[1:]] or lijn.vakken()
    laad()
    print('geladen', flush=True)
    with mp.get_context('fork').Pool(4) as p:
        som = np.zeros(5)
        for r in p.imap_unordered(vak, wil):
            som += r[2:]
            print('vak %d,%d: %d kB, %d panden, %d bomen, %d punten, %d ramen' % (r[0], r[1], r[2] // 1024, *r[3:]), flush=True)
    print('samen: %.1f MB, %d panden, %d bomen, %d k punten, %d ramen' % (som[0] / 1e6, som[1], som[2], som[3] / 1000, som[4]))


if __name__ == '__main__':
    main()
