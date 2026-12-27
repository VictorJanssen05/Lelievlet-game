"""Waar de steigers liggen: het terrein van Maasgroep 18, de jachthavens, de zeilschool en de gemeentekaart (BGT). Alles in spelassen, m."""
import json, math, os, struct, zlib
import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
DATA = os.path.join(HIER, '..', '..', '..', 'data')
BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
DEK, DEK_BGT = 0.69, 0.55      # bovenkant van het dek boven het water

# [a, d, a, d, breedte], net als _layout in scripts/world/maasgroep_site.gd en harderhaven_site.gd. main() kijkt na of ze nog kloppen.
MAASGROEP = [[-12.3, -0.2, -12.3, 33.5, 1.8], [-13.2, 33.5, -3.4, 33.5, 1.8], *[[-12.3, d, -7.4, d, 0.7] for d in (8.5, 13.2, 18.0, 22.7, 27.4)],
             [12.0, -0.2, 12.0, 37.5, 1.8], [12.9, 37.5, 5.5, 37.5, 1.8]]
ZEILSCHOOL = [[0.0, -1.0, 0.0, 43.6, 1.8], [0.9, 43.4, -7.2, 43.4, 1.6], [43.1, -1.6, 44.1, 19.8, 1.1], [43.5, 17.0, 40.2, 17.0, 2.8],
              [71.0, -1.6, 71.6, 36.7, 1.8], [72.4, 36.4, 65.0, 36.4, 1.5], [-9.0, -8.2, -9.0, -1.0, 2.0]]
ZEILSCHOOL_PALEN = [[1.03, 1.6], [1.03, 15.7], [1.03, 29.8], [1.03, 44.1], [-7.33, 44.1], [43.97, 5.0], [44.78, 19.7], [40.07, 18.5],
                    [72.05, 5.0], [72.66, 37.1], [64.87, 37.1], [70.2, 19.0]]


class Steiger:
    """Een recht stuk: hartlijn a-b over het hele dek, breedte en hoogte. soort: groep, haven of school."""

    def __init__(self, a, b, breed, hoog, soort, oud):
        self.a, self.b, self.breed, self.hoog, self.soort, self.oud = np.array(a, float), np.array(b, float), breed, hoog, soort, oud

    @property
    def lang(self):
        return math.dist(self.a, self.b)

    def capsule(self):
        """Waar je tegenaan vaart. De ronde kop valt binnen het dek; bij de jachthavens loopt het dek een halve breedte door."""
        e = (self.b - self.a) / self.lang * self.breed / 2
        return [*(self.a + e), *(self.b - e), self.breed / 2]


class Terrein:
    """Assen van een haventerrein: a langs de oever, d het water op."""

    def __init__(self, o, u):
        self.o, self.u = np.array(o, float), np.array(u, float) / np.hypot(*u)
        self.v = np.array([-self.u[1], self.u[0]])

    def punt(self, a, d):
        return self.o + self.v * a + self.u * d

    def steigers(self, rijen, soort):
        uit = []
        for a0, d0, a1, d1, b in rijen:
            s = Steiger(self.punt(a0, d0), self.punt(a1, d1), b, DEK, soort, None)
            s.oud = s.capsule()
            uit.append(s)
        return uit


def _json(*pad):
    with open(os.path.join(DATA, *pad), encoding='utf-8') as f:
        return json.load(f)


def terrein(gebied):
    if gebied:
        return Terrein((-362.0, -430.0), (0.55, 0.835))
    return Terrein((-566.60015, -68.40055), (0.910627, 0.413229))      # LakeData.start_point in Godot


def eigen(gebied):
    """De steigers die het spel zelf bouwt, elke groep apart: [[Steiger]]."""
    t = terrein(gebied)
    if gebied:
        return [t.steigers(ZEILSCHOOL, 'school')]
    haven = []
    for x0, z0, x1, z1, b in _json('havens.json')['steigers']:
        e = np.array([x1 - x0, z1 - z0]) / math.dist((x0, z0), (x1, z1)) * min(b / 2, 0.6)
        haven.append(Steiger((x0 - e[0], z0 - e[1]), (x1 + e[0], z1 + e[1]), b, DEK, 'haven', [x0, z0, x1, z1, b / 2]))
    return [t.steigers(MAASGROEP, 'groep'), haven]


def losse_palen(gebied):
    """Meerpalen van de jachthavens en de palen langs de steigers van de zeilschool."""
    if gebied:
        t = terrein(gebied)
        return [t.punt(*p) for p in ZEILSCHOOL_PALEN]
    return [np.array(p) for p in _json('havens.json')['palen']]


def bgt(gebied):
    """De steigers uit de gemeentekaart: [(omtrek, alle hoekpunten van het oude model)], uit bouwwerken.bin (tools/omgeving/maak_bouwwerken.py)."""
    with open(os.path.join(DATA, gebied or 'omgeving', 'bouwwerken.bin'), 'rb') as f:
        b = f.read()
    n = struct.unpack('<I', b[4:8])[0]
    kop, ruw = json.loads(b[8:8 + n]), zlib.decompress(b[8 + n:])
    omtrek, oud = [], []
    for d in kop['delen']:
        if d['soort'] != 'vast':
            continue
        p, nor = (np.frombuffer(ruw, '<f4', d[k][2] // 4, d[k][1]).reshape(-1, 3) for k in ('pos', 'nor'))
        p = p + np.array([d['x'], 0, d['z']], '<f4')
        i = 0
        while i < len(p):      # elke plaat: eerst de zijkanten (vier punten elk), dan de bovenkant met evenveel hoeken
            q = i
            while q < len(p) and abs(nor[q, 1]) < 0.5:
                q += 4
            e = q + 1
            while e < len(p) and nor[e, 1] > 0.5 and p[e, 1] == p[q, 1] and e - q < max((q - i) // 4, 3):
                e += 1
            onder, boven = round(float(p[i, 1]), 2), round(float(p[min(q, len(p) - 1), 1]), 2)
            if (onder, boven) == (0.38, DEK_BGT):
                omtrek.append(p[q:e][:, [0, 2]].astype(float))
                oud.append(p[i:e])
            elif (onder, boven) == (-1.6, 0.62):
                oud.append(p[i:e])
            i = e
    return omtrek, np.concatenate(oud)


def bgt_oud(gebied):
    """De oude botsing van die steigers."""
    return _json(gebied or 'omgeving', 'steigers.json')['steigers']


def omtrekken(gebied):
    """De omtrek van die steigers met de gaten erin: per steiger [buitenkant, gat, ...], uit omtrek_ophalen.py."""
    with open(os.path.join(HIER, 'omtrek.json')) as f:
        return json.load(f)[gebied]
