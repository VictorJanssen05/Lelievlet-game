#!/usr/bin/env python3
"""Bouwt de lelieschouw uit het Rhino-model tools/bron/lelieschouw.3dm.xz (van Casper):

  data/lelieschouw.json      het bootmodel: spanten en rompvolume voor de fysica, en alle zichtbare onderdelen
  data/schouw_physics.json   de getallen voor het rekenmodel (zelfde velden als vlet_physics.json)

De rekenregels zijn die van de vlet (scripts/core/boat_physics.gd); hier worden alleen de eigen maten van de schouw
gemeten: rompvorm, waterlijn, nat oppervlak, gewichten uit volumes, zijzwaarden per stand, roer en tuig. Wat niet in
het model zit (zeilen, voorstag, doften, vlonders) is afgeleid uit Caspers foto's; dat staat erbij als schatting.

Gebruik:  python3 tools/build_schouw_3dm.py   (rhino3dm, numpy en fast-simplification)
Niet met de hand aanpassen: dit script opnieuw draaien.
"""
import base64, json, math, os, struct

import numpy as np

import build_vlet_3dm as V
from build_vlet_3dm import RED, YEL, BEIGE, WOOD, METAL, ROPE, BLACK, WIRE, THWART, FLOOR, SHEET

SRC = os.path.join(V.ROOT, 'tools', 'bron', 'lelieschouw.3dm.xz')
OUT = os.path.join(V.ROOT, 'data', 'lelieschouw.json')
OUT_FYS = os.path.join(V.ROOT, 'data', 'schouw_physics.json')

# Model: mm, X dwars, Y langs de boot (boeg bij -Y, mast bij Y = 0), Z omhoog, Z = 0 ongeveer de waterlijn.
MIDDEN_Y = 1116.0                 # halverwege voor- en achterspiegel: de oorsprong van de boot in het spel
X_OFF, Y_OFF = 2.85, 0.291        # assen van het rekenmodel (vlet_physics.json): x vanaf de spiegel, z vanaf de basislijn


def to_game(p):
    p = np.asarray(p, dtype=np.float64)
    return np.stack([(MIDDEN_Y - p[..., 1]) / 1000.0, p[..., 2] / 1000.0, -p[..., 0] / 1000.0], -1)


def dir_to_game(n):
    n = np.asarray(n, dtype=np.float64)
    return np.stack([-n[..., 1], n[..., 2], -n[..., 0]], -1)


def naar_mm(g):
    """game (m) -> model (mm)"""
    g = np.asarray(g, dtype=np.float64)
    return np.stack([-g[..., 2] * 1000.0, MIDDEN_Y - g[..., 0] * 1000.0, g[..., 1] * 1000.0], -1)


V.to_game = to_game
V.dir_to_game = dir_to_game

ROMP = 54
RAILS = list(range(42, 54))
MAST, MASTTOP, MASTBESLAG = [4], [6], [2, 3, 5]
GIEK, GIEK_BESLAG = [8], [9, 10, 11, 12, 13, 14]
GAFFEL, GAFFEL_BESLAG = [28], [29, 30, 31, 32]
BOEGSPRIET, BOEGSPRIET_BESLAG = [60], [55, 58, 59]
ROERBLAD, HELMSTOK, ROERKOP = 61, 62, [63, 64]
ZWAARD = [18, 26, 27]             # rand, blad en versterking bij de bout (de kant met X < 0 = stuurboord)
BLAD = 26
ZWAARD_BESLAG = [17, 19, 20, 21, 24, 25, 68, 69, 70, 71]
ZWAARD_BOUT = (493.0, 639.0)      # draaipunt (Y, Z)
HOUT, STAAL = 560.0, 7850.0       # kg/m3 (lariks/grenen, staal)
WL = 0.0                          # waterlijn van het model


# ---------------------------------------------------------------- vlakken van de romp
def romp_vlakken(path):
    """De negen platen van de romp los van elkaar: [(hoekpunten, driehoeken)]."""
    import lzma, tempfile
    import rhino3dm as r3
    with tempfile.NamedTemporaryFile(suffix='.3dm') as tmp:
        with lzma.open(path) as fh:
            tmp.write(fh.read())
        tmp.flush()
        model = r3.File3dm.Read(tmp.name)
    uit = []
    for fc in list(model.Objects)[ROMP].Geometry.Faces:
        ms = fc.GetMesh(r3.MeshType.Any)
        v = np.array([[p.X, p.Y, p.Z] for p in ms.Vertices])
        f = []
        for k in range(len(ms.Faces)):
            a, b, c, d = ms.Faces[k]
            f.append((a, b, c))
            if c != d:
                f.append((a, c, d))
        uit.append((v, np.array(f)))
    return uit


BODEM, ZIJ, BOEISEL = [0, 1, 2], [5], [6, 8]      # plaatnummers; van zij en boeisel de kant met X > 0


def snijlijn(vlakken, ids, y):
    """Punten (X, Z) waar de platen het vlak Y = y snijden."""
    uit = []
    for i in ids:
        v, f = vlakken[i]
        t = v[f]
        d = t[:, :, 1] - y
        for a, b in ((0, 1), (1, 2), (2, 0)):
            m = d[:, a] * d[:, b] <= 0
            m &= np.abs(d[:, a] - d[:, b]) > 1e-9
            u = d[m, a] / (d[m, a] - d[m, b])
            p = t[m, a] + (t[m, b] - t[m, a]) * u[:, None]
            uit.append(p[:, [0, 2]])
    return np.concatenate(uit) if uit else np.zeros((0, 2))


def spant(vl, y):
    """Halve doorsnede op Y = y: boord, knik, kim, kiel als (halve breedte, hoogte) in mm."""
    b = snijlijn(vl, BODEM, y)
    z = snijlijn(vl, ZIJ, y)
    s = snijlijn(vl, BOEISEL, y)
    kiel = b[:, 1].min()
    kim = b[np.argmax(b[:, 0] + 0.001 * b[:, 1])]
    if len(z):
        zz = z[np.argmin(z[:, 1])]
        kim = zz if zz[0] > 50 else kim
    boord = s[np.argmax(s[:, 1])]
    knik = s[np.argmin(s[:, 1])] if len(s) else z[np.argmax(z[:, 1])]
    return np.array([boord, knik, kim, [0.0, kiel]])


# ---------------------------------------------------------------- meten
def volume(objs, ids):
    """Volume (m3) en zwaartepunt (game) van gesloten lichamen."""
    vs, ms = 0.0, np.zeros(3)
    for i in ids:
        v, _, f = objs[i]
        t = to_game(v)[f]
        o = t.mean((0, 1))
        w = np.einsum('ij,ij->i', t[:, 0] - o, np.cross(t[:, 1] - o, t[:, 2] - o)) / 6.0
        c = o + (t - o).sum(1) / 4.0
        vol = w.sum()
        vs += abs(vol)
        ms += np.sign(vol) * (c * w[:, None]).sum(0)
    return vs, ms / max(vs, 1e-12)


def omtrek_raster(v, f, stap=0.005):
    """Zijaanzicht (x, y) van een plaat als raster van punten binnen de omtrek."""
    p = to_game(v)[:, :2]
    lo, hi = p.min(0), p.max(0)
    nx, ny = (np.ceil((hi - lo) / stap)).astype(int) + 1
    vol = np.zeros((nx, ny), bool)
    for t in p[f]:
        a, b, c = t
        d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(d) < 1e-12:
            continue
        i0, i1 = np.floor((t[:, 0].min() - lo[0]) / stap).astype(int), np.ceil((t[:, 0].max() - lo[0]) / stap).astype(int)
        j0, j1 = np.floor((t[:, 1].min() - lo[1]) / stap).astype(int), np.ceil((t[:, 1].max() - lo[1]) / stap).astype(int)
        gx, gy = np.meshgrid(np.arange(i0, i1 + 1), np.arange(j0, j1 + 1), indexing='ij')
        px, py = lo[0] + gx * stap - a[0], lo[1] + gy * stap - a[1]
        u = (px * (c[1] - a[1]) - py * (c[0] - a[0])) / d
        w = ((b[0] - a[0]) * py - (b[1] - a[1]) * px) / d
        m = (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6)
        vol[np.clip(gx[m], 0, nx - 1), np.clip(gy[m], 0, ny - 1)] = True
    ij = np.argwhere(vol)
    return lo + ij * stap, stap * stap


def clip(poly, h):
    """Deel van een veelhoek (z, y) onder y = h."""
    uit = []
    for k in range(len(poly)):
        a, b = poly[k], poly[(k + 1) % len(poly)]
        if a[1] <= h:
            uit.append(a)
        if (a[1] <= h) != (b[1] <= h):
            t = (h - a[1]) / (b[1] - a[1])
            uit.append(a + (b - a) * t)
    return np.array(uit)


def opp_zwp(p):
    if len(p) < 3:
        return 0.0, np.zeros(2)
    q = np.roll(p, -1, 0)
    c = p[:, 0] * q[:, 1] - q[:, 0] * p[:, 1]
    a = c.sum() / 2.0
    if abs(a) < 1e-12:
        return 0.0, np.zeros(2)
    return abs(a), ((p + q) * c[:, None]).sum(0) / (6.0 * a)


class Drijven:
    """Hydrostatica uit fijne spanten (stap 40 mm)."""

    def __init__(self, vl):
        self.y = np.arange(-1866.0, 4146.0, 40.0)
        self.x = (MIDDEN_Y - self.y) / 1000.0
        self.dx = 0.04
        self.half = [spant(vl, y) / 1000.0 for y in self.y]
        self.poly = [np.r_[s, (s * [-1, 1])[:3][::-1]] for s in self.half]

    def onder(self, h, hoek=0.0):
        """Volume, drukkingspunt (x, z, y) in gedraaide assen, waterlijnoppervlak, lwl, bwl, zij-oppervlak, nat oppervlak."""
        c, s = math.cos(hoek), math.sin(hoek)
        rot = np.array([[c, -s], [s, c]])
        vol, mom, awp, zij, nat, xs, br = 0.0, np.zeros(3), 0.0, 0.0, 0.0, [], []
        for x, p in zip(self.x, self.poly):
            q = clip(p @ rot.T, h)
            a, g = opp_zwp(q)
            if a <= 0:
                continue
            vol += a * self.dx
            mom += np.array([x, g[0], g[1]]) * a * self.dx
            w = q[np.abs(q[:, 1] - h) < 1e-9]
            b = np.ptp(w[:, 0]) if len(w) > 1 else 0.0
            awp += b * self.dx
            zij += (h - q[:, 1].min()) * self.dx
            r = np.linalg.norm(np.roll(q, -1, 0) - q, axis=1).sum() - b
            nat += r * self.dx
            xs.append(x); br.append(b)
        return dict(vol=vol, cb=mom / max(vol, 1e-9), awp=awp, lwl=(max(xs) - min(xs) + self.dx) if xs else 0.0, bwl=max(br, default=0.0),
                    zij=zij, nat=nat, x=np.array(xs), b=np.array(br))

    def waterlijn(self, massa, hoek=0.0):
        lo, hi = -1.5, 1.5
        for _ in range(40):
            m = 0.5 * (lo + hi)
            lo, hi = (m, hi) if self.onder(m, hoek)['vol'] < massa / 1000.0 else (lo, m)
        return 0.5 * (lo + hi)


# ---------------------------------------------------------------- vormen die niet in het model zitten
def prisma(rand, z0, z1):
    """Plank: omtrek (X, Y) in mm (tegen de klok in), van z0 tot z1."""
    rand = np.asarray(rand, dtype=float)
    if ((np.roll(rand[:, 0], -1) - rand[:, 0]) * (np.roll(rand[:, 1], -1) + rand[:, 1])).sum() > 0:
        rand = rand[::-1]
    n = len(rand)
    v, f = [], []
    for z, om in ((z1, False), (z0, True)):
        b = len(v)
        v += [[p[0], p[1], z] for p in rand]
        for k in range(1, n - 1):
            f.append((b, b + k + 1, b + k) if om else (b, b + k, b + k + 1))
    for k in range(n):
        a, c = rand[k], rand[(k + 1) % n]
        b = len(v)
        v += [[a[0], a[1], z0], [c[0], c[1], z0], [c[0], c[1], z1], [a[0], a[1], z1]]
        f += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
    v, f = np.array(v, float), np.array(f)
    return v, V.vertex_normals(v, f), f


def buis(p0, p1, r, n=8):
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    ax = (p1 - p0) / np.linalg.norm(p1 - p0)
    a = np.cross(ax, [1.0, 0, 0] if abs(ax[0]) < 0.9 else [0, 1.0, 0])
    a /= np.linalg.norm(a)
    b = np.cross(ax, a)
    v, nn, f = [], [], []
    for k in range(n):
        d = a * math.cos(2 * math.pi * k / n) + b * math.sin(2 * math.pi * k / n)
        v += [p0 + d * r, p1 + d * r]; nn += [d, d]
        i, j = 2 * k, 2 * ((k + 1) % n)
        f += [(i, j, j + 1), (i, j + 1, i + 1)]
    return np.array(v), np.array(nn), np.array(f)


def lint(punten, normalen, breed):
    """Geschilderde streep: lijn van punten op de romp, met de normaal van de plaat."""
    p, nn = np.asarray(punten, float), np.asarray(normalen, float)
    d = np.gradient(p, axis=0)
    zij = np.cross(nn, d)
    zij /= np.linalg.norm(zij, axis=1, keepdims=True)
    a, b = p + zij * breed / 2 + nn * 3.0, p - zij * breed / 2 + nn * 3.0
    v = np.empty((2 * len(p), 3)); v[0::2] = a; v[1::2] = b
    f = []
    for k in range(len(p) - 1):
        f += [(2 * k, 2 * k + 1, 2 * k + 3), (2 * k, 2 * k + 3, 2 * k + 2)]
    f = np.array(f)
    t = v[f]
    if (np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * nn[np.minimum(f[:, 0] // 2, len(nn) - 1)]).sum() < 0:
        f = f[:, ::-1]
    return v, np.repeat(nn, 2, 0), f


def naar_buiten(v, f):
    """Draai de plaat zo dat hij van de boot af wijst."""
    t = v[f]
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    c = t.mean(1)
    binnen = np.c_[np.zeros(len(c)), np.clip(c[:, 1], -900.0, 3200.0), np.full(len(c), 330.0)]
    return f if (n * (c - binnen)).sum() > 0 else f[:, ::-1]


VLOER_Z = -215.0          # bovenkant vlonders (mm): 8 cm boven het vlak (schatting)
BANKEN = [                # doften en dekjes (schatting naar de foto's): (y0, y1, bovenkant, wat)
    (-1560.0, -900.0, 400.0, BEIGE),      # voorplecht
    (-90.0, 170.0, 380.0, THWART),        # mastbank
    (1480.0, 1740.0, 360.0, THWART),      # middendoft
    (2750.0, 3080.0, 380.0, THWART),      # doft van de stuurman
    (3500.0, 3960.0, 380.0, BEIGE),       # achterplechtje
]


def breedte_op(vl, y, z):
    """Halve breedte van de binnenkant op (y, z)."""
    s = spant(vl, y)
    pts = s[::-1]
    return float(np.interp(z, pts[1:, 1], pts[1:, 0])) - 12.0


def bouw(objs, vl):
    parts = {n: V.Part(n) for n in ['hull', 'vhull', 'vhull_lo', 'vfit', 'vmast', 'vboom', 'vgaff', 'vrudder', 'vboard_sb', 'vboard_bb', 'vspriet', 'vrand']}
    xf, meta = {}, {}

    # romp: buitenhuid rood, een binnenhuid 6 mm ernaast beige; 'hull' = alleen de buitenhuid, voor het rompvolume
    for v, f in vl:
        f = naar_buiten(v, f)
        n = V.vertex_normals(v, f)
        parts['hull'].add(v, n, f, RED)
        for nm in ('vhull', 'vhull_lo'):
            parts[nm].add(v, n, f, RED)
            parts[nm].add(v - n * 6.0, -n, f[:, ::-1], BEIGE)

    def beide(v, n, f, col, *namen):
        for nm in namen:
            parts[nm].add(v, n, f, col)

    for i in RAILS:      # ronde buizen met heel veel driehoeken: een kwart is genoeg
        beide(*V.simplify(*objs[i], 0.25), BEIGE, 'vrand', 'vhull_lo')
    # vlonders: planken van 160 mm over de vlakke bodem
    for k in range(-4, 4):
        x0, x1 = k * 160.0 + 4.0, (k + 1) * 160.0 - 4.0
        ys = np.arange(-1150.0, 3300.0, 50.0)
        past = [y for y in ys if breedte_op(vl, y, max(VLOER_Z, spant(vl, y)[3, 1] + 45.0)) > max(abs(x0), abs(x1)) + 5 and spant(vl, y)[3, 1] < VLOER_Z - 35.0]
        if past:
            beide(*prisma([[x0, past[0]], [x1, past[0]], [x1, past[-1]], [x0, past[-1]]], VLOER_Z - 22.0, VLOER_Z), FLOOR, 'vfit', 'vhull_lo')
    for y0, y1, z, wat in BANKEN:
        ys = np.linspace(y0, y1, 7)
        b = [breedte_op(vl, y, z - 15.0) for y in ys]
        rand = [[w, y] for w, y in zip(b, ys)] + [[-w, y] for w, y in zip(b[::-1], ys[::-1])]
        beide(*prisma(rand, z - 32.0, z), wat, 'vfit', 'vhull_lo')

    # gele biezen op het boeisel, zoals op de foto's: per kant een vak voor en een vak achter het zijzwaard
    def boeisel(y, t):
        s = spant(vl, y)
        return np.array([s[1, 0] + (s[0, 0] - s[1, 0]) * t, y, s[1, 1] + (s[0, 1] - s[1, 1]) * t])

    def normaal(y, t):
        a = boeisel(y + 10, t) - boeisel(y - 10, t); b = boeisel(y, 0.9) - boeisel(y, 0.1)
        n = np.cross(a, b); n /= np.linalg.norm(n)
        return n if n[0] > 0 else -n

    biezen = []
    for y0, y1 in ((-1250.0, 330.0), (2050.0, 3960.0)):
        ys = np.arange(y0, y1 + 1, 45.0)
        om = [(y, 0.80) for y in ys] + [(y1, t) for t in np.linspace(0.75, 0.25, 4)] + [(y, 0.20) for y in ys[::-1]] + [(y0, t) for t in np.linspace(0.25, 0.75, 4)] + [(y0, 0.80)]
        v, n, f = lint([boeisel(y, t) for y, t in om], [normaal(y, t) for y, t in om], 15.0)
        biezen.append((v, n, f))
    for v, n, f in biezen:
        m = np.array([-1.0, 1.0, 1.0])
        beide(v, n, f, YEL, 'vfit', 'vhull_lo')
        beide(v * m, n * m, f[:, ::-1], YEL, 'vfit', 'vhull_lo')
    # plek van naam en nummer (game): midden van het vak, normaal en richting langs de boot
    meta['teksten'] = {k: {'p': [round(float(q), 4) for q in to_game(boeisel(y, 0.5) + normaal(y, 0.5) * 5.0)],
                           'n': [round(float(q), 4) for q in dir_to_game(normaal(y, 0.5))]} for k, y in (('voor', -460.0), ('achter', 3000.0))}

    # boegspriet, zijzwaardbouten
    for i in BOEGSPRIET:
        beide(*objs[i], WOOD, 'vspriet', 'vhull_lo')
    for i in BOEGSPRIET_BESLAG + ZWAARD_BESLAG:
        if i in objs:
            parts['vspriet' if i in BOEGSPRIET_BESLAG else 'vfit'].add(*V.detail(*objs[i]), METAL)
    # voorstag: van de ogen op de boegspriet naar de mastring onder de zwarte top (schatting, zit niet in het model)
    nok = objs[58][0].mean(0) * [0, 1, 0] + [0, 0, 655.0]
    hommer = np.array([0.0, -62.0, 6290.0])
    parts['vmast'].add(*buis(nok, hommer, 3.5), WIRE)
    meta['voorstag'] = [to_game(nok).round(4).tolist(), to_game(hommer).round(4).tolist()]

    # mast: blank hout met een zwarte top boven de hommer
    v, n, f = objs[MAST[0]]
    parts['vmast'].add_split(v, n, f, np.where(v[f][:, :, 2].mean(1) > 6300.0, BLACK, WOOD).astype(np.uint8))
    for i in MASTTOP + MASTBESLAG:
        parts['vmast'].add(*V.detail(*objs[i]), METAL)
    mv = np.concatenate([objs[i][0] for i in MAST + MASTTOP])
    meta['mastTop'] = float(mv[:, 2].max() / 1000.0)
    mast_x = MIDDEN_Y / 1000.0

    # giek: lokaal t.o.v. mast en giekas
    boom_y = float(np.median(objs[GIEK[0]][0][:, 2]) / 1000.0)
    xf['vboom'] = ('shift', np.array([mast_x, boom_y, 0.0]))
    parts['vboom'].add(*objs[GIEK[0]], WOOD)
    for i in GIEK_BESLAG:
        if i in objs:
            parts['vboom'].add(*V.detail(*objs[i]), METAL)
    meta['boomY'] = boom_y

    # kromme gaffel: as = koorde van de klauw (bij de mast) naar de piek
    g = to_game(objs[GAFFEL[0]][0])
    achter = mast_x - g[:, 0]
    vak = np.arange(0.0, achter.max(), 0.04)
    hart = np.array([[mast_x - a - 0.02, 0.5 * (g[(achter >= a) & (achter < a + 0.04)][:, 1].min() + g[(achter >= a) & (achter < a + 0.04)][:, 1].max())]
                     for a in vak if ((achter >= a) & (achter < a + 0.04)).any()])
    hart[-1, 1] = hart[-2, 1] + (hart[-2, 1] - hart[-3, 1])
    klauw = np.array([mast_x, float(np.interp(0.0, mast_x - hart[:, 0], hart[:, 1]))])
    piek = np.array([mast_x - achter.max(), hart[-1, 1]])
    ax = (piek - klauw) / np.linalg.norm(piek - klauw)
    nrm = np.array([-ax[1], ax[0]]) * -1.0
    if nrm[1] < 0:
        nrm = -nrm
    elev = float(np.arctan2(ax[1], -ax[0]))
    xf['vgaff'] = ('gaff', klauw, ax, nrm)
    for i in GAFFEL:
        parts['vgaff'].add(*objs[i], WOOD)
    for i in GAFFEL_BESLAG:
        parts['vgaff'].add(*V.detail(*objs[i]), METAL)
    langs, dwars = (hart - klauw) @ ax, (hart - klauw) @ nrm
    lengte = float(np.linalg.norm(piek - klauw))
    meta['gaffElev'] = elev
    kromming = [[round(u, 3), round(float(np.interp(u * lengte, langs, dwars)), 4)] for u in np.linspace(0, 1, 11)]

    # roer en zijzwaarden
    parts['vrudder'].add(*objs[ROERBLAD], WOOD)
    parts['vrudder'].add(*objs[HELMSTOK], WOOD)
    for i in ROERKOP:
        parts['vrudder'].add(*objs[i], METAL)
    for i in ZWAARD:
        kant = 'vboard_sb' if objs[i][0][:, 0].mean() < 0 else 'vboard_bb'
        parts[kant].add(*V.detail(*objs[i]), WOOD if i == BLAD else METAL)
    m = np.array([-1.0, 1.0, 1.0])
    ander = 'vboard_bb' if parts['vboard_sb'].n else 'vboard_sb'
    for i in ZWAARD:
        v, n, f = V.detail(*objs[i])
        parts[ander].add(v * m, n * m, f[:, ::-1], WOOD if i == BLAD else METAL)

    def anker(frame, mm):
        q = to_game(np.asarray(mm, float))
        if frame == 'boom':
            q = q - np.array([mast_x, boom_y, 0.0])
        elif frame == 'gaff':
            d = q[:2] - klauw
            q = np.array([d @ nrm, d @ ax, q[2]])
        return [frame, [round(float(k), 4) for k in q]]

    meta['ropes'] = [
        {'r': 0.004, 'soort': 'schoot', 'a': anker('hull', [12, 2915, 385]), 'b': anker('boom', [6, 2900, 940])},
        {'r': 0.004, 'soort': 'schoot', 'a': anker('hull', [-12, 2925, 385]), 'b': anker('boom', [-6, 2912, 940])},
        {'r': 0.004, 'soort': 'val', 'a': anker('hull', [2, 75, 6790]), 'b': anker('gaff', [0, 847, 6500])},     # piekeval
        {'r': 0.004, 'soort': 'val', 'a': anker('hull', [-2, 90, 6290]), 'b': anker('gaff', [0, 95, 6040])},     # klauwval
        {'r': 0.003, 'soort': 'val', 'a': anker('hull', [0, 60, 7050]), 'b': anker('boom', [0, 3840, 1000])},    # kraanlijn
    ]
    meta['antifoulY'] = 0.012
    meta['mastX'] = mast_x
    meta['mastFoot'] = float(objs[MAST[0]][0][:, 2].min() / 1000.0)
    meta['mastLen'] = meta['mastTop'] - meta['mastFoot']
    meta['gaffLen'] = lengte
    meta['boomLen'] = float(objs[GIEK[0]][0][:, 1].max() / 1000.0)
    meta['stem'] = to_game(nok).round(4).tolist()
    # roeras: langs de voorkant van het roer, evenwijdig aan de achterspiegel
    meta['hinge'] = [to_game([0, 3995.0, 0.0]).round(4).tolist(), to_game([0, 4180.0, 572.0]).round(4).tolist()]
    meta['pivot'] = to_game([0, ZWAARD_BOUT[0], ZWAARD_BOUT[1]]).round(4).tolist()
    meta['zwaarden'] = [{'deel': 'vboard_sb', 'z': 1.02}, {'deel': 'vboard_bb', 'z': -1.02}]
    return parts, xf, meta, dict(klauw=klauw, piek=piek, elev=elev, lengte=lengte, kromming=kromming, boom_y=boom_y, mast_x=mast_x)


SPANT_Y = [4138.0, 3986.0, 3500.0, 2900.0, 2200.0, 1400.0, 600.0, -200.0, -800.0, -1100.0, -1350.0, -1589.0, -1862.0]
ZWAARD_NEER = 68.0        # graden onder horizontaal bij neergelaten zijzwaard (schatting naar de foto's)
ZWAARD_OP = 4.0


def fysica(objs, vl, meta, tuig, dr):
    """De getallen voor BoatPhysics. Verhoudingen die bij de rekenregels horen (profielen, golftabel, spectrum) komen uit
    vlet_physics.json; alles wat van de vorm en het gewicht afhangt wordt hier gemeten."""
    vlet = json.load(open(os.path.join(V.ROOT, 'data', 'vlet_physics.json')))
    r = lambda x, n=4: round(float(x), n)
    # --- gewichten: hout en rondhout uit volume x dichtheid; het casco is de rest van de 800 kg
    los = {'mast': (MAST + MASTTOP, HOUT), 'giek': (GIEK, HOUT), 'gaffel': (GAFFEL, HOUT), 'boegspriet': (BOEGSPRIET, HOUT)}
    kg, mom, delen = 0.0, np.zeros(3), []
    for nm, (ids, rho) in los.items():
        vol, c = volume(objs, ids)
        kg += vol * rho; mom += c * vol * rho; delen.append((vol * rho, c))
        print('  %-10s %5.1f kg' % (nm, vol * rho))
    vol_z, c_z = volume(objs, [BLAD])
    for k in (-1, 1):
        c = np.array([c_z[0], c_z[1], 1.02 * k])
        kg += vol_z * 700.0; mom += c * vol_z * 700.0; delen.append((vol_z * 700.0, c))
    print('  zijzwaard  %5.1f kg per stuk' % (vol_z * 700.0))
    vol_r, c_r = volume(objs, [ROERBLAD, HELMSTOK] + ROERKOP)
    doek = np.array([0.0, 3.2, 0.0])
    for m_, c in ((vol_r * 700.0, c_r), (16.0, doek)):      # roer; zeilen, vallen, schoten en beslag
        kg += m_; mom += c * m_; delen.append((m_, c))
    tuig_kg, tuig_c = kg, mom / kg
    casco_kg = 800.0 - tuig_kg
    # casco: plaat van gelijke dikte + rand + vlonders en doften
    pts, w = [], []
    for v, f in vl:
        t = to_game(v)[f]
        pts.append(t.mean(1)); w.append(0.5 * np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1))
    huid = np.concatenate(w).sum()
    for x in np.linspace(-2.9, 2.9, 60):      # dolboord: 9 kg/m boot
        s = spant(vl, MIDDEN_Y - x * 1000.0) / 1000.0
        for k in (-1, 1):
            pts.append(np.array([[x, s[0, 1], s[0, 0] * k]])); w.append(np.array([5.8 / 60 * 4.5 / 32.0]))
    for y0, y1, z, _ in BANKEN:
        for k in (-0.4, 0.4):
            pts.append(np.array([[(MIDDEN_Y - (y0 + y1) / 2) / 1000.0, z / 1000.0, k]])); w.append(np.array([0.35]))
    for x in np.linspace(-2.0, 2.2, 20):
        for k in (-0.35, 0.35):
            pts.append(np.array([[x, VLOER_Z / 1000.0 - 0.03, k]])); w.append(np.array([0.08]))
    pts, w = np.concatenate(pts), np.concatenate(w)
    casco_c = (pts * w[:, None]).sum(0) / w.sum()
    def straal2(p, m, c):
        d = p - c
        return [float((m * (d[:, 1] ** 2 + d[:, 2] ** 2)).sum() / m.sum()), float((m * (d[:, 0] ** 2 + d[:, 2] ** 2)).sum() / m.sum()),
                float((m * (d[:, 0] ** 2 + d[:, 1] ** 2)).sum() / m.sum())]
    k_casco = straal2(pts, w, casco_c)
    k_tuig = straal2(np.array([c for _, c in delen]), np.array([m_ for m_, _ in delen]), tuig_c)
    k_tuig[0] += 1.2; k_tuig[2] += 1.2        # de lengte van de mast zelf (staaf van 7,3 m, ca. een derde van het tuig)
    print('  tuig %.0f kg, casco %.0f kg (huid %.1f m2), zwaartepunt casco %s tuig %s' % (tuig_kg, casco_kg, huid, casco_c.round(2), tuig_c.round(2)))

    # --- hydrostatica
    tabel, hoeken = [], [0, 5, 10, 15, 20, 25, 30, 35, 40, 45, 50, 55, 60]
    kn, onder = [], []
    massas = [800, 950, 1100, 1250, 1400]
    kiel = float(min(s[3, 1] for s in dr.half))
    for m_ in massas:
        h = dr.waterlijn(m_); d = dr.onder(h)
        tabel.append({'massa_kg': m_, 'waterlijn_z': r(h + Y_OFF), 'lwl': r(d['lwl'], 3), 'bwl': r(d['bwl'], 3), 'waterlijnoppervlak': r(d['awp'], 3), 'drukkingspunt_z': r(d['cb'][2] + Y_OFF)})
        print('  %4d kg: diepgang %.3f lwl %.2f bwl %.2f awp %.2f' % (m_, h - kiel, d['lwl'], d['bwl'], d['awp']))
    for m_ in massas[:3]:
        rij, weg = [], 60.0
        for g in hoeken:
            a = math.radians(g)
            h = dr.waterlijn(m_, a); d = dr.onder(h, a)
            # arm t.o.v. de kiel, dwars op de zwaartekracht (gedraaide assen: kiel ligt op R*(0, kiel))
            rij.append(r(abs(d['cb'][1] - (-math.sin(a) * kiel))))
            boord = min(math.cos(a) * s[0, 1] - math.sin(a) * s[0, 0] for s in dr.half[8:-8])
            if boord < h and weg == 60.0:
                weg = float(g)
        kn.append(rij); onder.append(weg)
    ontwerp = 950.0
    h0 = dr.waterlijn(ontwerp); d0 = dr.onder(h0)
    wl = h0

    # --- zijzwaard per stand
    zv, _, zf = objs[BLAD]
    ras, da = omtrek_raster(zv, zf)
    piv = to_game([0, *ZWAARD_BOUT])[:2]
    standen = []
    for st in (0.0, 0.25, 0.5, 0.75, 1.0):
        # in het model staat het blad horizontaal; + = het achtereind omlaag
        a = math.radians(ZWAARD_OP + (ZWAARD_NEER - ZWAARD_OP) * st)
        q = ras - piv
        q = np.stack([q[:, 0] * math.cos(a) - q[:, 1] * math.sin(a), q[:, 0] * math.sin(a) + q[:, 1] * math.cos(a)], 1) + piv
        o = q[q[:, 1] < kiel]
        if len(o) < 5:
            standen.append([st, 0.0, 0.0, None, None]); continue
        diep = kiel - o[:, 1].min()
        rij = o[np.abs(o[:, 1] - (kiel - 0.43 * diep)) < 0.004][:, 0]
        cp = rij.max() - 0.25 * (rij.max() - rij.min())
        standen.append([st, r(len(o) * da, 3), r(diep, 3), r(cp + X_OFF, 3), r(o[:, 0].mean() + X_OFF, 3)])
    eerste = next(s for s in standen if s[3] is not None)
    for s in standen:
        if s[3] is None:
            s[3], s[4] = eerste[3], eerste[4]
    print('  zijzwaard standen', standen, 'heel blad %.2f m2' % (len(ras) * da))

    # --- roer
    rv, _, rf = objs[ROERBLAD]
    rr, da = omtrek_raster(rv, rf)
    nat = rr[rr[:, 1] < wl]
    r_opp, r_diep = len(nat) * da, wl - nat[:, 1].min()
    laag = rr[rr[:, 1] < 0.15]
    hoog = rr[rr[:, 1] >= 0.15]
    dik = 0.028
    delen_r = []
    for q, onderw in ((laag, len(nat) / len(laag)), (hoog, 0.0)):
        vol = len(q) * da * dik
        c = q.mean(0)
        delen_r.append([r(vol * 700.0, 1), [r(c[0]), r(c[1]), 0.0], r(vol, 5), r(onderw, 2)])
    vh, ch = volume(objs, [HELMSTOK])
    delen_r.append([r(vh * 700.0, 1), [r(ch[0]), r(ch[1]), 0.0], r(vh, 5), 0.0])
    print('  roer onder water %.3f m2, %.2f m diep' % (r_opp, r_diep), delen_r)

    # --- tuig en zeilen
    hals = [tuig['mast_x'] - 0.10, tuig['boom_y'] + 0.10]
    schoot = [tuig['mast_x'] - 3.42, tuig['boom_y'] + 0.10]
    voor0, voor1 = np.array(meta['voorstag'][0][:2]), np.array(meta['voorstag'][1][:2])
    op_stag = lambda y: voor0 + (voor1 - voor0) * (y - voor0[1]) / (voor1[1] - voor0[1])
    fok = [op_stag(1.42), op_stag(5.85), np.array([1.55, 1.42])]
    fok_opp = opp_zwp(np.array(fok))[0]
    dy_kop = 0.030
    gl = tuig['lengte'] - 0.10 / math.cos(tuig['elev']) - 0.02
    ty = tuig['klauw'][1] + 0.10 * math.tan(tuig['elev']) - dy_kop / math.cos(tuig['elev'])
    piek = [hals[0] - math.cos(tuig['elev']) * gl, ty + math.sin(tuig['elev']) * gl]
    vlak = np.array([hals, schoot, piek, [hals[0], ty]])
    groot, _ = opp_zwp(vlak)
    print('  grootzeil %.2f m2, fok %.2f m2 (samen 16 volgens Scoutpedia)' % (groot, fok_opp))
    schaal = 16.0 / (groot + fok_opp)
    dol = []
    for x in np.arange(-0.4, 2.3, 0.2):
        s = spant(vl, MIDDEN_Y - x * 1000.0) / 1000.0
        dol.append([r(x, 2), r(s[0, 1] + 0.03, 3), r(s[0, 0] + 0.02, 3)])
    oog_x = 1.10
    so = spant(vl, MIDDEN_Y - oog_x * 1000.0) / 1000.0

    # --- golven op de waterlijn
    wlijn = [[r(x + X_OFF, 3), r(b / 2, 4)] for x, b in zip(d0['x'][::-1][::12], d0['b'][::-1][::12])]
    wlijn[0][1] = max(wlijn[0][1], 0.05)
    wlijn = [[r(d0['x'].min() + X_OFF - 0.02, 3), 0]] + wlijn + [[r(d0['x'].max() + X_OFF + 0.02, 3), 0]]
    lv = d0['lwl'] / (ontwerp / 1000.0) ** (1 / 3)
    f_golf = (4.34 / lv) ** 2 * 1.35 / 1.2
    print('  L/V^(1/3) = %.2f, golfweerstand x %.2f' % (lv, f_golf))
    hb = lambda x: float(spant(vl, MIDDEN_Y - x * 1000.0)[0, 0] / 1000.0)
    gw = vlet['weerstand']; gz = vlet['zeilen']
    cfg = {
        '_uitleg': 'Gemaakt door tools/build_schouw_3dm.py uit het 3D-model van de lelieschouw; niet met de hand aanpassen. Zelfde velden, eenheden en assen als vlet_physics.json (x = spel-x + 2,85; z = spel-y + 0,291).',
        'soort': 'schouw',
        'massa': {
            '_uitleg': 'Lelieschouw ca. 800 kg (Scoutpedia). Tuig, zijzwaarden en roer uit hun volume in het 3D-model; het casco is de rest.',
            'casco_kg': r(casco_kg, 1), 'casco_zwaartepunt': {'x': r(casco_c[0] + X_OFF, 3), 'z': r(casco_c[1] + Y_OFF, 3)},
            'tuigage_kg': r(tuig_kg, 1), 'tuigage_zwaartepunt': {'x': r(tuig_c[0] + X_OFF, 3), 'z': r(tuig_c[1] + Y_OFF, 3)},
            'casco_k2': [r(k, 3) for k in k_casco], 'tuigage_k2': [r(k, 3) for k in k_tuig],
            '_k2_uitleg': 'Traagheidsstralen in het kwadraat (m2) om de as langs, omhoog en dwars; uit de verdeling van de huid, het dolboord en de vloer.',
            'bemanning': [
                {'naam': 'stuurman', 'kg': 75, 'x': r(-1.85 + X_OFF, 3), 'z': 0.75, 'max_uitzit_y': r(hb(-1.85) - 0.15, 3)},
                {'naam': 'fokkenmaat', 'kg': 75, 'x': r(0.1 + X_OFF, 3), 'z': 0.75, 'max_uitzit_y': r(hb(0.1) - 0.15, 3)}],
            'extra_bemanning': [
                {'naam': 'midden_3', 'kg': 75, 'x': r(-0.7 + X_OFF, 3), 'z': 0.75, 'max_uitzit_y': r(hb(-0.7) - 0.15, 3)},
                {'naam': 'voor_4', 'kg': 75, 'x': r(0.8 + X_OFF, 3), 'z': 0.75, 'max_uitzit_y': r(hb(0.8) - 0.15, 3)}],
            'bemanning_max_uitzit_y': 0.72, 'bemanning_x_grens': [-2.45, 2.0]},
        'romp': {
            '_uitleg': 'Botsmaten van de romp als capsule (halve lengte van de hartlijn, halve breedte), hoeveel water er in past tot de luchtkasten hem drijvend houden, en waar je staat te wrikken.',
            'half_len': 2.15, 'half_breed': 0.95, 'max_water_kg': 700.0, 'wrikker': [-1.80, 1.18, 0.34], 'wrik_x': -2.99,
            'lwl_max': 6.0, 'bwl_max': 2.0, 'golf_x': [-3.0, 1.5]},
        'hydrostatica': {
            '_uitleg': 'Ligging in het water per massa, uit de doorsneden van het 3D-model.',
            'tabel': tabel, 'kiel_z': r(kiel + Y_OFF), 'nat_oppervlak_factor': r(d0['nat'] / d0['awp'], 3),
            'traagheid_waterlijn_factor': 0.62, 'dolboord_z': r(so[0, 1] + Y_OFF, 3),
            'kn_tabel': {'_uitleg': vlet['hydrostatica']['kn_tabel']['_uitleg'], 'hoeken_graden': hoeken, 'massa_kg': massas[:3], 'kn_m': kn, 'dolboord_onder_graden': onder}},
        'weerstand': dict({k: v for k, v in gw.items() if k not in ('golf_per_gewicht', '_golf_uitleg')}, **{
            'vormfactor': 0.16,
            'golf_per_gewicht': [r(k * f_golf, 7) for k in gw['golf_per_gewicht']],
            '_golf_uitleg': 'Tabel van de vlet (Delft-reeks, L/V^(1/3) = 4,34) x (4,34/%.2f)^2 omdat de schouw langer en lichter op het water ligt, x 1,35/1,2 voor de stompe schouwkop (schatting).' % lv,
            'windvang_romp_bemanning_m2': 1.55, 'windvang_tuig_m2': 0.75}),
        'wind': vlet['wind'],
        'zeilen': {
            'grootzeil': dict({k: v for k, v in gz['grootzeil'].items() if not k.startswith('_')}, **{
                'oppervlak_m2': r(groot * schaal, 2), 'hoekpunten_xz': [[r(p[0] + X_OFF), r(p[1] + Y_OFF)] for p in (vlak[0], vlak[3], vlak[2], vlak[1])],
                'draaipunt_x': r(tuig['mast_x'] + X_OFF, 3),
                '_geometrie_uitleg': 'Mast, giek en kromme gaffel gemeten in het 3D-model; hals en schoothoorn naar de foto\'s (los onderlijk). Samen met de fok 16 m2 (Scoutpedia).'}),
            'fok': dict({k: v for k, v in gz['fok'].items() if not k.startswith('_')}, **{
                'oppervlak_m2': r(fok_opp * schaal, 2), 'hoekpunten_xz': [[r(p[0] + X_OFF), r(p[1] + Y_OFF)] for p in fok], 'draaipunt_x': r(fok[0][0] + X_OFF),
                'langs_voorstag': True,
                '_geometrie_uitleg': 'Fok aan het voorstag, dat van het eind van de boegspriet naar de hommer loopt (schatting naar de foto\'s).'}),
            'profiel': gz['profiel'], 'spleet': gz['spleet']},
        'aanhangsels': {
            'zwaard': dict({k: v for k, v in vlet['aanhangsels']['zwaard'].items() if k in ('clmax', 'cd0', 'rendement_e')}, **{
                'x': standen[-1][4], 'drukpunt_x': standen[-1][3], 'oppervlak_m2': standen[-1][1], 'diepte_m': standen[-1][2], 'cd0': 0.016,
                'dwars_m': [1.02, -1.02], 'standen': standen,
                '_uitleg': 'Twee zijzwaarden in plaats van een midzwaard: dwars_m = afstand van het blad tot de hartlijn (+ = stuurboord). Alleen het lijzwaard staat neer; het loefzwaard gaat op. standen = [stand 0 op .. 1 neer, oppervlak onder het vlak m2, diepte onder het vlak m, drukpunt x aanliggend, midden x], gemeten door het blad uit het 3D-model om de bout te draaien; neer = %d graden (schatting naar de foto\'s).' % ZWAARD_NEER}),
            'roer': dict({k: v for k, v in vlet['aanhangsels']['roer'].items() if not k.startswith('_')}, **{
                'x': r(nat[:, 0].mean() + X_OFF, 3), 'oppervlak_m2': r(r_opp, 3), 'diepte_m': r(r_diep, 3), 'koorde_m': r(r_opp / r_diep, 3), 'delen': delen_r, 'traagheid': 6.5,
                '_uitleg': 'Houten roer van 28 mm uit het 3D-model: groot en ondiep, het steekt niet onder het vlak uit. delen = [kg, zwaartepunt (spel-assen), volume m3, deel onder water].'}),
            'romp_lateraal': dict(vlet['aanhangsels']['romp_lateraal'], **{'x': r(d0['cb'][0] + X_OFF, 3), 'oppervlak_m2': r(d0['zij'], 3), 'diepte_m': r(h0 - kiel, 3)}),
            'romp_dwarsstroming': dict(vlet['aanhangsels']['romp_dwarsstroming'], **{'midden_x': r(d0['cb'][0] + X_OFF, 3)})},
        'dynamica': dict(vlet['dynamica'], **{'gyratiestraal_gieren_m': r(math.sqrt(k_casco[1]), 3), 'gyratiestraal_hellen_m': r(math.sqrt(k_casco[0]), 3)}),
        'golven': dict({k: v for k, v in vlet['golven'].items() if not k.startswith('_')}, **{'waterlijn_xy': wlijn, 'diepgang_m': r(h0 - kiel, 3)}),
        'tuig': {
            '_uitleg': 'Tuig van de schouw: giek, kromme gaffel en mast uit het 3D-model. losse_broek = het onderlijk zit alleen met hals en schoothoorn aan de giek. bovenlijk_kromming = [deel van de gaffel, uitwijking t.o.v. de koorde].',
            'giek_y': r(tuig['boom_y']), 'giek_lengte_achter_mast': 3.42, 'gaffel_y': r(tuig['klauw'][1]), 'gaffel_hoek_gr': r(math.degrees(tuig['elev']), 2),
            'gaffel_lengte': r(gl), 'voorlijk_achter_mast': 0.10, 'onderlijk_boven_giek': 0.10, 'bovenlijk_onder_gaffel': dy_kop, 'losse_broek': True,
            'bovenlijk_kromming': tuig['kromming'], 'giek_traagheid': 48.0, 'schoot_arm': 2.1, 'gaffel_traagheid': 5.0,
            'fokleioog': [oog_x, r(so[0, 1] + 0.03, 3), r(so[0, 0] + 0.02, 3)], 'dolboord': dol},
    }
    json.dump(cfg, open(OUT_FYS, 'w'), indent=1, ensure_ascii=False)
    print('geschreven', OUT_FYS)


def main():
    objs = V.load_objects(SRC)
    vl = romp_vlakken(SRC)
    parts, xf, meta, tuig = bouw(objs, vl)
    sp = [spant(vl, y) / 1000.0 for y in SPANT_Y]
    meta['soort'] = 'schouw'
    meta['spanten'] = [[round((MIDDEN_Y - y) / 1000.0, 4)] + [[round(float(a), 4) for a in p] for p in s] for y, s in zip(SPANT_Y, sp)]
    st = []
    for x in np.linspace(-3.0, 2.97, 60):
        s = spant(vl, MIDDEN_Y - x * 1000.0) / 1000.0
        st.append([round(float(x), 4), round(float(s[0, 0]), 4), round(float(s[0, 1] + 0.02), 4), round(float(s[3, 1]), 4), round(float(s[2, 1]), 4), round(float(s[1, 1]), 4)])
    meta['stations'] = st
    meta['raster'] = [-3.10, 3.10, -0.36, 0.76]      # vak van het rompvolume (HullVolume)
    meta['xs'] = -3.03; meta['hl'] = 6.06
    fysica(objs, vl, meta, tuig, Drijven(vl))
    packed = []
    for nm, part in parts.items():
        pk = V.pack(part, xf.get(nm))
        if pk is not None:
            packed.append(pk)
            print(f"{nm:9s} {pk[0]['n']:7d} hoekpunten {pk[0]['f']:7d} driehoeken", pk[0]['lo'], pk[0]['hi'])
    out = bytearray(); infos = []
    for info, bufs in packed:
        offs = []
        for b in bufs:
            while len(out) % 4:
                out.append(0)
            offs.append(len(out)); out += b
        info['off'] = offs
        infos.append(info)
    meta['parts'] = infos
    meta['bron'] = 'tools/bron/lelieschouw.3dm.xz (Rhino, van Casper, 22-12-2026)'
    hdr = json.dumps(meta).encode()
    while (len(hdr) + 4) % 4:
        hdr += b' '
    data = struct.pack('<I', len(hdr)) + hdr + bytes(out)
    json.dump({'b64': base64.b64encode(data).decode()}, open(OUT, 'w'))
    print('geschreven', OUT, len(data), 'bytes')


if __name__ == '__main__':
    main()
