"""De delen van de Avontuur die los van de romp bewegen of te verbergen zijn: roer, mast, want, kachelpijp, stootblokken, kussens en loopplank."""
import numpy as np
from scipy.interpolate import CubicSpline
from shapely.geometry import Polygon, box

from opbouw import kap
from romp import breed, lijn
from vormen import Bak

MAST = (6.98, 2.10, 0.03)      # draaipunt, bovenin de koker
ROER = -11.77                  # x van de roerkoning


def roer():
    """Het grote roer: een helemaal dicht, strak blad (Victor: geen gat, ook niet het hijsoog van de scan), geel verstevigd; onder water loopt het door tot de hak. Oorsprong: de roerkoning."""
    b = Bak()
    rand = np.array([(-0.735, -0.81), (-0.745, -0.40), (-0.745, 0.10), (-0.725, 0.50), (-0.690, 0.90), (-0.650, 1.25), (-0.600, 1.50), (-0.510, 1.71), (-0.390, 1.84), (-0.250, 1.90)])
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(rand, axis=0), axis=1))]
    achter = CubicSpline(t, rand)(np.linspace(0, t[-1], 40))
    blad = Polygon([(0.03, 1.90), (0.03, -0.81), *achter]).buffer(0)
    geel = Polygon([(0.2, 1.235), (-0.66, 1.165), (-0.72, 1.16), (-0.70, 1.04), (-0.62, 0.90), (-0.50, 0.79), (-0.36, 0.72), (-0.20, 0.685), (0.2, 0.66)])
    onder = box(-1, -2, 1, 0.13)
    for stof, vlak in (("geel", blad.intersection(geel)), ("onderwater", blad.intersection(onder)), ("rood", blad.difference(geel).difference(onder))):
        b.plaat(stof, vlak, (0, 0, 0.012), (1, 0, 0), (0, 1, 0), dik=0.024)
    for stof, deel in (("onderwater", achter[achter[:, 1] < 0.16]), ("rood", achter[achter[:, 1] > 0.10])):      # ronde staaf langs de achterkant
        b.buis(stof, np.c_[deel, np.zeros(len(deel))], 0.016, 8)
    for stof, a, e, y0, y1 in (("geel", 0.03, -0.655, 1.235, 1.165), ("rood", 0.03, -0.72, 0.42, 0.36), ("onderwater", 0.03, -0.735, -0.40, -0.40)):
        b.plaat(stof, Polygon([(a, y0), (e, y1), (e, y1 - 0.055), (a, y0 - 0.055)]), (0, 0, 0.076), (1, 0, 0), (0, 1, 0), dik=0.152)
    b.buis("rood", [(0.0, 1.95, 0), (0, 1.24, 0)], 0.045, 14)
    b.buis("geel", [(0.0, 1.24, 0), (0, 0.66, 0)], 0.045, 14)
    b.buis("rood", [(0.0, 0.66, 0), (0, 0.13, 0)], 0.045, 14)
    b.buis("onderwater", [(0.0, 0.13, 0), (0, -0.84, 0)], 0.045, 14)
    b.doos("rood", (-0.36, 1.86, -0.05), (0.06, 1.925, 0.05), 0.01)
    b.buis("rood", [(-0.12, 1.92, 0), (-0.13, 2.02, 0.0), (-0.14, 2.06, 0)], [0.035, 0.022, 0.006], 8)
    for z in (-0.05, 0.05):
        b.buis("hutrood", [(-0.02, 1.47, z), (0.30, 1.47, z)], 0.020, 8)
    return b


def mast():
    """Houten mast met toplicht. Oorsprong: MAST. De scan houdt op 1,7 m boven het draaipunt op; daarboven is hij zo hoog als hij in het vorige model was."""
    b = Bak()
    hel = np.radians(6.0)
    r = np.array((-np.sin(hel), np.cos(hel), 0.0))
    h = np.array([-0.62, 0.0, 1.0, 2.5, 4.0, 5.2, 5.7])
    b.buis("masthout", h[:, None] * r, [0.044, 0.046, 0.045, 0.042, 0.037, 0.031, 0.027], 12)
    b.buis("geel", [r * 0.80, r * 0.84], 0.0475, 12, doppen=False)
    b.draaivorm("staal", [(5.70, 0.034), (5.74, 0.034), (5.75, 0.0)], (0, 0, 0), r, 10)
    b.draaivorm("staal", [(5.02, 0.040), (5.10, 0.040)], (0, 0, 0), r, 10)
    p = r * 4.05 + (0.075, 0, 0)
    b.doos("zwart", p + (-0.05, -0.05, -0.02), p + (0.03, -0.03, 0.02))
    b.draaivorm("matglas", [(-0.03, 0.035), (0.05, 0.035)], p, hoeken=12)
    b.draaivorm("zwart", [(0.05, 0.042), (0.075, 0.035), (0.09, 0.0)], p, hoeken=12)
    return b, np.array(MAST) + r * 5.06


def want(top):
    """Voorstag, zijstagen en de stok van de vlag; weg zolang de mast plat ligt."""
    b = Bak()
    for voet in ((11.52, 1.99, 0.0), (5.95, float(kap(5.95, 1.37)), -1.37), (5.95, float(kap(5.95, 1.37)), 1.37)):
        b.buis("staal", [voet, top], 0.0045, 5)
        a, e = np.array(voet), eenheid1(top - np.array(voet))
        b.buis("staal", [a + e * 0.03, a + e * 0.28], 0.011, 6)
    b.buis("eik", [(-11.35, 1.60, 0.0), (-11.72, 2.58, 0.0), (-12.13, 3.68, 0.0)], [0.020, 0.018, 0.013], 10)      # vlaggen.cpp: de vlag hangt hieraan
    b.draaivorm("geel", [(3.68, 0.0), (3.685, 0.020), (3.71, 0.022), (3.73, 0.0)], (-12.13, 0, 0), hoeken=10)
    return b


def eenheid1(v):
    return v / np.linalg.norm(v)


def pijp():
    b = Bak()
    x, z = -5.28, 1.10
    b.draaivorm("hutrood", [(1.20, 0.0), (1.20, 0.082), (2.24, 0.080)], (x, 0, z), hoeken=18)
    b.draaivorm("geel", [(2.24, 0.083), (2.29, 0.083), (2.29, 0.070)], (x, 0, z), hoeken=18)
    b.draaivorm("roest", [(2.29, 0.070), (3.38, 0.068)], (x, 0, z), hoeken=18)
    b.draaivorm("rubber", [(3.38, 0.069), (3.45, 0.062), (3.50, 0.035), (3.51, 0.0)], (x, 0, z), hoeken=18)
    return b


def stootblok(kant):
    """Twee houten stootblokken die langszij hangen, elk aan een lijn over de reling."""
    b = Bak()
    for x in (2.70, 4.45):
        rel = float(lijn("reling", x))
        w = float(breed(x))
        b.doos("eik", (x - 0.09, 0.24, (w + 0.022) * kant), (x + 0.09, rel - 0.10, (w + 0.112) * kant), 0.012)
        for k in (-0.05, 0.05):
            b.buis("touw", [(x + k, rel - 0.16, (w + 0.08) * kant), (x + k, rel - 0.09, (w + 0.07) * kant), (x + k * 0.6, rel + 0.012, (w + 0.02) * kant), (x + k * 0.4, rel + 0.012, (w - 0.09) * kant), (x + k * 0.3, rel - 0.10, (w - 0.11) * kant)], 0.009, 7)
    return b


def kussens():
    """Blauwe stootkussens tussen het schip en zijn steiger, aan stuurboord."""
    b = Bak()
    for x in (8.6, 5.2, 1.4, -2.0, -4.6, -8.6):
        w, rel = float(breed(x)), float(lijn("reling", x))
        b.draaivorm("blauw", [(0.22, 0.0), (0.225, 0.05), (0.27, 0.115), (0.75, 0.115), (0.80, 0.05), (0.83, 0.03), (0.84, 0.0)], (x, 0, w + 0.135), hoeken=16)
        b.buis("touw", [(x, 0.83, w + 0.135), (x, rel + 0.012, w + 0.018), (x, rel + 0.012, w - 0.09), (x, rel - 0.10, w - 0.11)], 0.008, 6)
    return b


def plank(steiger):
    """Loopplank van de reling naar de steiger, met latten tegen het uitglijden."""
    b = Bak()
    a, e = np.array((-5.90, float(lijn("reling", -5.90)) + 0.036, float(breed(-5.90)) - 0.16)), np.array((-5.90, steiger + 0.045, 2.80))
    r = (e - a) / np.linalg.norm(e - a)
    m = np.stack([(1, 0, 0), np.cross(r, (1, 0, 0)), r], 1)
    lang = np.linalg.norm(e - a)
    b.doos("eik", a + (-0.28, -0.035, 0), a + (0.28, 0.0, lang), 0.004, m=m, om=a)
    for q in np.arange(0.12, lang, 0.22):
        b.doos("eik", a + (-0.26, 0.0, q - 0.015), a + (0.26, 0.016, q + 0.015), 0.003, m=m, om=a)
    return b


def wiel():
    """Stuurwiel met acht spaken, op de maten van het vorige model. De kleuren wijzen in motorverf.py het hout en het messing aan."""
    b = Bak()
    q = np.arange(64) / 64 * 2 * np.pi
    rond = np.stack([0 * q, np.cos(q), np.sin(q)], 1)
    b.buis("wielhout", rond * 0.36, 0.022, 14, dicht=True)
    for kant in (-1, 1):
        b.buis("wielmessing", rond * 0.335 + (0.006 * kant, 0, 0), 0.0075, 8, dicht=True)
    b.draaivorm("wielhout", [(-0.065, 0.0), (-0.065, 0.054), (-0.057, 0.062), (0.092, 0.062), (0.10, 0.054), (0.10, 0.0)], (0, 0, 0), (1, 0, 0), 28)
    b.draaivorm("wielmessing", [(-0.075, 0.0), (-0.075, 0.036), (-0.070, 0.042), (-0.062, 0.042)], (0, 0, 0), (1, 0, 0), 24)
    b.draaivorm("wielas", [(0.10, 0.04), (0.18, 0.04), (0.18, 0.0)], (0, 0, 0), (1, 0, 0), 18)
    for a in np.arange(8) * np.pi / 4:
        as_ = (0, np.cos(a), np.sin(a))
        b.draaivorm("wielhout", [(0.05, 0.019), (0.12, 0.019), (0.15, 0.023), (0.19, 0.017), (0.23, 0.021), (0.27, 0.016), (0.345, 0.018)], (0, 0, 0), as_, 14)
        b.draaivorm("wielhout", [(0.375, 0.016), (0.385, 0.019), (0.40, 0.0165), (0.425, 0.0205), (0.455, 0.0225), (0.48, 0.0205), (0.497, 0.016), (0.506, 0.009), (0.51, 0.0)], (0, 0, 0), as_, 14)
    return b
