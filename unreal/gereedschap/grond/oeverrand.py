"""Waar op de plas een houten rand langs het water hoort: lijnen voor beschoeiing.py en waterkant.py.

De gemeentekaart tekent de beschoeiing niet overal. Waar gras of beplanting tot aan het water loopt en niets getekend is, nemen we de waterlijn zelf (aangevuld).
Niet bij het strand, in het riet, bij steigers, kades en het terrein van Maasgroep 18.
"""
import functools, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import glb
import raster as R
from oever_ver import RIET, groeikaart
from soortkaart import BRON

LAND = ('begroeidterreindeel', 'onbegroeidterreindeel', 'wegdeel', 'ondersteunendwegdeel', 'ondersteunendwaterdeel')      # het eerste is groen
WAL = ('walbescherming', 'damwand')
STIL = ('muur', 'kademuur')            # daar staat al iets anders
KORT = 3.0                             # m: kortere stukken slaan we over
WEST = -830.0                          # m: verder naar het westen begint de vaarroute, met zijn eigen oever


def getekend():
    for g, p in R.lees_bgt('scheiding_lijn', 0):
        if p.get('type') in WAL:
            yield from (q for q in getattr(g, 'geoms', [g]) if q.geom_type == 'LineString')


def spelrand(H):
    """De waterlijn van het spel: daar houdt de grond op. Die ligt in het park tot 5 m naast de gemeentekaart. Lijnen op een rooster van 1 m."""
    s = H.s4[::2, ::2]
    p = np.arange(len(s)) + 0.25 - 1200.0      # midden van een vakje van H.s4
    a = [s[:-1, :-1], s[:-1, 1:], s[1:, 1:], s[1:, :-1]]
    hoek = [(0, 0), (1, 0), (1, 1), (0, 1)]
    z, x = np.mgrid[0:len(s) - 1, 0:len(s) - 1]
    kruis, punt = [], []
    for k in range(4):      # waar de lijn elke kant van een vakje snijdt
        m = (k + 1) % 4
        d = a[k] - a[m]
        f = np.clip(a[k] / np.where(d == 0, 1.0, d), 0, 1)
        kruis.append((a[k] < 0) != (a[m] < 0))
        punt.append(np.stack([p[x] + hoek[k][0] + f * (hoek[m][0] - hoek[k][0]), p[z] + hoek[k][1] + f * (hoek[m][1] - hoek[k][1])], -1))
    kruis, punt = np.stack(kruis, -1), np.stack(punt, -2)
    vak = np.nonzero(kruis.sum(-1) == 2)
    q = punt[vak][kruis[vak]].reshape(-1, 2, 2).round(3)
    return shapely.line_merge(shapely.union_all(shapely.linestrings(q)))


@functools.lru_cache
def groen_dichtbij():
    """Op 2 vakjes per m: is het dichtstbijzijnde stuk land op de gemeentekaart begroeid? Strand, erf, weg en rietoever niet."""
    af = []
    for n in LAND:
        beeld = Image.new('L', (4800, 4800))
        R.teken(beeld, [g for g, _ in R.lees_bgt(n, 0)], 1, 1200, 2)
        af.append(nd.distance_transform_edt(np.asarray(beeld) == 0) / 2)
    return (af[0] < 7.0) & (af[0] <= np.min(af[1:], 0))


def bij_groen(v):
    i = np.clip(((v + 1200) * 2).astype(int), 0, 4799)
    return groen_dichtbij()[i[:, 1], i[:, 0]]


def goede_stukken(H, lijn, riet, steiger):
    for q in getattr(lijn, 'geoms', [lijn]):
        if q.geom_type != 'LineString' or q.length < KORT:
            continue
        v = shapely.get_coordinates(shapely.line_interpolate_point(q, np.arange(0, q.length, 0.25)))[:, :2]
        goed = bij_groen(v) & (np.abs(H.sdf(v)) < 2.2) & (np.abs(v).max(1) < 1185) & (v[:, 0] > WEST) & (riet.query(v)[0] > 3.0) & (steiger.query(v)[0] > 1.5)
        for deel in np.split(np.arange(len(v)), np.nonzero(np.diff(goed))[0] + 1):
            if goed[deel[0]] and len(deel) * 0.25 > KORT:
                yield shapely.simplify(shapely.LineString(v[deel]), 0.04)


def aangevuld(H):
    """Stukken oever zonder getekende beschoeiing, met groen erachter: eerst de waterlijn van de gemeentekaart, waar die niet klopt met het spel de spelrand."""
    lijnen = list(getekend())
    muren = [g for g, p in R.lees_bgt('scheiding_lijn', 0) if p.get('type') in STIL] + [g for n in ('overbruggingsdeel', 'kunstwerkdeel_vlak') for g, _ in R.lees_bgt(n, 0)]
    water = shapely.union_all([shapely.make_valid(g) for g, _ in R.lees_bgt('waterdeel', 0)]).buffer(0.05).buffer(-0.05)
    riet = cKDTree(np.argwhere(groeikaart('')[0] == RIET)[:, ::-1] - 1200)
    steiger = np.concatenate([v for n in ('haven_0', 'haven_1', 'steigers') for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))])
    steiger = cKDTree(np.unique(steiger[(steiger[:, 1] > -0.5) & (steiger[:, 1] < 1.6)][:, [0, 2]].round(0), axis=0))
    rand = spelrand(H)
    bezet = shapely.union_all([q.buffer(1.5) for q in lijnen + muren])
    kaart = list(goede_stukken(H, shapely.line_merge(shapely.boundary(water).intersection(shapely.box(WEST, -1190, 1190, 1190)).difference(bezet)), riet, steiger))
    yield from kaart
    klaar = shapely.union_all([q.buffer(2.6) for q in lijnen + kaart] + [q.buffer(1.5) for q in muren])
    yield from goede_stukken(H, shapely.line_merge(rand.difference(klaar)), riet, steiger)


def randlijnen(H):
    yield from getekend()
    yield from aangevuld(H)
