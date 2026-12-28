"""De Langepadbrug achter de sluis Kralingseverlaat en de oever langs de vaargeul: Bron/route_sluis.glb.

De stroken van de weg (stoep, fietspad, rijbaan) sluiten aan op die in ondergrond.glb en krijgen dezelfde stof (Python/plas/sluis.py).
"""
import json
import os

import numpy as np
from shapely.geometry import Point, Polygon

import letters
from kade import BAKSTEEN, PAAL
from kolk import DEK, Kolk
from maat import BOEZEM, BRON, GODOT_LANG, KAS, TOT
from tuin import bij_de_brug

ONDER, BOVEN = 2.5, 2.95      # m; vaarroute.gd (LANGEPADBRUG) en route.json (bruggen)
BREED = 9.6                   # m aan elke kant van het midden van de kolk
STROKEN = (("stoep", 33.25), ("fietspad", 35.15), ("asfalt", 40.25), ("fietspad", 41.95), ("stoep", 99.0))      # tot waar, langs de kolk
SCHEEF = -0.035               # de weg kruist de kolk niet helemaal haaks
GODOT = os.path.join(BRON, "..", "..", "..", "data", "route", "route.json")


def brug(k):
    s = k.s
    l0, l1 = s.lang + s.voorbij, s.lang + TOT
    for kant in (-1, 1):
        k.blok(BAKSTEEN, (l0 - 0.02, l1), (kant * s.half, kant * (s.half + 2.6)), (-2.4, ONDER), water=2, tint=0.5)
        k.blok(BAKSTEEN, (l1 - 0.5, l1), (kant * s.half, kant * 9.5), (-1.6, BOVEN - 0.02), water=2, tint=0.5)
        k.blok(BAKSTEEN, (l0, l0 + 0.4), (kant * (s.half + KAS), kant * 5.5), (s.kade - 0.3, BOVEN - 0.02), tint=0.5)
        for d0 in np.arange(s.half, 9.4, 1.2):      # dekstenen op de muur aan de plas
            k.blok(DEK, (l1 - 0.62, l1 + 0.07), (kant * (d0 + 0.004), kant * min(d0 + 1.196, 9.6)), (BOVEN - 0.05, BOVEN + 0.08), af=0.015)
        for d0 in np.arange(s.half + KAS, 5.4, 1.2):
            k.blok(DEK, (l0 - 0.07, l0 + 0.46), (kant * (d0 + 0.004), kant * min(d0 + 1.196, 5.6)), (BOVEN - 0.05, BOVEN + 0.08), af=0.015)
    # het dek: een betonnen plaat met een randbalk
    k.blok(DEK, (l0 + 0.05, l1 - 0.05), (-BREED, BREED), (ONDER, BOVEN - 0.03))
    for l in (l0 - 0.03, l1 - 0.22):
        k.blok(DEK, (l, l + 0.25), (-s.half - 0.5, s.half + 0.5), (ONDER - 0.04, BOVEN + 0.08), af=0.02, water=2)
    van = [l0 + 0.4, l0 + 0.4]
    for stof, tot in STROKEN:
        eind = [min(tot + s.lang - GODOT_LANG + SCHEEF * d, l1 - 0.6) for d in (-BREED, BREED)]
        hoek = [s.plek(l, d, BOVEN + (0.05 if stof == "stoep" else 0.0)) for l, d in ((van[0], -BREED), (eind[0], -BREED), (eind[1], BREED), (van[1], BREED))]
        k.vlak(stof, hoek, (0, 1, 0), [(0, van[0]), (0, eind[0]), (2 * BREED, eind[1]), (2 * BREED, van[1])] if stof != "asfalt" else None)
        van = eind
    for d in np.arange(-BREED + 0.6, BREED - 1, 3.0):      # onderbroken streep midden op de rijbaan
        k.blok("wit", (s.lang + 9.11, s.lang + 9.21), (d, d + 1.2), (BOVEN, BOVEN + 0.004))
    leuning(k, l1 - 0.28, -9.5, 9.5)
    leuning(k, l0 + 0.2, -5.4, 5.4)
    # borden naast de doorvaart, aan de kant van de plas; de maten komen van de waterkaart
    d0, d1 = s.half + 0.45, s.half + 2.05
    k.blok("wit", (l1 + 0.01, l1 + 0.04), (d0, d1), (0.95, 2.1), af=0.006, water=2)
    k.blok("blauw", (l1 + 0.035, l1 + 0.045), (d0 + 0.05, d1 - 0.05), (1.76, 2.05))
    for stof, regel, y, hoog in (("wit", "Kralingseverlaat", 1.84, 0.13), ("zwart", "Schutlengte 25 m", 1.55, 0.095), ("zwart", "Breedte 4 m", 1.33, 0.095), ("zwart", "Drempeldiepte 1,40 m", 1.11, 0.095)):
        letters.schrijf(k, stof, regel, s.plek(l1 + 0.048, d0 + 0.13, y), (s.q[0], 0, s.q[1]), hoog, d1 - d0 - 0.26)
    for i in range(16):      # hoeveel ruimte er onder de brug is
        k.blok("geel" if i % 2 else "zwart", (l1 + 0.005, l1 + 0.025), (-s.half - 0.42, -s.half - 0.24), (0.2 + i * 0.14, 0.34 + i * 0.14), water=2)


def leuning(k, l, van, tot):
    """Houten palen met een leuning en spijlen."""
    n = round((tot - van) / 1.6)
    for i in range(n + 1):
        d = van + (tot - van) * i / n
        k.blok(PAAL, (l - 0.055, l + 0.055), (d - 0.055, d + 0.055), (BOVEN - 0.05, BOVEN + 1.13), nerf=1, af=0.012)
    for a, b, dik in ((1.03, 1.12, 0.06), (0.16, 0.24, 0.035)):
        for i in range(n):
            d = van + (tot - van) * np.array((i, i + 1)) / n
            k.blok(PAAL, (l - dik, l + dik), (d[0] + 0.002, d[1] - 0.002), (BOVEN + a, BOVEN + b), nerf=2, af=0.008)
    for d in np.arange(van + 0.13, tot, 0.13):
        k.pijp("ijzer", [(l, d, BOVEN + 0.2), (l, d, BOVEN + 1.05)], 0.008, 5, dicht=False)


def oeverlijnen():
    """De randen van de vaargeul uit de kaart: (a, b, richting naar het land, waterstand). Bij de sluis zelf staan de muren."""
    from maat import sluizen
    s = sluizen()[0]
    with open(GODOT, encoding="utf-8") as f:
        j = json.load(f)
    geul = [Polygon(g) for g in j["geul"]]
    for lijn in j["wal"]:
        for a, b in zip(np.array(lijn), np.array(lijn[1:])):
            m, lang = (a + b) / 2, np.linalg.norm(b - a)
            l, d = (m - s.a) @ s.r, (m - s.a) @ s.q
            if lang < 0.3 or 0.5 < l < s.lang + TOT + 0.3 and abs(d) < BREED - 0.1:
                continue
            if -s.voor - 0.5 < l <= 0.5:      # tot aan de kade
                da, db = (a - s.a) @ s.q, (b - s.a) @ s.q
                rand = s.half + s.breed[int(d > 0)] - 0.02
                if max(abs(da), abs(db)) < rand:
                    continue
                if min(abs(da), abs(db)) < rand:
                    m = a + (b - a) * (np.sign(d) * rand - da) / (db - da)
                    a, b = (m, b) if abs(da) < rand else (a, m)
                    m, lang = (a + b) / 2, np.linalg.norm(b - a)
            r = (b - a) / lang
            land = np.array([r[1], -r[0]])
            if min(geul, key=lambda g: g.exterior.distance(Point(m))).contains(Point(m + land * 0.4)):
                land = -land
            yield a, b, land, BOEZEM if l < s.lang / 2 else 0.0


def oever(k):
    """Beschoeiing van liggende planken achter ronde palen, met een deksloof en een strook gras."""
    for a, b, land, y in oeverlijnen():
        lang, water = np.linalg.norm(b - a), 1 if y else 2
        r = (b - a) / lang
        e = np.array([[r[0], 0, r[1]], [0, 1, 0], [land[0], 0, land[1]]])
        p = lambda l, d, h: np.array([a[0] + r[0] * l + land[0] * d, y + h, a[1] + r[1] * l + land[1] * d])
        blok = lambda l, d, h, half, nerf: k.balk(PAAL, p(l, d, h), np.array(half)[:, None] * e, nerf, water)
        n = max(1, round(lang / 1.25))
        for i in range(n):
            m = (i + 0.5) * lang / n
            for h in (-0.85, -0.63, -0.41, -0.19, 0.03, 0.215):
                blok(m, 0.02 + k.r.uniform(-0.006, 0.006), h, (lang / n / 2 - 0.003, 0.105 if h < 0.2 else 0.075, 0.025), 0)
            top = 0.40 + k.r.uniform(-0.03, 0.05)
            k.buis(PAAL, [p(m, -0.075, -1.6), p(m, -0.075, top - 0.03), p(m, -0.075, top)], (0.075, 0.07, 0.05), 9, water)
            blok(m, 0.05, 0.32, (lang / n / 2 - 0.003, 0.03, 0.09), 0)
        hoek = [p(0, 0.05, 0.335), p(lang, 0.05, 0.335), p(lang, 2.2, 0.20), p(0, 2.2, 0.20)]
        k.vlak("gras_sluis", hoek, (0, 1, 0))


def drijflijnen(k):
    """Gele balken op het water waar het bevaarbare stuk van een zijwater ophoudt."""
    with open(GODOT, encoding="utf-8") as f:
        for a, b in json.load(f)["balken"]:
            a, b = np.array(a), np.array(b)
            lang = np.linalg.norm(b - a)
            r = (b - a) / lang
            y = BOEZEM if a[0] > -3530 else 1.95
            n = max(1, round(lang / 2.4))
            for i in range(n):
                van, tot = (a + r * (lang * q / n + o) for q, o in ((i, 0.12), (i + 1, -0.12)))
                k.buis("geel", [(van[0], y + 0.06, van[1]), (tot[0], y + 0.06, tot[1])], 0.16, 14)
            k.buis("ijzer", [(a[0], y + 0.06, a[1]), (b[0], y + 0.06, b[1])], 0.02, 6)


def route_sluis(s):
    k = Kolk(s)
    brug(k)
    oever(k)
    drijflijnen(k)
    bij_de_brug(k)
    k.bewaar("route_sluis")
