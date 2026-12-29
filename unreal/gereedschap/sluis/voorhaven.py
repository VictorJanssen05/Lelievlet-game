"""Het water voor en achter de Bergsluis: kademuren rondom, wachtplaatsen en houten geleiding naar de deuren. Komt in Bron/route_kade_1.glb.

De kademuren staan waar de gemeentekaart (BGT, scheiding "kademuur") en de modellen Bron/route_<n>.glb ze hebben. De nieuwe muur staat er een
decimeter voor, zodat de effen oude muur erachter verdwijnt. De wachtplaatsen en de geleiding liggen zoals op de luchtfoto (PDOK, 8 cm per pixel):
een balk langs palen in het water, zonder loopplank. Je kunt er wachten, maar niet van boord.
Waar je tegenaan vaart en aan kunt aanleggen komt met botsen() in "obstakels" van Bron/scene.json.
"""
import json
import os

import numpy as np

from bergkade import KOP
from kolk import DEK
from maat import BOEZEM, BRON, SCHIE
from sluisraster import GROND, hoogte

STEEN, HOUT, PAAL, TEGEL = "sluis_baksteen", "sluis_steigerhout", "sluis_paalhout", "sluis_tegel"
VOOR = 0.10                   # m: zo ver staat de nieuwe muur voor de oude
BIJ = 45.0                    # m voorbij de deuren: verder is de oever van gereedschap/grond

HEK = 25.5                    # m van het midden van de kolk: daar staat een hek, en daar houdt het lopen op (lopen.py)

# langs en dwars (m, assen van de sluis) en de hoogte van het land erachter. Elke lijn begint bij de kade van de sluis.
MUREN = [
    (1, BOEZEM, [(-3.1, -5.3, 1.95), (-3.1, -9.5, 1.93), (-3.1, -11.4, 2.30), (-7.7, -12.4, 2.09), (-12.6, -13.5, 1.95), (-27.1, -16.7, 1.86), (-41.7, -20.0, 1.87)]),
    (1, BOEZEM, [(-3.3, 5.3, 2.54), (-3.3, 7.5, 2.50), (-3.3, 9.0, 2.31), (-3.2, 16.7, 2.0), (-3.2, 20.9, 2.22), (-18.9, 20.9, 2.17), (-33.8, 20.9, 2.05), (-42.8, 20.9, 1.95)]),
    (2, SCHIE, [(94.75, -5.3, 2.19), (94.6, -9.0, 2.20), (94.6, -11.3, 2.45), (111.6, -11.3, 2.43), (114.0, -11.3, 2.25), (127.6, -11.3, 2.2)]),
    (2, SCHIE, [(94.75, 5.3, 2.52), (94.7, 7.2, 2.30), (94.6, 18.5, 2.25), (94.6, 20.95, 2.38), (131.0, 21.0, 2.38)]),
]
HOEKEN = [((-3.0, -0.6), (18.6, 22.4), 2.22), ((92.4, 94.5), (18.6, 22.4), 2.38)]      # hier zat geen grond achter de muur
# van, tot (langs, dwars), waterstand, welk water, hoeveel palen
WACHTPLAATSEN = [((-28.4, -10.35), (-69.0, -19.9), BOEZEM, 1, 9), ((107.4, 6.8), (124.2, 14.1), SCHIE, 2, 4), ((124.2, 14.1), (163.6, 13.8), SCHIE, 2, 9)]
GELEIDING = [((-4.5, d * 3.15), (-8.1, d * 4.1), BOEZEM, 1, 2) for d in (-1, 1)] + [((95.9, d * 3.1), (99.7, d * 4.15), SCHIE, 2, 2) for d in (-1, 1)]
BALK_R = 0.2                  # m: zo dik is de balk om tegenaan te varen
WACHT_VER = 80.0              # m voorbij de deuren: tot hier liggen er vormen van ons in scene.json


def lijn(s, a, b):
    """Een stuk van a naar b: p(langs, naar het water, hoogte), de richtingen als matrix, en de lengte. Het water is de kant van het midden van de voorhaven."""
    a, b = np.array(a[:2], float), np.array(b[:2], float)
    lang = np.linalg.norm(b - a)
    r = (b - a) / lang
    q = np.array([r[1], -r[0]])
    midden = np.array([-20.0 if a[0] < 40 else s.lang + 22.0, 3.0])
    q = q if (midden - a) @ q > 0 else -q
    as_ = lambda v: s.r * v[0] + s.q * v[1]
    R, Q = as_(r), as_(q)
    return (lambda l, d, y: s.plek(*(a + r * l + q * d), y)), np.array([[R[0], 0, R[1]], [0, 1, 0], [Q[0], 0, Q[1]]]), lang


def ladder(k, p, l, top, peil, water):
    for dl in (-0.19, 0.19):
        k.buis("zink", [p(l + dl, VOOR + 0.22, peil - 1.2), p(l + dl, VOOR + 0.22, top + 0.75), p(l + dl, VOOR + 0.05, top + 0.85), p(l + dl, -0.3, top + 0.85), p(l + dl, -0.36, top)], 0.021, 9, strak=True)
    for y in np.arange(peil - 1.1, top + 0.05, 0.28):
        k.buis("zink", [p(l - 0.19, VOOR + 0.22, y), p(l + 0.19, VOOR + 0.22, y)], 0.015, 7)


def bolder(k, p, l, top):
    k.buis("ijzer", [p(l, -0.62, top + h) for h in (-0.02, 0.05, 0.20, 0.27, 0.31, 0.345)], (0.105, 0.082, 0.078, 0.115, 0.112, 0.07), 16)


def muur(k, water, peil, punten, vrij):
    """Metselwerk met dekstenen, een balk op de waterlijn en palen ervoor. vrij: hier geen ladder of palen, want daar ligt een steiger."""
    for nr, (a, b) in enumerate(zip(punten, punten[1:])):
        p, e, lang = lijn(k.s, a, b)
        blok = lambda stof, l, d, y, **w: k.balk(stof, p(sum(l) / 2, sum(d) / 2, sum(y) / 2), np.array([l[1] - l[0], y[1] - y[0], d[1] - d[0]])[:, None] / 2 * e, water=water, **w)
        hoog = lambda l: a[2] + (b[2] - a[2]) * l / lang + 0.05
        # in een hoek ligt de deksteen van het volgende stuk al, dus dan houdt deze eerder op
        hoek = VOOR + 0.07 if nr + 2 < len(punten) and abs(lijn(k.s, b, punten[nr + 2])[1][0] @ e[0]) < 0.5 else 0.0
        blok(STEEN, (-0.05, lang), (-0.35, VOOR), (-1.8, min(a[2], b[2]) - 0.08), langs=e[0], tint=0.5)
        n = max(1, round(lang / 1.1))
        for i in range(n):
            blok(DEK, (lang * i / n + 0.004, lang * (i + 1) / n - 0.004 - (hoek if i == n - 1 else 0)), (-0.55, VOOR + 0.07), (hoog(lang * i / n) - 0.24, hoog(lang * (i + 0.5) / n)), af=0.012)
        n = max(1, round(lang / 2.6))
        for i in range(n):
            blok(PAAL, (lang * i / n + 0.004, lang * (i + 1) / n - 0.004), (VOOR, VOOR + 0.12), (peil + 0.02, peil + 0.17), nerf=0, af=0.012)
            m = lang * (i + 0.5) / n
            plek = np.array(a[:2]) + (np.array(b[:2]) - a[:2]) * m / lang
            if vrij(plek):
                top = hoog(m) - 0.02
                k.buis(PAAL, [p(m, VOOR + 0.22, -1.9), p(m, VOOR + 0.22, top), p(m, VOOR + 0.22, top + 0.05)], (0.125, 0.12, 0.09), 14, water)
                if i % 5 == 2:
                    ladder(k, p, m + lang / n / 2, hoog(m), peil, water)
            if i % 4 == 1:
                bolder(k, p, m, hoog(m))


def balken(k, a, b, peil, water, palen):
    """Liggende balken langs palen: de geleiding naar de deuren, en de plaatsen waar je wacht. De palen staan aan de kant van de oever."""
    p, e, lang = lijn(k.s, a, b)
    n = max(2, round(lang / 2.4))
    for i in range(palen):
        l = 0.7 + (lang - 1.4) * i / (palen - 1)
        top = peil + 1.15
        k.buis(PAAL, [p(l, -0.16, -2.2), p(l, -0.16, top)], 0.145, 16, water)
        k.buis("wit", [p(l, -0.16, top), p(l, -0.16, top + 0.05), p(l, -0.16, top + 0.09)], (0.155, 0.155, 0.06), 16)
    for h in (0.10, 0.42, 0.74):
        for i in range(n):
            k.balk(HOUT, p(lang * (i + 0.5) / n, 0.055, peil + h + k.r.uniform(-0.008, 0.008)), np.array((lang / n / 2 - 0.004, 0.10, 0.055))[:, None] * e, 0, water, 0.012)
    k.balk(PAAL, p(lang / 2, -0.03, peil + 0.94), np.array((lang / 2 + 0.05, 0.035, 0.16))[:, None] * e, 0, water, 0.01)


def letter_p(k, midden, rechts, voor):
    """De witte P van het bord "hier mag je aanleggen" (BPR E.5): een stok en een boog, op een plek met de richtingen naar rechts en naar de kijker."""
    m, r, v = (np.asarray(w, float) for w in (midden, rechts, voor))
    op = np.array([0.0, 1.0, 0.0])
    h = np.linspace(-np.pi / 2, np.pi / 2, 9)
    boog = [(0.02 + 0.075 * np.cos(q), 0.07 + 0.085 * np.sin(q)) for q in h]
    lijnen = [((-0.075, -0.17), (-0.075, 0.177))] + [((-0.075, y), (0.02, y)) for y in (-0.015, 0.155)] + list(zip(boog, boog[1:]))
    for i, (a, b) in enumerate(lijnen):
        a, b = np.array(a), np.array(b)
        lang = np.linalg.norm(b - a)
        q = (b - a) / lang
        e = np.array([r * q[0] + op * q[1], r * -q[1] + op * q[0], v])
        k.balk("wit", m + r * (a + b)[0] / 2 + op * (a + b)[1] / 2 + v * i * 0.0006, np.array((lang / 2 + 0.008, 0.022, 0.003))[:, None] * e)


def hekwerk(k):
    """Groen gaashek aan de landkant, want verder kun je niet lopen. Op de kaart (BGT) staat er op ongeveer deze plek ook een."""
    s = k.s
    n = round((s.lang + 2 * BIJ) / 2.5)
    l = np.linspace(-BIJ, s.lang + BIJ, n + 1)
    for kant in (-1, 1):
        p = np.array([s.plek(q, kant * HEK, 0) for q in l])
        vak = np.floor(p[:, [0, 2]] / 0.5).astype(int)
        x0, z0 = vak.min(0)
        breed, diep = vak.max(0) - (x0, z0) + 1
        y = hoogte(("route_8.glb", "route_rand.glb"), GROND, x0, z0, breed, diep, 0.5, 3.3)[vak[:, 1] - z0, vak[:, 0] - x0]
        droog = y > 1.45
        p[:, 1] = y
        for i in np.nonzero(droog)[0]:
            k.buis("groen", [p[i] - (0, 0.3, 0), p[i] + (0, 1.35, 0)], 0.024, 7)
            if i < n and droog[i + 1]:
                for h in np.linspace(0.08, 1.30, 7):
                    k.buis("groen", [p[i] + (0, h, 0), p[i + 1] + (0, h, 0)], 0.012 if h > 1.2 else 0.004, 4, dicht=False)
                for f in np.arange(0.04, 1.0, 0.08):      # het gaas, van ver een waas
                    m = p[i] + (p[i + 1] - p[i]) * f
                    k.buis("groen", [m + (0, 0.08, 0), m + (0, 1.30, 0)], 0.003, 3, dicht=False)


def voorhaven(k):
    for water, peil, punten in MUREN:
        muur(k, water, peil, punten, lambda q: True)
    for l, d, y in HOEKEN:
        k.blok(TEGEL, l, d, (y - 0.5, y), tint=0.5)
    hekwerk(k)
    for g in GELEIDING + WACHTPLAATSEN:
        balken(k, *g)


def botsen(s):
    """Zet de wachtplaatsen, de geleiding, het verlengde van de kolkmuur en de voorkant van de kades in "obstakels" van scene.json; wat er nog van een vorige keer staat gaat weg."""
    nieuw = [(a, b, BALK_R) for a, b, *_ in WACHTPLAATSEN + GELEIDING]
    nieuw += [((s.lang + 3.9, d * (s.half + 0.3)), (s.lang + s.voorbij, d * (s.half + 0.3)), 0.3) for d in (-1, 1)]
    koppen = (0.3 - s.voor, s.lang + s.voorbij - 0.3)      # langs: de voorkant van de vier brede koppen; hier schoof een boot zo de kade in
    nieuw += [((l, d * (s.half + 0.3)), (l, d * (KOP - 0.3)), 0.3) for l in koppen for d in (-1, 1)]
    rij = [[round(float(w), 3) for q in (a, b) for w in s.plek(*q, 0)[[0, 2]]] + [r, 0.0] for a, b, r in nieuw]
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    kop = '"obstakels":'
    van = tekst.index(kop) + len(kop)
    oud, lang = json.JSONDecoder().raw_decode(tekst[van:])

    def van_ons(c):
        w = [np.array(c[i:i + 2]) - s.a for i in (0, 2)]
        l, d = [q @ s.r for q in w], [abs(q @ s.q) for q in w]
        # dun: van ons. Dikker en dichtbij: de wachtsteigers die hier eerst lagen. Verderop liggen woonboten, die blijven.
        ver = WACHT_VER if c[4] < 0.31 else BIJ if abs(c[4] - 0.7) < 0.001 else 0.0
        if c[4] < 0.31 and abs(l[0] - l[1]) < 0.01 and min(abs(l[0] - k) for k in koppen) < 0.01:
            return True
        return max(d) < 30 and (-ver < min(l) and max(l) < -4.1 or s.lang + 3.8 < min(l) and max(l) < s.lang + ver)
    uit = [c for c in oud if not van_ons(c)] + rij
    if uit != oud:
        with open(pad, "w", encoding="utf-8", newline="") as f:
            f.write(tekst[:van] + json.dumps(uit, separators=(",", ":")) + tekst[van + lang:])
        print("%d vormen om tegenaan te varen bij de Bergsluis" % len(rij))
