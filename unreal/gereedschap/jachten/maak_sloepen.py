"""De sloepen van andere mensen die af en toe langsvaren (zeilkern/spel/sloepen.h), in drie kleuren.

    python3 unreal/gereedschap/jachten/maak_sloepen.py      (daarna gereedschap/rompatlas.py, voor waar geen water hoort)

Lengte 6,50 m en breedte 2,50 m zoals een Interboat Intender 650 (devalk.nl, jacht 810929). De rest van de indeling is een gewone open sloep:
banken langs de kant, een stuurconsole aan stuurboord en een kabelaring. Gebouwd met de bouwstenen van de boten in de jachthaven.
Schrijft Bron/sloep_0.glb tot en met sloep_2.glb, Bron/sloep_rompbreedte.png en Bron/sloep.json. Het stuurwiel en de gashendel zijn die van
de Baldur; waar die zitten staat in spel/sloep_beeld.cpp, en dat moet passen bij WIEL en VLOER hier.
"""
import json
import os
import sys

import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "grond")]
from glb import schrijf
from uitrusting import bank
from vormen import A, Boot, Romp

BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
LANG, BREED, VLOER, ZIT = 6.5, 2.5, 0.10, 0.54      # m; ZIT: bovenkant van de kussens
WIEL, AS = A([-0.777, 1.022, 0.34]), A([-0.6548, 0.7558])      # midden van het stuurwiel, en de stuuras in het vlak van x en y
KLEUREN = (dict(romp="marine", bies="wit", onder="onderrood", kussen="dcreme", rand="dtouw", dek="teak", binnen="creme"),
           dict(romp="creme", bies="groen", onder="onderzwart", kussen="dgroen", rand="mahonie", dek="teak", binnen="wit"),
           dict(romp="grijs", bies="wit", onder="onderzwart", kussen="dzand", rand="dtouw", dek="grijsteak", binnen="lichtgrijs"))
VAK = dict(x0=-3.40, y0=-0.44, w=6.80, h=1.60, breedte=1.30)      # wat het plaatje van de romp laat zien (m); ook in spel/sloep_beeld.cpp


def console(bt, k):
    """Kastje met een schuin paneel haaks op de stuuras, en een laag ruitje ervoor."""
    z0, z1 = WIEL[2] - 0.30, WIEL[2] + 0.32
    langs = A([AS[1], -AS[0]])
    voet = WIEL[:2] - AS * 0.07
    a, b = voet - langs * 0.17, voet + langs * 0.24
    omtrek = [A([a[0], VLOER]), a, b, A([b[0] + 0.12, b[1] - 0.02]), A([b[0] + 0.24, VLOER])]
    hart = A([(a[0] + b[0]) / 2 + 0.1, 0.55, (z0 + z1) / 2])
    for p, q in zip(omtrek[:-1], omtrek[1:]):
        bt.vlak([[*p, z0], [*q, z0], [*q, z1], [*p, z1]], "rgrijs" if p is a else k["binnen"], hart)
    for z in (z0, z1):
        bt.vlak([[*p, z] for p in omtrek], k["binnen"], hart)
    bt.buis([[*voet, WIEL[2]], [*(WIEL[:2] - AS * 0.01), WIEL[2]]], 0.025, "rzwart", 8, True)
    r0, r1 = b + [0.06, 0.0], b + [-0.05, 0.30]
    bt.vlak([[*r0, z0 + 0.02], [*r0, z1 - 0.02], [*r1, z1 - 0.06], [*r1, z0 + 0.06]], "helder", hart)
    bt.buis([[*r0, z0 + 0.02], [*r1, z0 + 0.06], [*r1, z1 - 0.06], [*r0, z1 - 0.02]], 0.011, "rvs", 5)


def sloep(bt, k):
    r = Romp(LANG, BREED, 0.70, 0.82, 0.30, 2.9, 0.05)
    r.bouw(bt, k["romp"], k["onder"], k["bies"], None, k["rand"], 0.065)
    r.dekvlak(bt, k["dek"], (0.05, 0.72, VLOER, 0.12), k["dek"], k["binnen"])
    h, w = r.rand(0.0, 1, -0.065), np.linspace(-1, 1, 5)[:, None]      # de stootrand loopt achterlangs door, met de bolling van het dek mee
    hoog = h * [1, 1, 0] + [-0.024, 0.004, 0] + np.hstack([0 * w, 0.03 * r.b * (1 - w * w), w * h[2]])
    laag, naar = hoog * [1, 0, 1] + [0, h[1] - 0.072, 0], A([0.05, 0, 0])
    for p, q, uit in ((hoog, laag, [-9, 0, 0]), (hoog + naar, hoog, [0, 9, 0]), (laag, laag + naar, [0, -9, 0])):
        bt.net(np.stack([p, q]), k["rand"], A(uit))
    t = np.linspace(0.08, 0.69, 14)
    for s in (-1, 1):
        a, c = r.rand(t, s, 0.14), r.rand(t, s, 0.14 + 0.18 * BREED)
        a[:, 1] = c[:, 1] = ZIT - 0.08
        dik = A([0, 0.08, 0])
        voor = c * [1, 0, 0.96] + [0, VLOER, 0]
        bt.net(np.stack([a + dik, c + dik]), k["kussen"], A([0, -9, 0]))
        bt.net(np.stack([c + dik, c]), k["kussen"], c * [1, 1, 3])
        bt.net(np.stack([c, voor]), k["binnen"], c * [1, 1, 3])
        for e, uit in ((0, 1), (-1, -1)):
            bt.vlak([a[e] + dik, c[e] + dik, voor[e], a[e] * [1, 0, 1] + [0, VLOER, 0]], k["binnen"], a[e] + [uit, 0, 0])
    bank(bt, [-0.41 * LANG, (VLOER + ZIT - 0.08) / 2, 0], [0.24, (ZIT - 0.08 - VLOER) / 2, float(r.half(0.1)) - 0.16], k["kussen"], k["binnen"])
    console(bt, k)
    bt.doos([-0.12, VLOER + 0.21, -0.02], [0.42, 0.21, 0.27], k["binnen"], "teak")      # over de motor, met een blad om iets op te zetten
    for t0 in (0.06, 0.93):      # bolders
        for s in (-1, 1):
            q = r.rand(t0, s, 0.09 if t0 < 0.5 else 0.12)
            bt.buis([q + [0, 0.01, 0], q + [0, 0.10, 0]], [0.022, 0.030], "rvs", 8, True)
    roer = A([r.x(0.0) - 0.04, 0, 0])
    bt.vlak([roer + [0, 0.1, 0], roer + [-0.25, 0.0, 0], roer + [-0.25, -0.5, 0], roer + [0, -0.5, 0]], k["onder"], roer + [0, 0, 1])
    bt.vlak([roer + [0, 0.1, 0], roer + [-0.25, 0.0, 0], roer + [-0.25, -0.5, 0], roer + [0, -0.5, 0]], k["onder"], roer - [0, 0, 1])
    return r


def breedte(r):
    """Hoe breed de romp is per plek in de lengte (kolommen) en in de hoogte (rijen, van onder naar boven)."""
    n, m = 170, 40
    t = np.linspace(0, 1, 400)
    im = np.zeros((m, n))
    for j in range(m):
        y = VAK["y0"] + VAK["h"] * j / (m - 1)
        p = r.punten(t, np.full(400, y))
        w = np.where((y <= r.dek(t) + 0.04) & (y >= p[:, 1] - 0.02), p[:, 2], 0.0)
        im[j] = np.interp(VAK["x0"] + VAK["w"] * np.arange(n) / (n - 1), p[:, 0], w, 0.0, 0.0)
    return Image.fromarray(np.clip(im / VAK["breedte"] * 255 + 0.5, 0, 255).astype(np.uint8))


if __name__ == "__main__":
    for i, k in enumerate(KLEUREN):
        bt = Boot()
        romp = sloep(bt, k)
        p, n, uv, waar, f = bt.klaar()
        nul = np.zeros((len(p), 2))
        maat = schrijf(os.path.join(BRON, "sloep_%d.glb" % i), "sloep_%d" % i, [("jachten", p, n, uv, f, nul, nul + [0, 0.31 * i], waar)])
        print("sloep_%d" % i, "driehoeken", len(f), "maat", np.ptp(p, 0).round(2), "kB %d" % (maat / 1e3))
    breedte(romp).save(os.path.join(BRON, "sloep_rompbreedte.png"))
    with open(os.path.join(BRON, "sloep.json"), "w", encoding="utf-8") as uit:
        json.dump({"romp": VAK}, uit)
