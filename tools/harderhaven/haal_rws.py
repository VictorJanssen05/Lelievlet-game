"""Haalt de betonning (Rijkswaterstaat) en het wijdere water (TOP10NL, Kadaster) op bij PDOK, naar de cache van de kaart.
    PLEK=harderhaven python tools/harderhaven/haal_rws.py
"""
import json, os, sys, urllib.parse, urllib.request

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'omgeving'))
import plek

RD = 'http://www.opengis.net/def/crs/EPSG/0/28992'
LAGEN = [('rws/vaarwegmarkeringen-nederland', 'vaarweg_markeringen_drijvend_rd', 4000), ('rws/vaarwegmarkeringen-nederland', 'vaarweg_markeringen_vast_rd', 4000),
         ('brt/top10nl', 'waterdeel_vlak', 9000), ('brt/top10nl', 'wegdeel_hartlijn', 1200)]


def haal(url):
    for keer in range(4):
        try:
            return json.load(urllib.request.urlopen(url, timeout=60))
        except OSError as e:
            fout = e
    raise fout


def main():
    os.makedirs(os.path.join(plek.CACHE, 'rws'), exist_ok=True)
    for dienst, laag, half in LAGEN:
        u = 'https://api.pdok.nl/%s/ogc/v1/collections/%s/items?' % (dienst, laag) + urllib.parse.urlencode(
            {'f': 'json', 'limit': 1000, 'bbox': '%f,%f,%f,%f' % plek.rd_vak(half), 'bbox-crs': RD, 'crs': RD})
        uit = []
        while u:
            d = haal(u)
            uit += d['features']
            u = next((q['href'] for q in d.get('links', []) if q['rel'] == 'next'), None)
        json.dump(uit, open(os.path.join(plek.CACHE, 'rws', laag + '.json'), 'w'))
        print(laag, len(uit))


if __name__ == '__main__':
    main()
