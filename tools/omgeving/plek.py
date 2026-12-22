"""Gedeelde maten van de omgeving. Voor een andere zeilplas: pas alleen dit bestand aan en draai de stappen opnieuw.

Spelassen: +X = oost, +Z = zuid, +Y = omhoog, 1 eenheid = 1 meter. Alles wordt gerekend in RD (EPSG:28992) en verschoven
naar OORSPRONG, zodat de getallen in het spel klein blijven.
"""
import os

NAAM = 'Kralingse Plas'
OORSPRONG = (95044.0, 438938.0)      # RD, dezelfde als tools/kaart/osm.py
PEIL_NAP = -2.4                      # m NAP: het water van de plas in de AHN (laagste metingen op het water)
GROND = 1200.0                       # m, half vierkant met echte grond, wegen en bomen (= de kaart van het spel)
RAND = 2000.0                        # m, half vierkant met DSM voor de zichtlijnen en gebouwen dichtbij
SKYLINE = 15000.0                    # m, tot hier hoge gebouwen
SKYLINE_MIN_H = 45.0                 # m, lagere gebouwen verdwijnen op die afstand achter bomen en huizen

HIER = os.path.dirname(os.path.abspath(__file__))
WORTEL = os.path.abspath(os.path.join(HIER, '..', '..'))
CACHE = os.environ.get('OMGEVING_CACHE', os.path.join(HIER, 'cache'))      # niet in git
UIT = os.path.join(WORTEL, 'data', 'omgeving')


def naar_spel(x, y):
    return x - OORSPRONG[0], -(y - OORSPRONG[1])


def rd_vak(half):
    return OORSPRONG[0] - half, OORSPRONG[1] - half, OORSPRONG[0] + half, OORSPRONG[1] + half
