"""De damwanden, kademuren en beschoeiing van Harderhaven, en de strook water ervoor die op onze kaart ten onrechte land is.

    PLEK=harderhaven OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/wal_harderhaven.py      (alleen opnieuw als de gemeentekaart verandert)
Maakt Bron/harderhaven/wal.json: [[soort, [[x, z], ...]], ...], uit de gemeentekaart (BGT, laag scheiding_lijn).
Voor de muren ligt op de kaart een strook "planten" van ongeveer 3 m, die in het spel onder water staat. Daar groeiden wilgen in het water, voor de muur.
soortkaart.py maakt er met voor_de_wal() en ondiep() weer water van.
"""
import json, os, sys
HIER = os.path.dirname(os.path.abspath(__file__))
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

PAD = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron', 'harderhaven', 'wal.json')
GROEN = os.path.join(os.path.dirname(PAD), 'groenhoogte.png')      # groen_harderhaven.py
SOORTEN = ('damwand', 'walbescherming', 'kademuur')
BREED = 4.0          # m: zo breed is de strook hooguit
OEVER, DIEP = 6.0, -0.12      # m van het vaarwater, en hoe diep de grond er minstens onder water ligt
WIJK, TUIN_VER = (-480.0, 120.0, 740.0, 1190.0), 25.0      # x van, x tot, z van, z tot van de woonwijk aan het water; en m van het water
GLOOIING = 18.0       # m van het water: tot hier noemt de kaart de oever soms "plein", ook waar hij begroeid is
DUIN = (-520.0, -290.0, 170.0, 420.0)      # x van, x tot, z van, z tot: op de kaart zand, op de luchtfoto droog gras en struiken
STAP = 0.25          # m tussen de punten op een lijn


def lijnen(soorten=SOORTEN):
    with open(PAD, encoding='utf-8') as f:
        return [np.array(p) for s, p in json.load(f) if s in soorten]


def op_afstand(v, stap):
    """Punten om de stap m langs een lijn (n, 2), met begin en eind erbij."""
    l = np.r_[0, np.cumsum(np.hypot(*np.diff(v, axis=0).T))]
    waar = np.append(np.arange(0, l[-1], stap), l[-1])
    return np.column_stack([np.interp(waar, l, v[:, k]) for k in (0, 1)])


def voor_de_wal(nat, x0, z0):
    """nat: 2 vakjes per m, waar het vaarwater is. Geeft de vakjes tussen het vaarwater en een muur: die liggen dichter bij het water dan de muur zelf."""
    p = np.concatenate([op_afstand(v, STAP) for v in lijnen()])
    ver = nd.distance_transform_edt(~nat) / 2
    n, m = nat.shape
    i, j = (np.clip(((p[:, k] - o) * 2).astype(int), 0, g - 1) for k, o, g in ((0, x0, m), (1, z0, n)))
    muur = ver[j, i]
    goed = muur < BREED      # muren verder van het water horen bij een sloot
    dicht = np.argwhere(~nat & (ver < BREED))
    af, wie = cKDTree(p[goed]).query(np.column_stack([dicht[:, 1] * 0.5 + 0.25 + x0, dicht[:, 0] * 0.5 + 0.25 + z0]), distance_upper_bound=BREED)
    erin = np.isfinite(af)
    dicht, wie = dicht[erin], wie[erin]
    dicht = dicht[ver[dicht[:, 0], dicht[:, 1]] < muur[goed][wie] - 0.2]
    uit = np.zeros(nat.shape, bool)
    uit[dicht[:, 0], dicht[:, 1]] = True
    return uit


def ondiep(nat, g):
    """Ook langs een oever zonder muur ligt een strook planten die onder water staat: daar telt de hoogte van de grond."""
    ver = nd.distance_transform_edt(~nat) / 2
    j, i = np.nonzero(~nat & (ver < OEVER))
    y = nd.map_coordinates(g.hoogte, [(j * 0.5 + 0.25) / 2, (i * 0.5 + 0.25) / 2], order=1)
    muur = cKDTree(np.concatenate([op_afstand(v, STAP) for v in lijnen()]))      # vlak bij een muur is de hoogte (om de 2 m) te grof: dat doet voor_de_wal
    laag = (y < DIEP) & (muur.query(np.column_stack([i * 0.5 + 0.25 + g.x0, j * 0.5 + 0.25 + g.z0]))[0] > 3.0)
    uit = nat.copy()
    uit[j[laag], i[laag]] = True
    nr, _ = nd.label(uit)      # alleen wat aan het vaarwater vastzit
    return np.isin(nr, np.unique(nr[nat])) & ~nat


def tuinen(g, nr):
    """De kaart noemt een hele achtertuin "erf": dan lag er tegel tot aan het water. Waar de luchtfoto groenig is, wordt het gazon, met de kleur van echt gras."""
    c = g.kleur.astype(int)
    groen = nd.median_filter(2 * c[..., 1] - c[..., 0] - c[..., 2], 3) > 12
    z, x = np.mgrid[0:g.water.shape[0], 0:g.water.shape[1]]
    x, z = x + g.x0, z + g.z0
    wijk = (x > WIJK[0]) & (x < WIJK[1]) & (z > WIJK[2]) & (z < WIJK[3]) & (g.water > 0) & (g.water < TUIN_VER) & groen
    tuin = wijk.repeat(2, 0).repeat(2, 1) & (g.soort == nr['erf'])
    g.soort = np.where(tuin, nr['gras'], g.soort).astype(np.uint8)
    dun = tuin[::2, ::2]
    gras = np.median(g.kleur[(g.soort[::2, ::2] == nr['gras']) & ~dun & (g.water > 0) & (g.water < 60)], 0)
    g.kleur = g.kleur.copy()
    g.kleur[dun] = (0.3 * g.kleur[dun] + 0.7 * gras).astype(np.uint8)


def begroeid(g, nr):
    """De glooiing van dijken en eilanden heet op de kaart "plein" en was een kale steenvlakte. Waar iets groeit wordt het planten, en op de dijken gras; vlak aan het
    water blijft de rand van stortsteen liggen waar niets groeit."""
    if not os.path.exists(GROEN):
        return
    hoog = nd.maximum_filter(np.asarray(Image.open(GROEN)), 5).repeat(2, 0).repeat(2, 1)
    water = g.water.repeat(2, 0).repeat(2, 1)
    glooiing = (g.soort == nr['plein']) & (water > 0) & (water < GLOOIING)
    x, z = (np.arange(g.soort.shape[1]) / 2 + g.x0)[None, :], (np.arange(g.soort.shape[0]) / 2 + g.z0)[:, None]
    duin = (g.soort == nr['zand']) & (x > DUIN[0]) & (x < DUIN[1]) & (z > DUIN[2]) & (z < DUIN[3])
    anders = (glooiing & ((hoog > 7) | (water > 2.5))) | duin
    g.soort = np.where(anders, np.where(hoog > 7, nr['planten'], nr['gras']), g.soort).astype(np.uint8)
    dun = anders[::2, ::2]
    gras = np.median(g.kleur[(g.soort[::2, ::2] == nr['gras']) & ~dun & (g.water > 0) & (g.water < 60)], 0)
    g.kleur = g.kleur.copy()
    g.kleur[dun] = (0.4 * g.kleur[dun] + 0.6 * gras).astype(np.uint8)


def main():
    sys.path.insert(0, os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving'))
    import haal
    import raster as R
    import shapely
    haal.bgt_laag('scheiding_lijn')
    uit = [[p['type'], shapely.get_coordinates(q)[:, :2].round(2).tolist()] for g, p in R.lees_bgt('scheiding_lijn', 0) if p.get('type') in SOORTEN
           for q in getattr(g, 'geoms', [g]) if q.length > 0.5]
    with open(PAD, 'w', encoding='utf-8') as f:
        json.dump(uit, f, separators=(',', ':'))
    print(len(uit), 'lijnen,', round(sum(shapely.LineString(p).length for _, p in uit)), 'm')


if __name__ == '__main__':
    main()
