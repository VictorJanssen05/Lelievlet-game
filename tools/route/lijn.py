"""De vaarroute Kralingse Plas -> sluis Kralingseverlaat -> Boezem -> Noorderkanaal -> Delfshavense Schie -> Coolhaven.

Alle stappen in tools/route delen deze maten. RD (EPSG:28992) naar spel: zie tools/omgeving/plek.py (zelfde oorsprong als de plas).
Alles wordt ten opzichte van het water ter plekke gelegd (PEIL): die komen er in maak_vakken.py weer bij (sluis_peil.PEIL).
"""
import os, sys
import numpy as np
from shapely.geometry import LineString, box, Point

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.append(os.path.join(HIER, '..', 'omgeving'))
import plek

CACHE = os.environ.get('ROUTE_CACHE', os.path.join(HIER, 'cache'))      # niet in git
UIT = os.path.join(plek.WORTEL, 'data', 'route')
BRON = (88500, 434900, 94800, 440400)       # RD, hier halen we de BGT op

# hart van het vaarwater (RD)
ROUTE = [(94231, 438804), (94204, 438816), (94131, 438826), (94123, 438858), (93950, 439078), (93560, 439605), (93400, 439652), (93240, 439618), (93100, 439592),
         (92960, 439590), (92800, 439592), (92500, 439552), (92000, 439452), (91760, 439450), (91660, 439385), (91549, 439308), (91473, 439263), (91360, 439200),
         (90630, 438768), (90520, 438790), (90400, 438832), (90260, 438785), (89900, 438455), (89420, 438040), (89350, 437960), (89400, 437820), (89620, 437520),
         (89720, 437380), (90030, 437070), (90110, 436880), (90440, 436160), (90490, 436095), (90570, 435985), (90940, 435930), (91060, 435985),
         (91250, 436020), (91390, 435970)]
LIJN = LineString(ROUTE)

# kaart met de afstand tot de oever (LakeData, voorbij x = -1200)
X0, Z0, X1, Z1 = -6000.0, -1200.0, -1190.0, 3300.0       # spel
CEL = 2.5
VAK = 250.0              # m, zo groot is een stuk dat het spel in een keer laadt
BREED = 190.0            # m vanaf het hart van de route: hier ligt echte grond met huizen

# waterpeil (m NAP) op punten langs de route: plas, Boezem/Rotte/Noorderkanaal tot de Bergsluis, daarna de Schie
PEIL_PLAS, PEIL_ROTTE, PEIL_SCHIE = -2.4, -1.0, -0.4


def spel(p):
    return plek.naar_spel(*p)


ROUTE_SPEL = LineString([spel(p) for p in ROUTE])


VAK_X = 50.0             # de vakken beginnen precies op de rand van de kaart van de plas (x = -1200)


def vak_van(x, z):
    return int((x - VAK_X) // VAK), int(z // VAK)


def hoek(i, j):
    return i * VAK + VAK_X, j * VAK


def vakken():
    """[(i, j)] van alle vakken die de route raakt (zie hoek), alleen voorbij de kaart van de plas."""
    zone = ROUTE_SPEL.buffer(BREED)
    uit = []
    for i in range(int(X0 // VAK), -5):
        for j in range(int(Z0 // VAK) - 1, int(Z1 // VAK) + 1):
            x, z = hoek(i, j)
            if box(x, z, x + VAK, z + VAK).intersects(zone):
                uit.append((i, j))
    return uit
