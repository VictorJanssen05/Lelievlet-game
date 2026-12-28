"""Meet de romp van de Avontuur uit Victors 3D-scan (KIRI Engine) en bewaart alleen getallen: vorm.json. Het model zelf maakt alles opnieuw.

Eenmalig, alleen nodig bij een nieuwe scan:
    python3 unreal/gereedschap/avontuur/meten.py <map met 3DModel.obj en 3DModel.jpg>
De stand van de scan (waterpas, boeg naar +x) en de schaal staan vast in STAND: de schaal volgt uit de meetbrief, 23,47 x 3,89 m.
Alleen bakboord is goed te zien, want aan stuurboord lag hij tegen de steiger. Stuurboord wordt het spiegelbeeld.
Een plek op de huid is (s, y): s loopt langs het schip en buigt om de kop en de kont heen, r is de afstand tot het midden (zie plek in romp.py).
"""
import json
import os
import sys

import numpy as np
from PIL import Image
from scipy.interpolate import LSQBivariateSpline, LSQUnivariateSpline

HIER = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(HIER, "stand.json"), encoding="utf-8") as _f:
    STAND = json.load(_f)
KOP, KONT, KOP_R, KONT_R = 9.0, -8.6, 1.9, 1.8      # hier begint de ronding, en zoveel m s is een radiaal
S = np.round(np.arange(-11.4, 11.95, 0.2), 3)


ACHTER = ((-11.65, 1.36), (-11.2, 1.345), (-10.8, 1.29), (-10.3, 1.19), (-9.8, 1.115), (-9.3, 1.065), (-8.8, 1.03), (-8.3, 1.0))      # reling (x, y) achter: daar ligt een touw op
ANKER = ((10.4, 0.62, -1.0), (12.0, 1.45, 0.0))


def lees(map_):
    v, vt, f, ft = [], [], [], []
    with open(os.path.join(map_, "3DModel.obj"), encoding="utf-8") as bestand:
        for r in bestand:
            if r.startswith("v "):
                v.append(r.split()[1:4])
            elif r.startswith("vt "):
                vt.append(r.split()[1:3])
            elif r.startswith("f "):
                h = [q.split("/") for q in r.split()[1:4]]
                f.append([q[0] for q in h])
                ft.append([q[1] for q in h])
    v, vt, f, ft = np.array(v, float), np.array(vt, float), np.array(f, int) - 1, np.array(ft, int) - 1
    v = (v @ np.array(STAND["draai"]).T + STAND["schuif"]) * STAND["schaal"] - np.array(STAND["nul"])
    Image.MAX_IMAGE_PIXELS = None
    foto = np.asarray(Image.open(os.path.join(map_, "3DModel.jpg")).convert("RGB"))
    h, b = foto.shape[:2]
    uv = vt[ft].mean(1)
    kleur = foto[np.clip(((1 - uv[:, 1]) * h).astype(int), 0, h - 1), np.clip((uv[:, 0] * b).astype(int), 0, b - 1)].astype(int)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return v[f].mean(1), n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12), kleur


def langs(p):
    x, z = p[:, 0], p[:, 2]
    kop, kont = x > KOP, x < KONT
    s = np.where(kop, KOP + np.arctan2(x - KOP, -z) * KOP_R, np.where(kont, KONT - np.arctan2(KONT - x, -z) * KONT_R, x))
    r = np.where(kop, np.hypot(x - KOP, z), np.where(kont, np.hypot(KONT - x, z), -z))
    uit = np.stack([np.where(kop, x - KOP, np.where(kont, x - KONT, 0.0)), z], 1) / np.maximum(r, 1e-6)[:, None]
    return s, r, uit


def kromme(x, y, knopen, rondes=6):
    """Vloeiende lijn door de punten; wat er ver naast ligt (een touw, een anker) telt niet mee."""
    x, y = np.array(x), np.array(y)
    for _ in range(rondes):
        fn = LSQUnivariateSpline(x, y, knopen, k=3)
        af = np.abs(fn(x) - y)
        goed = af < max(2.5 * np.median(af), 0.012)
        x, y = x[goed], y[goed]
    return fn


def main():
    p, n, kleur = lees(sys.argv[1])
    bak = (p[:, 2] < 0.0) & (p[:, 0] > -11.7)
    p, n, kleur = p[bak], n[bak], kleur[bak]
    s, r, uit = langs(p)
    dwars = np.abs(n[:, 0] * uit[:, 0] + n[:, 2] * uit[:, 1])
    buiten = np.zeros(len(p), bool)
    ps, pt = [], []
    for a in S:
        w = (np.abs(s - a) < 0.12) & (dwars > 0.6) & (r > 1.55)
        if w.sum() < 20:
            continue
        # de huid is per hoogte het verste vlak
        for h in np.arange(-0.05, 2.2, 0.1):
            u = np.flatnonzero(w & (np.abs(p[:, 1] - h) < 0.06))
            if len(u) > 3:
                buiten[u[r[u] > np.quantile(r[u], 0.85) - 0.03]] = True
        u = np.flatnonzero(w & buiten & (r > np.quantile(r[w], 0.6) - 0.15))
        ps.append(a)
        pt.append(np.quantile(p[u, 1], 0.985))
    top = kromme(ps, pt, [-10, -8, -4, 0, 4, 7, 9.5, 10.5])
    reling = top(S)
    kont = S < -8.3
    reling[kont] = np.interp(KONT - 2.6 * np.sin(np.maximum(KONT - S[kont], 0) / KONT_R) - np.minimum(KONT - S[kont], 0), *zip(*ACHTER))
    hoog = np.interp(s, S, reling)
    goed = buiten & (p[:, 1] < hoog - 0.03) & (p[:, 1] > -0.02) & (p[:, 2] < -0.13) & ~((p > ANKER[0]) & (p < ANKER[1])).all(1)
    a, b, c = s[goed], np.maximum(p[goed, 1] / hoog[goed], 0.0), r[goed]      # van het water (0) tot de reling (1)
    for _ in range(8):      # de huid als een vloeiend vlak
        vlak = LSQBivariateSpline(a, b, c, [-11.0, -10.6, -10.1, -9.6, -9.1, -8.4, -6, -3, 0, 3, 6, 8, 9.0, 9.6, 10.1, 10.6, 11.0, 11.4], [0.33, 0.66], kx=3, ky=2)
        af = np.abs(vlak.ev(a, b) - c)
        k = af < max(3.0 * np.median(af), 0.02)
        a, b, c = a[k], b[k], c[k]
    print("huid: %d vlakjes, gemiddeld %.1f mm naast het vloeiende vlak" % (len(a), af[k].mean() * 1000))
    geel = goed & (kleur[:, 0] > 140) & (kleur[:, 1] > 110) & (kleur[:, 2] < 95) & (p[:, 1] > 0.15)
    gs, laag, hoog = [], [], []
    for q in S:
        u = geel & (np.abs(s - q) < 0.1)
        if u.sum() > 8:
            gs.append(q)
            laag.append(np.quantile(p[u, 1], 0.03))
            hoog.append(np.quantile(p[u, 1], 0.97))
    kn = [-9, -5, 0, 5, 8, 10]
    onder, boven = kromme(gs, laag, kn), kromme(gs, hoog, kn)
    vs = np.round(np.linspace(0, 1, 13), 4)
    huid = vlak(S, vs)
    dicht = (S < -11.3) | (S > 11.55)      # vlak bij de stevens is er niets te meten: daar staat de huid dwars op het schip
    for i in np.flatnonzero(dicht):
        j = np.flatnonzero(~dicht)[0 if S[i] < 0 else -1]
        om, r0 = (KONT, KONT_R) if S[i] < 0 else (KOP, KOP_R)
        huid[i] = huid[j] * np.sin(abs(S[j] - om) / r0) / np.sin(abs(S[i] - om) / r0)
    uit = {"s": S.tolist(), "v": vs.tolist(), "reling": np.round(reling, 4).tolist(), "band_onder": np.round(onder(S), 4).tolist(), "band_boven": np.round(boven(S), 4).tolist(),
           "r": np.round(huid, 4).tolist()}
    with open(os.path.join(HIER, "vorm.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(uit, f, separators=(",", ":"))
        f.write("\n")
    for i in range(0, len(S), 6):
        print("%6.1f reling %.2f band %.2f-%.2f r %s" % (S[i], reling[i], onder(S[i]), boven(S[i]), np.round(uit["r"][i][::3], 2)))


if __name__ == "__main__":
    main()
