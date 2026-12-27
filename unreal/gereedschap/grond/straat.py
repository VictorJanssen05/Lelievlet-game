"""Maakt Bron/straat.json: lantaarns, banken, prullenbakken, wegwijzers, stoplichten en fietsenrekken die je vanaf het water kunt zien.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/straat.py
Plekken: gemeentekaart (BGT, CC0) en OpenStreetMap (ODbL, noem "© OpenStreetMap-bijdragers"). Zichtbaar: vanaf een punt op de plas, op ooghoogte in
de boot, langs de hoogtekaart met bomen en huizen. Rij: [x, y, z, draai]; draai in graden, met de voorkant naar het dichtstbijzijnde pad.
"""
import json, os, sys, urllib.request
import xml.etree.ElementTree as ET
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import pyproj
import shapely
from scipy.spatial import cKDTree

import glb
import plek
import raster as R
from hoogte import Hoogte
from masker import _zand

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
VAKKEN = ('4.491,51.921,4.511,51.933', '4.511,51.921,4.531,51.933', '4.491,51.933,4.511,51.945', '4.511,51.933,4.531,51.945')
OOG = 2.0
# soort: (hoogte waarop je hem ziet in m, tot hoe ver van het water)
SOORTEN = {'lantaarn': (4.5, 400.0), 'bank': (0.9, 150.0), 'bak': (1.0, 150.0), 'wijzer': (2.2, 200.0), 'stoplicht': (3.0, 500.0), 'fietsen': (0.9, 150.0)}


def osm(vakken=VAKKEN, naam='osm%d.xml'):
    """[(tags, x, z)] van alle punten met een eigenschap; van een vlak of lijn het eerste punt."""
    uit, om = {}, pyproj.Transformer.from_crs(4326, 28992, always_xy=True)
    for nr, vak in enumerate(vakken, 1):
        pad = os.path.join(plek.CACHE, 'osm', naam % nr)
        if not os.path.exists(pad):
            os.makedirs(os.path.dirname(pad), exist_ok=True)
            v = urllib.request.Request('https://www.openstreetmap.org/api/0.6/map?bbox=' + vak, headers={'User-Agent': 'python-urllib'})
            with urllib.request.urlopen(v, timeout=120) as r, open(pad, 'wb') as f:
                f.write(r.read())
        wortel = ET.parse(pad).getroot()
        punt = {n.get('id'): (float(n.get('lon')), float(n.get('lat'))) for n in wortel.iter('node')}
        for e in list(wortel.iter('node')) + list(wortel.iter('way')):
            t = {q.get('k'): q.get('v') for q in e.iter('tag')}
            q = punt.get(e.get('id') if e.tag == 'node' else e.find('nd').get('ref')) if t else None
            if q:
                uit[e.tag, e.get('id')] = (t, *plek.naar_spel(*om.transform(*q)))
    return list(uit.values())


def bgt(naam, soort):
    v = [g for g, p in R.lees_bgt(naam) if p.get('plus_type') == soort]
    return shapely.get_coordinates(shapely.centroid(v)) if v else np.zeros((0, 2))


def zichtbaar(p, y, hoog, water, dsm, hoek=(-plek.GROND, -plek.GROND), per_m=2, peil=0.0):
    """Kijk vanaf de dichtstbijzijnde punten op het water of er niets tussen staat. hoek = noordwesthoek van dsm."""
    goed = np.zeros(len(p), bool)
    boom = cKDTree(water)
    for k in range(0, 72, 3):
        d, i = boom.query(p, k=[1 + k * k // 2])
        van = water[i[:, 0]]
        t = np.linspace(0.02, 0.96, 160)[:, None, None]
        q = van * (1 - t) + p * t
        c = np.clip(((q - hoek) * per_m).astype(int), 0, np.array(dsm.shape[::-1]) - 1)
        lijn = (peil + OOG) * (1 - t[..., 0]) + (y + hoog) * t[..., 0]
        goed |= (dsm[c[..., 1], c[..., 0]] < lijn).mean(0) > 0.985
    return goed


def main():
    H = Hoogte(shapely.box(-9999, -9999, -9998, -9998))
    g = np.arange(-1180, 1180, 12.0)
    w = np.stack(np.meshgrid(g, g), -1).reshape(-1, 2)
    water = w[H.sdf(w) < -6.0]
    dsm = np.nan_to_num(R.ahn('dsm_05m', plek.GROND), nan=-9.0) - plek.PEIL_NAP
    kaart = osm()
    al = {'bank': [q[1:] for q in kaart if q[0].get('amenity') == 'bench'], 'stoplicht': [q[1:] for q in kaart if q[0].get('highway') == 'traffic_signals'],
          'fietsen': [q[1:] for q in kaart if q[0].get('amenity') == 'bicycle_parking'], 'bak': [q[1:] for q in kaart if q[0].get('amenity') == 'waste_basket'],
          'lantaarn': bgt('paal', 'lichtmast'), 'wijzer': bgt('bord', 'wegwijzer')}
    al['bak'] = np.concatenate([bgt('bak', 'afvalbak'), np.array(al['bak']).reshape(-1, 2)])
    zand = shapely.union_all([shapely.make_valid(q) for n in ('onbegroeidterreindeel',) for q, p in R.lees_bgt(n, 0) if _zand(n, p)])
    haven = cKDTree(np.concatenate([v[:, [0, 2]] for n in ('haven_0', 'haven_1', 'haven_2', 'steigers') for _, v, _ in glb.lees(os.path.join(BRON, n + '.glb'))]))
    wegen = shapely.union_all([shapely.make_valid(q) for q, _ in R.lees_bgt('wegdeel', 0)])
    uit = {'bron': 'BGT (CC0), (c) OpenStreetMap-bijdragers (ODbL)'}
    for soort, (hoog, ver) in SOORTEN.items():
        p = np.array(al[soort], float).reshape(-1, 2)
        n0 = len(p)
        p = p[(np.abs(p) < plek.GROND - 5).all(1)]
        p = p[np.unique((p / 1.5).round(), axis=0, return_index=True)[1]]      # dezelfde plek op twee kaarten
        s = H.sdf(p)
        p = p[(s > 0.6) & (s < ver)]
        p = p[~shapely.contains_xy(zand, p[:, 0], p[:, 1]) & (haven.query(p)[0] > 1.5)]
        y = Hoogte.op(H.land, p)[0]
        ziet = zichtbaar(p, y, hoog, water, dsm)
        p, y = p[ziet], y[ziet]
        bij = shapely.get_coordinates(shapely.shortest_line(shapely.points(p), wegen if soort != 'lantaarn' else shapely.boundary(wegen))).reshape(-1, 2, 2)
        r = bij[:, 1] - bij[:, 0]
        draai = np.degrees(np.arctan2(-r[:, 1], r[:, 0]))
        uit[soort] = [[round(float(q), 2) for q in rij] for rij in np.column_stack([p[:, 0], y, p[:, 1], draai])]
        print(soort, n0, 'op de kaart,', len(p), 'te zien vanaf het water')
    with open(os.path.join(BRON, 'straat.json'), 'w') as f:
        json.dump(uit, f, separators=(',', ':'))


if __name__ == '__main__':
    main()
