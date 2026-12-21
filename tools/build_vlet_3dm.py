#!/usr/bin/env python3
"""Bouwt data/lelievlet_3d.json (het zichtbare bootmodel) uit het Rhino-model tools/bron/lelievletgoed.3dm.xz.

Alleen voor het beeld: de fysica (stations, rompvolume, water in de boot) blijft data/lelievlet.json gebruiken.
Beide modellen staan in hetzelfde assenstelsel (mm, X langs de boot, Z omhoog), dus de draaipunten van roer
en zwaard en de mastpositie uit lelievlet.json kloppen ook voor dit model.

Gebruik:  python3 tools/build_vlet_3dm.py   (heeft rhino3dm, numpy en fast-simplification nodig)
Formaat: hetzelfde als lelievlet.json ({"b64": u32 kopgrootte + JSON-kop + binaire delen}), kleuren als
index in het palet van ModelData (0 romp-rood ... 11 blok). Niet met de hand aanpassen: dit script opnieuw draaien.
"""
import base64, json, lzma, os, struct, sys, tempfile

import numpy as np
import rhino3dm as r3

try:
    import fast_simplification
except ImportError:  # zonder deze module: geen verlaagd detail
    fast_simplification = None

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'tools', 'bron', 'lelievletgoed.3dm.xz')
OUT = os.path.join(ROOT, 'data', 'lelievlet_3d.json')

# Paletindex (zie ModelData.PALETTE)
RED, YEL, BEIGE, WOOD, DARK, BROWN, RAIL, METAL, ROPE, BLACK, WIRE, BLOCK, THWART, FLOOR, SPARFIT, SHEET = range(16)
# THWART = doften + knieen, FLOOR = vlonders (buikdenning): eigen materiaal in res://materials/

# Antifouling tot net boven de waterlijn. Handboek Lelievlet (spantenlijst) en vlet_physics.json "hydrostatica":
# met twee man (ca. 900 kg) ligt de waterlijn ca. 0,30 m boven de basislijn (= Z = 0 van dit model).
WL_Z = 310.0
MAST_X = 0.895          # game-x van de mast in lelievlet.json (giek en gaffel draaien hier omheen)


def to_game(p):
    """mm, Z omhoog -> game-assen (m): x = voor, y = omhoog, z = stuurboord."""
    p = np.asarray(p, dtype=np.float64)
    return np.stack([(p[..., 0] - 3475.0) / 1000.0, p[..., 2] / 1000.0 - 0.291, -p[..., 1] / 1000.0], -1)


def dir_to_game(n):
    n = np.asarray(n, dtype=np.float64)
    return np.stack([n[..., 0], n[..., 2], -n[..., 1]], -1)


# ---------------------------------------------------------------- inlezen
def load_objects(path):
    if path.endswith('.xz'):
        tmp = tempfile.NamedTemporaryFile(suffix='.3dm', delete=False)
        with lzma.open(path) as fh:
            tmp.write(fh.read())
        tmp.close()
        model = r3.File3dm.Read(tmp.name)
        os.unlink(tmp.name)
    else:
        model = r3.File3dm.Read(path)
    objs = {}
    for i, o in enumerate(model.Objects):
        g = o.Geometry
        meshes = []
        if isinstance(g, r3.Brep):
            for fc in g.Faces:
                ms = fc.GetMesh(r3.MeshType.Any)
                if ms and len(ms.Faces):
                    meshes.append(ms)
        elif isinstance(g, r3.Mesh):
            meshes.append(g)
        elif isinstance(g, r3.Extrusion):
            ms = g.GetMesh(r3.MeshType.Any)
            if ms:
                meshes.append(ms)
        if not meshes:
            continue
        V, N, F = [], [], []
        base = 0
        for ms in meshes:
            v = np.array([[p.X, p.Y, p.Z] for p in ms.Vertices], dtype=np.float64)
            if len(ms.Normals) == len(v):
                n = np.array([[q.X, q.Y, q.Z] for q in ms.Normals], dtype=np.float64)
            else:
                n = None
            fs = []
            for k in range(len(ms.Faces)):
                a, b, c, d = ms.Faces[k]
                fs.append((a, b, c))
                if c != d:
                    fs.append((a, c, d))
            fs = np.array(fs, dtype=np.int64)
            if n is None:
                n = vertex_normals(v, fs)
            V.append(v); N.append(n); F.append(fs + base)
            base += len(v)
        V, N, F = np.concatenate(V), np.concatenate(N), np.concatenate(F)
        # Sommige solids staan in het bestand binnenstebuiten (negatief volume): omdraaien, zodat de
        # driehoeksnormalen naar buiten wijzen en de binnen/buiten-kleur klopt.
        tri = V[F]
        vol = np.einsum('ij,ij->i', tri[:, 0], np.cross(tri[:, 1], tri[:, 2])).sum() / 6.0
        if vol < 0:
            F = F[:, ::-1]
            N = -N
        objs[i] = (V, N, F)
    return objs


def vertex_normals(v, f):
    tri = v[f]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    ln = np.linalg.norm(n, axis=1, keepdims=True)
    return n / np.maximum(ln, 1e-12)


# ---------------------------------------------------------------- welk object is wat
PLATES = [153, 154, 204, 205, 144, 214, 145]          # bodem-, kim- en boordgang en de spiegel (dunne stalen platen)
STRIPE = [206]                                         # berghout (20 mm rond) op de naad boeisel/kim: de gele streep
STRIPE_MIRROR = 206                                    # het stuurboord-berghout (181) heeft in het bestand een lege mesh: spiegelen
RAILS = [216, 217, 219, 218, 207, 208, 209, 210, 157]  # beige zoals de binnenkant (Victor, 20-12-2026): dolboord, binnenrand, spiegelkap, voorplecht-rand, zwaardkastkap
THWARTS = [139, 140, 177, 178, 179, 180]  # doften, knieen
FLOORS = list(range(114, 134))  # buikdenning (vlonders)
DECKS = [166, 200]                                     # achter- en voordek: beige zoals de binnenkant (Victor, 20-12-2026)
BEIGES = [146, 147, 148, 149, 150, 151, 152, 201, 202, 203, 155, 156, 159, 160]  # spanten, zwaardkast, mastkoker
# kikkers (klampen): achterdek, voordek, bij de mastbank en twee paar laag in de boot: beige (Victor, 20-12-2026)
KIKKERS = [171, 172, 187, 188, 183, 184, 185, 186, 163, 167, 164, 168]
METALS = [161, 162, 170, 182, 189, 190, 191, 192, 193, 194, 195, 196, 197, 198, 199]  # beslag, dollen, putting
OARS = [141, 142, 143]
WRIKRIEM = 141   # de lange riem (3,12 m) op bakboord: die wordt in het wrikgat gelegd
SKEG = [169]

# 175/176 = roerkop (het 'hoedje' waar de helmstok in zit): rood zoals de romp (Victor); 138 = helmstok, Oregon pine
RUDDER = {173: 'blade', 174: 'blade', 175: RED, 176: RED, 138: WOOD, 211: METAL, 212: METAL, 213: METAL}
BOARD = [158]
MAST = [135]
MAST_BANDS = [(1280.0, 1345.0), (4755.0, 4800.0), (5630.0, 5672.0)]   # mm: stalen ringen bij de lummel, de wanten (met ogen) en de top
MAST_FIT = [8, 9, 10, 11, 12, 13, 15, 16, 17, 18, 32, 33, 34, 35, 36, 37, 38, 46, 47, 48, 49, 50, 51, 52, 62, 63, 64, 65]
BOOM = {136: WOOD, 137: METAL}
BOOM_FIT = list(range(85, 101))                       # grootschoot-blok en beugel onder de giek
GAFF = {134: WOOD}
GAFF_FIT = [22, 23, 24, 25, 26, 27, 29, 30, 31, 40, 41, 42, 43, 44, 45, 54]  # spruit-blokken en klauwblok
GAFF_ROPE = [28]                                       # spruit van de piekeval
STATIC_FIT = [0, 1, 2, 3, 4, 5, 6, 7, 55, 56, 57, 58, 59, 60, 61] + list(range(67, 84)) + list(range(101, 112))
WIRES = [14, 19, 21]                                   # wanten en voorstag (staaldraad)
STATIC_ROPES = [66]                                    # fokkeval
MAINSHEET = 112                                        # alleen het eind op de bodem blijft vast; de parten bewegen met de giek
PEAK_HAL = 39                                          # piekeval: langs de mast vast, het stuk naar de gaffel beweegt
THROAT_HAL = 53                                        # klauwval: idem


def face_mask_keep(v, f, drop):
    c = v[f].mean(1)
    return ~drop(c)


def sub(v, n, f, keep):
    f2 = f[keep]
    used = np.unique(f2)
    remap = -np.ones(len(v), dtype=np.int64)
    remap[used] = np.arange(len(used))
    return v[used], n[used], remap[f2]


# ---------------------------------------------------------------- onderdelen opbouwen
class Part:
    def __init__(self, name):
        self.name = name
        self.V, self.N, self.C, self.F = [], [], [], []
        self.n = 0

    def add(self, v, n, f, col):
        """v, n in mm (Rhino); col = paletindex of array per hoekpunt."""
        col = np.broadcast_to(np.asarray(col, dtype=np.uint8), (len(v),)).copy()
        self.V.append(v); self.N.append(n); self.C.append(col); self.F.append(f + self.n)
        self.n += len(v)

    def add_split(self, v, n, f, fcol):
        """Kleur per driehoek: hoekpunten verdubbelen waar een plaat van binnen- naar buitenkleur gaat."""
        for c in np.unique(fcol):
            vv, nn, ff = sub(v, n, f, fcol == c)
            self.add(vv, nn, ff, c)

    def arrays(self):
        if not self.V:
            return None
        return np.concatenate(self.V), np.concatenate(self.N), np.concatenate(self.C), np.concatenate(self.F)


HULL_MID = None   # (x-bakken, hoogte halverwege kiel en boord), gevuld door build()


def plate_colours(v, f):
    """Buitenhuid rood (de rompshader maakt daaronder antifouling), binnenkant beige.
    Een driehoek is buitenkant als zijn normaal van een punt binnen in de boot af wijst; dat punt ligt op de
    middellijn halverwege kiel en boord ter plaatse (bij de boeg loopt de bodem ver omhoog)."""
    tri = v[f]
    fn = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    c = tri.mean(1)
    xs, zm = HULL_MID
    xr = np.clip(c[:, 0], 1500.0, 5500.0)
    inside = np.c_[xr, np.zeros(len(c)), np.interp(c[:, 0], xs, zm)]
    outer = (fn * (c - inside)).sum(1) > 0
    return np.where(outer, RED, BEIGE).astype(np.uint8)


def waterline_colours(v, f, above):
    c = v[f].mean(1)
    return np.where(c[:, 2] < WL_Z, BLACK, above).astype(np.uint8)


def simplify(v, n, f, ratio):
    if fast_simplification is None or ratio >= 0.999 or len(f) < 200:
        return v, n, f
    try:
        v2, f2 = fast_simplification.simplify(v.astype(np.float32), f.astype(np.int32), target_reduction=1.0 - ratio)
    except Exception:
        return v, n, f
    v2 = v2.astype(np.float64); f2 = f2.astype(np.int64)
    return v2, vertex_normals(v2, f2), f2


def detail(v, n, f):
    """Kleine onderdelen met veel driehoeken (sluitingen, schijven) iets eenvoudiger maken."""
    diag = np.linalg.norm(v.max(0) - v.min(0))
    if diag < 150.0 and len(f) > 800:
        return simplify(v, n, f, 0.3)
    return v, n, f


def rope_cut(v, n, f, moving):
    """Laat de driehoeken weg die bij het bewegende stuk van een lijn horen."""
    return sub(v, n, f, face_mask_keep(v, f, moving))


def build(objs):
    parts = {nm: Part(nm) for nm in ['vhull', 'vfit', 'vmast', 'vboom', 'vgaff', 'vrudder', 'vboard', 'vriem', 'vhull_lo']}
    xf = {}  # extra transformatie (game -> lokaal) per onderdeel
    meta = {}

    def get(i):
        return objs[i]

    def ids_with_mesh(ids):
        return [i for i in ids if i in objs]   # bogen en lijnen (curves) hebben geen vlakken

    # --- romp (rompshader) ---
    global HULL_MID
    pv = np.concatenate([get(i)[0] for i in PLATES if i != 145])
    xs = np.arange(700.0, 6400.0, 100.0)
    zm = []
    for x0 in xs:
        s_ = pv[np.abs(pv[:, 0] - x0) < 80.0]
        zm.append(0.5 * (s_[:, 2].min() + s_[:, 2].max()) if len(s_) else 500.0)
    HULL_MID = (xs, np.array(zm))
    for i in PLATES:
        v, n, f = get(i)
        parts['vhull'].add_split(v, n, f, plate_colours(v, f))
    keel = np.array([pv[np.abs(pv[:, 0] - x0) < 80.0][:, 2].min() if np.any(np.abs(pv[:, 0] - x0) < 80.0) else 0.0 for x0 in xs])
    for i in SKEG:
        v, n, f = get(i)
        c = v[f].mean(1)
        below = c[:, 2] < np.interp(c[:, 0], xs, keel) + 8.0     # het deel onder de bodem is buitenkant
        parts['vhull'].add_split(v, n, f, np.where(below, RED, BEIGE).astype(np.uint8))

    # --- vast beslag en hout ---
    groups = [(STRIPE, YEL), (RAILS, BEIGE), (THWARTS, THWART), (FLOORS, FLOOR), (BEIGES + DECKS + KIKKERS, BEIGE), (METALS, METAL), ([i for i in OARS if i != WRIKRIEM], WOOD),
              (STATIC_FIT, BLOCK), (WIRES, WIRE), (STATIC_ROPES, ROPE)]
    for ids, col in groups:
        for i in ids_with_mesh(ids):
            v, n, f = detail(*get(i))
            if col == BLOCK:
                col_i = METAL if len(f) < 160 else BLOCK
                parts['vfit'].add(v, n, f, col_i)
            else:
                parts['vfit'].add(v, n, f, col)

    v, n, f = get(STRIPE_MIRROR)
    parts['vfit'].add(v * np.array([1.0, -1.0, 1.0]), n * np.array([1.0, -1.0, 1.0]), f[:, ::-1], YEL)
    lo_stripe = (v * np.array([1.0, -1.0, 1.0]), n * np.array([1.0, -1.0, 1.0]), f[:, ::-1])

    # grootschoot: het eind over de bodem blijft vast
    v, n, f = rope_cut(*get(MAINSHEET), lambda c: c[:, 2] > 345.0)
    parts['vfit'].add(v, n, f, SHEET)      # schoten gevlochten, vallen (ROPE) geslagen
    # piekeval en klauwval: het stuk langs de mast blijft vast
    v, n, f = rope_cut(*get(PEAK_HAL), lambda c: (c[:, 0] < 4300.0) & (c[:, 2] > 5000.0))
    parts['vfit'].add(v, n, f, ROPE)
    v, n, f = rope_cut(*get(THROAT_HAL), lambda c: (c[:, 0] < 4300.0) & (c[:, 2] > 4100.0) & (c[:, 2] < 4725.0))
    parts['vfit'].add(v, n, f, ROPE)

    # --- mast ---
    for i in MAST:
        v, n, f = get(i)
        # stalen ringen: in het model verdikkingen van hetzelfde lichaam; het hout houdt ervoor en erna op
        cz = v[f][:, :, 2].mean(1)
        band = np.zeros(len(f), bool)
        for z0, z1 in MAST_BANDS:
            band |= (cz > z0) & (cz < z1)
        parts['vmast'].add_split(v, n, f, np.where(band, SPARFIT, WOOD).astype(np.uint8))
    for i in ids_with_mesh(MAST_FIT):
        v, n, f = detail(*get(i))
        parts['vmast'].add(v, n, f, METAL if len(f) < 160 else BLOCK)
    mv = get(MAST[0])[0]
    meta['mastTop'] = float(to_game(mv[np.argmax(mv[:, 2])])[1])

    # --- giek: lokaal ten opzichte van de lummel (mast-x, hoogte van de giekas) ---
    bv = get(136)[0]
    boom_y = float(np.median(bv[:, 2]) / 1000.0 - 0.291)
    xf['vboom'] = ('shift', np.array([MAST_X, boom_y, 0.0]))
    for i, col in BOOM.items():
        v, n, f = get(i)
        if i == 136:
            # stalen kappen op beide uiteinden: het hout loopt van x 1550 tot 4104 mm
            cx = v[f][:, :, 0].mean(1)
            parts['vboom'].add_split(v, n, f, np.where((cx < 1550.0) | (cx > 4104.0), SPARFIT, WOOD).astype(np.uint8))
        else:
            parts['vboom'].add(v, n, f, SPARFIT)
    for i in ids_with_mesh(BOOM_FIT):
        v, n, f = detail(*get(i))
        parts['vboom'].add(v, n, f, METAL if len(f) < 160 else BLOCK)
    meta['boomY'] = boom_y

    # --- gaffel: lokaal langs de gaffelas (+y = naar de piek), oorsprong op de as ter hoogte van de mast ---
    gv = to_game(get(134)[0])
    xy = gv[:, :2]
    ctr = xy.mean(0)
    _, _, vt = np.linalg.svd(xy - ctr)
    ax = vt[0]
    if ax[0] > 0:
        ax = -ax                      # naar achteren-boven
    elev = float(np.arctan2(ax[1], -ax[0]))
    t0 = (MAST_X - ctr[0]) / ax[0]
    origin = ctr + ax * t0
    nrm = np.array([np.sin(elev), np.cos(elev)])
    xf['vgaff'] = ('gaff', origin, ax, nrm)
    meta['gaffElev'] = elev
    for i, col in GAFF.items():
        v, n, f = get(i)
        parts['vgaff'].add(v, n, f, col)
    for i in ids_with_mesh(GAFF_FIT):
        v, n, f = detail(*get(i))
        parts['vgaff'].add(v, n, f, METAL if len(f) < 160 else BLOCK)
    for i in GAFF_ROPE:
        v, n, f = get(i)
        parts['vgaff'].add(v, n, f, ROPE)

    # --- roer (game-coordinaten; de bouwer trekt het scharnierpunt eraf) ---
    for i, col in RUDDER.items():
        v, n, f = get(i)
        if col == 'blade':
            parts['vrudder'].add_split(v, n, f, waterline_colours(v, f, RED))
        else:
            parts['vrudder'].add(v, n, f, col)

    # --- wrikriem: los onderdeel, oorsprong midden in het eind van het handvat (de bouwer legt hem in het wrikgat) ---
    v, n, f = get(WRIKRIEM)
    parts['vriem'].add(v, n, f, WOOD)
    hand = v[v[:, 0] > v[:, 0].max() - 20.0]
    eind = np.array([v[:, 0].max(), 0.5 * (hand[:, 1].min() + hand[:, 1].max()), 0.5 * (hand[:, 2].min() + hand[:, 2].max())])
    xf['vriem'] = ('shift', to_game(eind))
    meta['riem'] = {'rust': [round(float(x), 4) for x in to_game(eind)], 'lengte': round(float(np.ptp(v[:, 0])) / 1000.0, 4)}

    # --- zwaard ---
    for i in BOARD:
        v, n, f = get(i)
        parts['vboard'].add(v, n, f, BLACK)

    # --- verlaagd detail voor de andere boten: platen, berghout, dolboord, doften ---
    lo = parts['vhull_lo']
    for i in PLATES:
        v, n, f = get(i)
        # niet decimeren: de dunne platen scheuren daarvan (omgeklapte driehoeken, Victor zag stekels)
        lo.add_split(v, n, f, plate_colours(v, f))
    # vlonders, spanten en zwaardkast ook: zonder bodem keek je door de romp heen het water in (Victor, 21-12-2026)
    for ids, col in [(STRIPE, YEL), ([216, 217, 218], BEIGE), ([139, 140], THWART), ([166, 200], BEIGE), (FLOORS, FLOOR), (BEIGES, BEIGE)]:
        for i in ids:
            v, n, f = get(i)   # ook niet decimeren: dolboord en dekken scheuren dan net zo
            lo.add(v, n, f, col)
    v, n, f = lo_stripe
    lo.add(v, n, f, YEL)

    # --- lijnen die met giek of gaffel meebewegen (de bouwer tekent ze elke beeldje opnieuw) ---
    def anchor(frame, p_mm):
        g = to_game(p_mm)
        if frame == 'boom':
            g = g - np.array([MAST_X, boom_y, 0.0])
        elif frame == 'gaff':
            d = g[:2] - origin
            g = np.array([d @ nrm, d @ ax, g[2]])
        return [frame, [round(float(x), 4) for x in g]]

    meta['antifoulY'] = WL_Z / 1000.0 - 0.291
    meta['ropes'] = [
        {'r': 0.0035, 'soort': 'schoot', 'a': anchor('hull', [2502, 4, 340]), 'b': anchor('boom', [2490, 3, 1085])},
        {'r': 0.0035, 'soort': 'schoot', 'a': anchor('hull', [2516, -2, 340]), 'b': anchor('boom', [2498, -3, 1085])},
        {'r': 0.0035, 'soort': 'val', 'a': anchor('hull', [4278, 2, 5596]), 'b': anchor('gaff', [3777, 4, 5098])},
        {'r': 0.0035, 'soort': 'val', 'a': anchor('hull', [4289, -1, 4712]), 'b': anchor('gaff', [4259, -1, 4114])},
    ]
    return parts, xf, meta


# ---------------------------------------------------------------- inpakken (zelfde formaat als lelievlet.json)
def pack(part, xform):
    arr = part.arrays()
    if arr is None:
        return None
    v, n, c, f = arr
    p = to_game(v); nn = dir_to_game(n)
    if xform is not None:
        if xform[0] == 'shift':
            p = p - xform[1]
        else:
            _, origin, ax, nrm = xform
            d = p[:, :2] - origin
            p = np.stack([d @ nrm, d @ ax, p[:, 2]], 1)
            nn = np.stack([nn[:, :2] @ nrm, nn[:, :2] @ ax, nn[:, 2]], 1)
    ln = np.linalg.norm(nn, axis=1, keepdims=True)
    nn = nn / np.maximum(ln, 1e-12)
    lo, hi = p.min(0), p.max(0)
    q = np.round((p - lo) / (hi - lo + 1e-9) * 65535).astype('<u2')
    ni = np.clip(np.round(nn * 32767), -32767, 32767).astype('<i2')
    big = len(p) > 65535
    idx = f.astype('<u4' if big else '<u2')
    info = {'name': part.name, 'n': int(len(p)), 'f': int(len(f)), 'lo': lo.round(5).tolist(), 'hi': hi.round(5).tolist(), 'big': bool(big)}
    return info, [q.tobytes(), ni.tobytes(), c.astype(np.uint8).tobytes(), idx.tobytes()]


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else SRC
    objs = load_objects(src)
    parts, xf, meta = build(objs)
    packed = []
    for nm, part in parts.items():
        pk = pack(part, xf.get(nm))
        if pk is not None:
            packed.append(pk)
            print(f"{nm:9s} {pk[0]['n']:7d} hoekpunten {pk[0]['f']:7d} driehoeken")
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
    meta['bron'] = 'tools/bron/lelievletgoed.3dm.xz (Rhino, 20-12-2026)'
    hdr = json.dumps(meta).encode()
    while (len(hdr) + 4) % 4:
        hdr += b' '
    data = struct.pack('<I', len(hdr)) + hdr + bytes(out)
    with open(OUT, 'w') as fh:
        json.dump({'b64': base64.b64encode(data).decode()}, fh)
    print('geschreven', OUT, len(data), 'bytes; mastTop', round(meta['mastTop'], 3), 'giek', round(meta['boomY'], 3),
          'gaffelhoek', round(np.degrees(meta['gaffElev']), 1))


if __name__ == '__main__':
    main()
