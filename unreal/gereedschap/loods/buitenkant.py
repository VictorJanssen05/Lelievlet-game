"""De buitenkant van de botenloods aan het erf, de helling, en wat er beweegt: schuifdeuren, botenkar, wielen en bokken."""
import numpy as np

from binnenkant import DEUR, DICHT, GLASDEUR, PUI, RAMEN
from bouwer import NR

ERF = 1.3                                      # z van de gevel aan het erf
KANT = (-19.7, -10.9)                          # hiertussen planken, ernaast beton
KOP, EIND, STEIL = -14.0, -0.4, 0.16           # de helling: begin van het talud, onderkant, m zakken per m (helling/terrein.h)
Z_A, Z_B, SPOOR, HART = 6.5, 10.5, 0.75, 8.9   # breedte van het haventje, halve spoorbreedte, hart van de rails
AS, HOOG, WIEL_R = 1.2, 0.62, 0.27             # de kar, zoals scripts/world/helling_kar.gd


def gevel(b):
    """Overnaadse planken naast de deuren, de rail waar de deuren aan hangen, een goot met regenpijp en een lamp."""
    for v in ((KANT[0], DEUR[0] - 0.12), (DEUR[1] + 0.12, KANT[1])):
        b.doos("loods_verf", "zwart", *v, 0.0, 2.9, ERF - 0.004, ERF)
        for i in range(18):
            y = 0.10 + i * 0.158
            b.balk("loods_delen", ((v[0] + v[1]) / 2, y + 0.082, ERF + 0.017), ((v[1] - v[0]) / 2 * np.array([1, 0, 0]), np.array([0, 0.083, -0.007]), np.array([0, 0.001, 0.010])), 0, NR["delen"], 0.003)
        b.doos("loods_beton", "beton", *v, 0.0, 0.10, ERF - 0.01, ERF + 0.03, 0.004, los=True)
        for x in v:
            b.doos("loods_delen", "delen", x - 0.045, x + 0.045, 0.02, 2.77, ERF, ERF + 0.036, 0.004)
    # rail
    b.doos("loods_staal", "ijzer", DEUR[0] - 2.0, DEUR[1] + 2.0, 2.84, 2.90, ERF + 0.12, ERF + 0.128)
    b.doos("loods_staal", "ijzer", DEUR[0] - 2.0, DEUR[1] + 2.0, 2.84, 2.848, ERF + 0.12, ERF + 0.17)
    for x in (DEUR[0] - 2.0, DEUR[1] + 2.0):
        b.doos("loods_staal", "ijzer", x - 0.02, x + 0.02, 2.80, 2.92, ERF + 0.12, ERF + 0.18, 0.004)
    # goot onder de dakrand
    h = np.linspace(np.pi, 2 * np.pi, 9)
    z, y, r = ERF + 0.41, 2.74, 0.065
    for p, q in zip(h, h[1:]):
        rand = [(x, y + r * np.sin(k), z + r * np.cos(k)) for x, k in ((-21.1, p), (-8.85, p), (-8.85, q), (-21.1, q))]
        m = (p + q) / 2
        for s in (1, -1):
            b.vlak("loods_verf", rand, (0, s * np.sin(m), s * np.cos(m)), None, NR["zink"])
    for x in np.arange(-20.8, -8.8, 0.9):
        b.lat("loods_verf", "zink", (x, y + 0.004, z - r), (x, y + 0.004, z + r), 0.02, 0.004)
    b.rond("loods_verf", "zink", [(-10.35, y - r, z), (-10.35, 2.60, z), (-10.35, 2.42, ERF + 0.06), (-10.35, 0.05, ERF + 0.06)], 0.035, 14, strak=True)
    for yb in (0.5, 1.4, 2.3):
        b.rond("loods_verf", "zink", [(-10.35, yb, ERF + 0.06), (-10.35, yb + 0.03, ERF + 0.06)], 0.041, 14)
    # stallamp boven de deur
    x, yl, zl = DEUR[1] + 1.05, 2.42, ERF + 0.036
    b.rond("loods_verf", "groen", [(x, yl, zl), (x, yl + 0.09, zl + 0.05), (x, yl + 0.10, zl + 0.16), (x, yl + 0.04, zl + 0.19)], 0.011, 10)
    b.draai("loods_verf", "groen", (x, yl + 0.05, zl + 0.19), (0, -1, 0), [(0, 0), (0, 0.03), (0.05, 0.04), (0.08, 0.10), (0.11, 0.135), (0.115, 0.135), (0.085, 0.10), (0.06, 0.03)], 28)
    b.draai("loods_licht", "wit", (x, yl, zl + 0.19), (0, -1, 0), [(0, 0), (0, 0.02), (0.03, 0.032), (0.055, 0.02), (0.06, 0)], 16)


def pui(b):
    """De rode houten pui aan de waterkant onder het balkon: staande delen om de ramen heen."""
    z0, z1, top = -7.4, -1.0, 2.70
    gaten = [DICHT, GLASDEUR, *RAMEN]
    n = 30
    for i in range(n):
        a, c = z0 + (z1 - z0) * i / n, z0 + (z1 - z0) * (i + 1) / n
        y = 0.0
        for g0, g1, y0, y1 in gaten:
            if g0 + 0.03 < (a + c) / 2 < g1 - 0.03:
                if y0 > 0.1:
                    b.doos("loods_hout", "rood", PUI - 0.02, PUI, 0.0, y0, a + 0.002, c - 0.002, 0.004)
                y = y1
        b.doos("loods_hout", "rood", PUI - 0.02, PUI, y, top, a + 0.002, c - 0.002, 0.004)
    b.doos("loods_verf", "zwart", PUI - 0.03, PUI - 0.02, 2.45, top, z0, z1)
    for a, c in ((z0, DICHT[0]), (DICHT[1], GLASDEUR[0]), (GLASDEUR[1], RAMEN[0][0]), (RAMEN[0][1], RAMEN[1][0]), (RAMEN[1][1], z1)):
        b.doos("loods_verf", "zwart", PUI - 0.03, PUI - 0.02, 0.0, 2.45, a, c)


def talud(b):
    """Het beton van de helling: platen met voegen en een ruw geborsteld loopvlak, en de rails van U-profiel met dwarsstrippen."""
    onder = lambda x: -STEIL * (x - KOP)      # noqa: E731
    n = np.array([STEIL, 1, 0]) / np.hypot(STEIL, 1)
    b.doos("loods_beton", "beton", -20.8, KOP - 0.004, -0.3, 0.012, Z_A, Z_B, 0.008, los=True)
    xs = np.linspace(KOP, EIND, 7)
    for x0, x1 in zip(xs, xs[1:]):
        p0, p1 = np.array([x0 + 0.006, onder(x0 + 0.006), 0]), np.array([x1 - 0.006, onder(x1 - 0.006), 0])
        m = (p0 + p1) / 2 - n * 0.10 + (0, 0, (Z_A + Z_B) / 2)
        b.balk("loods_beton", m, ((p1 - p0) / 2, n * 0.10, np.array([0, 0, (Z_B - Z_A) / 2])), None, NR["beton"], 0.010, langs=(1, 0, 0))
    b.plaat("loods_verf", "zwart", [(KOP, -0.05, Z_A), (EIND, onder(EIND) - 0.05, Z_A), (EIND, onder(EIND) - 0.05, Z_B), (KOP, -0.05, Z_B)], n)
    stukken = [((-20.35, 0.012), (KOP, 0.012)), ((KOP, 0.0), (EIND, onder(EIND)))]
    for nr, (p, q) in enumerate(stukken):
        op = np.array([0, 1, 0]) if nr == 0 else n
        p, q = np.array([*p, 0.0]), np.array([*q, 0.0])
        for k in (-1, 1):
            z = HART + SPOOR * k
            b.lat("loods_roest", "roest", p + (0, 0, z) + op * 0.003, q + (0, 0, z) + op * 0.003, 0.24, 0.006, op, 0.001)
            for r in (-0.115, 0.115):
                b.lat("loods_roest", "roest", p + (0, 0, z + r) + op * 0.025, q + (0, 0, z + r) + op * 0.025, 0.010, 0.050, op, 0.002)
        for t in np.arange(0.6, np.linalg.norm(q - p), 1.5):
            m = p + (q - p) / np.linalg.norm(q - p) * t
            b.lat("loods_roest", "roest", m + (0, 0, HART - SPOOR) + op * 0.002, m + (0, 0, HART + SPOOR) + op * 0.002, 0.08, 0.004, op, 0.001)
            for k in (-1, 1):
                for r in (-0.17, 0.17):
                    c = m + (0, 0, HART + SPOOR * k + r)
                    b.lat("loods_roest", "roest", c - (0, 0, 0.05) + op * 0.004, c + (0, 0, 0.05) + op * 0.004, 0.07, 0.008, op, 0.002)
                    b.rond("loods_roest", "roest", [c + op * 0.008, c + op * 0.024], 0.012, 6)


def deur(b, k):
    """Een schuifdeur in zijn eigen assen: midden onder, z naar buiten. k: -1 of 1, de kant waar hij heen schuift."""
    h, top = (DEUR[1] - DEUR[0]) / 4 + 0.01, 2.72
    for i in range(17):
        y = 0.045 + i * 0.157
        b.balk("loods_delen", (0, y + 0.081, 0.040), (np.array([h, 0, 0]), np.array([0, 0.082, -0.007]), np.array([0, 0.001, 0.010])), 0, NR["deurhout"], 0.003)
    # raamwerk en schoor aan de binnenkant
    for x in (-h + 0.05, 0.0, h - 0.05):
        b.doos("loods_delen", "delen_binnen", x - 0.05, x + 0.05, 0.04, top, 0.0, 0.026, 0.004)
    for y in (0.14, 1.38, top - 0.08):
        b.doos("loods_delen", "delen_binnen", -h, h, y - 0.06, y + 0.06, -0.012, 0.012, 0.004)
    b.lat("loods_delen", "delen_binnen", (-h + 0.08, 0.22, -0.002), (h - 0.08, 1.30, -0.002), 0.10, 0.018, (0, 0, 1))
    b.doos("loods_staal", "rood", -k * h - 0.02, -k * h + 0.02, 0.04, top, 0.0, 0.062, 0.004)
    for x in (-h + 0.25, h - 0.25):      # hangers met een looprol op de rail
        b.doos("loods_staal", "ijzer", x - 0.03, x + 0.03, 2.40, 2.93, 0.054, 0.060, 0.001)
        b.rond("loods_verf", "ijzer", [(x, 2.905, 0.060), (x, 2.905, 0.100)], 0.045, 18)
        for y in (2.46, 2.60):
            b.rond("loods_verf", "ijzer", [(x, y, 0.060), (x, y, 0.072)], 0.012, 6)
    x = -k * (h - 0.12)
    b.doos("loods_staal", "ijzer", x - 0.03, x + 0.03, 0.96, 1.28, 0.050, 0.056, 0.002)
    b.rond("loods_verf", "ijzer", [(x, 1.00, 0.05), (x, 1.00, 0.10), (x, 1.24, 0.10), (x, 1.24, 0.05)], 0.011, 10, strak=True)


def kar(b):
    """De botenkar: groen stalen kokers, houten balken waar de vlet op rust, en vier paaltjes die boven water uitsteken."""
    def groen(*m):
        b.doos("loods_staal", "groen", *m, 0.005)
    for k in (-1, 1):
        groen(AS * k - 0.05, AS * k + 0.05, HOOG - 0.17, HOOG - 0.09, -1.02, 1.02)
        for z in (-1.02, 1.02):
            b.doos("loods_verf", "zwart", AS * k - 0.045, AS * k + 0.045, HOOG - 0.165, HOOG - 0.095, z - 0.004, z + 0.004, 0.002)
        b.doos("loods_delen", "delen_binnen", AS * k - 0.055, AS * k + 0.055, HOOG - 0.09, HOOG, -0.95, 0.95, 0.010)
        for z in (-0.8, -0.3, 0.3, 0.8):
            b.rond("loods_verf", "ijzer", [(AS * k, HOOG, z), (AS * k, HOOG + 0.004, z)], 0.016, 12)
        groen(-AS + 0.05, AS - 0.05, HOOG - 0.18, HOOG - 0.11, 0.58 * k - 0.04, 0.58 * k + 0.04)
        b.doos("loods_delen", "delen_binnen", -AS + 0.12, AS - 0.12, HOOG - 0.11, HOOG + 0.11, 0.58 * k - 0.05, 0.58 * k + 0.05, 0.012)
        b.doos("loods_doek", "grijs", -AS + 0.12, AS - 0.12, HOOG + 0.105, HOOG + 0.117, 0.58 * k - 0.052, 0.58 * k + 0.052, 0.003)      # vloerbedekking, tegen krassen
        for x in (-0.8, 0.0, 0.8):      # beugels om de kimbalk
            b.doos("loods_staal", "ijzer", x - 0.02, x + 0.02, HOOG - 0.11, HOOG + 0.02, 0.58 * k - 0.056, 0.58 * k + 0.056, 0.001)
        for j in (-1, 1):
            b.lat("loods_staal", "groen", (AS * j, HOOG - 0.14, 0.12 * k), ((AS - 0.5) * j, HOOG - 0.14, 0.56 * k), 0.05, 0.05)
            for r in (-0.1, 0.1):
                groen(AS * j - 0.05, AS * j + 0.05, WIEL_R - 0.05, HOOG - 0.15, SPOOR * k + r - 0.006, SPOOR * k + r + 0.006)
            b.rond("loods_staal", "groen", [(AS * j, HOOG - 0.14, 1.06 * k), (AS * j, HOOG + 1.05, 1.06 * k)], 0.026, 16)
            b.rond("loods_verf", "geel", [(AS * j, HOOG + 0.85, 1.06 * k), (AS * j, HOOG + 1.05, 1.06 * k), (AS * j, HOOG + 1.06, 1.06 * k)], [0.035, 0.035, 0.022], 16)
            b.lat("loods_staal", "groen", (AS * j, HOOG - 0.13, 0.99 * k), (AS * j, HOOG + 0.10, 1.05 * k), 0.008, 0.06, (1, 0, 0))
        b.rond("loods_verf", "ijzer", [(AS * k, WIEL_R, -SPOOR - 0.13), (AS * k, WIEL_R, SPOOR + 0.13)], 0.018, 12)
    b.rond("loods_staal", "groen", [(-AS - 0.05, 0.50, 0), (-AS - 0.12, 0.50, 0)], 0.03, 14)
    h = np.linspace(0, 2 * np.pi, 21)
    b.rond("loods_verf", "geel", np.column_stack([-1.36 + 0.048 * np.cos(h), np.full(21, 0.50), 0.048 * np.sin(h)]), 0.013, 10, dicht=False)
    b.doos("loods_staal", "groen", -1.32, -1.24, 0.485, 0.515, -0.03, 0.03, 0.004)


def wiel(b):
    """Luchtband met profiel op een rode velg; de as loopt langs z."""
    band = [(-0.060, 0.145), (-0.068, 0.19), (-0.066, 0.225), (-0.055, 0.250), (-0.045, 0.262), (-0.032, WIEL_R)]
    for g in (-0.018, 0.018):
        band += [(g - 0.005, WIEL_R), (g - 0.004, WIEL_R - 0.009), (g + 0.004, WIEL_R - 0.009), (g + 0.005, WIEL_R)]
    band += [(-l, r) for l, r in reversed(band[:6])]
    b.draai("loods_verf", "rubber", (0, 0, 0), (0, 0, 1), band, 48)
    for i in range(40):      # noppen op de schouder
        h = 2 * np.pi * i / 40
        e, t = np.array([np.cos(h), np.sin(h), 0]), np.array([-np.sin(h), np.cos(h), 0])
        for s in (-1, 1):
            b.balk("loods_verf", e * 0.259 + (0, 0, 0.050 * s), (t * 0.011, e * 0.006, np.array([0, 0, 0.011])), 0, NR["rubber"], 0.002)
    for s in (-1, 1):
        b.draai("loods_verf", "brandrood", (0, 0, 0), (0, 0, s), [(0.050, 0.148), (0.066, 0.146), (0.068, 0.138), (0.052, 0.128), (0.034, 0.120), (0.030, 0.095), (0.044, 0.070), (0.046, 0.045), (0.046, 0.0)], 36)
        b.draai("loods_verf", "ijzer", (0, 0, 0), (0, 0, s), [(0.04, 0.034), (0.085, 0.032), (0.092, 0.022), (0.092, 0.0)], 20)
        for i in range(5):
            h = 2 * np.pi * i / 5
            c = np.array([np.cos(h) * 0.058, np.sin(h) * 0.058, 0])
            b.rond("loods_verf", "alu", [c + (0, 0, 0.044 * s), c + (0, 0, 0.058 * s)], 0.009, 6)


def bok(b):
    """Twee bokken onder een vlet; het vlak loopt naar de spiegel (+x) op."""
    for x in (-AS, AS):
        top = HOOG - 0.05 + (0.165 if x > 0 else 0.04)
        b.doos("loods_delen", "delen_binnen", x - 0.05, x + 0.05, top - 0.1, top, -0.7, 0.7, 0.008)
        b.doos("loods_doek", "grijs", x - 0.052, x + 0.052, top - 0.004, top + 0.004, -0.7, 0.7, 0.002)
        for z in (-0.6, 0.6):
            for k in (-1, 1):
                b.lat("loods_staal", "ijzer", (x, top - 0.1, z), (x + 0.24 * k, 0.0, z), 0.04, 0.04)
            b.lat("loods_staal", "ijzer", (x - 0.15, 0.2, z), (x + 0.15, 0.2, z), 0.02, 0.03)
            for k in (-1, 1):
                b.doos("loods_staal", "ijzer", x + 0.24 * k - 0.04, x + 0.24 * k + 0.04, 0.0, 0.008, z - 0.04, z + 0.04, 0.001)


