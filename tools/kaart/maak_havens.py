"""Maakt data/havens.json: de jachthavens ten zuiden van Maasgroep 18 (Aeolus/WSVR, de kade langs de vaargeul, RZV).

Hoofdsteigers: OpenStreetMap (bron/osm_water.json.gz, ODbL). Vingersteigers en ligplaatsen: met de hand afgelezen van
de open luchtfoto van PDOK ("Actueel_orthoHR", CC BY 4.0). Elke haven is afgelezen in een eigen strook: een basislijn
(meestal een steiger) met s = meter langs de lijn en d = meter dwars (+ = rechts van de lijn, dus meestal zuid).

    python tools/kaart/maak_havens.py       # nodig: numpy shapely pyproj
"""
import json, math, os, random
from osm import lees_osm, _pts, HIER

rnd = random.Random(18)
WIT, CREME, BLAUW, MARINE, GROEN, HOUT, ROOD, ZWART = (
    '#eeeeea', '#e6dcc4', '#2f6fb5', '#1c2f52', '#2f6b52', '#8a5a2c', '#8c2a24', '#23262b')
GRIJS, BEIGE, DZWART, DBLAUW, DROOD, DGROEN = '#a9adb0', '#b8a88c', '#2b2f36', '#2b5fae', '#93302c', '#2f6257'
BREED = {'m': 0.345, 's': 0.33, 'v': 0.30, 'o': 0.36, 'd': 0.33}     # breedte / lengte per soort (zie HavenBoten)

steigers, palen, boten, kades = [], [], [], []


class Strook:
    def __init__(self, x0, z0, x1, z1):
        self.o = (x0, z0)
        self.len = math.hypot(x1 - x0, z1 - z0)
        self.e = ((x1 - x0) / self.len, (z1 - z0) / self.len)

    def p(self, s, d):
        ex, ez = self.e
        return self.o[0] + ex * s - ez * d, self.o[1] + ez * s + ex * d

    def steiger(self, s0, d0, s1, d1, breed):
        a, b = self.p(s0, d0), self.p(s1, d1)
        steigers.append([*a, *b, breed])

    def vingers(self, lijst, lang, breed=0.5, van=0.0):
        """Vingersteigers dwars op de basislijn; lang < 0 = aan de linkerkant. Aan het eind staat een meerpaal."""
        for s in lijst:
            self.steiger(s, van, s, van + lang, breed)
            palen.append(self.p(s, van + lang + math.copysign(0.5, lang)))

    def boot(self, soort, s, d, lengte, romp=WIT, doek=None, langs=False, wal=0, hoek=0.0):
        """langs = evenwijdig aan de basislijn, anders er dwars op. wal: 1 = op bokken aan land, 2 = op een vlonder."""
        ex, ez = self.e
        r = (ex, ez) if langs else (-ez, ex)
        if rnd.random() < 0.5:
            r = (-r[0], -r[1])
        c, q = math.cos(hoek), math.sin(hoek)
        r = (r[0] * c - r[1] * q, r[0] * q + r[1] * c)
        x, z = self.p(s, d)
        doek = doek or rnd.choice([GRIJS, BEIGE, DZWART, DBLAUW, WIT, GRIJS])
        boten.append([soort, x, z, -math.atan2(r[1], r[0]), lengte, romp, doek, wal])


# ------------------------------------------------------------------ hoofdsteigers uit OpenStreetMap
BREEDTE = {451450909: 1.7, 451450912: 1.7, 451450915: 1.8, 451450916: 1.6, 451450918: 2.0, 451450917: 2.4, 451450920: 2.0,
           451450921: 1.6, 451450922: 1.6, 965888753: 1.7, 572903085: 1.1, 572903092: 2.0}
OVERSLAAN = {451450910, 451450911,           # Stella Maris en Maasgroep 18: staan in MaasgroepSite
             676802258, 1122251318, 1122251319}      # vlakken, hieronder als brede vlonder
for e in lees_osm('osm_water.json.gz'):
    t = e.get('tags', {})
    if t.get('man_made') != 'pier' or 'geometry' not in e or e['id'] in OVERSLAAN or 'canoe' in t:
        continue
    p = _pts(e['geometry'])
    mx, mz = sum(q[0] for q in p) / len(p), sum(q[1] for q in p) / len(p)
    if not (-800 < mx < -480 and -100 < mz < 340):
        continue
    # rechte stukken samenvoegen: OSM heeft soms om de 3 m een punt
    uit = [p[0]]
    for i in range(1, len(p) - 1):
        a, b, c = uit[-1], p[i], p[i + 1]
        kr = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(kr) / max(math.hypot(c[0] - a[0], c[1] - a[1]), 1e-6) > 0.5:
            uit.append(b)
    uit.append(p[-1])
    for a, b in zip(uit, uit[1:]):
        steigers.append([*a, *b, BREEDTE.get(e['id'], 1.1)])

# ------------------------------------------------------------------ 1. naast Maasgroep 18 (Aeolus)
A = Strook(-577.8, -33.4, -531.7, -13.4)
A.steiger(-4.8, 0.0, 0.0, 0.0, 1.7)            # tot aan de kade van MaasgroepSite
A.vingers([5.5, 11.2, 17.5, 24.0, 30.3, 36.4, 43.0], -10)
A.vingers([5.3, 10.4, 15.0, 20.2, 26.5, 32.4, 38.2, 43.7], 8.3)
for b in [('m', 7.0, -4.6, 7.2, WIT, GRIJS), ('s', 9.7, -4.9, 7.3, WIT, GRIJS), ('m', 12.8, -5.3, 8.0, WIT, DROOD),
          ('m', 15.7, -4.5, 6.8, WIT, DGROEN), ('s', 19.2, -5.7, 7.8, WIT, GRIJS), ('m', 22.2, -6.2, 9.7, WIT, DROOD),
          ('m', 25.6, -5.4, 8.2, WIT, DROOD), ('m', 28.7, -5.5, 8.2, WIT, WIT), ('m', 31.9, -5.4, 8.0, WIT, DBLAUW),
          ('d', 34.8, -6.2, 6.7, WIT, DGROEN), ('m', 41.3, -5.0, 7.5), ('m', 47.6, -5.0, 7.8, WIT, DZWART),
          ('o', 2.2, 3.0, 4.0, ZWART), ('o', 4.3, 3.4, 4.0), ('o', 6.5, 3.8, 5.0), ('m', 21.4, 5.1, 7.3, CREME, BEIGE),
          ('m', 27.8, 3.9, 6.0), ('s', 30.9, 4.7, 6.7), ('s', 34.0, 4.7, 7.0, WIT, DBLAUW), ('s', 41.9, 4.9, 8.2)]:
    A.boot(*b)

# ------------------------------------------------------------------ 2.
B = Strook(-592.8, -8.2, -537.2, 16.6)
B.vingers([4.7, 10.4, 17.2, 24.0, 30.8, 37.4, 44.5, 51.2], -9.5)
B.vingers([7.0, 13.1, 19.2, 25.0, 31.4, 37.6, 44.4, 51.7], 9)
for b in [('m', 2.0, -5.6, 8.7), ('m', 22.5, -5.0, 7.7, HOUT, DROOD), ('m', 28.9, -5.9, 9.5), ('m', 33.0, -5.6, 9.2),
          ('s', 36.0, -4.7, 6.5), ('m', 39.3, -5.4, 8.0, WIT, DBLAUW), ('m', 42.7, -5.8, 9.3), ('m', 49.3, -5.7, 8.5, WIT, DZWART),
          ('m', 53.0, -6.3, 10.3, MARINE, GRIJS), ('m', 56.8, -6.1, 10.0, WIT, BEIGE), ('m', 1.9, 5.6, 8.5, WIT, DZWART),
          ('d', 5.0, 5.1, 7.6, MARINE, DBLAUW), ('d', 8.3, 5.5, 7.0, WIT, DBLAUW), ('s', 11.6, 5.3, 7.5), ('s', 14.6, 4.9, 7.0),
          ('m', 26.5, 5.2, 7.7, CREME, BEIGE), ('m', 29.6, 5.4, 8.2, GROEN, DGROEN), ('m', 32.8, 4.0, 6.0, CREME),
          ('d', 46.1, 5.3, 9.3, WIT, DBLAUW), ('m', 53.9, 5.7, 9.6, CREME, BEIGE)]:
    B.boot(*b)

# ------------------------------------------------------------------ 3.
C = Strook(-606.2, 18.8, -534.3, 50.2)
C.vingers([26.9, 33.7, 41.0, 47.7, 54.7, 61.7, 68.7], -9.5)
C.vingers([12.0, 20.0, 27.0, 33.7, 40.8, 47.6, 54.6, 61.7, 69.0], 10)
for b in [('o', 11.2, -3.3, 4.8, WIT, DZWART), ('v', 14.3, -4.5, 6.8), ('s', 28.6, -4.9, 7.5), ('s', 42.9, -5.3, 7.5, HOUT, DBLAUW),
          ('m', 49.4, -5.5, 8.0), ('m', 53.2, -5.0, 7.0, WIT, DBLAUW), ('d', 56.6, -5.2, 7.2, WIT, '#c98a62'),
          ('m', 63.7, -5.5, 8.3), ('m', 67.1, -5.5, 8.3), ('m', 70.6, -5.5, 8.3, WIT, DROOD), ('m', 74.6, -5.6, 8.6),
          ('m', 9.4, 6.4, 9.3), ('m', 14.6, 6.9, 10.5), ('m', 18.0, 5.9, 8.0), ('s', 22.0, 6.0, 8.3), ('m', 24.9, 6.1, 8.6, WIT, DBLAUW),
          ('m', 28.9, 6.1, 8.8), ('m', 35.5, 5.9, 8.7, WIT, DROOD), ('m', 39.0, 5.5, 7.5), ('m', 43.1, 6.6, 10.3), ('m', 49.5, 6.1, 9.2),
          ('s', 52.7, 6.1, 9.0), ('s', 56.5, 6.1, 9.0), ('s', 59.8, 5.9, 8.5), ('m', 63.7, 6.1, 9.0)]:
    C.boot(*b)

# ------------------------------------------------------------------ 4. vooral zeilboten
D = Strook(-618.6, 46.3, -544.1, 79.0)
D.vingers([13.9, 19.3, 24.8, 30.4, 37.2, 43.9, 50.9, 57.9, 64.8, 72.3], -5.8)
D.vingers([5.3, 10.4, 15.0, 20.7, 26.1, 31.8, 38.2, 44.7, 51.6, 58.6], 5.8)
D.vingers([66.0], 10, 1.0)
for b in [('s', 15.4, -4.3, 6.6, WIT, DBLAUW), ('o', 28.2, -4.0, 5.8), ('s', 32.2, -4.6, 7.0), ('s', 59.8, -5.2, 7.7), ('s', 70.6, -4.9, 7.2),
          ('d', 4.0, 4.1, 5.2), ('s', 7.0, 4.2, 5.7), ('d', 13.4, 3.9, 4.8), ('o', 19.0, 4.2, 5.7, WIT, DZWART), ('o', 33.5, 4.3, 5.8, WIT, DZWART),
          ('v', 36.2, 5.0, 6.8, WIT, DROOD), ('s', 42.6, 5.6, 8.4), ('s', 46.5, 5.5, 8.2), ('s', 49.8, 5.3, 8.0)]:
    D.boot(*b)

# ------------------------------------------------------------------ 5. landtong met het clubhuis: boxen aan de zuidkant, boten op de kant
E = Strook(-632.0, 96.0, -556.0, 130.0)
E.vingers([16.0, 21.2, 26.6, 31.8, 37.0, 42.3, 50.5, 56.7, 63.0, 68.2], 7.5, van=6.3)
for b in [('s', 14.1, 10.7, 6.8), ('d', 17.6, 10.3, 6.3, WIT, DZWART), ('s', 24.6, 10.5, 6.5), ('d', 28.1, 10.3, 6.3, WIT, WIT), ('v', 30.3, 10.4, 6.6),
          ('v', 35.4, 10.4, 6.6), ('d', 38.4, 10.3, 6.4, WIT, WIT), ('s', 40.9, 11.6, 7.8), ('s', 52.0, 11.5, 7.2), ('v', 55.1, 10.6, 7.0),
          ('d', 58.4, 11.0, 7.4, WIT, GRIJS), ('v', 61.2, 10.4, 6.6), ('v', 64.4, 11.0, 6.6), ('v', 66.8, 11.0, 6.6), ('s', 71.0, 10.8, 7.4)]:
    E.boot(*b)
for b in [('m', 30.4, -1.0, 9.5, WIT, DZWART), ('d', 40.8, -1.2, 7.0, WIT, WIT), ('m', 50.4, -1.4, 9.6, ROOD, DROOD), ('d', 20.2, 2.7, 9.0, WIT, WIT),
          ('d', 31.3, 2.4, 9.6, WIT, DBLAUW), ('d', 42.3, 2.3, 9.2, WIT, WIT), ('d', 50.6, 2.6, 5.8, WIT, DBLAUW)]:
    E.boot(*b, langs=True, wal=1)
# winterstalling op het erf van de haven (luchtfoto 94384,438798..94544,438918: 7,57 px per meter)
Y = Strook(-660.0, 20.0, -659.0, 20.0)
for px, py, hoek in [(170, 113, 20), (158, 135, 22), (150, 163, 24), (141, 186, 20), (127, 203, 22), (133, 230, 20), (125, 252, 24), (115, 278, 24),
                     (228, 122, 112), (252, 130, 112), (220, 180, 112), (244, 177, 115)]:
    Y.boot(rnd.choice('ddov'), px / 7.57, py / 7.57, rnd.uniform(4.6, 6.0), langs=True, wal=1, hoek=math.radians(hoek))

# ------------------------------------------------------------------ 6. grote steiger zuid van de landtong
F = Strook(-645.6, 131.9, -572.9, 164.8)
F.vingers([9.2, 16.7, 24.0, 31.3, 37.8, 43.8, 50.3, 57.0, 63.4, 70.8], -9.5)
F.vingers([8.6, 16.3, 24.2, 32.2, 40.0, 47.8, 53.3, 61.3, 70.0], 7.3)
for b in [('m', 6.6, -7.0, 11.2), ('m', 14.7, -5.3, 8.0, WIT, WIT), ('s', 18.7, -6.0, 8.0), ('s', 33.1, -5.9, 8.0), ('v', 35.7, -5.2, 7.8),
          ('s', 39.7, -5.9, 7.8), ('s', 51.8, -5.5, 7.8), ('m', 61.2, -6.0, 7.5), ('m', 65.3, -6.0, 8.0), ('m', 3.4, 6.7, 10.0), ('m', 13.6, 7.3, 11.0),
          ('m', 18.8, 6.8, 10.0), ('s', 34.6, 6.1, 9.2, WIT, DROOD), ('m', 42.6, 7.3, 11.2), ('m', 50.5, 7.1, 11.0), ('m', 58.7, 7.6, 12.0, GROEN, GRIJS),
          ('m', 67.2, 7.5, 11.6), ('m', 72.6, 7.2, 11.0)]:
    F.boot(*b)

# ------------------------------------------------------------------ 7. kade langs de vaargeul naar de sluis (Kralingse Plaslaan)
G = Strook(-765.8, 186.5, -656.0, 243.8)
for b in [('o', 4.3, -20.4, 5.2, WIT, DZWART), ('o', 3.0, -13.0, 4.4, HOUT), ('m', 54.6, -26.5, 7.6), ('d', 53.7, -15.4, 6.5, WIT, DZWART), ('o', 53.8, -7.1, 5.6),
          ('o', 31.0, -29.8, 4.6), ('o', 66.7, -18.7, 5.0, CREME), ('d', 69.1, -19.2, 4.8), ('o', 71.4, -18.9, 5.2), ('o', 73.7, -19.4, 4.8, HOUT),
          ('m', 101.8, -32.7, 8.3), ('m', 105.8, -32.9, 8.5), ('s', 109.9, -32.6, 7.8), ('m', 123.0, -33.0, 8.8), ('m', 122.4, -20.3, 9.8), ('m', 121.4, -6.8, 10.2)]:
    G.boot(*b)
for b in [('m', 17.9, -35.6, 10.5, '#4f9a70', DGROEN), ('o', 13.0, -23.3, 6.6), ('o', 13.5, -17.2, 5.8, CREME, BEIGE), ('m', 12.7, -8.4, 7.2), ('o', 13.1, -2.4, 5.4),
          ('o', 22.2, -23.3, 5.0), ('o', 22.2, -17.0, 5.0), ('d', 22.4, -11.2, 5.5, WIT, WIT), ('o', 36.6, -25.5, 4.7), ('d', 36.9, -17.8, 5.0, ZWART, DZWART),
          ('o', 37.0, -11.0, 5.2, ZWART), ('s', 37.3, -5.8, 6.3), ('o', 48.2, -30.0, 4.4, ZWART), ('o', 49.0, -27.2, 3.6, ROOD), ('o', 48.6, -22.3, 4.6),
          ('d', 48.5, -17.7, 4.8), ('o', 48.9, -15.4, 4.2), ('m', 48.3, -12.8, 5.3), ('d', 48.6, -10.3, 4.6), ('o', 48.2, -5.6, 4.8), ('o', 48.5, -3.0, 4.4),
          ('m', 80.2, -29.2, 6.0), ('d', 80.1, -27.0, 5.5, WIT, DBLAUW), ('o', 79.4, -21.7, 4.6, HOUT), ('m', 80.1, -16.8, 6.0, CREME, BEIGE), ('o', 79.7, -14.1, 5.4),
          ('o', 79.2, -6.7, 4.8, MARINE), ('d', 62.6, -6.8, 4.0), ('o', 62.3, -2.6, 4.2, ZWART), ('o', 68.4, -8.2, 4.4, CREME), ('o', 68.0, -2.8, 4.0),
          ('m', 104.0, -24.9, 6.0), ('d', 104.0, -21.3, 5.8, WIT, WIT), ('o', 104.6, -18.0, 4.9, ZWART), ('o', 112.6, -16.9, 4.9, CREME), ('m', 104.4, -12.2, 5.3),
          ('d', 104.7, -6.7, 4.8, GROEN, DGROEN), ('o', 105.0, -2.5, 4.4), ('o', 111.6, -2.5, 4.0, ZWART)]:
    G.boot(*b, langs=True)
K = Strook(-812.0, 164.0, -752.0, 192.0)
K.vingers([25.4], -8.5, van=-18.8); K.vingers([31.7], -8.7, van=-19.2); K.vingers([38.1], -8.8, van=-20.0); K.vingers([44.5], -8.8, van=-20.6)
for b in [('d', 26.9, -23.6, 6.2, GROEN, DZWART), ('o', 29.9, -23.8, 5.8, HOUT), ('m', 33.6, -24.1, 6.6, HOUT, BEIGE), ('o', 46.2, -25.4, 7.4, GRIJS), ('o', 26.0, -5.5, 5.8)]:
    K.boot(*b)
for b in [('o', 24.6, -14.2, 5.2), ('o', 30.7, -14.6, 5.5), ('o', 38.3, -15.0, 6.4, CREME)]:
    K.boot(*b, langs=True)

# ------------------------------------------------------------------ 8. Rotterdamsche Zeilvereeniging (RZV)
R = Strook(-615.1, 268.2, -529.0, 328.0)
R.steiger(-0.3, -2.2, 47.5, -2.2, 4.6)          # vlonder met jollen
R.steiger(58.0, -1.9, 74.0, -1.9, 3.8)
R.vingers([17.6, 20.4, 25.6, 31.0, 36.5, 42.0], -2.4, 0.5, van=-20.0)
R.vingers([14.0, 19.0, 24.1, 29.2, 34.1, 39.2, 44.1], 2.4, 0.5, van=-20.0)
for b in [('d', 9.0, -25.0, 6.6, HOUT, BEIGE), ('o', 24.3, -25.6, 4.8), ('v', 32.0, -25.3, 6.2), ('v', 34.8, -25.2, 6.2), ('v', 40.4, -25.5, 6.6),
          ('d', 15.5, -15.0, 6.0, WIT, DBLAUW), ('v', 17.4, -15.0, 6.2), ('v', 27.6, -15.0, 6.3), ('v', 30.8, -14.8, 6.6), ('v', 35.5, -14.8, 6.6), ('v', 37.6, -15.3, 5.5)]:
    R.boot(*b)
for b in [('s', 53.0, -23.3, 6.2, WIT, DBLAUW), ('d', 52.6, -18.0, 6.2, WIT, WIT), ('v', 52.0, -15.2, 5.0), ('v', 52.6, -12.5, 6.0), ('v', 52.8, -9.5, 6.4),
          ('m', 69.6, -37.4, 8.2, CREME, BEIGE), ('v', 70.0, -19.9, 6.8, ZWART), ('s', 70.2, -16.8, 6.4), ('s', 70.2, -13.8, 6.4), ('v', 70.0, -10.9, 6.5),
          ('s', 80.8, -26.6, 7.0, WIT, DROOD), ('s', 80.6, -22.7, 6.5), ('v', 80.6, -16.4, 6.5), ('v', 80.4, -8.1, 6.0), ('v', 80.4, -5.6, 6.2),
          ('d', 97.2, -21.5, 6.4, WIT, DBLAUW), ('s', 97.2, -16.0, 6.4), ('d', 97.4, -10.7, 6.0, WIT, DBLAUW), ('o', 97.6, -7.9, 4.3, HOUT),
          ('v', 106.4, -21.2, 5.0), ('v', 107.0, -18.4, 6.0), ('v', 107.0, -15.8, 6.0), ('v', 107.0, -10.8, 6.0), ('v', 107.0, -5.0, 6.0)]:
    R.boot(*b, langs=True)
for i in range(24):
    R.boot('d', 3.6 + 1.78 * i, -2.3, 4.2, WIT, rnd.choice([WIT, GRIJS, WIT, BEIGE, DBLAUW]), wal=2)
for s in [61.0, 62.8, 64.6, 66.4, 68.2, 70.0, 71.8]:
    R.boot('d', s, -2.0, 4.0, WIT, rnd.choice([WIT, GRIJS, DBLAUW]), wal=2)
Z = Strook(-579.5, 237.7, -497.4, 297.2)
Z.vingers([70.3, 75.8, 81.7, 87.7, 94.2], 3.4)
for b in [('d', 73.4, 5.0, 6.3, WIT, DBLAUW), ('s', 79.6, 5.2, 6.4), ('s', 83.6, 5.4, 7.2), ('d', 85.9, 5.6, 7.6, WIT, GRIJS), ('s', 89.6, 6.0, 8.2), ('s', 92.4, 5.3, 7.2), ('s', 96.0, 5.5, 7.4)]:
    Z.boot(*b)

# ------------------------------------------------------------------ beschoeiing langs de kades (alleen beeld)
kades += [[-582.0, -26.5, -592.8, -8.2], [-592.8, -8.2, -606.2, 18.8], [-606.2, 18.8, -618.6, 46.3]]
for st, s0, s1, d in [(E, 6.0, 74.0, 6.2), (G, 9.0, 124.0, 0.2), (R, -0.5, 106.0, 0.2)]:
    kades.append([*st.p(s0, d), *st.p(s1, d)])


def r2(v):
    return round(v, 2) if isinstance(v, float) else v


woon = A.p(-1.6, 6.6)      # witte woonboot met groene randen van Aeolus, langs de kade
uit = {
    'woonboot': [r2(woon[0]), r2(woon[1]), r2(-math.atan2(A.e[0], -A.e[1])), 9.6, 4.0],
    'bron': 'Steigers: OpenStreetMap (ODbL). Vingersteigers en ligplaatsen: afgelezen van de luchtfoto van PDOK / Beeldmateriaal.nl (CC BY 4.0). Gemaakt door tools/kaart/maak_havens.py; niet met de hand bewerken.',
    'steigers': [[r2(float(v)) for v in s] for s in steigers],
    'palen': [[r2(v) for v in p] for p in palen],
    'boten': [[r2(v) for v in b] for b in boten],
    'breed': BREED,
    'kades': [[r2(v) for v in k] for k in kades],
}
pad = os.path.join(HIER, '..', '..', 'data', 'havens.json')
with open(pad, 'w', encoding='utf8') as f:
    f.write('{\n' + ',\n'.join('%s: %s' % (json.dumps(k), json.dumps(v, ensure_ascii=False, separators=(',', ':'))) for k, v in uit.items()) + '\n}\n')
print(len(steigers), 'steigerdelen,', len(boten), 'boten,', len(palen), 'palen')
