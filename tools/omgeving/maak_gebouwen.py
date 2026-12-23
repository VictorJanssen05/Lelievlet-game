"""Stap 3: gebouwen uit de 3D BAG -> data/omgeving/gebouwen.bin.

Dichtbij: elk pand met zijn echte dakvorm (LoD2.2), hoogte en bouwjaar, met schoorstenen; tussenmuren van rijtjes vallen weg.
Verder weg: alleen wat je vanaf het water boven huizen en bomen uit kunt zien (zicht.py), op de echte plek en hoogte.
De gevels (steen, ramen, deuren, avondlicht) tekent shaders/omgeving/gevel.gdshader met de gegevens die hier per hoekpunt meegaan.
"""
import glob, hashlib, json, math, os, pickle, sys
import mapbox_earcut as earcut
import numpy as np
from shapely import STRtree, Point
from shapely.geometry import Polygon, box
from PIL import Image
from scipy import ndimage as nd
import pak, plek, raster as R, zicht
import sier as S

OEVER, OEVER_ZICHT = 150.0, 330.0      # m vanaf het water: altijd mooi, en mooi als je het pand vanaf de plas ziet

VAK = 250.0
STIJL = dict(herenhuis=0, wederopbouw=1, nieuwbouw=2, modern=3, toren=4, schuur=5, hal=6, glas=7)
STEEN = {0: [(122, 62, 46), (134, 72, 52), (104, 56, 44), (146, 88, 62), (92, 52, 44), (168, 120, 84)],
         1: [(150, 104, 74), (166, 128, 92), (138, 88, 64), (176, 150, 116), (120, 78, 60)],
         2: [(158, 96, 70), (172, 132, 98), (190, 164, 130), (134, 84, 66), (148, 112, 90)],
         3: [(112, 84, 72), (86, 76, 72), (196, 184, 166), (150, 118, 96), (202, 198, 188)],
         4: [(184, 180, 172), (160, 158, 154), (200, 192, 178), (142, 134, 126), (120, 122, 126)],
         5: [(96, 78, 60), (78, 66, 54), (60, 62, 58), (120, 100, 78)],
         6: [(168, 170, 170), (132, 138, 144), (190, 188, 180), (104, 110, 116)],
         7: [(92, 112, 128), (110, 124, 134), (80, 96, 112)]}


def normaal(r):
    q = np.roll(r, -1, 0)
    n = np.array([((r[:, 1] - q[:, 1]) * (r[:, 2] + q[:, 2])).sum(), ((r[:, 2] - q[:, 2]) * (r[:, 0] + q[:, 0])).sum(),
                  ((r[:, 0] - q[:, 0]) * (r[:, 1] + q[:, 1])).sum()])
    l = np.linalg.norm(n)
    return (n / l, l / 2) if l > 1e-9 else (None, 0.0)


class Bak:
    def __init__(self):
        self.pos, self.nor, self.uv, self.uv2, self.k0, self.k1, self.idx, self.n = [], [], [], [], [], [], [], 0

    def vlak(self, ringen, n, uv, uv2, k0, k1):
        """ringen in RD+NAP, naar buiten wijzende normaal n"""
        a = np.concatenate(ringen)
        t = np.cross([0, 0, 1.0], n) if abs(n[2]) < 0.95 else np.array([1.0, 0, 0])
        t /= np.linalg.norm(t)
        plat = np.column_stack([a @ t, a @ np.cross(n, t)])
        tri = earcut.triangulate_float64(plat - plat.mean(0), np.cumsum([len(r) for r in ringen]).astype(np.uint32)).astype(np.int32)
        if not len(tri):
            return
        self.pos.append(np.column_stack([a[:, 0] - plek.OORSPRONG[0], a[:, 2] - plek.PEIL_NAP, -(a[:, 1] - plek.OORSPRONG[1])]))
        self.nor.append(np.tile([n[0], n[2], -n[1]], (len(a), 1)))
        self.uv.append(uv(a, t))
        self.uv2.append(np.tile(uv2, (len(a), 1)))
        self.k0.append(np.tile(k0, (len(a), 1)))
        self.k1.append(np.tile(k1, (len(a), 1)))
        # Godot: voorkant met de klok mee
        p = plat[tri].reshape(-1, 3, 2)
        kr = (p[:, 1, 0] - p[:, 0, 0]) * (p[:, 2, 1] - p[:, 0, 1]) - (p[:, 1, 1] - p[:, 0, 1]) * (p[:, 2, 0] - p[:, 0, 0])
        tri = tri.reshape(-1, 3)
        tri[kr > 0] = tri[kr > 0][:, ::-1]
        self.idx.append(tri.ravel() + self.n)
        self.n += len(a)

    def deel(self, x, z, ver):
        p = np.concatenate(self.pos).astype('<f4')
        q = p - np.array([x, 0, z], '<f4')
        return dict(x=float(x), z=float(z), ver=ver, top=float(p[:, 1].max()), pos=q.astype('<f4'), nor=np.concatenate(self.nor).astype('<f4'),
                    uv=np.concatenate(self.uv).astype('<f4'), uv2=np.concatenate(self.uv2).astype('<f4'),
                    k0=np.clip(np.concatenate(self.k0), 0, 255).astype('u1'), k1=np.clip(np.concatenate(self.k1), 0, 255).astype('u1'),
                    idx=np.concatenate(self.idx).astype('<i4'))


# midden van het achtkant en stelling (m boven de grond), zie scripts/world/omgeving/molen.gd: daarboven tekent het spel de molen
MOLENS = [] if plek.PLEK != 'plas' else [(398.9, 456.7, 10.95, 9.5), (431.5, 369.1, 5.3, 8.5)]


# Panden aan de Plaszoom die we kennen: (x, z), eigenschappen. Bronnen: luchtfoto PDOK 2026 en Monumentenregister 32921.
BIJZONDER = [] if plek.PLEK != 'plas' else [((410, 371), dict(negen=True, steen=(118, 66, 50), dakpan=(176, 88, 52), delen=(38, 62, 48), luiken=False, banden=False)),
             ((399, 401), dict(glazen=404.0, steen=(150, 142, 128), dakpan=(104, 106, 104), luiken=False, banden=False)),
             ((381, 474), dict(steen=(150, 116, 90), dakpan=(122, 120, 112), balkon=False)), ((380, 485), dict(steen=(150, 116, 90), dakpan=(116, 116, 110), balkon=False)),
             ((393, 464), dict(steen=(112, 66, 52), dakpan=(90, 90, 88), balkon=False)), ((427, 375), dict(steen=(118, 66, 50), dakpan=(150, 76, 52), balkon=False))]


def kies_stijl(p, h, opp):
    j = p['oorspronkelijkbouwjaar'] or 1960
    if opp < 28 and h < 4.5 or opp < 12:
        return 'schuur'
    if h > 60 and j > 1985:
        return 'glas'
    if h > 26:
        return 'toren'
    if (p['b3_aantal_vbo'] or 0) <= 2 and opp > 700 and h < 16:
        return 'hal'
    return 'herenhuis' if j < 1945 else 'wederopbouw' if j < 1976 else 'nieuwbouw' if j < 2004 else 'modern'


# De Vuurtoren en de koepel van het Dolfinarium: scripts/world/harderhaven/harderwijk.gd
EIGEN_PANDEN = {'NL.IMBAG.Pand.0243100001384846', 'NL.IMBAG.Pand.0243100001311222'}


def eigen_bouw():
    """Hier staan gebouwen die het spel zelf mooier maakt: het terrein van Maasgroep 18 en de molens (alleen het achtkant: MOLENS)."""
    if plek.PLEK != 'plas':
        return []
    sys.path.insert(0, os.path.join(plek.WORTEL, 'tools', 'kaart'))
    import maak_stad
    return [maak_stad.site_vlak()]


def main():
    pd = []
    for f in sorted(glob.glob(os.path.join(plek.CACHE, 'panden', '*.pkl'))):
        pd += pickle.load(open(f, 'rb'))
    zien = {}
    for p in pd:
        zien.setdefault(p['identificatie'], p)
    pd = list(zien.values())
    print(len(pd), 'panden in de cache')
    z = zicht.Zicht()
    foto = np.asarray(R.foto(plek.GROND, 1).convert('RGB'), np.float32)
    eigen = eigen_bouw()
    houd = []
    weg = 0
    for p in pd:
        x, zz = plek.naar_spel(p['x'], p['y'])
        d = math.hypot(x, zz)
        top = p['b3_z_max'] - plek.PEIL_NAP
        p['sp'] = (x, zz)
        if p['identificatie'] in EIGEN_PANDEN or any(g.contains(Point(x, zz)) for g in eigen):
            continue
        if max(abs(x), abs(zz)) > plek.GROND - 60.0 and z.speling(x, zz, top) < (-4.0 if d < 2500 else 0.0):
            weg += 1
            continue
        houd.append(p)
    print(weg, 'panden verstopt achter bomen en huizen;', len(houd), 'blijven')
    # tussenmuren: een muur waar direct aan de andere kant een even hoog pand tegenaan staat, zie je nooit
    vorm, hoog, nr = [], [], []
    for i, p in enumerate(houd):
        if p['dicht']:
            for t, r in p['vlakken']:
                if t == 'R' and r:
                    g = Polygon(r[0][:, :2]).buffer(0)
                    if g.area > 0.5:
                        vorm.append(g); hoog.append(r[0][:, 2].min()); nr.append(i)
    boom = STRtree(vorm)
    vakken, muren = {}, 0
    s24 = R.plas_sdf(2400)
    sdf = lambda x, z: float(s24[min(max(int(z + 1200), 0), 2399), min(max(int(x + 1200), 0), 2399)])
    mooi = S.Sier(sdf)
    luxe_n = 0
    telling = {}
    for i, p in enumerate(houd):
        x, zz = p['sp']
        rnd = np.random.default_rng(int(hashlib.md5(str(p['identificatie']).encode()).hexdigest()[:8], 16))
        voet, top = p['b3_z_maaiveld'], p['b3_z_max']
        h = top - voet
        opp = p['b3_opp_grond'] or 60.0
        stijl = kies_stijl(p, h, opp)
        telling[stijl] = telling.get(stijl, 0) + 1
        st = STEEN[STIJL[stijl]]
        # rijtjes hebben dezelfde steen: kies op buurt (40 m) en bouwjaar in plaats van per huis
        buurt = np.random.default_rng([int(p['x'] // 45), int(p['y'] // 45), int(p['oorspronkelijkbouwjaar'] or 0)])
        k = np.array(st[buurt.integers(len(st))], float) * (0.93 + 0.14 * rnd.random())
        plat = p['b3_dak_type'] != 'slanted'
        dakk = np.array([70, 70, 72] if plat else [(118, 62, 46), (74, 70, 70), (132, 74, 52)][buurt.integers(3)], float)
        c, r = int(x + plek.GROND), int(zz + plek.GROND)
        if p['dicht'] and 6 < c < 2393 and 6 < r < 2393:
            m = max(2, int(math.sqrt(opp) / 4))
            f = np.median(foto[max(r - m, 0):r + m + 1, max(c - m, 0):c + m + 1].reshape(-1, 3), 0)
            dakk = 0.45 * dakk + 0.55 * np.clip(f * 0.95, 30, 215)
        laag = p['b3_bouwlagen'] or max(1, round(h / 3.1))
        k1 = [rnd.integers(256), min(255, laag), STIJL[stijl] * 16 + (8 if plat else 0), 255 * (0 if stijl in ('schuur', 'hal') else 1)]
        af = sdf(x, zz) if max(abs(x), abs(zz)) < 1195 else 999.0
        luxe = p['dicht'] and stijl in S.MAAT and opp > 18 and (af < OEVER or af < OEVER_ZICHT and z.speling(x, zz, top - plek.PEIL_NAP) > -1.5)
        if luxe:
            luxe_n += 1
            k = k * 0.72 + k.mean() * 0.28 + 6          # echte baksteen is minder fel
            wit = buurt.random() < 0.75
            jaar = p['oorspronkelijkbouwjaar'] or 1960
            p.update(wit=wit, hout=S.WIT if wit or stijl == 'herenhuis' else (52, 56, 60), luiken=jaar < 1932 and h < 12 and rnd.random() < 0.7, banden=buurt.random() < 0.5,
                     luik=[S.GROEN, (30, 44, 78), (112, 28, 26)][buurt.integers(3)], deurkleur=[S.GROEN, (28, 40, 74), (110, 26, 24), (54, 56, 60)][rnd.integers(4)],
                     balkon=h > 8.5 and stijl in ('wederopbouw', 'nieuwbouw', 'modern', 'toren'))
            k1[3] = 0
            for (bx, bz), e in BIJZONDER:
                if math.hypot(x - bx, zz - bz) < 3.0:
                    p.update(e)
                    k = np.array(e['steen'], float)
                    dakk = np.array(e['dakpan'], float)
        bezet = lambda q, zq, i=i: any(hoog[j] > zq for j in boom.query(Point(q[:2]), predicate='intersects'))
        dakvl = []
        if p['dicht']:
            sl = (math.floor(x / VAK), math.floor(zz / VAK), 0)
        else:
            sl = (math.floor(x / 3000.0), math.floor(zz / 3000.0), 1)
        b = vakken.setdefault(sl, Bak())
        nok = None
        for t, rs in p['vlakken']:
            if not rs:
                continue
            mol = [m for m in MOLENS if math.hypot(x - m[0], zz - m[1]) < 16 and p['b3_z_max'] - voet > 14]
            if mol:
                q = rs[0]
                if t == 'W' and q[:, 2].min() > voet + mol[0][2] - 1.0 or t == 'R' and q[:, 2].max() > voet + mol[0][2] + 0.6:
                    continue
                rs = [np.column_stack([r[:, :2], np.minimum(r[:, 2], voet + mol[0][2])]) for r in rs]
            n, a = normaal(rs[0])
            if n is None or a < 0.15:
                continue
            if t == 'W' and abs(n[2]) < 0.35:
                q = rs[0]
                if p['dicht']:
                    m = q.mean(0) + n * 0.35
                    if any(nr[j] != i and hoog[j] > q[:, 2].max() - 0.6 for j in boom.query(Point(m[:2]), predicate='intersects')):
                        muren += 1
                        continue
                tg = np.cross([0, 0, 1.0], n)
                tg /= np.linalg.norm(tg)
                u = q @ tg
                br = u.max() - u.min()
                bov = q[q[:, 2] > voet + 0.5 * (q[:, 2].max() - voet)]
                goot = bov[:, 2].min() - voet if len(bov) else h
                if br < 0.3:                       # splinters in het model
                    continue
                o, l = q[:, 2].min(), np.ptp(q[:, 2])
                if p['dicht'] and o > voet + 2.6 and 0.9 < l < 2.4 and br > 1.0 and not plat and (k1[3] or luxe):      # dakkapel: eigen raam en lichte bekleding
                    if luxe:
                        mooi.gevel(rs, n, p, stijl, voet, rnd, bezet, False, True)
                    b.vlak(rs, n, lambda a_, t_, u0=u.min(), tg=tg, o=o: np.column_stack([a_ @ tg - u0, a_[:, 2] - o]), [br, l],
                           [*(np.array([188, 186, 178.0]) if k1[0] % 3 else np.array([92, 94, 96.0])), 0], [*k1[:3], 0 if luxe else 128])
                    continue
                if luxe:
                    m = q.mean(0)
                    gx, gz = m[0] - plek.OORSPRONG[0], plek.OORSPRONG[1] - m[1]
                    mooi.gevel(rs, n, p, stijl, voet, rnd, bezet, sdf(gx + n[0] * 12, gz - n[1] * 12) < sdf(gx, gz) - 5.0)
                if p.get('delen') and q[:, 2].max() > voet + 2.7:      # bovenste deel van de gevel in geschilderde houten delen
                    uz = np.column_stack([u, q[:, 2]])
                    knip = Polygon(uz).buffer(0)
                    for onder_, stuk in ((True, box(-1e7, -99, 1e7, voet + 2.5)), (False, box(-1e7, voet + 2.5, 1e7, 999))):
                        for g in getattr(knip.intersection(stuk), 'geoms', [knip.intersection(stuk)]):
                            if g.geom_type != 'Polygon' or g.area < 0.1:
                                continue
                            w = np.array(g.exterior.coords)[:-1]
                            r3 = q[0] + np.outer(w[:, 0] - u[0], tg)
                            r3[:, 2] = w[:, 1]
                            if normaal(r3)[0] @ n < 0:
                                r3 = r3[::-1]
                            b.vlak([r3], n, lambda a_, t_, u0=u.min(), tg=tg: np.column_stack([a_ @ tg - u0, a_[:, 2] - voet]), [br, 0.0],
                                   [*(k if onder_ else np.array(p['delen'], float)), 0], k1 if onder_ else [k1[0], k1[1], STIJL['schuur'] * 16, 0])
                    continue
                b.vlak(rs, n, lambda a_, t_, u0=u.min(), tg=tg: np.column_stack([a_ @ tg - u0, a_[:, 2] - voet]), [br, max(goot, 0.0)], [*k, 0], k1)
            else:
                if n[2] < 0 and t == 'R':
                    rs, n = [q[::-1] for q in rs], -n
                schuin = n[2] < 0.985
                if luxe and t == 'R':
                    dakvl.append((n, rs[0]))
                b.vlak(rs, n, (lambda a_, t_, n=n: np.column_stack([a_ @ t_, a_ @ np.cross(n, t_)])) if schuin else
                       (lambda a_, t_: a_[:, :2] - [p['x'], p['y']]), [1.0 if schuin else 0.0, h], [*dakk, 255], k1)
                if schuin and t == 'R' and p['dicht']:
                    q = rs[0]
                    hi = q[q[:, 2] > q[:, 2].max() - 0.15]
                    if nok is None or q[:, 2].max() > nok[0][2]:
                        nok = (hi[0], hi[-1])
        # schoorsteen op de nok van huizen met een pannendak
        if nok is not None and stijl in ('herenhuis', 'wederopbouw', 'nieuwbouw') and opp > 35 and rnd.random() < 0.8 and max(abs(x), abs(zz)) < plek.GROND:
            e, f = nok
            m = e + (f - e) * (0.12 if rnd.random() < 0.6 else 0.88)
            as_ = (f - e)[:2] / max(np.linalg.norm((f - e)[:2]), 1e-6) if np.linalg.norm((f - e)[:2]) > 0.3 else np.array([1.0, 0])
            dw = np.array([-as_[1], as_[0]])
            l, w = 0.45, 0.3
            hk = [m[:2] + as_ * l * sx + dw * w * sy for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            o, bv = m[2] - 0.9, m[2] + 0.95
            for j in range(4):
                g, g2 = hk[j], hk[(j + 1) % 4]
                q = np.array([[*g, o], [*g2, o], [*g2, bv], [*g, bv]])
                b.vlak([q], normaal(q)[0], lambda a_, t_: np.column_stack([a_ @ t_ % 50, a_[:, 2] - voet]), [0.0, 0.0], [*(k * 0.85), 0], k1)
            if luxe:
                mooi.schoorsteen(m, as_, l, w, bv)
            q = np.array([[*g, bv] for g in hk])
            b.vlak([q], np.array([0, 0, 1.0]), lambda a_, t_: a_[:, :2] * 0, [0.0, h], [52, 50, 50, 255], k1)
        if luxe:
            mooi.dak(p, dakvl, stijl, dakk, bezet)
    print(telling, 'tussenmuren weg:', muren, '; aan het water extra mooi:', luxe_n)
    if plek.PLEK == 'plas':
        mooi.terras_de_tuin()
    mooi.schrijf()
    delen = []
    for (i, j, ver), b in sorted(vakken.items()):
        s = 3000.0 if ver else VAK
        delen.append(b.deel((i + 0.5) * s, (j + 0.5) * s, ver))
    n = pak.schrijf(os.path.join(plek.UIT, 'gebouwen.bin'), dict(bron='3D BAG (3dbag.nl), CC BY 4.0', panden=len(houd)), delen)
    print(len(delen), 'vakken', sum(len(d['pos']) for d in delen) // 1000, 'k punten', sum(len(d['idx']) for d in delen) // 3000, 'k driehoeken', n // 1024, 'kB')
    ver = sorted(((p['b3_z_max'] - p['b3_z_maaiveld'], p) for p in houd if not p['dicht']), key=lambda t: -t[0])[:12]
    for h, p in ver:
        print('  %.0f m hoog, x %.0f z %.0f, %s, %s' % (h, *p['sp'], p['oorspronkelijkbouwjaar'], p['identificatie']))
    pickle.dump([(p['sp'], [r[0][:, :2] for t, r in p['vlakken'] if t == 'R' and r]) for p in houd if p['dicht']], open(os.path.join(plek.CACHE, 'daken.pkl'), 'wb'))


if __name__ == '__main__':
    main()
