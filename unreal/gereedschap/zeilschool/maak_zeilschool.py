"""Maakt Bron/harderhaven/zeilschool.glb en zeilschool.json: hagen, tenten, tonnen, boten op de kant en banken bij de zeilschool in Harderhaven.

    python3 unreal/gereedschap/zeilschool/maak_zeilschool.py      (nodig: numpy, scipy, shapely)
Opnieuw draaien na gereedschap/export.gd voor Harderhaven (haven, lopen of groei). Haalt dan ook de oude blokhagen en tafels en de losse eenden bij de steiger
uit haven.glb, zet muren in loopkaart.bin en haalt het gazon van de paden in groeikaart.bin. Vaker draaien kan geen kwaad.
De grond zelf staat in schoolgrond.py; verander je die, draai dan ook grond/kaartgrond.py en grond/groen_buiten.py.
"""
import json
import os

import numpy as np

import schoolspullen
import schooltonnen
from schoolgrond import TERREIN, foto
from schoolplek import KADE, School

import bouw      # deze komen uit ../sluis en ../steigers
import lopen
import oud_weg
import shapely
import terreinplek      # noqa: F401
from soortkaart import NR

MAP = os.path.join(bouw.BRON, "harderhaven")
OUD = ("wand_16", "hout_11", "mat_81", "mat_82", "mat_83", "mat_84")      # hagen, tafels, en eenden die allemaal op een punt staan
bouw.STOF.update({
    "hekgroen": ((0.012, 0.035, 0.018), 0.2, 0.5), "band": ((0.014, 0.014, 0.015), 0.0, 0.85), "polyester": ((0.62, 0.62, 0.58), 0.0, 0.28),
    "dekzeil": ((0.030, 0.042, 0.055), 0.0, 0.75), "vletzwart": ((0.022, 0.023, 0.025), 0.0, 0.5), "tent": ((0.72, 0.72, 0.70), 0.0, 0.8), "doek": ((0.52, 0.46, 0.35), 0.0, 0.9),
    "tonrood": ((0.42, 0.018, 0.014), 0.0, 0.45), "tongroen": ((0.006, 0.13, 0.055), 0.0, 0.45), "tongeel": ((0.70, 0.36, 0.010), 0.0, 0.45), "aanslag": ((0.075, 0.070, 0.045), 0.0, 0.9)})


def langs(punten, stap):
    """Punten om de stap m langs een lijn, met de richting (graden)."""
    lijn = shapely.LineString(punten)
    for l in np.arange(stap / 2, lijn.length, stap):
        p, q = lijn.interpolate(l), lijn.interpolate(min(l + 0.1, lijn.length))
        yield p.x, p.y, np.degrees(np.arctan2(q.y - p.y, q.x - p.x))


def haag(s, r):
    """Struiken dicht op elkaar, even hoog: rijen voor plas/neerzetten.py."""
    rijen = []
    for punten, hoog in schoolspullen.HAGEN:
        for x, z, _ in langs([foto(*q) for q in punten], 0.62):
            nr, echt = (6, 4.2) if r.random() < 0.6 else (7, 5.1)
            h = hoog * r.uniform(0.95, 1.10) / echt
            rijen.append([nr, *(round(q, 3) for q in (x + r.uniform(-0.12, 0.12), s.land(x, z) - 0.12, z + r.uniform(-0.12, 0.12), h, h * 1.05)), round(r.uniform(0, 360), 1)])
    return rijen


def muren(t, los):
    """Vakjes waar je niet doorheen loopt: alles in het model tussen knie en hoofd, de hagen, tafels en banken."""
    vak = set()
    for driehoek in lopen.driehoeken("harderhaven/zeilschool.glb"):
        m = driehoek.mean(1)
        for p, k in zip(m, driehoek):
            y = t.s.land(p[0], p[2])
            if k[:, 1].max() > y + 0.35 and k[:, 1].min() < y + 1.7:
                n = max(2, int(np.ptp(k, axis=0).max() / 0.12) + 1)
                u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
                w = u + v <= 1.0001
                q = k[0] + u[w][:, None] * (k[1] - k[0]) + v[w][:, None] * (k[2] - k[0])
                q = q[(q[:, 1] > y + 0.35) & (q[:, 1] < y + 1.7)]
                vak.update(map(tuple, np.unique(np.floor(q[:, [0, 2]] / lopen.VAK).astype(int), axis=0)))
    vlak = [shapely.LineString([foto(*q) for q in p]).buffer(0.45) for p, _ in schoolspullen.HAGEN]
    vlak += [shapely.Point(q[0], q[2]).buffer(r) for soort, r in (("picknick", 0.85), ("bank", 0.6)) for q in los[soort]]
    for g in vlak:
        x0, z0, x1, z1 = (int(np.floor(q / lopen.VAK)) for q in g.bounds)
        i, j = np.meshgrid(np.arange(x0, x1 + 1), np.arange(z0, z1 + 1))
        w = shapely.intersects_xy(g, (i + 0.5) * lopen.VAK, (j + 0.5) * lopen.VAK)
        vak.update(zip(i[w].tolist(), j[w].tolist()))
    return vak


def gazon(g):
    """Zet gazon op het nieuwe gras en haalt het weg van de paden: laag 1 van groeikaart.bin (gereedschap/export/groei.gd), bits 16 en 32."""
    pad = os.path.join(MAP, "groeikaart.bin")
    a = np.fromfile(pad, np.uint8).reshape(-1, 3)
    n = a[:, 0].astype(int) | a[:, 1].astype(int) << 8
    alles = np.repeat(a[:, 2], n).reshape(4, 2400, 2400)
    j, i = np.mgrid[0:2400, 0:2400]
    hier = shapely.intersects_xy(shapely.Polygon(TERREIN), i[600:900, 700:900] - 1199.5, j[600:900, 700:900] - 1199.5)
    s = g.soort.reshape(2400, 2, 2400, 2).transpose(0, 2, 1, 3)[600:900, 700:900].reshape(300, 200, 4)
    stuk = alles[0, 600:900, 700:900]
    stuk[hier & (s == NR["klinkers"]).any(2)] &= 0b11001111
    gras = hier & (s == NR["gras"]).all(2) & (stuk & 48 == 0)
    stuk[gras] |= 32
    from gras import pak
    with open(pad, "wb") as f:
        f.write(b"".join(pak(q) for q in alles))
    print("gazon erbij:", int(gras.sum()), "m2")


def main():
    t = School()
    schoolspullen.alles(t)
    schooltonnen.alles(t)
    t.bewaar("harderhaven/zeilschool")
    op = lambda q, h: [round(w, 3) for w in (foto(*q)[0], t.s.land(*foto(*q)), foto(*q)[1])] + [round(-h, 1)]
    los = {"picknick": [op(q, h) for q, h in schoolspullen.PICKNICK], "bank": [op(q, h) for q, h in schoolspullen.BANKEN], "haag": haag(t.s, t.r)}
    with open(os.path.join(MAP, "zeilschool.json"), "w", encoding="utf-8") as f:
        json.dump(los, f, separators=(",", ":"))
    print("oude hagen, tafels en eenden weg:", oud_weg.knip(os.path.join(MAP, "haven.glb"), stoffen=OUD), "driehoeken")
    lopen.muren(muren(t, los), KADE, pad=os.path.join(MAP, "loopkaart.bin"))
    gazon(t.s.gebied)


if __name__ == "__main__":
    main()
