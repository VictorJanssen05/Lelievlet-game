#!/usr/bin/env python3
"""Bouwt data/thor.bin (sleepboot Thor) uit het Onshape-model tools/bron/Thor.step.xz.

Gebruik:  python3 -I tools/build_thor.py     (heeft cadquery-ocp en numpy nodig)
Het model is op schaal 1:10 in mm getekend, dus 1 eenheid = 1 cm echt. Assen: x = stuurboord, y = voor, z = omhoog.
In het spel (m): x = voor, y = omhoog, z = stuurboord; nulpunt = CG op de waterlijn (Y0, WL hieronder).

Formaat: u32 kopgrootte + JSON-kop + per stuk: posities u16x3 (tussen lo en hi), normalen i8x3, uv f32x2 (m, langs en
dwars op de nerf), indices u32. Daarna de antislipkaart (zie antislip). De kop heeft ook de rompmaten die ThorPhysics gebruikt. Niet met de hand aanpassen.
"""
import json, lzma, os, struct, tempfile
import numpy as np
from OCP.STEPCAFControl import STEPCAFControl_Reader
from OCP.TDocStd import TDocStd_Document
from OCP.TCollection import TCollection_ExtendedString
from OCP.XCAFDoc import XCAFDoc_DocumentTool, XCAFDoc_ColorType
from OCP.collections import Sequence_TDF_Label
from OCP.Quantity import Quantity_Color, Quantity_TOC_sRGB
from OCP.BRepMesh import BRepMesh_IncrementalMesh
from OCP.TopExp import TopExp_Explorer
from OCP.TopAbs import TopAbs_FACE, TopAbs_REVERSED
from OCP.TopoDS import TopoDS
from OCP.BRep import BRep_Tool
from OCP.TopLoc import TopLoc_Location
from OCP.BRepAdaptor import BRepAdaptor_Surface
from OCP.BRepLProp import BRepLProp_SLProps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, 'tools', 'bron', 'Thor.step.xz')
OUT = os.path.join(ROOT, 'data', 'thor.bin')
WL = 52.0        # waterlijn: net onder de rand van de antifouling (56 cm)
Y0 = 330.0       # drukkingspunt van het onderwaterschip = CG
ROER_Y = 15.0    # hart roerkoning
SCHROEF = (47.4, 9.87)   # y, z van de as
DEUR = (-102.27, 308.1)  # x, y van de scharnieren (buitenkant, aan de romp)

ONDER, ROMP, KAJUIT, SCHROEF_NR, DEUR_NR, DEURGLAS_NR = 1, 2, 3, 29, 37, 38
NAAMBORD = (4, 5, 33, 34)
KLEUR = {  # kleur in het model -> materiaal in ThorBuilder
    (188, 239, 234): 'glas', (157, 207, 237): 'glas', (184, 13, 9): 'rood', (241, 212, 133): 'ivoor', (244, 213, 125): 'ivoor',
    (243, 221, 160): 'ivoor', (234, 230, 197): 'dek', (230, 230, 230): 'wit', (0, 0, 0): 'zwart', (165, 165, 165): 'alu',
    (196, 226, 243): 'alu', (153, 153, 153): 'rvs', (153, 148, 135): 'rvs', (127, 127, 127): 'rvs', (207, 219, 229): 'rvs',
    (121, 90, 0): 'teak', (166, 124, 5): 'teak', (119, 73, 19): 'berghout', (193, 118, 28): 'hout', (114, 62, 0): 'mahonie',
    (153, 90, 14): 'mahonie', (232, 146, 42): 'hout', (131, 188, 104): 'lamp_groen', (152, 45, 13): 'lamp_rood',
    (255, 193, 14): 'lamp_wit', (250, 182, 1): 'geel', (245, 213, 120): 'brons', (128, 124, 112): 'onder'}


def lees():
    with tempfile.NamedTemporaryFile(suffix='.step') as t:
        t.write(lzma.open(SRC).read()); t.flush()
        doc = TDocStd_Document(TCollection_ExtendedString('x'))
        r = STEPCAFControl_Reader(); r.SetColorMode(True); r.ReadFile(t.name); r.Transfer(doc)
    st = XCAFDoc_DocumentTool.ShapeTool_s(doc.Main()); ct = XCAFDoc_DocumentTool.ColorTool_s(doc.Main())
    ls = Sequence_TDF_Label(); st.GetFreeShapes(ls)

    def kleur(s):
        c = Quantity_Color()
        for k in (XCAFDoc_ColorType.XCAFDoc_ColorSurf, XCAFDoc_ColorType.XCAFDoc_ColorGen):
            if ct.GetColor(s, k, c):
                return tuple(round(x * 255) for x in c.Values(Quantity_TOC_sRGB))
        return None
    delen = []
    for i in range(1, ls.Length() + 1):
        sh = st.GetShape_s(ls.Value(i)); basis = kleur(sh)
        BRepMesh_IncrementalMesh(sh, *((0.35, False, 0.35) if i - 1 in (ONDER, ROMP) else (0.6, False, 0.5)), True)
        vl = []; ex = TopExp_Explorer(sh, TopAbs_FACE)
        while ex.More():
            f = TopoDS.Face(ex.Current()); ex.Next()
            loc = TopLoc_Location(); tr = BRep_Tool.Triangulation_s(f, loc)
            if tr is None:
                continue
            om = -1.0 if f.Orientation() == TopAbs_REVERSED else 1.0
            T = loc.Transformation(); P = np.array([(q.X(), q.Y(), q.Z()) for q in (tr.Node(k).Transformed(T) for k in range(1, tr.NbNodes() + 1))])
            F = np.array([tr.Triangle(k).Get() for k in range(1, tr.NbTriangles() + 1)]) - 1
            if om < 0:
                F = F[:, [0, 2, 1]]
            fn = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
            N = np.zeros_like(P)
            for k in range(3):
                np.add.at(N, F[:, k], fn)
            if tr.HasUVNodes():                       # echte normaal van het CAD-vlak: geen naden tussen rakende vlakken
                prop = BRepLProp_SLProps(BRepAdaptor_Surface(f), 1, 1e-6)
                for k in range(len(P)):
                    uv = tr.UVNode(k + 1); prop.SetParameters(uv.X(), uv.Y())
                    if prop.IsNormalDefined():
                        d = prop.Normal(); q = np.array((d.X(), d.Y(), d.Z())) * om
                        if q @ N[k] > 0 or np.linalg.norm(N[k]) < 1e-12:
                            N[k] = q
            N /= np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
            vl.append((P, F, N, kleur(f) or basis))
        delen.append(vl)
    return delen


def spel(p):
    p = np.asarray(p, float)
    return np.stack([(p[..., 1] - Y0) / 100, (p[..., 2] - WL) / 100, p[..., 0] / 100], -1)


def plek(nr, vl):
    """(onderdeel, materiaal) van een vlak"""
    P, F, N, c = vl
    lo, hi = P.min(0), P.max(0); m = KLEUR[c]
    if nr == SCHROEF_NR:
        return 'schroef', 'brons'
    if nr in (DEUR_NR, DEURGLAS_NR):
        return 'deur', m
    if nr in NAAMBORD:
        return 'vast', 'letter' if c == (114, 62, 0) and nr in (4, 33) else 'mahonie'
    if nr == ONDER and m == 'onder':
        if hi[1] < 32.5 and abs(P[:, 0]).max() < 5.1 and lo[1] < 19.5 and lo[1] > -22 and hi[2] < 61:
            return 'roer', 'onder'
        n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]).sum(0)
        if n[2] > .9 * np.linalg.norm(n) and lo[2] > 50:
            return 'vast', 'vloer'
    return 'vast', m


def nerf(P):
    q = P - P.mean(0); w, v = np.linalg.eigh(q.T @ q); g = v[:, 2]
    return g / np.linalg.norm(g)


def rompmaten(delen):
    """Spanten van het onderwaterschip: per 25 cm het oppervlak, de breedte op de waterlijn en de kieldiepte."""
    T = np.vstack([P[F] for nr in (ONDER, ROMP) for P, F, N, c in delen[nr] if plek(nr, (P, F, N, c))[0] == 'vast'])
    zs = np.arange(-30, WL, 1.0) + .5; uit = []
    for y in np.arange(10, 705, 25.0):
        s = T[:, :, 1] - y; seg = []
        for t, q in zip(*(a[(s.min(1) < 0) & (s.max(1) > 0)] for a in (T, s))):
            p = [t[a] + q[a] / (q[a] - q[b]) * (t[b] - t[a]) for a, b in ((0, 1), (1, 2), (2, 0)) if q[a] * q[b] < 0]
            if len(p) == 2:
                seg.append(p)
        if not seg:
            continue
        g = np.array(seg)[:, :, [0, 2]]
        def half(z):
            m = (g[:, 0, 1] - z) * (g[:, 1, 1] - z) < 0
            if not m.any():
                return 0.0
            h = g[m]; f = (z - h[:, 0, 1]) / (h[:, 1, 1] - h[:, 0, 1])
            return float(np.abs(h[:, 0, 0] + f * (h[:, 1, 0] - h[:, 0, 0])).max())
        b = np.array([half(z) for z in zs]); nat = b > 0.4
        opp = float(b.sum() * 2 / 1e4)
        if opp < 1e-4:
            continue
        diep = float(WL - zs[nat].min() + .5) / 100 if nat.any() else 0.0
        uit.append([round(v, 4) for v in ((y - Y0) / 100, opp, half(WL - .01) * 2 / 100, diep, float((b * (zs - WL)).sum() / max(b.sum(), 1e-9)) / 100)])
    return uit


def half_op(T, y, zs):
    """Halve breedte van de romp op lengte y voor elke hoogte in zs (cm)."""
    s = T[:, :, 1] - y; m = (s.min(1) < 0) & (s.max(1) > 0); seg = []
    for t, q in zip(T[m], s[m]):
        p = [t[a] + q[a] / (q[a] - q[b]) * (t[b] - t[a]) for a, b in ((0, 1), (1, 2), (2, 0)) if q[a] * q[b] < 0]
        if len(p) == 2:
            seg.append(p)
    uit = np.zeros(len(zs))
    if seg:
        g = np.array(seg)[:, :, [0, 2]]
        for i, z in enumerate(zs):
            m = (g[:, 0, 1] - z) * (g[:, 1, 1] - z) < 0
            if m.any():
                h = g[m]; f = (z - h[:, 0, 1]) / (h[:, 1, 1] - h[:, 0, 1])
                uit[i] = np.abs(h[:, 0, 0] + f * (h[:, 1, 0] - h[:, 0, 0])).max()
    return uit


# Interieur (het model is van binnen leeg): dozen x0, x1, y0, y1, z0, z1 (cm), materiaal
VLOER_Z = 58.0
BINNEN = [
    (-97, -8, 394, 424, 58, 150, 'mahonie'),      # dashboard, stuurstand aan bakboord
    (-99, -6, 390, 428, 150, 153, 'zwart'),
    (44, 98, 313, 346, 58, 98, 'mahonie'), (44, 98, 313, 346, 98, 105, 'kussen'),     # bankje aan stuurboord
    (32, 70, 432, 520, 58, 88, 'mahonie'), (32, 70, 432, 520, 88, 96, 'kussen'),      # kooien in de kajuit
    (-70, -32, 432, 520, 58, 88, 'mahonie'), (-70, -32, 432, 520, 88, 96, 'kussen'),
]


def dozen(T):
    """Interieur als stukken (P, F, N, uv) per materiaal, plus alle driehoeken voor de loopkaart."""
    uit = {}
    def quad(p, n, m, langs):
        p = np.array(p, float); n = np.array(n, float)
        f = [[0, 1, 2], [0, 2, 3]]
        if np.dot(np.cross(p[1] - p[0], p[2] - p[0]), n) < 0:
            f = [[0, 2, 1], [0, 3, 2]]
        uit.setdefault(m, []).append((p, np.array(f), np.repeat(n[None], 4, 0), langs))
    for x0, x1, y0, y1, z0, z1, m in BINNEN:
        lg = (1, 0, 0) if x1 - x0 > y1 - y0 else (0, 1, 0)
        for a, lo, hi in ((0, x0, x1), (1, y0, y1), (2, z0, z1)):
            for v, sg in ((lo, -1), (hi, 1)):
                r = [[x0, x1], [y0, y1], [z0, z1]]; b, c = [k for k in range(3) if k != a]
                q = []
                for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                    w = [0, 0, 0]; w[a] = v; w[b] = r[b][i]; w[c] = r[c][j]; q.append(w)
                n = [0, 0, 0]; n[a] = sg
                quad(q, n, m, lg)
    ys = np.arange(309.7, 531, 20.0); hw = [half_op(T, y, [VLOER_Z])[0] - 4 for y in ys]
    for y0, y1, a, b in zip(ys, ys[1:], hw, hw[1:]):
        quad([(-a, y0, VLOER_Z), (a, y0, VLOER_Z), (b, y1, VLOER_Z), (-b, y1, VLOER_Z)], (0, 0, 1), 'teak', (0, 1, 0))
    return uit


def antislip(delen, cel=2.0):
    """Afstand (mm, hooguit 255) van elk punt op het dek tot de rand ervan, per cel van 2 cm; 0 = geen dek.
    Zo weet het spel waar de gladde rand langs het dek ophoudt en de antislipverf begint."""
    T = np.vstack([P[F] for P, F, N, c in delen[ROMP] if KLEUR[c] == 'dek' and N[:, 2].mean() > .7])[:, :, :2]
    xs = np.arange(-140, 141, cel); ys = np.arange(-4, 726, cel); X, Y = np.meshgrid(xs, ys); binnen = np.zeros(X.shape, bool)
    for a, b, c in T:
        d = [(q[0] - p[0]) * (Y - p[1]) - (q[1] - p[1]) * (X - p[0]) for p, q in ((a, b), (b, c), (c, a))]
        binnen |= (np.minimum.reduce(d) >= -1e-6) | (np.maximum.reduce(d) <= 1e-6)
    tel = {}
    for t in T:
        for p, q in ((0, 1), (1, 2), (2, 0)):
            k = tuple(sorted((tuple(t[p].round(2)), tuple(t[q].round(2)))))
            tel[k] = tel.get(k, 0) + 1
    af = np.full(X.shape, 25.5)
    for (a, b), n in tel.items():      # rand = zijde van maar een driehoek; op de hartlijn komen bakboord en stuurboord samen
        if n > 1 or a == b or max(abs(a[0]), abs(b[0])) < .1:
            continue
        dx, dy = b[0] - a[0], b[1] - a[1]; u = np.clip(((X - a[0]) * dx + (Y - a[1]) * dy) / (dx * dx + dy * dy), 0, 1)
        af = np.minimum(af, np.hypot(X - a[0] - u * dx, Y - a[1] - u * dy))
    # het spel leest dit als plaatje: breedte = langsscheeps, hoogte = dwarsscheeps
    return dict(nx=len(ys), nz=len(xs), x0=(ys[0] - Y0) / 100, z0=xs[0] / 100, cel=cel / 100), np.round(np.where(binnen, af, 0) * 10).astype('u1').T.tobytes()


def loopkaart(T):
    """Per cel van 5 cm: hoogtes (cm boven WL) waar je kunt staan, met minstens 1,30 m vrij erboven. Hoogste eerst."""
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); keep = np.abs(n[:, 2]) > 1e-6; T = T[keep]
    xs = np.arange(-147.5, 150, 5.0); ys = np.arange(-45.0, 735, 5.0); lo = T.min(1); hi = T.max(1)
    kaart = []; e1 = T[:, 1] - T[:, 0]; e2 = T[:, 2] - T[:, 0]; det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
    for y in ys:
        m = np.nonzero((lo[:, 1] <= y) & (hi[:, 1] >= y))[0]
        for x in xs:
            k = m[(lo[m, 0] <= x) & (hi[m, 0] >= x)]; hs = []
            if len(k):
                dx = x - T[k, 0, 0]; dy = y - T[k, 0, 1]
                u = (dx * e2[k, 1] - dy * e2[k, 0]) / det[k]; v = (dy * e1[k, 0] - dx * e1[k, 1]) / det[k]
                g = (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
                z = np.sort(T[k[g], 0, 2] + u[g] * e1[k[g], 2] + v[g] * e2[k[g], 2])
                z = z[np.concatenate(([True], np.diff(z) > .5))] if len(z) else z
                for i, h in enumerate(z):
                    if (i == len(z) - 1 or z[i + 1] - h >= 130) and h > 50:
                        hs.append(int(round(h - WL)))
            kaart.append(sorted(hs, reverse=True)[:3])
    # zwemplateau: de kieren tussen de latten dichten, daar zak je niet doorheen
    for iz in range(len(xs)):
        r = [ix for ix in range(len(ys)) if ys[ix] < 6 and any(20 < h < 40 for h in kaart[ix * len(xs) + iz])]
        for ix in range(min(r), max(r)) if r else ():
            if not kaart[ix * len(xs) + iz]:
                kaart[ix * len(xs) + iz] = [27]
    return dict(x0=(ys[0] - Y0) / 100, z0=xs[0] / 100, cel=.05, nx=len(ys), nz=len(xs), h=kaart)


def main():
    delen = lees()
    huid = np.vstack([P[F] for nr in (ONDER, ROMP) for P, F, N, c in delen[nr] if plek(nr, (P, F, N, c))[0] == 'vast'])
    binnen = dozen(huid)
    draai = {'vast': (0, 0, 0), 'deur': spel((DEUR[0], DEUR[1], 0 + WL)), 'schroef': spel((0, SCHROEF[0], SCHROEF[1])), 'roer': spel((0, ROER_Y, WL))}
    groep = {}
    for nr, vls in enumerate(delen):
        for vl in vls:
            groep.setdefault(plek(nr, vl), []).append((nr,) + vl)
    for m, l in binnen.items():
        groep.setdefault(('vast', m), []).extend((-1, P, F, N, np.array(g, float)) for P, F, N, g in l)
    stukken = []; data = b''
    for (ond, mat), vls in sorted(groep.items()):
        V, I, NN, UV = [], [], [], []; o = 0
        for nr, P, F, N, c in vls:
            Q = spel(P) - draai[ond]; M = N[:, [1, 2, 0]].copy()
            if ond == 'schroef':       # in het model rechtsdraaiend getekend; de Thor heeft een linksdraaiende schroef
                Q[:, 2] *= -1; M[:, 2] *= -1; F = F[:, [0, 2, 1]]
            if mat == 'letter' and Q[:, 2].mean() < 0:      # naam aan bakboord: in het model in spiegelschrift
                x = spel(np.vstack([q[1] for q in vls if spel(q[1])[:, 2].mean() < 0])); xm = x[:, 0].min() + x[:, 0].max()
                Q[:, 0] = xm - Q[:, 0]; M[:, 0] *= -1; F = F[:, [0, 2, 1]]
            if mat in ('teak', 'mahonie', 'hout', 'berghout'):
                g = c[[1, 2, 0]] if nr == -1 else np.array((1., 0, 0)) if mat == 'berghout' or nr == ROMP else nerf(Q)
                n = M.mean(0); d = np.cross(n, g); d = d / max(np.linalg.norm(d), 1e-6)
                UV.append(np.stack([Q @ g, Q @ d], 1))
            else:
                UV.append(Q[:, [0, 2]] if abs(M[:, 1]).mean() > .7 else Q[:, [0, 1]])
            V.append(Q); NN.append(M); I.append(F + o); o += len(Q)
        V, NN, UV, I = map(np.vstack, (V, NN, UV, I))
        lo, hi = V.min(0), V.max(0)
        blok = np.round((V - lo) / np.maximum(hi - lo, 1e-9) * 65535).astype('<u2').tobytes()
        blok += np.round(NN * 127).astype('i1').tobytes()
        while len(blok) % 4:
            blok += b'\0'
        blok += UV.astype('<f4').tobytes()
        # Godot: met de klok mee is de voorkant
        blok += I[:, [0, 2, 1]].astype('<u4').tobytes()
        stukken.append(dict(deel=ond, mat=mat, nv=len(V), nd=len(I), off=len(data), lo=lo.tolist(), hi=hi.tolist())); data += blok
    anti, kaart = antislip(delen); anti['off'] = len(data); data += kaart
    sp = rompmaten(delen)
    alles = np.vstack([P[F] for (d, m), v in groep.items() if d not in ('deur', 'schroef', 'roer') for _, P, F, _, _ in v])
    zs = np.arange(20, 160, 5.0)     # masker: hier hoort geen meerwater (halve breedte min de huid)
    mask = [[round(max(b - 2.0, 0) / 100, 3) for b in half_op(huid, y, zs)] for y in np.arange(-4, 726, 10.0)]
    kop = json.dumps(dict(vloer=(VLOER_Z - WL) / 100, antislip=anti, stukken=stukken, draai={k: list(map(float, v)) for k, v in draai.items()}, spanten=[list(map(float, r)) for r in sp],
                          masker=dict(x0=(-4 - Y0) / 100, dx=.1, y0=(20 - WL) / 100, dy=.05, b=mask), loop=loopkaart(alles))).encode()
    kop += b' ' * (-len(kop) % 4)
    open(OUT, 'wb').write(struct.pack('<I', len(kop)) + kop + data)
    print('%d driehoeken, %.2f MB' % (sum(s['nd'] for s in stukken), os.path.getsize(OUT) / 1e6))
    for s in stukken:
        print('  %-8s %-10s %6d' % (s['deel'], s['mat'], s['nd']))
    a = np.array(sp); print('volume %.2f m3, LCB x %.2f' % (a[:, 1].sum() * .25, (a[:, 0] * a[:, 1]).sum() / a[:, 1].sum()))


main()
