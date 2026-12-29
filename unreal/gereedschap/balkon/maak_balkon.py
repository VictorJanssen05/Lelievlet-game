"""Maakt de buitentrap naar het balkon van het hoofdgebouw van Maasgroep 18 en de frituurpan die daar staat: Bron/haven_loods_balkon.glb.

    python3 unreal/gereedschap/balkon/maak_balkon.py      (na elke nieuwe export van de haven uit Godot; daarna bami.py)
Haalt eerst de oude wenteltrap en de korte reling aan die kant uit Bron/haven_0.glb: die trap eindigde los in de lucht, op een plek waar je niet op het
balkon kon. De nieuwe staat op dezelfde plek en is even breed, maar draait zo dat hij op het balkon uitkomt. De maten staan ook in zeilkern/helling/balkon.h.
"""
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, "..", "loods"), os.path.join(HIER, "..", "steigers")]
from bouwer import BRON, KADE, LANGS, NUL, UIT, Loods      # noqa: E402
from oud_weg import knip      # noqa: E402
import glb      # noqa: E402

# in de assen van bouwer.py: x = d, y vanaf de tegels, z = a - 12
MX, MZ, R = -8.55, 0.45, 0.95                 # de spil en de straal van de trap
DEK = 3.00                                    # bovenkant van het balkon
TREDEN, TOP = 13, np.radians(225.0)           # treden onder het bordes; de trap begint bij hoek 0 (naar het water) en draait via het zuiden naar TOP
STAP, OP = TOP / TREDEN, DEK / (TREDEN + 1)
VOOR, KANT, GEVEL = -8.65, -0.52, -9.5        # de relingen van het balkon, en de muur ernaast
TAFEL = (-10.62, -2.05)                       # midden van de tafel met de frituurpan
TAFEL_H = 0.80


def plek(hoek, r, y=0.0):
    return np.array([MX + np.cos(hoek) * r, y, MZ + np.sin(hoek) * r])


def oud(q):
    """Punten van de oude trap en de korte reling."""
    xz = q[:, [0, 2]] - NUL
    x, y, z = xz @ UIT, q[:, 1] - KADE, xz @ LANGS - 12.0
    trap = (np.hypot(x - MX, z - MZ) < 1.12) & (y > -0.02) & (y < 4.4) & ~((y > 2.95) & (z < -0.46))
    reling = (abs(z - KANT) < 0.05) & (x > -9.56) & (x < -8.62) & (y > 3.05) & (y < 4.2)
    return trap | reling


def trap(b):
    b.rond("loods_staal", "zink", [plek(0, 0), plek(0, 0, DEK + 1.02)], 0.057, 16)
    b.doos("loods_staal", "zink", MX - 0.13, MX + 0.13, 0.0, 0.012, MZ - 0.13, MZ + 0.13)
    vorige = None
    for i in range(TREDEN):
        h0, h1, y = i * STAP, (i + 1) * STAP + 0.035, (i + 1) * OP
        rand = [plek(h, r, y) for h, r in ((h0, 0.05), (h0, R), ((h0 + h1) / 2, R + 0.004), (h1, R), (h1, 0.05))]
        tredeplaat(b, rand, y)
        b.lat("loods_staal", "zink", plek(h0 + 0.006, 0.05, y - 0.03), plek(h0 + 0.006, R, y - 0.03), 0.006, 0.06)      # de voorkant hangt omlaag
        for k in range(1, 6):      # ribbels tegen uitglijden
            b.lat("loods_staal", "zink", plek(h0 + 0.03 + STAP * 0.16 * k, 0.16 + 0.05 * k, y + 0.0015), plek(h0 + 0.03 + STAP * 0.16 * k, R - 0.05, y + 0.0015), 0.007, 0.003)
        h = (h0 + h1) / 2
        lv = plek(h, R - 0.02, y + 1.0)
        b.rond("loods_staal", "zink", [plek(h, R - 0.02, y - 0.04), lv], 0.010, 8)
        if vorige is None:      # de leuning begint met een bocht omlaag
            b.rond("loods_staal", "zink", [plek(0.02, R - 0.02, y + 0.82), plek(0.05, R - 0.02, y + 0.93), lv], 0.019, 10)
        else:
            tussen = plek(h - STAP / 2, (R - 0.02), y + 1.0 - OP / 2)
            b.rond("loods_staal", "zink", [vorige, tussen, lv], 0.019, 10)
        vorige = lv
    eind = np.array([GEVEL + 0.05, DEK + 1.05, KANT + 0.06])      # tegen de muur bij het balkon
    b.rond("loods_staal", "zink", [vorige, plek(TOP, R - 0.02, DEK + 1.02), eind], 0.019, 10)


def tredeplaat(b, rand, y, dik=0.005):
    rand = [np.asarray(p, float) for p in rand]
    b.plaat("loods_staal", "zink", rand, (0, 1, 0))
    b.plaat("loods_staal", "zink", [p - (0, dik, 0) for p in rand], (0, -1, 0))
    m = np.mean(rand, 0)
    for p, q in zip(rand, rand[1:] + rand[:1]):
        n = np.cross(q - p, (0, 1, 0))
        b.plaat("loods_staal", "zink", [p, q, q - (0, dik, 0), p - (0, dik, 0)], n / np.linalg.norm(n) * (1 if n @ (p - m) > 0 else -1))


def bordes(b):
    """Een driehoek tussen de spil, de muur en de rand van het balkon."""
    hoeken = [(MX + 0.02, MZ), (GEVEL + 0.01, -0.50), (MX + 0.02, -0.50)]
    tredeplaat(b, [(x, DEK, z) for x, z in hoeken], DEK, 0.006)
    for (x0, z0), (x1, z1) in zip(hoeken, hoeken[1:] + hoeken[:1]):
        b.lat("loods_staal", "zink", (x0, DEK - 0.035, z0), (x1, DEK - 0.035, z1), 0.006, 0.06)
    x = MX + 0.02      # de reling aan de kant van het water, van de spil naar die van het balkon
    b.rond("loods_staal", "zink", [(x, DEK + 1.02, MZ), (x, DEK + 1.02, -0.50), (VOOR, DEK + 1.02, KANT)], 0.019, 10)
    for z in np.linspace(MZ - 0.12, -0.48, 8):
        b.rond("loods_staal", "zink", [(x, DEK - 0.03, z), (x, DEK + 1.02, z)], 0.010, 8)


def frituurpan(b):
    """Een grote dubbele horecapan, 0,58 bij 0,43 m: de linkerbak met de mand erin, de rechtermand hangt uit te lekken."""
    x, z, y = TAFEL[0], TAFEL[1], DEK + TAFEL_H
    x0, x1, h = x - 0.215, x + 0.215, 0.215
    for zz in (z - 0.15, z + 0.15):
        z0, z1 = zz - 0.142, zz + 0.142
        b.doos("loods_staal", "alu", x0, x1, y + 0.02, y + 0.035, z0, z1)
        for a in ((x0, x0 + 0.012, z0, z1), (x1 - 0.012, x1, z0, z1), (x0, x1, z0, z0 + 0.012), (x0, x1, z1 - 0.012, z1)):      # de bak is open
            b.doos("loods_staal", "alu", a[0], a[1], y + 0.02, y + h, a[2], a[3], 0.002)
        b.doos("loods_staal", "alu", x0 + 0.012, x1 - 0.10, y + h - 0.012, y + h - 0.006, z0 + 0.012, z0 + 0.022)
        b.plaat("loods_verf", "lak", [(x0 + 0.01, y + h - 0.055, z0 + 0.01), (x1 - 0.01, y + h - 0.055, z0 + 0.01), (x1 - 0.01, y + h - 0.055, z1 - 0.01), (x0 + 0.01, y + h - 0.055, z1 - 0.01)], (0, 1, 0))      # het vet
        b.doos("loods_staal", "ijzer", x0, x0 + 0.075, y + 0.03, y + h + 0.10, zz - 0.10, zz + 0.10, 0.006)      # de kop met de knoppen, achteraan
        b.draai("loods_verf", "zwart", (x0 + 0.075, y + h + 0.05, zz - 0.045), (1, 0, 0), [(0, 0.022), (0.018, 0.019), (0.018, 0)], 16)
        b.doos("loods_verf", "brandrood", x0 + 0.074, x0 + 0.079, y + h + 0.042, y + h + 0.056, zz + 0.03, zz + 0.055)
        for a in (-1, 1):
            for c in (x0 + 0.04, x1 - 0.04):
                b.draai("loods_verf", "rubber", (c, y, zz + a * 0.11), (0, 1, 0), [(0, 0.014), (0.022, 0.016)], 10)
    mand(b, x + 0.02, y + h - 0.105, z - 0.15)
    mand(b, x + 0.02, y + h - 0.012, z + 0.15)
    b.draai("loods_verf", "wit", (x + 0.02, y, z - 0.475), (0, 1, 0), [(0.004, 0), (0.004, 0.07), (0.022, 0.115), (0.024, 0.113), (0.007, 0.068), (0.007, 0)], 32)      # een bord ernaast
    b.rond("loods_verf", "zwart", [(x0 + 0.01, y + 0.06, z), (x0 - 0.05, y + 0.02, z + 0.1), (x0 - 0.10, y - 0.25, z + 0.3), (x0 - 0.13, DEK + 0.02, z + 0.6), (-10.97, DEK + 0.25, z + 0.8)], 0.0045, 6)


def mand(b, x, y, z, diep=0.10):
    """Een mand van staaldraad met een zwart handvat dat naar voren steekt."""
    hx, hz, d = 0.125, 0.105, 0.0013
    for q in np.linspace(-hx, hx, 15):
        b.rond("loods_staal", "alu", [(x + q, y + diep, z - hz), (x + q, y, z - hz), (x + q, y, z + hz), (x + q, y + diep, z + hz)], d, 4, strak=True)
    for q in np.linspace(-hz, hz, 13):
        b.rond("loods_staal", "alu", [(x - hx, y + diep, z + q), (x - hx, y, z + q), (x + hx, y, z + q), (x + hx, y + diep, z + q)], d, 4, strak=True)
    for h, dik in ((0.03, d), (0.065, d), (diep, 0.0028)):
        b.rond("loods_staal", "alu", [(x - hx, y + h, z - hz), (x + hx, y + h, z - hz), (x + hx, y + h, z + hz), (x - hx, y + h, z + hz), (x - hx, y + h, z - hz)], dik, 5, strak=True)
    greep = [(x + hx, y + diep, z), (x + hx + 0.05, y + diep + 0.03, z)]
    for s in (-0.012, 0.012):
        b.rond("loods_staal", "alu", [(p[0], p[1], p[2] + s) for p in greep], 0.0028, 6)
    b.rond("loods_verf", "zwart", [greep[1], (x + hx + 0.19, y + diep + 0.045, z)], 0.013, 10)


def main():
    pad = os.path.join(BRON, "haven_0.glb")
    weg = np.concatenate([p[oud(p)] for naam, p, _ in glb.lees(pad) if naam == "mat_30"])
    print(knip(pad, weg), "oude driehoeken weg")
    b = Loods()
    trap(b)
    bordes(b)
    frituurpan(b)
    b.naar_kaart()
    b.bewaar("haven_loods_balkon")
    meld()


def meld():
    """Alleen modellen die in scene.json staan komen in het level (Python/plas_bouw.py)."""
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    kop, erbij = '{"bestanden":{', '"haven_loods_balkon":["haven_loods_balkon","haven_loods_frituur"],"loods_bami":["loods_bami","loods_vlek"],'
    assert tekst.startswith(kop)
    if erbij not in tekst:
        with open(pad, "w", encoding="utf-8", newline="") as f:
            f.write(kop + erbij + tekst[len(kop):])


if __name__ == "__main__":
    main()
