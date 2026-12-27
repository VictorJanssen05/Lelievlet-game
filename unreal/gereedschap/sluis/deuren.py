"""De puntdeuren van de sluizen en de schuiven erin: Bron/sluis_deur_<nr>.glb en Bron/sluis_schuif_<nr>.glb.

Een deur draait om x = 0 en loopt naar +x. De kant van het hoge water is +z: daar zitten de planken. Aan de lage kant (-z) zit het raamwerk.
VletSluis.cpp zet elk blad op zijn plek en spiegelt het tweede; een schuif gaat daar SCHUIF_OP omhoog als hij opengaat.
"""
import numpy as np

from bouw import Bouw
from maat import DEUR_ONDER

HOUT = "sluis_deurhout"
HOOG, LAAG = 1, 2
RIJ = 0.19                              # m breed zijn de planken
SCHUIF = (0.62, 0.62)                   # m breed en hoog; hij gaat SCHUIF_OP omhoog (VletSluis.cpp)
SCHUIF_ONDER = -1.45


def regels(top):
    """Hoogte van de liggende balken: beneden dicht op elkaar, want daar duwt het water het hardst."""
    return [DEUR_ONDER + 0.12, -0.78, 0.12, (top + 0.12) / 2 + 0.05, top - 0.12]


def _x(x, y, z):
    return np.array([x, y, z], float)


def blad(s):
    b, l, top = Bouw(11 + s.nr), s.blad, s.deur_boven
    hoog = (top - DEUR_ONDER) / 2
    mid = (top + DEUR_ONDER) / 2
    # achterhar bij de muur en voorhar in het midden, die schuin tegen het andere blad sluit
    b.buis(HOUT, [_x(0.09, DEUR_ONDER, 0), _x(0.09, top, 0)], 0.13, 20, HOOG)
    b.balk(HOUT, _x(l - 0.10, mid, -0.01), [(0.10, 0, 0), (0, hoog, 0), (0, 0, 0.125)], 1, HOOG, 0.02)
    for y in regels(top):
        b.balk(HOUT, _x(l / 2, y, -0.055), [(l / 2 - 0.19, 0, 0), (0, 0.105, 0), (0, 0, 0.085)], 0, LAAG, 0.012)
    # planken aan de kant van het hoge water, met een kier ertussen
    n = round((l - 0.36) / RIJ)
    stap = (l - 0.36) / n
    for i in range(n):
        x = 0.19 + (i + 0.5) * stap
        dik = 0.030 + b.r.random() * 0.004
        b.balk(HOUT, _x(x, mid - 0.02, 0.06), [(stap / 2 - 0.004, 0, 0), (0, hoog - 0.04, 0), (0, 0, dik)], 1, HOOG, 0.006)
        b.balk(HOUT, _x(x, mid - 0.02, 0.026), [(stap / 2 - 0.006, 0, 0), (0, hoog - 0.05, 0), (0, 0, 0.004)], 1, LAAG)      # de achterkant krijgt het lage water
    b.balk("zwart", _x(l / 2, mid - 0.02, 0.0335), [(l / 2 - 0.2, 0, 0), (0, hoog - 0.06, 0), (0, 0, 0.002)])      # breeuwsel: je kijkt niet door de kieren
    # ijzeren banden met bouten, aan beide kanten
    for y in (-0.78, 0.12, top - 0.12):
        for z in (0.099, -0.146):
            b.balk("roest", _x(l * 0.32, y, z), [(l * 0.32 - 0.02, 0, 0), (0, 0.045, 0), (0, 0, 0.006)], water=HOOG)
            for x in np.arange(0.12, l * 0.62, 0.24):
                b.buis("roest", [_x(x, y, z), _x(x, y, z + np.sign(z) * 0.018)], (0.017, 0.012), 6)
    # de trekstang over de hoek houdt het blad recht
    b.balk("roest", _x(l / 2, (0.12 + top - 0.12) / 2 - 0.4, -0.152), [((l - 0.5) / 2, 0.62, 0), (-0.024, 0.024 * (l - 0.5) / 1.24, 0), (0, 0, 0.005)])
    # bovenaan de halsbeugel, die met twee stangen in de kade vastzit
    b.buis("ijzer", [_x(0.09, top - 0.16, 0), _x(0.09, top - 0.04, 0)], 0.152, 20)
    b.buis("ijzer", [_x(0.09, top, 0), _x(0.09, top + 0.05, 0)], (0.09, 0.06), 14)
    _schuifraam(b, s)
    _loopplank(b, l, top)
    windwerk(b, s)
    b.bewaar("sluis_deur_%d" % s.nr)


def schuif_x(s):
    return s.blad * 0.56


def _schuifraam(b, s):
    x, w, h = schuif_x(s), *SCHUIF
    for k in (-1, 1):      # geleiders waar de schuif langs omhoog gaat
        b.balk("roest", _x(x + k * (w / 2 + 0.03), SCHUIF_ONDER + h, 0.125), [(0.035, 0, 0), (0, h, 0), (0, 0, 0.030)])
    for y in (0.62, s.deur_boven - 0.34):      # beugels om de stang
        b.balk("ijzer", _x(x, y, 0.125), [(0.075, 0, 0), (0, 0.04, 0), (0, 0, 0.035)], af=0.006)


def schuif(s):
    """De schuif zelf met zijn tandstang; het windwerk staat vast op de loopplank."""
    b, x, w, h = Bouw(31 + s.nr), schuif_x(s), *SCHUIF
    b.balk(HOUT, _x(x, SCHUIF_ONDER + h / 2, 0.125), [(w / 2, 0, 0), (0, h / 2, 0), (0, 0, 0.024)], 0, HOOG, 0.006)
    b.balk("ijzer", _x(x, (SCHUIF_ONDER + h + s.deur_boven + 0.55) / 2, 0.125), [(0.022, 0, 0), (0, (s.deur_boven + 0.55 - SCHUIF_ONDER - h) / 2, 0), (0, 0, 0.022)])
    for y in np.arange(s.deur_boven - 0.75, s.deur_boven + 0.54, 0.045):      # tanden
        b.balk("ijzer", _x(x + 0.030, y, 0.125), [(0.010, 0, 0), (0, 0.011, 0), (0, 0, 0.020)])
    b.bewaar("sluis_schuif_%d" % s.nr)


def _loopplank(b, l, top):
    """Planken over de deur, met aan beide kanten een gegalvaniseerde leuning."""
    for x in np.linspace(0.25, l - 0.15, 4):
        b.balk("zink", _x(x, top + 0.03, 0), [(0.025, 0, 0), (0, 0.03, 0), (0, 0, 0.29)])
    for z in (-0.20, 0.0, 0.20):
        for k, (a, e) in enumerate(((0.02, l / 2 - 0.004), (l / 2 + 0.004, l - 0.02))):
            b.balk("sluis_steigerhout", _x((a + e) / 2, top + 0.08, z), [((e - a) / 2, 0, 0), (0, 0.02, 0), (0, 0, 0.095)], 0, 0, 0.005)
    for z in (-0.27, 0.27):
        for x in (0.12, l * 0.5, l - 0.12):
            b.buis("zink", [_x(x, top - 0.05, z), _x(x, top + 1.08, z)], 0.021, 10)
            b.balk("zink", _x(x, top + 0.02, z), [(0.05, 0, 0), (0, 0.06, 0), (0, 0, 0.008)])
        for y in (0.56, 1.08):
            b.buis("zink", [_x(0.02, top + y, z), _x(l - 0.03, top + y, z)], 0.021, 10)
        b.balk("zink", _x(l / 2, top + 0.17, z), [(l / 2 - 0.1, 0, 0), (0, 0.055, 0), (0, 0, 0.004)])      # schopplaat


def windwerk(b, s):
    """Kast met tandwiel en slinger bij de schuifstang, vast op het blad."""
    x, top = schuif_x(s), s.deur_boven
    b.balk("groen", _x(x - 0.10, top + 0.33, 0.125), [(0.075, 0, 0), (0, 0.13, 0), (0, 0, 0.075)], af=0.012)
    b.buis("ijzer", [_x(x - 0.10, top + 0.33, 0.05), _x(x - 0.10, top + 0.33, -0.02)], 0.016, 8)
    b.buis("ijzer", [_x(x - 0.10, top + 0.33, -0.02), _x(x - 0.10, top + 0.12, -0.02), _x(x - 0.10, top + 0.12, -0.11)], 0.012, 8, strak=True)
