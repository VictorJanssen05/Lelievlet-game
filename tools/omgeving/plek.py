"""Gedeelde maten van de omgeving. Voor een andere zeilplas: zet hem hieronder in _KAARTEN en draai de stappen opnieuw.

Spelassen: +X = oost, +Z = zuid, +Y = omhoog, 1 eenheid = 1 meter. Alles wordt gerekend in RD (EPSG:28992) en verschoven
naar OORSPRONG, zodat de getallen in het spel klein blijven.
"""
import os

# Welke kaart: PLEK=harderhaven python tools/omgeving/haal.py (leeg = de Kralingse Plas). Een nieuw vaargebied begint hier.
PLEK = os.environ.get('PLEK', 'plas')
_KAARTEN = {
    # naam, midden (RD), waterpeil (m NAP), map met de uitkomst, bestand met oever en landgebruik
    'plas': ('Kralingse Plas', (95044.0, 438938.0), -2.4, 'omgeving', 'plas.json'),      # RD, dezelfde als tools/kaart/osm.py
    'harderhaven': ('Harderhaven', (170880.0, 486470.0), -0.2, 'harderhaven', os.path.join('harderhaven', 'kaart.json')),
}
NAAM, OORSPRONG, PEIL_NAP, _MAP, _KAART = _KAARTEN[PLEK]      # PEIL_NAP: laagste metingen van de AHN op het water
GROND = 1200.0                       # m, half vierkant met echte grond, wegen en bomen (= de kaart van het spel)
RAND = 2000.0                        # m, half vierkant met DSM voor de zichtlijnen en gebouwen dichtbij
SKYLINE = 15000.0 if PLEK == 'plas' else 6000.0      # m, tot hier hoge gebouwen
SKYLINE_MIN_H = 45.0 if PLEK == 'plas' else 25.0     # m, lagere gebouwen verdwijnen op die afstand achter bomen en huizen

HIER = os.path.dirname(os.path.abspath(__file__))
WORTEL = os.path.abspath(os.path.join(HIER, '..', '..'))
CACHE = os.environ.get('OMGEVING_CACHE', os.path.join(HIER, 'cache' if PLEK == 'plas' else 'cache_' + PLEK))      # niet in git
UIT = os.path.join(WORTEL, 'data', _MAP)
KAART = os.path.join(WORTEL, 'data', _KAART)      # oever en landgebruik van deze kaart


def naar_spel(x, y):
    return x - OORSPRONG[0], -(y - OORSPRONG[1])


def rd_vak(half):
    return OORSPRONG[0] - half, OORSPRONG[1] - half, OORSPRONG[0] + half, OORSPRONG[1] + half
