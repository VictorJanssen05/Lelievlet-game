#!/usr/bin/env python3
"""Bouwt data/whaly.bin en data/animal.bin: de motorboten van de zeilschool in Harderhaven, getekend naar Victors foto's.

Gebruik:  python3 -I tools/build_bijboten.py     (heeft alleen numpy nodig)
Whaly 435: maten en gewicht van de fabrikant (4,35 x 1,73 m, 184 kg, spiegel 0,52 m); de vorm is van de foto's genomen.
Animal: van deze boot zijn geen papieren bekend. Lengte en breedte zijn geschat uit de foto's (motorkap en mensen als maat),
het gewicht volgt uit de platen: 2,5 mm aluminium op de zijden, 3 mm op de bodem.
Assen hier en in het spel (m): x = voor, y = omhoog, z = stuurboord. Hier is x = 0 de achterkant en y = 0 de onderkant; in het
spel is nul het zwaartepunt op de waterlijn. Formaat: zie tools/build_thor.py. De .bin-bestanden niet met de hand aanpassen.
"""
import json, os, struct
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
WATER = 1000.0


class Model:
    def __init__(self):
        self.groep = {}

    def erbij(self, mat, P, F, N, UV=None):
        P = np.asarray(P, float); F = np.asarray(F, int).reshape(-1, 3); N = np.asarray(N, float)
        if UV is None:                                      # uitslag in meters over de as waar het vlak het meest op staat
            a = np.abs(N); UV = np.where((a[:, 1] > .7)[:, None], P[:, [0, 2]], np.where((a[:, 2] > .4)[:, None], P[:, [0, 1]], P[:, [2, 1]]))
        self.groep.setdefault(mat, []).append((P, F, N, np.asarray(UV, float)))

    def rooster(self, mat, G, naar=None, spiegel=False, UV=None, plat=False):
        """Glad vlak door de punten G[i, j]. naar: punt of richting(en) waar de voorkant naartoe wijst (functie van het midden)."""
        G = np.asarray(G, float); n, m = G.shape[:2]
        P = G.reshape(-1, 3); q = np.arange(n * m).reshape(n, m)
        a, b, c, d = q[:-1, :-1].ravel(), q[1:, :-1].ravel(), q[1:, 1:].ravel(), q[:-1, 1:].ravel()
        F = np.vstack([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
        kr = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
        goed = np.linalg.norm(kr, axis=1) > 1e-10; F, kr = F[goed], kr[goed]
        if naar is not None and (kr * naar(P[F].mean(1))).sum() < 0:
            F = F[:, [0, 2, 1]]; kr = -kr
        uv = None if UV is None else np.asarray(UV, float).reshape(-1, 2)
        if plat:
            P = P[F].reshape(-1, 3); N = np.repeat(kr, 3, 0); uv = None if uv is None else uv[F].reshape(-1, 2)
            F = np.arange(len(P)).reshape(-1, 3)
        else:                                                # punten op dezelfde plek (boeg, hartlijn) delen hun normaal
            _, inv = np.unique(np.round(P, 5), axis=0, return_inverse=True); inv = inv.ravel()
            S = np.zeros((inv.max() + 1, 3))
            for k in range(3):
                np.add.at(S, inv[F[:, k]], kr)
            N = S[inv]
            if spiegel:                                      # op de hartlijn loopt het vlak door aan de andere kant
                N[np.abs(P[:, 2]) < 1e-6, 2] = 0.0
        N = N / np.maximum(np.linalg.norm(N, axis=1), 1e-12)[:, None]
        self.erbij(mat, P, F, N, uv)
        if spiegel:
            s = np.array([1, 1, -1.0]); self.erbij(mat, P * s, F[:, [0, 2, 1]], N * s, uv)

    def doos(self, mat, lo, hi, r=0.0):
        """Rechte doos met rondingen r langs de randen."""
        lo, hi = np.array(lo, float), np.array(hi, float); mid = (lo + hi) / 2; h = (hi - lo) / 2; r = min(r, h.min() * .98)
        for a in range(3):
            b, c = (a + 1) % 3, (a + 2) % 3
            for sg in (-1.0, 1.0):
                k = np.array([-1, -.7, -.35, 0, 1]) if r else np.array([0, 1])
                def lijn(H):
                    if not r: return np.array([-H, H]), np.zeros(2)
                    w = np.linspace(-np.pi / 4, 0, 4); s = np.concatenate([-(H - r) + r * np.sin(w), (H - r) - r * np.sin(w[::-1])])
                    return s, np.concatenate([np.sin(w), -np.sin(w[::-1])])
                sb, nb = lijn(h[b]); sc, nc = lijn(h[c]); B, C = np.meshgrid(sb, sc, indexing='ij'); NB, NC = np.meshgrid(nb, nc, indexing='ij')
                N = np.zeros(B.shape + (3,)); N[..., b] = NB; N[..., c] = NC; N[..., a] = sg * np.sqrt(np.maximum(1 - NB**2 - NC**2, 0))
                P = np.zeros_like(N); P[..., b] = np.clip(B, -h[b] + r, h[b] - r) + r * NB; P[..., c] = np.clip(C, -h[c] + r, h[c] - r) + r * NC
                P[..., a] = sg * (h[a] - r) + r * N[..., a]
                n, m = B.shape; q = np.arange(n * m).reshape(n, m)
                F = np.vstack([np.stack([q[:-1, :-1].ravel(), q[1:, :-1].ravel(), q[1:, 1:].ravel()], 1), np.stack([q[:-1, :-1].ravel(), q[1:, 1:].ravel(), q[:-1, 1:].ravel()], 1)])
                if sg < 0: F = F[:, [0, 2, 1]]
                self.erbij(mat, P.reshape(-1, 3) + mid, F, N.reshape(-1, 3))

    def buis(self, mat, pts, r, n=10, dicht=False, touw=False):
        """Buis of touw door de punten."""
        p = np.asarray(pts, float); t = np.gradient(p, axis=0)
        if dicht: t[0] = t[-1] = p[1] - p[-2]
        t /= np.linalg.norm(t, axis=1)[:, None]
        op = np.array([0, 1.0, 0]) if abs(t[0][1]) < .9 else np.array([1.0, 0, 0]); ring, nor, uv = [], [], []; s = 0.0
        for i in range(len(p)):
            op = op - t[i] * (op @ t[i]); op /= np.linalg.norm(op); z = np.cross(t[i], op)
            s += np.linalg.norm(p[i] - p[i - 1]) if i else 0.0
            h = np.linspace(0, 2 * np.pi, n + 1); d = op * np.cos(h)[:, None] + z * np.sin(h)[:, None]
            ring.append(p[i] + d * (r[i] if np.ndim(r) else r)); nor.append(d)
            uv.append(np.stack([h / (2 * np.pi), np.full(n + 1, s)] if touw else [np.full(n + 1, s), h * .02], 1))
        q = np.arange(len(p) * (n + 1)).reshape(len(p), n + 1)
        F = np.vstack([np.stack([q[:-1, :-1].ravel(), q[1:, 1:].ravel(), q[1:, :-1].ravel()], 1), np.stack([q[:-1, :-1].ravel(), q[:-1, 1:].ravel(), q[1:, 1:].ravel()], 1)])
        P, N = np.vstack(ring), np.vstack(nor); kr = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
        if (kr * N[F[:, 0]]).sum() < 0: F = F[:, [0, 2, 1]]
        self.erbij(mat, P, F, N, np.vstack(uv))
        if not dicht:
            for i, sg in ((0, -1), (-1, 1)):
                P = np.vstack([p[i], ring[i]]); F = np.array([[0, k, k + 1] for k in range(1, n + 1)])
                if np.cross(P[1] - P[0], P[2] - P[0]) @ (t[i] * sg) < 0: F = F[:, [0, 2, 1]]
                self.erbij(mat, P, F, np.repeat((t[i] * sg)[None], n + 2, 0))

    def plaat(self, mat, hoeken, dik, UV=None):
        """Vlakke plaat: hoeken is de voorkant, linksonder, rechtsonder, rechtsboven, linksboven."""
        h = np.asarray(hoeken, float); n = np.cross(h[1] - h[0], h[3] - h[0]); n /= np.linalg.norm(n); a = h - n * dik
        self.erbij(mat, h, [[0, 1, 2], [0, 2, 3]], np.repeat(n[None], 4, 0), UV)
        self.erbij(mat + '_kant', a, [[0, 2, 1], [0, 3, 2]], np.repeat(-n[None], 4, 0))
        for i in range(4):
            j = (i + 1) % 4; q = np.array([h[i], a[i], a[j], h[j]]); k = np.cross(q[1] - q[0], q[2] - q[0]); k /= np.linalg.norm(k)
            self.erbij(mat + '_kant', q, [[0, 1, 2], [0, 2, 3]], np.repeat(k[None], 4, 0))

    def driehoeken(self, *mats):
        return np.vstack([P[F] for m in mats for P, F, N, U in self.groep.get(m, [])])


def spline(t, x, p):
    """Vloeiende lijn (natuurlijke kubische spline) door p op de plekken x."""
    x, p = np.asarray(x, float), np.asarray(p, float); n = len(x); h = np.diff(x); A = np.eye(n); b = np.zeros(p.shape)
    for i in range(1, n - 1):
        A[i, i - 1:i + 2] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]; b[i] = 3 * ((p[i + 1] - p[i]) / h[i] - (p[i] - p[i - 1]) / h[i - 1])
    c = np.linalg.solve(A, b); t = np.atleast_1d(t); i = np.clip(np.searchsorted(x, t) - 1, 0, n - 2); s = t - x[i]; hh = h[i]
    if p.ndim > 1: s, hh = s[:, None], hh[:, None]
    return p[i] + ((p[i + 1] - p[i]) / hh - hh * (2 * c[i] + c[i + 1]) / 3) * s + c[i] * s**2 + (c[i + 1] - c[i]) / (3 * hh) * s**3


glad = lambda a: (lambda t: t * t * (3 - 2 * t))(np.clip(a, 0, 1))


# ------------------------------------------------------------------------------------------------ Whaly 435
def whaly():
    m = Model(); XT, XB, Z0 = 0.44, 2.55, 0.42             # voorkant van de spiegel, begin van de boegronding, halve breedte van de motoruitsparing
    # per hoogtelijn: halve breedte, voorste punt, hoogte midscheeps, hoogte bij de boeg
    BUITEN = [(0.0, 3.62, 0.0, .17), (.34, 3.66, .035, .19), (.60, 3.74, .085, .235), (.70, 3.82, .135, .29), (.785, 3.99, .235, .40), (.825, 4.18, .335, .545)]
    WANG = [(.825, 4.18, .335, .545), (.852, 4.29, .40, .625), (.865, 4.35, .47, .70), (.845, 4.335, .535, .765), (.79, 4.28, .578, .805), (.725, 4.21, .575, .80), (.672, 4.15, .535, .765)]
    BINNEN = [(.672, 4.15, .535, .765), (.655, 4.125, .47, .69), (.645, 4.10, .375, .50), (.62, 4.06, .345, .46)]
    BANK = [(.62, 4.06, .345, .46), (.42, 3.50, .335, .445)]
    WAND = [(.42, 3.50, .335, .445), (.40, 3.46, .315, .425), (.385, 3.42, .155, .19), (.36, 3.38, .14, .165)]
    VLOER = [(.36, 3.38, .14, .165), (0.0, 3.36, .135, .16)]
    x0 = np.concatenate([np.linspace(0, 1, 34), 1 + np.linspace(0, 1, 34)[1:]])

    def lijn(W, L, y0, y1, u=x0):
        a = np.clip(u - 1, 0, 1) * np.pi / 2; e = 2 / 2.7
        x = np.where(u <= 1, XT + (XB - XT) * u, XB + (L - XB) * np.sin(a)**e); z = W * np.where(u <= 1, 1.0, np.maximum(np.cos(a), 0)**e)
        z = np.where(u >= 2, 0.0, z) * (1 - .035 * glad((1.3 - x) / 1.3))
        return np.stack([x, y0 + (y1 - y0) * glad((x - 1.2) / (L - 1.2) * .5) * 2, z], -1)

    def vlak(tab, per, u=x0, glad_=True):
        t = np.linspace(0, len(tab) - 1, (len(tab) - 1) * per + 1); q = spline(t, np.arange(len(tab)), tab) if glad_ and len(tab) > 2 else np.array([np.interp(t, np.arange(len(tab)), np.array(tab)[:, k]) for k in range(4)]).T
        return np.stack([lijn(*r, u=u) for r in q], 1)

    uit = lambda C: C - np.stack([np.minimum(C[:, 0], 2.6), np.full(len(C), .33), 0 * C[:, 2]], 1)
    naar_in = lambda C: np.array([0, 1.0, 0]) - np.stack([np.maximum(C[:, 0] - 2.6, 0) * .8, 0 * C[:, 0], C[:, 2]], 1)
    m.rooster('romp', vlak(BUITEN, 5), uit, True)
    m.rooster('romp', vlak(WANG, 5), uit, True)
    m.rooster('binnen', vlak(BINNEN, 4), naar_in, True)
    for tab in (BANK, VLOER):
        m.rooster('binnen' if tab is BANK else 'vloer', vlak(tab, 3), lambda C: np.array([0, 1.0, 0]), True)
    m.rooster('binnen', vlak(WAND, 4), naar_in, True)
    # de stootrand: een lip op de knik van de romp
    h = np.linspace(-np.pi / 2, np.pi / 2, 7); rand = lijn(*WANG[0]); d = np.gradient(rand, axis=0); nz = np.stack([-d[:, 2], 0 * d[:, 0], d[:, 0]], 1); nz /= np.linalg.norm(nz, axis=1)[:, None]
    m.rooster('romp', np.stack([rand + nz * .016 * np.cos(a) + np.array([0, .016 * np.sin(a), 0]) for a in h], 1), uit, True)
    # achterkant: twee ronde drijvers met de motor ertussen
    ring = [np.array([[XT, .055, Z0]])] + [vlak(BUITEN, 5, np.zeros(1))[0][6:]] + [vlak(WANG, 5, np.zeros(1))[0][1:-6]]
    ring = np.vstack(ring); top = ring[-1]; ring = np.vstack([ring, [[XT, top[1] - .003, Z0 + .10], [XT, top[1] - .012, Z0 + .05], [XT, top[1] - .04, Z0 + .012], [XT, top[1] - .08, Z0], [XT, .3, Z0], [XT, .1, Z0], [XT, .055, Z0]]])
    s = np.sin(np.linspace(0, 1, 22) * np.pi / 2); pod = []
    for t in s:
        boven, onder, zij = (1 - t**2.6)**(1 / 2.6), (1 - t**7)**(1 / 7) * (1 - .25 * t), (1 - t**5)**(1 / 5)
        r = ring.copy(); r[:, 0] = XT * (1 - t); y = r[:, 1] - .25; r[:, 1] = .25 + np.where(y > 0, y * boven, y * onder); r[:, 2] = .64 + (r[:, 2] - .64) * zij; pod.append(r)
    m.rooster('romp', np.array(pod), lambda C: C - np.array([.35, .28, 0]) - np.stack([0 * C[:, 0], 0 * C[:, 0], np.sign(C[:, 2]) * .64], 1), True)
    m.doos('romp', (XT - .10, .05, -Z0 - .005), (XT, .505, Z0 + .005), .02)
    m.doos('zwart', (XT - .115, .33, -.17), (XT + .012, .525, .17), .01)                                  # de plaat waar de motor op klemt
    schot = vlak([BINNEN[0], BINNEN[1], BINNEN[2], BINNEN[3], BANK[1], WAND[2], VLOER[0], VLOER[1]], 1, np.zeros(1), False)[0]
    m.rooster('binnen', np.array([np.where([[True, i == 0, True]], q, q) if i else q * np.array([1, 0, 1]) + np.array([0, .13, 0]) for i, q in ((0, schot), (1, schot))]) + np.array([.001, 0, 0]), lambda C: np.array([1.0, 0, 0]), True)
    m.rooster('binnen', np.array([[[XT + .001, y, z] for y in (.33, top[1] - .004)] for z in (Z0, .60, .69)]), lambda C: np.array([1.0, 0, 0]), True)
    # nokken waar het touw doorheen loopt: 8 aan elke kant en een op de boeg
    dicht = np.linspace(0, 2, 1601); lang = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(lijn(*WANG[3], u=dicht), axis=0), axis=1))])
    plekken = np.linspace(.12, lang[-1], 9); touw = []
    tt = np.linspace(2.55, 5.7, 13); bult = np.minimum(1, np.minimum(np.linspace(0, 1, 13), np.linspace(1, 0, 13)) * 3.2)**.7
    prof = spline(tt, np.arange(len(WANG)), WANG)
    for i, l in enumerate(plekken):
        us = np.interp([l - .034, l - .026, l, l + .026, l + .034] if i < 8 else [l - .034, l - .026, l], lang, dicht); G = np.stack([lijn(*r, u=us) for r in prof], 1)
        n = np.cross(np.gradient(G, axis=0), np.gradient(G, axis=1)); n /= np.linalg.norm(n, axis=2)[..., None] + 1e-12
        mid = G.mean((0, 1)); n *= np.sign((n * (G - np.array([min(mid[0], 2.6), .42, mid[2] * .75]))).sum()) or 1
        op = np.array([-.004, 1, 1, 1, -.004] if i < 8 else [-.004, 1, 1])[:, None] * bult[None] * .034
        G = G + n * op[..., None]
        if i == 8: G[-1, :, 2] = 0
        m.rooster('romp', G, lambda C, mm=mid: C - np.array([min(mm[0], 2.6), .40, mm[2] * .75]), True)
        k = 7; touw.append(G[2, k] - n[2, k] * .012)
    pts = []
    for a, b, la, lb in zip(touw[:-1], touw[1:], plekken[:-1], plekken[1:]):
        for t in np.linspace(0, 1, 9)[:-1]:
            u = np.interp(la + (lb - la) * t, lang, dicht); q = lijn(*spline([4.0], np.arange(len(WANG)), WANG)[0], u=np.array([u]))[0]
            recht = a + (b - a) * t; pts.append(q + np.array([0, .013, 0]) if 0 < t < 1 else recht)
            if 0 < t < 1: pts[-1] = recht * .45 + pts[-1] * .55 + np.array([0, .004, 0])
    pts.append(touw[-1]); pts = np.array(pts); heel = np.vstack([pts, (pts * np.array([1, 1, -1]))[-2::-1]])
    m.buis('touw_zwart', heel, .0085, 8, touw=True)
    # sleepoog op de boeg, met een lichte lijn erdoor
    m.doos('romp', (3.74, .285, -.026), (3.875, .39, .026), .012)
    a = np.linspace(-np.pi / 2, np.pi / 2, 12); m.buis('staal', [[3.87 + .055 * np.cos(q), .335 + .032 * np.sin(q), 0] for q in a], .006, 8)
    # losse banken: vierkante bakken tussen de zijbanken
    for x in (1.42, 2.62):
        m.doos('binnen', (x, .135, -.40), (x + .30, .385, .40), .03)
    for i in range(9):                                                                                    # antislip op de vloer
        for z in np.linspace(-.27, .27, 7):
            m.doos('vloer', (.62 + i * .3 + .02, .138, z - .036), (.62 + i * .3 + .26, .1475 + .006 * (i > 7), z + .036), .004) if not 1.3 < .62 + i * .3 + .14 < 1.75 and not 2.5 < .62 + i * .3 + .14 < 2.95 else None
    # tank en benzineslang
    m.doos('tank', (.52, .145, .02), (.88, .365, .28), .04); m.buis('zwart', [[.70, .365, .15], [.70, .40, .15]], .03, 12)
    m.buis('zwart', spline(np.linspace(0, 4, 26), range(5), [[.62, .37, .20], [.55, .44, .19], [.47, .53, .12], [.42, .60, .07], [.38, .66, .05]]), .006, 6)
    # het nummerbord hangt aan touwtjes over de boeg-schouder, aan beide kanten
    for zij in (1.0, -1.0):
        # raakt de stootrand onder en de wang boven; leunt daarom iets naar buiten
        xa, xb = 2.38, 3.18
        def op_wang(x, r):
            q = lijn(*r); return np.array([x, np.interp(x, q[:, 0], q[:, 1]), np.interp(x, q[:, 0], q[:, 2])])
        ond, bov = (WANG[0][0] + .022,) + WANG[0][1:], (WANG[3][0] + .024,) + WANG[3][1:]
        h = [op_wang(xa, ond), op_wang(xb, ond), op_wang(xb, bov), op_wang(xa, bov)]; laag = np.array([0, .012, 0])
        z = max(h[0][2], h[3][2], h[1][2] + .03); z2 = max(h[1][2], h[2][2], z - .22)
        for q, zz in zip(h, (z, z2, z2, z)): q[2] = zz + .034
        h = [h[0] - laag, h[1] - laag, h[2] - laag, h[3] - laag]; s_ = np.array([1, 1, zij])
        hh = [q * s_ for q in h]; hh = hh if zij > 0 else [hh[1], hh[0], hh[3], hh[2]]
        m.plaat('bord', hh, .008, [[0, 1], [1, 1], [1, 0], [0, 0]])
        for q, i in ((h[3], 5), (h[2], 6)):
            eind = min(touw, key=lambda e: abs(e[0] - q[0]))
            m.buis('touw_rood', [(q + np.array([.03 if i == 5 else -.03, -.025, .004])) * s_, (eind * .5 + q * .5 + np.array([0, .02, .022])) * s_, (eind + np.array([0, .01, .006])) * s_], .0035, 6, touw=True)
        # logo achter op de wang
        us = np.interp(np.linspace(.86, 1.34, 15), lijn(*WANG[2])[:, 0], x0); r = spline(np.linspace(.35, 2.6, 9), np.arange(len(WANG)), WANG)
        G = np.stack([lijn(q[0] + .007, *q[1:], u=us) for q in r], 1) * s_
        U, V = np.meshgrid(np.linspace(0, 1, 15), np.linspace(1, 0, 9), indexing='ij'); U = U if zij > 0 else 1 - U
        m.rooster('logo', G, lambda C, s=zij: np.array([0, 0, s]), UV=np.stack([U, V], -1))
    # landvast voorop
    m.buis('touw', spline(np.linspace(0, 6, 60), range(7), [[4.12, .81, 0], [4.02, .80, .10], [3.93, .60, .16], [3.80, .49, .02], [3.60, .475, -.18], [3.40, .47, .02], [3.62, .485, .16]]), .007, 8, touw=True)
    huid = m.driehoeken('romp')
    gew = [['romp van polyetheen', 184.0, 1.98, .33], ['Mercury 15 pk', 52.0, .26, .62], ['tank en uitrusting', 18.0, .75, .25], ['stuurman', 75.0, .98, .62]]
    return m, gew, dict(L=4.35, XT=XT, hoog=.9)


# ------------------------------------------------------------------------------------------------ Animal
def animal():
    m = Model(); L = 5.0
    x = np.concatenate([np.linspace(0, 2.8, 24), np.linspace(2.8, L, 40)[1:]])
    f = lambda xs, ys: (lambda q: spline(np.asarray(q, float), xs, np.array(ys, float)))
    boord_z, boord_y = f([0, 1.2, 2.4, 3.6, 4.4, L], [.665, .745, .775, .72, .60, .45]), f([0, 1.2, 2.4, 3.6, 4.4, L], [.425, .435, .465, .555, .655, .755])
    lijst_z, lijst_y = f([0, 1.2, 2.4, 3.6, 4.4, L], [.635, .70, .725, .665, .545, .405]), f([0, 1.2, 2.4, 3.6, 4.4, L], [.165, .18, .215, .32, .47, .665])
    kim_z = f([0, 1.2, 2.4, 3.6, 4.4, L], [.57, .62, .635, .56, .45, .335])
    kiel = lambda q: .645 * np.clip((np.asarray(q, float) - 2.75) / (L - 2.75), 0, 1)**2.15
    kim_y = lambda q: kiel(q) + .012 + .0 * q
    lijn = lambda fy, fz, q=x: np.stack([q, fy(q), fz(q)], -1)
    mix = lambda A, B, n, b=0.0: np.stack([A + (B - A) * t + np.array([0, 0, b * 4 * t * (1 - t)]) for t in np.linspace(0, 1, n)], 1)
    hart = lijn(kiel, lambda q: 0 * q); kim = lijn(kim_y, kim_z); lst = lijn(lijst_y, lijst_z); brd = lijn(boord_y, boord_z)
    uit = lambda C: C - np.stack([C[:, 0], np.full(len(C), .33), 0 * C[:, 0]], 1); omlaag = lambda C: np.array([0, -1.0, 0]); omhoog = lambda C: np.array([0, 1.0, 0])
    m.rooster('bodem', mix(hart, kim, 7), omlaag, True)
    m.rooster('bodem', mix(kim, lst, 6, .012), uit, True)
    m.rooster('romp', mix(lst, brd, 6, .006), uit, True)
    # witte stootstrip op de naad en de ombuiging van het boord
    def profiel(basis, w, h_, punten, mat):
        d = np.gradient(basis, axis=0); n = np.stack([-d[:, 2], 0 * d[:, 0], d[:, 0]], 1); n /= np.linalg.norm(n, axis=1)[:, None]
        m.rooster(mat, np.stack([basis + n * a * w + np.array([0, b * h_, 0]) for a, b in punten], 1), lambda C: C - np.stack([C[:, 0], np.interp(C[:, 0], basis[:, 0], basis[:, 1]), np.sign(C[:, 2]) * (np.interp(C[:, 0], basis[:, 0], basis[:, 2]) - w * .2)], 1), True)
    a = np.linspace(-np.pi / 2, np.pi / 2, 7)
    profiel(lst, .016, .021, [(np.cos(q), np.sin(q)) for q in a], 'strip')
    a = np.linspace(-np.pi * .45, np.pi * 1.45, 13)
    profiel(brd, .020, .015, [(np.cos(q), np.sin(q)) for q in a], 'strip')
    # spiegel achter, het voorboord en de plaat daarboven
    rand = lambda i, d=0.0: np.array([hart[i], kim[i], lst[i], brd[i]])
    for i, r in ((0, -1.0), (-1, 1.0)):
        q = rand(i); hoog = q[-1, 1]; lo = np.stack([np.full(4, q[0, 0]), np.array([q[0, 1], kim[i][1], lst[i][1], hoog]), q[:, 2]], 1)
        bov = lo.copy(); bov[:, 1] = hoog
        m.rooster('romp', np.array([lo, bov]), lambda C, r=r: np.array([r, 0, 0]), True, plat=True)
        m.rooster('binnen', np.array([lo, bov]) - np.array([r * .006, 0, 0]), lambda C, r=r: np.array([-r, 0, 0]), True, plat=True)
    m.buis('strip', [[L + .004, boord_y(L)[0], z] for z in np.linspace(-.45, .45, 9)], .017, 10)
    m.buis('strip', [[-.002, .425, z] for z in np.linspace(-.665, .665, 9)], .014, 10)
    m.doos('binnen', (.006, .10, -.20), (.045, .455, .20), .004); m.doos('romp', (-.02, .20, -.17), (.0, .455, .17), .004)      # versterkte spiegel voor de motor
    # binnenkant: dezelfde platen, 4 mm naar binnen, en een vlakke vloer
    d = np.array([0, .004, -.004]); d2 = np.array([0, .006, 0])
    m.rooster('binnen', mix(lst, brd, 5, .006) + d * np.array([1, 0, 1]), lambda C: -uit(C), True); m.rooster('binnen', mix(kim, lst, 5, .012) + d, lambda C: -uit(C), True)
    m.rooster('binnen', mix(hart, kim, 5) + d2, omhoog, True)
    vx = np.linspace(.30, 3.55, 30); vz = np.minimum(kim_z(vx) - .006, .66); vy = np.maximum(.055, kiel(vx) + .02)
    m.rooster('vloer', np.stack([np.stack([vx, vy, vz * t], 1) for t in np.linspace(0, 1, 5)], 1), omhoog, True)
    # spanten om de halve meter
    for xs in np.arange(.55, 4.4, .55):
        q = np.array([xs]); p = [lijn(kim_y, kim_z, q)[0] + [0, .03, -.012], lijn(lijst_y, lijst_z, q)[0] + [0, 0, -.016], lijn(boord_y, boord_z, q)[0] + [0, -.015, -.014]]
        for z in (1.0, -1.0):
            for k in range(2):
                a_, b_ = p[k] * [1, 1, z], p[k + 1] * [1, 1, z]; t = (b_ - a_); inn = np.array([0, 0, -z * .028])
                G = [[a_ + [-.016, 0, 0], b_ + [-.016, 0, 0]], [a_ + [-.013, 0, 0] + inn, b_ + [-.013, 0, 0] + inn], [a_ + [.013, 0, 0] + inn, b_ + [.013, 0, 0] + inn], [a_ + [.016, 0, 0], b_ + [.016, 0, 0]]]
                m.rooster('binnen', G, lambda C, z=z: np.array([0, 0, -z]), plat=True)
    # driehoekige dekjes in de hoeken achter, bank midscheeps, lage bak voorin
    for z in (1.0, -1.0):
        y = .418; h = np.array([[.01, y, z * .655], [.44, y, z * .685], [.30, y, z * .52], [.01, y, z * .26]])
        m.rooster('dekje', [[h[0], h[3]], [h[1], h[2]]], omhoog); m.rooster('dekje', [[h[1], h[2]], [h[1] - [0, .05, 0], h[2] - [0, .05, 0]]], lambda C: np.array([1.0, 0, 0])); m.rooster('dekje', [[h[2], h[3]], [h[2] - [0, .05, 0], h[3] - [0, .05, 0]]], lambda C, z=z: np.array([.5, 0, -z]))
    def bank(x0_, x1, y0, y1, mat='binnen', r=.012):
        for a_, b_ in ((x0_, x1),):
            w = min(np.interp(y1, [float(lijst_y(q)[0]), float(boord_y(q)[0])], [float(lijst_z(q)[0]), float(boord_z(q)[0])]) for q in (a_, b_)) - .008
            m.doos(mat, (a_, y0, -w), (b_, y1, w), r)
    bank(1.92, 2.26, .31, .335); bank(.50, .78, .30, .335)
    # onder de middelste bank en voor de voorste bak een schot dat de vorm van de romp volgt
    def schot(xs, y0, y1, r):
        ys = np.linspace(y0, y1, 5); ws = [np.interp(b, [float(kim_y(xs)), float(lijst_y(xs)[0]), float(boord_y(xs)[0])], [float(kim_z(xs)[0]), float(lijst_z(xs)[0]), float(boord_z(xs)[0])]) - .008 for b in ys]
        m.rooster('binnen', [[[xs, b, 0], [xs, b, float(w)]] for b, w in zip(ys, ws)], lambda C: np.array([r, 0, 0]), True)
    schot(1.93, .06, .31, -1.0); schot(2.25, .06, .31, 1.0); schot(3.62, .10, .40, -1.0)
    q = np.linspace(3.62, 4.62, 12); y = np.maximum(.40 + (q - 3.62) * .06, lijst_y(q) * 0 + kiel(q) + .03); w = np.array([np.interp(b, [float(kim_y(a)), float(lijst_y(a)[0]), float(boord_y(a)[0])], [float(kim_z(a)[0]), float(lijst_z(a)[0]), float(boord_z(a)[0])]) for a, b in zip(q, y)]) - .008
    m.rooster('dekje', np.stack([np.stack([q, y, w * t], 1) for t in np.linspace(0, 1, 4)], 1), omhoog, True)
    m.doos('hout', (4.60, .60, -.38), (4.69, .70, .38), .012)                                               # houten balk in de boeg
    m.doos('roest', (4.36, .452, -.17), (4.52, .50, -.07), .006); m.doos('roest', (4.36, .452, .07), (4.52, .50, .17), .006)
    m.doos('kussen', (1.90, .336, -.50), (2.30, .378, .42), .018)                                          # het lichtblauwe matje van de foto
    m.doos('tank', (.62, .06, -.22), (.98, .265, .04), .04); m.buis('zwart', [[.80, .265, -.09], [.80, .298, -.09]], .028, 12)
    m.buis('zwart', spline(np.linspace(0, 4, 26), range(5), [[.66, .27, -.05], [.42, .36, .06], [.16, .47, .08], [.05, .54, .07], [-.02, .60, .05]]), .006, 6)
    # touwbos op het voordek en de landvast om de balk
    a = np.linspace(0, 5 * 2 * np.pi, 110); m.buis('touw', np.stack([4.02 + (.15 + .012 * np.sin(a * 2.3)) * np.cos(a) * 1.25, .455 + .0055 * a / np.pi + .004 * np.sin(a * 3.1), .06 + (.13 + .015 * np.cos(a * 1.7)) * np.sin(a)], 1), .006, 7, touw=True)
    for k in range(4):
        a = np.linspace(0, 2 * np.pi, 17); m.buis('touw_licht', np.stack([4.645 + .062 * np.cos(a), .65 + .066 * np.sin(a), np.full(17, .20 + .016 * k)], 1), .008, 8, touw=True)
    # klinknagels: langs de strip, onder het boord en op de spanten
    rij = []
    for q in np.arange(.08, 4.95, .11):
        rij.append((q, .90)); rij.append((q, .13))
    for xs in np.arange(.55, 4.4, .55):
        rij += [(xs, t) for t in (.32, .5, .7)]
    for q, t in rij:
        q1 = np.array([q, q + .01]); A, B = lijn(lijst_y, lijst_z, q1), lijn(boord_y, boord_z, q1); p = A[0] + (B[0] - A[0]) * t + [0, 0, .006 * 4 * t * (1 - t)]
        n = np.cross(A[1] - A[0], B[0] - A[0]); n /= np.linalg.norm(n); n *= np.sign(n[2]); e1 = np.array([1.0, 0, 0]); e2 = np.cross(n, e1)
        for z in (1.0, -1.0):
            s_ = np.array([1, 1, z]); h = np.linspace(0, 2 * np.pi, 7)[:-1]; ring = np.array([e1 * np.cos(k) + e2 * np.sin(k) for k in h])
            P = np.vstack([p + ring * .0062, p + ring * .0038 + n * .0030]) * s_; N = np.vstack([ring * .8 + n * .6, ring * .3 + n * .95]) * s_
            F = [[k, (k + 1) % 6, 6 + (k + 1) % 6] for k in range(6)] + [[k, 6 + (k + 1) % 6, 6 + k] for k in range(6)] + [[6, 6 + k, 7 + k] for k in range(1, 5)]
            F = np.array(F); F = F if np.cross(P[F[-1][1]] - P[F[-1][0]], P[F[-1][2]] - P[F[-1][0]]) @ (n * s_) > 0 else F[:, [0, 2, 1]]
            m.erbij('romp', P, F, N / np.linalg.norm(N, axis=1)[:, None])
    # registratienummer op beide zijden, achter het midden
    for zij in (1.0, -1.0):
        q = np.linspace(1.02, 1.80, 14); A, B = lijn(lijst_y, lijst_z, q), lijn(boord_y, boord_z, q); s_ = np.array([1, 1, zij])
        G = np.stack([(A + (B - A) * t + np.array([0, 0, .006 * 4 * t * (1 - t) + .002])) * s_ for t in np.linspace(.18, .80, 4)], 1)
        U, V = np.meshgrid(np.linspace(0, 1, 14), np.linspace(1, 0, 4), indexing='ij'); U = U if zij > 0 else 1 - U
        m.rooster('letters', G, lambda C, s=zij: np.array([0, 0, s]), UV=np.stack([U, V], -1))
    opp = lambda *g: (np.linalg.norm(np.cross(g[0][:, 1] - g[0][:, 0], g[0][:, 2] - g[0][:, 0]), axis=1) / 2).sum()
    bodem, zij = opp(m.driehoeken('bodem')), opp(m.driehoeken('romp'))
    print('  platen: bodem %.2f m2, zijden %.2f m2' % (bodem, zij))
    gew = [['bodem, 3 mm', bodem * .003 * 2700, 2.2, .10], ['zijden en spiegel, 2,5 mm', zij * .0025 * 2700, 2.2, .35], ['spanten, boord en banken', 34.0, 2.2, .30], ['vloer', 14.0, 1.9, .06],
           ['Yamaha 25 pk', 72.0, -.18, .50], ['tank en uitrusting', 20.0, 1.0, .18], ['stuurman', 75.0, .72, .64]]
    return m, gew, dict(L=L, XT=0.0, hoog=.9)


# ------------------------------------------------------------------------------------------------ motorkap van de Yamaha
def yamaha(m):
    """Grijze Yamaha-kap; nul = waar de spiegel in de klem ligt (Buitenboordmotor.HAAK), op ware grootte."""
    def lof(tab, mat, e=4.0, n=40, top=True):
        h = np.linspace(0, 2 * np.pi, n + 1); R = []
        for y, x0, x1, b, hel in tab:
            c, s = np.cos(h), np.sin(h); px = (x0 + x1) / 2 + (x1 - x0) / 2 * np.sign(c) * np.abs(c)**(2 / e); pz = b * np.sign(s) * np.abs(s)**(2 / e)
            R.append(np.stack([px, y + hel * (px - (x0 + x1) / 2), pz * (1 - .10 * np.clip((px - x0) / (x1 - x0), 0, 1)**2)], 1))
        G = np.array(R); mid = G.reshape(-1, 3).mean(0); m.rooster(mat, G, lambda C: C - mid)
        for i, sg in ((0, -1.0), (-1, 1.0)):
            c = G[i].mean(0); m.rooster(mat, np.array([np.repeat(c[None], n + 1, 0), G[i]]), lambda C, s=sg: np.array([0, s, 0]))
    t = np.linspace(0, 1, 12)
    kap = lambda q: (.150 + .285 * q, -.415 - .012 * np.sin(np.pi * q), .125 - .030 * q**2 - .015 * q, .172 - .010 * q**2, .06 * q)
    rij = [kap(q) for q in t]; y, a, b, w, h = rij[-1]
    rij += [(y + .040 * np.sin(k), a + .055 * (1 - np.cos(k)), b - .055 * (1 - np.cos(k)), w - .050 * (1 - np.cos(k)), h) for k in np.linspace(0, np.pi / 2, 8)[1:]]
    lof(rij, 'kap', 4.6, 56)
    lof([(.135, -.413, .130, .172, 0), (.140, -.420, .136, .178, 0), (.152, -.420, .136, .178, 0), (.157, -.413, .130, .172, 0)], 'motor_zwart', 4.6, 56)
    lof([(-.18, -.20, .03, .062, .0), (-.085, -.27, .045, .085, .10), (-.03, -.33, .075, .125, .06), (.05, -.385, .11, .158, .02), (.137, -.408, .126, .170, 0)], 'kap', 4.0, 48)
    for zij in (1.0, -1.0):
        w = lambda px, py: (.172 - .010 * ((py - .15) / .285)**2) * (1 - .10 * np.clip((px + .415) / .54, 0, 1)**2) * (1 - np.abs(np.clip((px + .145) / .272, -1, 1))**4.6)**(1 / 4.6) + .0012
        def vel(mat, x0, x1, y0, y1, hel=0.0):
            X, V = np.meshgrid(np.linspace(x0, x1, 16), np.linspace(0, 1, 6), indexing='ij'); Y = y0 + (y1 - y0) * V + hel * (X - x0); U = (X - x0) / (x1 - x0)
            m.rooster(mat, np.stack([X, Y, w(X, Y) * zij], -1), lambda C, s=zij: np.array([0, 0, s]), UV=np.stack([U if zij > 0 else 1 - U, 1 - V], -1))
        vel('yamaha', -.335, -.02, .300, .362, .10); vel('streep', -.37, .085, .212, .222, .16); vel('pk', -.372, -.30, .225, .262, .0)


# ------------------------------------------------------------------------------------------------ gewicht, drijven en wegschrijven
def half_op(T, x, ys):
    s = T[:, :, 0] - x; k = (s.min(1) < 0) & (s.max(1) > 0); seg = []
    for t, q in zip(T[k], s[k]):
        p = [t[a] + q[a] / (q[a] - q[b]) * (t[b] - t[a]) for a, b in ((0, 1), (1, 2), (2, 0)) if q[a] * q[b] < 0]
        if len(p) == 2: seg.append(p)
    uit = np.zeros(len(ys))
    if seg:
        g = np.array(seg)[:, :, [2, 1]]
        for i, y in enumerate(ys):
            k = (g[:, 0, 1] - y) * (g[:, 1, 1] - y) < 0
            if k.any():
                h = g[k]; f = (y - h[:, 0, 1]) / (h[:, 1, 1] - h[:, 0, 1]); uit[i] = np.abs(h[:, 0, 0] + f * (h[:, 1, 0] - h[:, 0, 0])).max()
    return uit


def fijn(T, maat):
    while True:
        r = np.linalg.norm(T - np.roll(T, -1, 1), axis=2); k = r.argmax(1); g = r.max(1) > maat
        if not g.any(): return T
        i = np.arange(len(T))[g]; a = T[i, k[g]]; b = T[i, (k[g] + 1) % 3]; c = T[i, (k[g] + 2) % 3]; q = (a + b) / 2
        T = np.concatenate([T[~g], np.stack([a, q, c], 1), np.stack([q, b, c], 1)])


def stukken_van(m, naar, deel):
    stukken, data = [], b''
    for mat, vls in sorted(m.groep.items()):
        o = 0; V, N, U, I = [], [], [], []
        for P, F, n, uv in vls:
            V.append(naar(P)); N.append(n); U.append(uv); I.append(F + o); o += len(P)
        V, N, U, I = map(np.vstack, (V, N, U, I)); lo, hi = V.min(0), V.max(0)
        blok = np.round((V - lo) / np.maximum(hi - lo, 1e-9) * 65535).astype('<u2').tobytes() + np.round(N * 127).astype('i1').tobytes()
        blok += b'\0' * (-len(blok) % 4) + U.astype('<f4').tobytes() + I[:, [0, 2, 1]].astype('<u4').tobytes()
        stukken.append(dict(deel=deel, mat=mat, nv=len(V), nd=len(I), off=len(data), lo=lo.tolist(), hi=hi.tolist())); data += blok
    return stukken, data


def schrijf(naam, m, gew, maat, buiten, extra=None):
    kg = sum(r[1] for r in gew); x0 = sum(r[1] * r[2] for r in gew) / kg; yg = sum(r[1] * r[3] for r in gew) / kg; leeg = kg - gew[-1][1]
    print('  leeg %.0f kg, met stuurman %.0f kg, zwaartepunt x %.2f y %.2f' % (leeg, kg, x0, yg))
    T = fijn(buiten, .04); v = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]) / 2; C = T.mean(1); A = np.linalg.norm(v, axis=1)
    k = (C[:, 1] < .62) & (A > 1e-9); C, v, A = C[k], v[k], A[k]
    bodem = v[:, 1] < -.72 * A; achter = (v[:, 0] < -.5 * A) & ~bodem; st = np.floor(C[:, 0] / .31).astype(int); zijde = (C[:, 2] > 0).astype(int)
    rij = np.where(achter, 9, np.where(bodem, (np.abs(C[:, 2]) > .30).astype(int), 2 + np.clip((C[:, 1] - .10) // .12, 0, 3).astype(int)))
    pan = []
    for s in np.unique(np.stack([st, rij, zijde], 1), axis=0):
        q = (st == s[0]) & (rij == s[1]) & (zijde == s[2]); a = A[q].sum()
        if a > .0015: pan.append([*(C[q] * A[q, None]).sum(0) / a, *v[q].sum(0), int(s[1] < 2)])
    p = np.array(pan); rest = p[:, 4].sum()
    print('  %d panelen, gesloten op %.4f m2 na (dwars %.4f, langs %.4f)' % (len(p), rest, p[:, 5].sum(), p[:, 3].sum()))
    def drijf(y, hoek):
        d = np.maximum(y - (p[:, 1] + (p[:, 0] - x0) * np.tan(hoek)), 0); f = WATER * d * -p[:, 4]
        return f.sum() - kg, (f * (p[:, 0] - x0)).sum()
    y, hoek = .15, 0.0
    for _ in range(4000):
        a, b = drijf(y, hoek); y -= a * .00008; hoek += b * .0002
    print('  drijft: waterlijn %.0f mm boven de onderkant, boeg %.1f graden omhoog (rest %.1f kg, %.1f kgm)' % (y * 1000, np.degrees(hoek), *drijf(y, hoek)))
    wl = y; naar = lambda P: P - np.array([x0, wl, 0]); stukken, data = stukken_van(m, naar, 'vast')
    if extra is not None:
        s2, d2 = stukken_van(extra, lambda P: P, 'kap')
        for s in s2: s['off'] += len(data)
        stukken += s2; data += d2
    alles = m.driehoeken(*[g for g in m.groep if g in ('romp', 'bodem', 'binnen')]); ys = np.arange(.02, maat['hoog'], .02)
    b = [[round(max(q - .007, 0), 3) for q in half_op(alles, x, ys)] for x in np.arange(.005, maat['L'], .08)]
    sp = [[*(round(float(q), 5) for q in (*naar(np.array(r[:3])), *r[3:6])), int(r[6])] for r in pan]
    kop = dict(stukken=stukken, kg=round(kg, 1), leeg=round(leeg, 1), gewichten=[[r[0], round(float(r[1]), 1)] for r in gew], y0=float(x0), wl=float(wl), cg_hoog=float(yg - wl),
               stil=float(hoek), lang=maat['L'], panelen=sp, masker=dict(x0=float(.005 - x0), dx=.08, y0=float(.02 - wl), dy=.02, b=b))
    kop = json.dumps(kop).encode(); kop += b' ' * (-len(kop) % 4); pad = os.path.join(ROOT, 'data', naam + '.bin')
    with open(pad, 'wb') as f: f.write(struct.pack('<I', len(kop)) + kop + data)
    print('  %d driehoeken, %.2f MB: %s' % (sum(s['nd'] for s in stukken), os.path.getsize(pad) / 1e6, ', '.join('%s %d' % (s['mat'], s['nd']) for s in stukken)))


if __name__ == '__main__':
    print('Whaly'); m, g, k = whaly(); T = m.driehoeken('romp')
    n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); los = (np.abs(T[:, :, 0] - k['XT']).max(1) < 1e-6) & (n[:, 0] > 0)      # voorkant van de spiegel: zit binnen
    schrijf('whaly', m, g, k, T[~los])
    print('Animal'); m, g, k = animal(); kap = Model(); yamaha(kap); schrijf('animal', m, g, k, m.driehoeken('romp', 'bodem'), kap)
