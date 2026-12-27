"""Wat er in de botenloods staat en hangt: werkbank, schragen, riemen, masten, zeilzakken, touw, lampen en de klussenlijst.

De giek op de schragen en de riem op de werkbank tekent het spel zelf, want daar kun je aan klussen (eigen/loods_hout.cpp).
Echte modellen van gereedschap en laarzen komen uit spullen.py.
"""
import numpy as np

from binnenkant import H, X0, X1, Z0, Z1

TL = [(-17.2, -7.6), (-14.6, -7.6), (-17.2, -2.2), (-14.6, -2.2)]      # x, z van de lampen; VletHelling.cpp zet hier het licht


def alles(b):
    werkbank(b)
    schragen(b)
    olievat(b)
    riemen(b)
    plank(b)
    onder_plafond(b)
    ladder(b)
    for x, z in TL:
        lamp(b, x, z)
    muur(b)
    blusser(b, -19.75, Z1)


def werkbank(b):
    z0, z1 = -8.35, -5.45
    for i in range(4):      # dikke planken
        x = X0 + 0.02 + i * 0.175
        b.doos("loods_hout", "werkbank", x, x + 0.171, 0.845, 0.91, z0, z1, 0.006)
    for z in (z0 + 0.10, (z0 + z1) / 2, z1 - 0.10):
        for x in (X0 + 0.08, X0 + 0.65):
            b.doos("loods_delen", "delen_binnen", x - 0.045, x + 0.045, 0.05, 0.845, z - 0.045, z + 0.045, 0.006)
        b.doos("loods_delen", "delen_binnen", X0 + 0.04, X0 + 0.70, 0.74, 0.845, z - 0.025, z + 0.025, 0.004)
    b.doos("loods_delen", "delen_binnen", X0 + 0.635, X0 + 0.665, 0.72, 0.84, z0 + 0.06, z1 - 0.06, 0.004)
    for i in range(3):
        b.doos("loods_delen", "delen_binnen", X0 + 0.03 + i * 0.19, X0 + 0.21 + i * 0.19, 0.30, 0.325, z0 + 0.05, z1 - 0.05, 0.004)
    # gereedschapsbord erboven
    b.doos("loods_hout", "blank", X0, X0 + 0.018, 1.20, 1.98, z0 + 0.15, z1 - 0.15, 0.003)
    for i in range(6):      # schroevendraaiers en vijlen in een rekje
        z = z0 + 0.45 + i * 0.06
        b.rond("loods_verf", ("geel", "brandrood", "olieblauw")[i % 3], [(X0 + 0.045, 1.52, z), (X0 + 0.045, 1.62, z)], 0.012, 10)
        b.rond("loods_verf", "alu", [(X0 + 0.045, 1.36 + 0.02 * (i % 3), z), (X0 + 0.045, 1.52, z)], 0.003, 6)
    b.doos("loods_hout", "blank", X0 + 0.018, X0 + 0.07, 1.50, 1.518, z0 + 0.40, z0 + 0.82, 0.002)
    for i in range(5):      # sleutels, van klein naar groot
        z, l = z1 - 0.45 - i * 0.07, 0.24 - i * 0.028
        b.doos("loods_verf", "alu", X0 + 0.018, X0 + 0.024, 1.82 - l, 1.82, z - 0.008, z + 0.008, 0.001)
        for y in (1.82, 1.82 - l):
            b.rond("loods_verf", "alu", [(X0 + 0.018, y, z), (X0 + 0.025, y, z)], 0.017, 6)


def schragen(b):
    for z in (-3.2, -0.9):
        b.doos("loods_delen", "delen_binnen", -20.42, -20.08, 0.775, 0.85, z - 0.045, z + 0.045, 0.005)
        for k in (-1, 1):
            for j in (-1, 1):
                b.lat("loods_delen", "delen_binnen", (-20.25 + 0.12 * k, 0.80, z + 0.02 * j), (-20.25 + 0.17 * k, 0.05, z + 0.22 * j), 0.045, 0.045)
            b.lat("loods_delen", "delen_binnen", (-20.25 + 0.155 * k, 0.32, z - 0.15), (-20.25 + 0.155 * k, 0.32, z + 0.15), 0.02, 0.05)


def olievat(b):
    c, r = (-18.67, 0.05, -9.22), 0.285
    ribbel = [(0, 0), (0, r), (0.02, r + 0.008), (0.035, r)]
    for y in (0.29, 0.58):
        ribbel += [(y - 0.018, r), (y, r + 0.012), (y + 0.018, r)]
    ribbel += [(0.845, r), (0.86, r + 0.008), (0.88, r + 0.004), (0.88, r - 0.012), (0.865, r - 0.014), (0.865, 0)]
    b.draai("loods_staal", "olieblauw", c, (0, 1, 0), ribbel, 40)
    b.rond("loods_verf", "ijzer", [(-18.50, 0.91, -9.22), (-18.50, 0.93, -9.22)], 0.028, 12)


def riemen(b):
    """Negen riemen rechtop, met het blad omhoog en leer waar de dol komt, achter een lat aan de wand."""
    for i in range(9):
        z, x = -7.05 + i * 0.08, X1 - 0.12 - 0.12 * (i % 3)
        voet, kop = np.array([x - 0.16, 0.05, z]), np.array([x, 2.68, z + 0.03])
        r = kop - voet
        op = lambda t: voet + r * t      # noqa: E731
        b.rond("loods_hout", "blank", [op(0.0), op(0.045), op(0.05), op(0.70)], [0.017, 0.017, 0.026, 0.024], 14)
        b.rond("loods_verf", "leer", [op(0.26), op(0.36)], 0.0285, 14)
        for t, breed, dik in ((0.70, 0.05, 0.034), (0.76, 0.085, 0.026), (0.82, 0.115, 0.018), (0.88, 0.125, 0.014), (0.94, 0.125, 0.011)):
            b.lat("loods_hout", "blank", op(t), op(t + 0.06), dik, breed, (0, 0, 1), 0.004)
        b.lat("loods_verf", "wit", op(0.985), op(1.0), 0.013, 0.127, (0, 0, 1), 0.002)
    b.doos("loods_hout", "werkbank", X1 - 0.50, X1 - 0.46, 1.60, 1.68, -7.15, -6.33, 0.004)
    for z in (-7.15, -6.35):
        b.doos("loods_hout", "werkbank", X1 - 0.50, X1, 1.60, 1.68, z - 0.02, z + 0.02, 0.004)


def zak(b, x0, z, verf, lang=0.86, r=0.12):
    """Zeilzak: een beetje doorgezakt, met een dichtgetrokken hals."""
    n = 15
    t = np.linspace(0, 1, n)
    vorm = r * np.clip(np.minimum(t / 0.10, (1 - t) / 0.16), 0.15, 1) ** 0.5 * (1 + 0.07 * np.sin(t * 23 + x0 * 7) + 0.05 * b.r.standard_normal(n))
    p = np.column_stack([x0 + t * lang, 2.04 + vorm * 0.96, z + 0.012 * np.sin(t * 9 + x0)])
    b.rond("loods_doek", verf, p, vorm, 20)
    b.rond("loods_verf", "touw", [p[-2] - (0.006, 0, 0), p[-2] + (0.010, 0, 0)], vorm[-2] + 0.006, 14)


def bos_touw(b, x, y, z, verf, r=0.15, slagen=7):
    """Opgeschoten touw aan een haak tegen de noordmuur."""
    b.rond("loods_verf", "ijzer", [(x, y + r, Z0), (x, y + r, Z0 + 0.10), (x, y + r + 0.03, Z0 + 0.11)], 0.006, 8, strak=True)
    for i in range(slagen):
        h = np.linspace(0, 2 * np.pi, 25)
        g = r + b.r.uniform(-0.012, 0.012)
        q = 1.35 + b.r.uniform(-0.05, 0.05)
        b.rond("loods_verf", verf, np.column_stack([x + g * np.sin(h) * 0.72 + b.r.uniform(-0.008, 0.008), y + r - g * q * (1 - np.cos(h)), z + 0.012 * (i % 4) + 0.006 * np.sin(h * 2 + i)]), 0.0075, 8, dicht=False)
    b.rond("loods_verf", verf, [(x - 0.02, y - 0.02, z - 0.012), (x + 0.02, y - 0.02, z + 0.055)], 0.05, 10)


def plank(b):
    """De lange plank langs de noordmuur, met zeilzakken; eronder opgeschoten touw, foto's van de groep en een klok."""
    for i in range(3):
        b.doos("loods_hout", "wit", -17.6, -12.3, 2.0, 2.035, Z0 + 0.005 + i * 0.165, Z0 + 0.165 + i * 0.165, 0.004)
    for x in np.linspace(-17.4, -12.5, 5):
        b.doos("loods_staal", "ijzer", x - 0.015, x + 0.015, 1.70, 2.0, Z0, Z0 + 0.008)
        b.doos("loods_staal", "ijzer", x - 0.015, x + 0.015, 1.992, 2.0, Z0, Z0 + 0.46)
        b.lat("loods_staal", "ijzer", (x, 1.72, Z0 + 0.01), (x, 1.99, Z0 + 0.42), 0.012, 0.02)
    for i, verf in enumerate(("zak_paars", "zak_groen", "zak_blauw", "zak_wit", "zak_rood")):
        zak(b, -17.45 + i * 1.02, Z0 + 0.20 + 0.03 * (i % 2), verf)
    zak(b, -16.9, Z0 + 0.40, "zak_wit", 0.7, 0.085)
    for i, (x, verf) in enumerate(((-14.15, "touw"), (-13.72, "touwblauw"), (-13.30, "touw"), (-12.88, "zak_wit"))):
        bos_touw(b, x, 1.32, Z0 + 0.03, verf, 0.13 + 0.01 * (i % 2))
    # foto's in houten lijstjes
    for i in range(6):
        x, y, s = -19.65 + i * 0.86, 1.46 + 0.10 * (i % 2), 1.0 - 0.12 * (i % 3)
        w, h = 0.24 * s, 0.16 * s
        for v in ((-w, w, -h - 0.018, -h), (-w, w, h, h + 0.018), (-w - 0.018, -w, -h - 0.018, h + 0.018), (w, w + 0.018, -h - 0.018, h + 0.018)):
            b.doos("loods_hout", "lak" if i % 2 else "zwart", x + v[0], x + v[1], y + v[2], y + v[3], Z0, Z0 + 0.020, 0.003)
        z = Z0 + 0.008
        b.foto("groep_%d" % i, [(x - w, y - h, z), (x + w, y - h, z), (x + w, y + h, z), (x - w, y + h, z)], (0, 0, 1))


def onder_plafond(b):
    """Masten en gieken in lussen, met hun beslag."""
    for z, r, lang, verf in ((-6.6, 0.062, 6.4, "lak"), (-6.2, 0.054, 5.9, "lak"), (-5.75, 0.058, 6.2, "lak"), (-5.3, 0.038, 5.0, "blank"), (-1.1, 0.048, 5.6, "lak"), (-0.75, 0.038, 4.4, "blank")):
        x, y = -16.0 - lang / 2, H - 0.30
        t = np.array([0, 0.004, 0.45, 0.8, 0.996, 1.0])
        b.rond("loods_hout", verf, np.column_stack([x + t * lang, np.full(6, y), np.full(6, z)]), r * np.array([0.8, 1.0, 1.0, 0.86, 0.68, 0.5]), 20)
        for u, k in ((0.03, 1.0), (0.62, 0.95), (0.93, 0.76)):
            b.rond("loods_verf", "alu", [(x + u * lang, y, z), (x + u * lang + 0.045, y, z)], r * k + 0.004, 20)
    for x in (-18.2, -13.9):
        for z, w in ((-5.96, 0.80), (-0.92, 0.28)):
            h = np.linspace(0, np.pi, 9)
            lus = [(x, H - 0.02, z - w - 0.02)] + [(x, H - 0.33 - 0.055 * np.sin(k), z - w * np.cos(k)) for k in h] + [(x, H - 0.02, z + w + 0.02)]
            for p, q in zip(lus, lus[1:]):
                b.lat("loods_doek", "zak_blauw", p, q, 0.045, 0.004, np.cross(np.subtract(q, p), (1, 0, 0)), 0.0)


def ladder(b):
    y = H - 0.30
    for z in (-3.47, -3.03):
        b.lat("loods_staal", "alu", (-18.6, y, z), (-13.2, y, z), 0.025, 0.075, af=0.004)
    for i in range(18):
        b.rond("loods_verf", "alu", [(-18.43 + i * 0.3, y, -3.47), (-18.43 + i * 0.3, y, -3.03)], 0.014, 10)
    for x in (-18.0, -14.2):
        for z in (-3.52, -2.98):
            b.rond("loods_verf", "ijzer", [(x, H, z), (x, y - 0.05, z)], 0.005, 6)
        b.rond("loods_verf", "ijzer", [(x, y - 0.045, -3.52), (x, y - 0.045, -2.98)], 0.008, 8)


def lamp(b, x, z):
    b.doos("loods_verf", "wit", x - 0.63, x + 0.63, H - 0.055, H - 0.012, z - 0.045, z + 0.045, 0.006)
    for s in (-1, 1):
        b.vlak("loods_verf", [(x - 0.62, H - 0.05, z + s * 0.045), (x + 0.62, H - 0.05, z + s * 0.045), (x + 0.62, H - 0.018, z + s * 0.11), (x - 0.62, H - 0.018, z + s * 0.11)], (0, -0.8, s * 0.4))
        b.rond("loods_licht", "wit", [(x - 0.59, H - 0.078, z + s * 0.032), (x + 0.59, H - 0.078, z + s * 0.032)], 0.013, 12)
        for e in (-1, 1):
            b.doos("loods_verf", "wit", x + e * 0.605 - 0.012, x + e * 0.605 + 0.012, H - 0.10, H - 0.05, z + s * 0.032 - 0.012, z + s * 0.032 + 0.012, 0.002)


def muur(b):
    """Het schoolbord met de klussenlijst, naast de ramen."""
    x, z0, z1, y0, y1 = X1, 0.10, 1.05, 1.15, 2.05
    for v in ((z0, z1, y0, y0 + 0.045), (z0, z1, y1 - 0.045, y1), (z0, z0 + 0.045, y0, y1), (z1 - 0.045, z1, y0, y1)):
        b.doos("loods_hout", "blank", x - 0.03, x, v[2], v[3], v[0], v[1], 0.004)
    b.foto("klussen", [(x - 0.012, y0 + 0.045, z0 + 0.045), (x - 0.012, y0 + 0.045, z1 - 0.045), (x - 0.012, y1 - 0.045, z1 - 0.045), (x - 0.012, y1 - 0.045, z0 + 0.045)], (-1, 0, 0))
    # kapstok voor de zwemvesten (spullen.py)
    b.doos("loods_hout", "blank", X0, X0 + 0.02, 2.02, 2.10, -3.5, -1.05, 0.004)
    for i in range(4):
        b.rond("loods_verf", "ijzer", [(X0 + 0.02, 2.06, -3.2 + i * 0.62), (X0 + 0.09, 2.07, -3.2 + i * 0.62), (X0 + 0.10, 2.11, -3.2 + i * 0.62)], 0.007, 8, strak=True)
    b.doos("loods_hout", "blank", x - 0.09, x, y0 - 0.02, y0, z0, z1, 0.004)
    for i in range(3):
        b.rond("loods_verf", ("papier", "geel", "papier")[i], [(x - 0.06, y0 + 0.006, z0 + 0.2 + i * 0.13), (x - 0.055, y0 + 0.006, z0 + 0.27 + i * 0.13)], 0.006, 8)


def blusser(b, x, z):
    """Brandblusser naast de schuifdeuren, met zijn bordje."""
    c = (x, 0.72, z - 0.085)
    b.draai("loods_verf", "brandrood", c, (0, 1, 0), [(0, 0), (0, 0.05), (0.012, 0.068), (0.03, 0.074), (0.40, 0.074), (0.44, 0.066), (0.468, 0.04), (0.48, 0.022), (0.51, 0.022), (0.51, 0)], 28)
    b.doos("loods_verf", "papier", x - 0.05, x + 0.05, 0.86, 1.00, z - 0.162, z - 0.157, 0.002)
    b.doos("loods_verf", "zwart", x - 0.012, x + 0.012, 1.23, 1.27, z - 0.19, z - 0.07, 0.003)
    b.rond("loods_verf", "zwart", [(x + 0.02, 1.235, z - 0.085), (x + 0.085, 1.24, z - 0.085), (x + 0.10, 1.15, z - 0.085), (x + 0.088, 0.85, z - 0.085)], 0.010, 8)
    b.doos("loods_verf", "ijzer", x - 0.03, x + 0.03, 0.95, 1.15, z - 0.012, z, 0.002)
    b.foto("blusser", [(x + 0.1, 1.55, z - 0.004), (x - 0.1, 1.55, z - 0.004), (x - 0.1, 1.75, z - 0.004), (x + 0.1, 1.75, z - 0.004)], (0, 0, -1))
