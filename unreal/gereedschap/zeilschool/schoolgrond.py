"""Gras en klinkerpaden op het terrein van de zeilschool in Harderhaven, overgetekend van de luchtfoto's van 2023 en 2026 (PDOK).

De gemeentekaart noemt het hele terrein "erf": dan lag er overal tegel. grond/soortkaart.py roept verbeter() aan, zodat de grond, het gras en de
struiken allemaal van dezelfde kaart uitgaan. Daarna opnieuw: grond/kaartgrond.py en grond/groen_buiten.py.
"""
import numpy as np
import shapely


def foto(x, y):
    """Van een punt op de luchtfoto (9 cm per punt, linksboven RD 170390, 486950) naar meters in het spel."""
    return -490 + 0.09 * x, -480 + 0.09 * y


# het terrein, ruim genomen aan de kant van het water en de weg: alleen wat op de kaart erf of stoep is, verandert
TERREIN = [(-495, -395), (-475, -381.5), (-442.4, -401.4), (-431, -383), (-330, -440), (-325, -470), (-363, -488), (-424, -448), (-417, -437.5)]
PADEN = [      # punten op de foto, breedte in m
    ([(1448, 505), (1330, 578), (1200, 655), (1085, 728), (1000, 783)], 3.4),                      # langs de haven
    ([(1000, 783), (940, 830), (850, 890), (750, 958), (690, 995), (648, 1016)], 2.6),
    ([(1140, 655), (1105, 600), (1040, 490), (1000, 420), (965, 365), (880, 385), (790, 420), (735, 460)], 2.5),      # van de weg naar de haven
    ([(1045, 485), (1085, 455), (1140, 410), (1235, 365)], 1.7), ([(1062, 580), (1025, 600)], 1.6)]
PLEINEN = [[(1095, 625), (1062, 712), (1130, 720), (1195, 665), (1150, 622)], [(1118, 330), (1195, 288), (1216, 298), (1240, 362), (1150, 410), (1108, 350)]]


def verharding():
    return shapely.union_all([shapely.LineString([foto(*p) for p in lijn]).buffer(breed / 2) for lijn, breed in PADEN] + [shapely.Polygon([foto(*p) for p in q]) for q in PLEINEN])


def verbeter(soort, nr, x0, z0):
    """soort: 2 vakjes per m, nr: getal per naam. Geeft een nieuwe kaart."""
    soort = soort.copy()
    j, i = np.nonzero(np.isin(soort, (nr["erf"], nr["stoep"])))
    x, z = i / 2 + x0 + 0.25, j / 2 + z0 + 0.25
    hier = shapely.intersects_xy(shapely.Polygon(TERREIN), x, z)
    hard = shapely.intersects_xy(verharding(), x[hier], z[hier])
    soort[j[hier], i[hier]] = np.where(hard, nr["klinkers"], nr["gras"])
    return soort
