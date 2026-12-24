"""Beschoeiing langs de oever -> data/omgeving/wal.json: lijnen met het land aan de linkerkant.
Omgeving gebruikt ze om het land precies bij de planken te laten ophouden (de hoogtekaart is daar met 2 m te grof voor).

    python3 tools/omgeving/maak_wal.py <scheiding_lijn.json>      (lijst GeoJSON in RD van api.pdok.nl/lv/bgt/ogc/v1)
"""
import base64, json, os, sys
import numpy as np
from scipy import ndimage as nd
from shapely.geometry import LineString
import plek


def main():
    k = json.load(open(plek.KAART))
    n = k['n']
    sdf = np.frombuffer(base64.b64decode(k['sdf']), '<f4').reshape(n, n)
    af = lambda p: nd.map_coordinates(sdf, [(p[:, 1] + plek.GROND) * n / 2400 - 0.5, (p[:, 0] + plek.GROND) * n / 2400 - 0.5], order=1, mode='nearest')
    uit = []
    for f in json.load(open(sys.argv[1])):
        p = f['properties']
        if p.get('eind_registratie') or p.get('type') not in ('walbescherming', 'damwand', 'kademuur') or p.get('relatieve_hoogteligging', 0) != 0:
            continue
        g = f['geometry']
        for c in g['coordinates'] if g['type'] == 'MultiLineString' else [g['coordinates']]:
            q = LineString([plek.naar_spel(a[0], a[1]) for a in c]).simplify(0.12)
            if q.length < 2:
                continue
            v = np.array(q.coords)
            d = np.diff(v, axis=0)
            l = np.hypot(*d.T)
            m = (v[:-1] + v[1:]) / 2
            links = np.column_stack([d[:, 1], -d[:, 0]]) / l[:, None]      # links van de looprichting, met z naar het zuiden
            if np.abs(m).max() > 1190 or np.average(np.abs(af(m)), weights=l) > 2.2:
                continue
            verschil = np.average(af(m + links * 3) - af(m - links * 3), weights=l)
            if abs(verschil) < 2.5:      # water aan beide kanten, of juist nergens
                continue
            uit.append(np.round(v if verschil > 0 else v[::-1], 2).ravel().tolist())
    json.dump(dict(bron='BGT (CC0)', lijnen=uit), open(os.path.join(plek.UIT, 'wal.json'), 'w'), separators=(',', ':'))
    print(len(uit), 'lijnen,', round(sum(LineString(np.array(u).reshape(-1, 2)).length for u in uit)), 'm')


if __name__ == '__main__':
    main()
