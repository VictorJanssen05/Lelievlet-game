#!/usr/bin/env python3
"""Bouwt data/baldur.bin (motorboot Baldur) uit het Onshape-model tools/bron/Baldur.step.xz, en rekent het gewicht uit.

Gebruik:  python3 -I tools/build_baldur.py     (heeft cadquery-ocp en numpy nodig)
Het model is op ware grootte in mm, maar getekend om te printen: de wanden zijn daar 12 mm dik en de buizen massief. Het
gewicht komt daarom uit het oppervlak maal 3 mm staal. De boot van de radiografische versie (servo, motorhuis) laten we weg;
de motorsteun blijft, daar hangt in het spel de Mercury aan. Niet in het model, hier toegevoegd: de vlonders en de twee
platen (vinnen) onder de spiegel.
Assen: x = stuurboord, y = voor, z = omhoog. In het spel (m): x = voor, y = omhoog, z = stuurboord; nul = zwaartepunt op de
waterlijn. Formaat: zie tools/build_thor.py. Niet met de hand aanpassen.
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
SRC = os.path.join(ROOT, 'tools', 'bron', 'Baldur.step.xz')
OUT = os.path.join(ROOT, 'data', 'baldur.bin')

STAAL, DIK, HOUT, WATER = 7850.0, 0.003, 620.0, 1000.0      # kg/m3, m, kg/m3 (hardhout, gelakt), kg/m3
ROMP = (10, 11, 12)                                          # achterschip, middenschip, voorschip
WEG = (0, 15, 16, 17, 18, 19, 20, 21)                        # servo en motor van het schaalmodel
BUIZEN = {3: 'beting', 4: 'beting', 5: 'beting', 14: 'steun', 22: 'console'}
BANKEN = (6, 7, 8, 9)
ROOD, GEEL, BRUIN = (184, 13, 9), (255, 193, 14), (153, 90, 14)

# De twee platen onder de spiegel, naar achteren (Victor: "gewoon twee platte platen, ertegenaan gelast")
VIN = dict(x0=125.0, x1=400.0, y0=-95.0, y1=300.0, z=190.0, dik=5.0)
VLOER_Z, PLANK, KIER, PLANK_D = 128.0, 92.0, 8.0, 18.0       # vlonders: bovenkant, breedte, kier en dikte (mm)
VLOER_Y = (1046.0, 2822.0)
MOTOR_X, MOTOR_KG = -330.0, 52.0                             # Mercury 25 pk, zelfde als op de RIB
STUUR_Y = 2290.0                                             # hier staat de stuurman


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
        BRepMesh_IncrementalMesh(sh, *((1.5, False, 0.4) if i - 1 in ROMP else (1.0, False, 0.35)), True)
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


def materiaal(nr, c):
    if nr in ROMP:
        return 'rood' if c == ROOD else 'geel' if c == GEEL else 'binnen'
    if nr in BANKEN:
        return 'bank'
    if nr == 22:
        return 'plank' if c == BRUIN else 'staal'
    return 'staal' if nr in BUIZEN else 'binnen'


def fijn(T, maat):
    """Verdeel driehoeken tot elke zijde korter is dan maat (mm)."""
    while True:
        r = np.linalg.norm(T - np.roll(T, -1, 1), axis=2); k = r.argmax(1); g = r.max(1) > maat
        if not g.any():
            return T
        i = np.arange(len(T))[g]; a = T[i, k[g]]; b = T[i, (k[g] + 1) % 3]; c = T[i, (k[g] + 2) % 3]; m = (a + b) / 2
        T = np.concatenate([T[~g], np.stack([a, m, c], 1), np.stack([m, b, c], 1)])


def vlakken(T):
    v = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) / 2
    return T.mean(1), v, np.linalg.norm(v, axis=1)


def half_op(T, y, zs):
    """Halve breedte op lengte y voor elke hoogte in zs."""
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


def doos(x0, x1, y0, y1, z0, z1):
    """Zes vlakken (P, F, N) van een doos; nerf langs y."""
    r = [(x0, x1), (y0, y1), (z0, z1)]; uit = []
    for a in range(3):
        for v, sg in zip(r[a], (-1, 1)):
            b, c = [k for k in range(3) if k != a]; q = np.zeros((4, 3)); q[:, a] = v
            q[:, b] = [r[b][i] for i in (0, 1, 1, 0)]; q[:, c] = [r[c][i] for i in (0, 0, 1, 1)]
            n = np.zeros(3); n[a] = sg
            f = [[0, 1, 2], [0, 2, 3]] if np.cross(q[1] - q[0], q[2] - q[0]) @ n > 0 else [[0, 2, 1], [0, 3, 2]]
            uit.append((q, np.array(f), np.repeat(n[None], 4, 0)))
    return uit


def vlonders(binnen):
    """Planken in de lengte, zo ver als de romp daar breed genoeg is, met leggers eronder."""
    ys = np.linspace(VLOER_Y[0], VLOER_Y[1], 25); uit = []; m3 = 0.0
    hw = np.array([half_op(binnen, y, [VLOER_Z - PLANK_D])[0] for y in ys]) - 8.0
    n = int(hw.max() // (PLANK + KIER)) + 1
    for k in range(-n, n):
        a = k * (PLANK + KIER) + KIER / 2; b = a + PLANK
        ok = hw >= max(abs(a), abs(b))
        if ok.sum() < 5:
            continue
        y0, y1 = ys[ok].min(), ys[ok].max()
        uit += doos(a, b, y0, y1, VLOER_Z - PLANK_D, VLOER_Z); m3 += PLANK * PLANK_D * (y1 - y0) / 1e9
    for y in (1120.0, 1560.0, 2010.0, 2450.0, 2760.0):
        h = half_op(binnen, y, [VLOER_Z - PLANK_D - 14])[0] - 25
        uit += doos(-h, h, y - 25, y + 25, VLOER_Z - PLANK_D - 14, VLOER_Z - PLANK_D - .5); m3 += 2 * h * 50 * 14 / 1e9
    return uit, m3


def main():
    delen = lees()
    huid = np.vstack([P[F] for nr in ROMP for P, F, N, c in delen[nr] if c == ROOD])
    creme = np.vstack([P[F] for nr in ROMP for P, F, N, c in delen[nr] if materiaal(nr, c) == 'binnen'])
    planken, plank_m3 = vlonders(creme)

    # ---- gewicht: elk onderdeel als [naam, kg, zwaartepunt y, z (mm)]
    m = []
    def plaat(naam, T, dik=DIK, deel=1.0):
        C, v, A = vlakken(T); kg = A.sum() / 1e6 * deel * dik * STAAL
        m.append([naam, kg, *(C[:, 1:] * A[:, None]).sum(0) / A.sum()])
    plaat('romp', huid)
    C, v, A = vlakken(creme); dek = (v[:, 2] > .85 * A) & (C[:, 2] > 430) & ((C[:, 1] < 1030) | (C[:, 1] > 2889))
    plaat('dekken', creme[dek])
    for nr, naam in ((1, 'achterschot'), (2, 'voorschot')):
        plaat(naam, np.vstack([P[F] for P, F, N, c in delen[nr]]), deel=.5)
    for naam, nrs, deel in (('beting', (3, 4, 5), .92), ('motorsteun', (14,), .5), ('console', (22,), .8)):
        plaat(naam, np.vstack([P[F] for nr in nrs for P, F, N, c in delen[nr]]), deel=deel)
    lengte = 2 * 4.15                                      # m, beide boorden
    m.append(['buis langs het boord', (lengte + 1.2) * np.pi * .031 * DIK * STAAL, 1950, 700])
    m.append(['berghout', lengte * np.pi / 2 * .030 * DIK * STAAL, 1950, 500])
    m.append(['spanten, oren en lassen', 14.0, 1900, 250])
    v_ = VIN; opp = 2 * (v_['x1'] - v_['x0']) * (v_['y1'] - v_['y0']) / 1e6
    m.append(['vinnen', opp * v_['dik'] / 1000 * STAAL, (v_['y0'] + v_['y1']) / 2, v_['z']])
    staal = sum(r[1] for r in m)
    b = np.vstack([P[F] for nr in BANKEN for P, F, N, c in delen[nr]])
    vol = sum(abs((np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])) / 6).sum()) for q in [np.vstack([P[F] for P, F, N, c in delen[nr]]) for nr in BANKEN])
    m.append(['banken', vol / 1e9 * HOUT, b[:, :, 1].mean(), b[:, :, 2].mean()])
    m.append(['vlonders', plank_m3 * HOUT, sum(VLOER_Y) / 2, VLOER_Z - 9])
    m.append(['motor', MOTOR_KG, MOTOR_X, 640])
    m.append(['tank, accu en kabels', 32.0, 1500, 250])
    leeg = sum(r[1] for r in m)
    m.append(['stuurman', 75.0, STUUR_Y, VLOER_Z + 950])
    kg = sum(r[1] for r in m)
    y0 = sum(r[1] * r[2] for r in m) / kg; zg = sum(r[1] * r[3] for r in m) / kg
    print('staal %.0f kg, leeg %.0f kg, met stuurman %.0f kg, zwaartepunt y %.0f z %.0f mm' % (staal, leeg, kg, y0, zg))
    for r in m:
        print('   %-26s %6.1f kg  y %5.0f  z %4.0f' % tuple(r))

    # ---- de huid in panelen voor de fysica: per vak het oppervlak als vector en het midden
    C, v, A = vlakken(fijn(huid, 40.0)); bodem = v[:, 2] < -.72 * A; spiegel = v[:, 1] < -.5 * A
    st = np.floor(C[:, 1] / 310).astype(int); zijde = (C[:, 0] > 0).astype(int)
    rij = np.where(spiegel, 9, np.where(bodem, (np.abs(C[:, 0]) > 230).astype(int), 2 + np.clip((C[:, 2] - 150) // 130, 0, 3).astype(int)))
    st = np.where(spiegel, 0, st)
    panelen = []
    for s in np.unique(np.stack([st, rij, zijde], 1), axis=0):
        k = (st == s[0]) & (rij == s[1]) & (zijde == s[2]); a = A[k].sum()
        if a > 1500:
            panelen.append([*(C[k] * A[k, None]).sum(0) / a, *v[k].sum(0), int(s[1] < 2)])
    p = np.array(panelen)

    # ---- evenwicht: hoe diep en hoe ver voorover ligt hij stil?
    def drijf(z, hoek):
        d = z - (p[:, 2] + (p[:, 1] - y0) * np.tan(hoek)); d = np.maximum(d, 0) / 1000
        f = 9.81 * WATER * d * -p[:, 5] / 1e6
        return f.sum() / 9.81 - kg, (f * (p[:, 1] - y0)).sum() / 9.81 / 1000
    z, hoek = 230.0, 0.0
    for _ in range(400):
        a, b_ = drijf(z, hoek); z -= a * .15; hoek += b_ * .0004
    print('drijft: waterlijn %.0f mm boven de kiel, boeg %.1f graden omhoog (rest %.1f kg, %.1f kgm)' % (z, np.degrees(hoek), *drijf(z, hoek)))
    wl = z

    def spel(q):
        q = np.asarray(q, float)
        return np.stack([(q[..., 1] - y0) / 1000, (q[..., 2] - wl) / 1000, q[..., 0] / 1000], -1)

    # ---- naam op de boeiplaat, tussen de gele lijst en de buis langs het boord
    B = fijn(huid, 45.0); C, v, A = vlakken(B)
    geel = np.vstack([P for nr in ROMP for P, F, N, c in delen[nr] if c == GEEL])
    lijst = lambda y: geel[np.abs(geel[:, 1] - y) < 45][:, 2].max()
    LANG, HOOG, MID = 540.0, 82.0, 3080.0
    naam = []
    vak = (C[:, 1] > MID - 450) & (C[:, 1] < MID + 450) & (np.abs(v[:, 0]) > .5 * A)
    B, C = B[vak], C[vak]; onder = np.array([lijst(y) for y in C[:, 1]]); g = C[:, 2] > onder - 10
    B = B[g]
    ys = np.arange(MID - 500, MID + 501, 50.0); rand = []
    for y in ys:
        q = B[np.abs(B[:, :, 1] - y) < 45]; rand.append((q[:, 2].max() + lijst(y)) / 2 if len(q) else np.nan)
    rand = np.array(rand); goed = ~np.isnan(rand)
    for zij in (-1, 1):
        q = B[np.sign(B.mean(1)[:, 0]) == zij]; P = q.reshape(-1, 3); F = np.arange(len(P)).reshape(-1, 3)
        n = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]); n /= np.linalg.norm(n, axis=1)[:, None]; N = np.repeat(n, 3, 0)
        # langs de plaat gemeten: daar loopt hij schuin naar binnen
        schuin = np.abs(n[:, 0]).mean(); u = (P[:, 1] - MID) / schuin / LANG
        uv = np.stack([.5 + u * zij, .5 - (P[:, 2] - np.interp(P[:, 1], ys[goed], rand[goed])) / HOOG * .6], 1)
        naam.append((P + N * 1.5, F, N, uv))

    # ---- stukken wegschrijven
    groep = {}
    for nr, vls in enumerate(delen):
        if nr not in WEG:
            for P, F, N, c in vls:
                groep.setdefault(materiaal(nr, c), []).append((P, F, N))
    groep['vlonder'] = planken
    groep['zwart'] = sum((doos(s * VIN['x0'], s * VIN['x1'], VIN['y0'], VIN['y1'], VIN['z'] - VIN['dik'], VIN['z']) if s > 0 else
                          doos(-VIN['x1'], -VIN['x0'], VIN['y0'], VIN['y1'], VIN['z'] - VIN['dik'], VIN['z']) for s in (1, -1)), [])
    groep['naam'] = naam
    stukken = []; data = b''
    for mat, vls in sorted(groep.items()):
        V, I, NN, UV = [], [], [], []; o = 0
        for vl in vls:
            P, F, N = vl[:3]; Q = spel(P); M = N[:, [1, 2, 0]]
            if mat == 'naam':
                UV.append(vl[3])
            elif mat in ('bank', 'vlonder'):           # nerf langs de boot
                UV.append(np.stack([Q[:, 0], Q[:, 1] + Q[:, 2]], 1))
            elif mat == 'plank':                        # nerf dwars
                UV.append(np.stack([Q[:, 2], Q[:, 0] + Q[:, 1]], 1))
            else:
                UV.append(Q[:, [0, 2]] if abs(M[:, 1]).mean() > .7 else Q[:, [0, 1]] if abs(M[:, 2]).mean() > .4 else Q[:, [2, 1]])
            V.append(Q); NN.append(M); I.append(F + o); o += len(Q)
        V, NN, UV, I = map(np.vstack, (V, NN, UV, I)); lo, hi = V.min(0), V.max(0)
        blok = np.round((V - lo) / np.maximum(hi - lo, 1e-9) * 65535).astype('<u2').tobytes()
        blok += np.round(NN * 127).astype('i1').tobytes()
        blok += b'\0' * (-len(blok) % 4) + UV.astype('<f4').tobytes() + I[:, [0, 2, 1]].astype('<u4').tobytes()
        stukken.append(dict(deel='vast', mat=mat, nv=len(V), nd=len(I), off=len(data), lo=lo.tolist(), hi=hi.tolist())); data += blok
    zs = np.arange(20, 900, 20.0)
    alles = np.vstack([huid, creme])
    mask = [[round(max(b - 7.0, 0) / 1000, 3) for b in half_op(alles, y, zs)] for y in np.arange(5, 3990, 80.0)]
    sp = [[*map(lambda x: round(float(x), 4), (*spel(r[:3]), r[4] / 1e6, r[5] / 1e6, r[3] / 1e6)), int(r[6])] for r in panelen]
    kop = dict(stukken=stukken, kg=round(kg, 1), leeg=round(leeg, 1), staal=round(staal, 1), gewichten=[[r[0], round(r[1], 1)] for r in m],
               y0=y0 / 1000, wl=wl / 1000, cg_hoog=(zg - wl) / 1000, stil=hoek, panelen=sp,
               masker=dict(x0=(5 - y0) / 1000, dx=.08, y0=(20 - wl) / 1000, dy=.02, b=mask))
    kop = json.dumps(kop).encode(); kop += b' ' * (-len(kop) % 4)
    open(OUT, 'wb').write(struct.pack('<I', len(kop)) + kop + data)
    print('%d driehoeken, %d panelen, %.2f MB' % (sum(s['nd'] for s in stukken), len(sp), os.path.getsize(OUT) / 1e6))
    for s in stukken:
        print('  %-10s %6d' % (s['mat'], s['nd']))


main()
