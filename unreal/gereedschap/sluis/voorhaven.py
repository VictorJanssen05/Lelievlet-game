"""Het water voor en achter de Bergsluis: kademuren rondom, wachtsteigers en houten geleiding naar de deuren. Komt in Bron/route_kade_1.glb.

De kademuren staan waar de gemeentekaart (BGT, scheiding "kademuur") en de modellen Bron/route_<n>.glb ze hebben. De nieuwe muur staat er een
decimeter voor, zodat de effen oude muur erachter verdwijnt. De wachtsteigers en de geleiding zijn van ons: in het echt lig je er aan de kade.
Waar je tegenaan vaart en aan kunt aanleggen komt met botsen() in "obstakels" van Bron/scene.json.
"""
import json
import os

import numpy as np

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
# van, tot (langs, dwars), waterstand, welk water. Het hart ligt 0,95 m voor de muur.
STEIGERS = [((-28.0, -15.85), (-8.6, -11.55), BOEZEM, 1), ((98.6, -10.2), (118.6, -10.2), SCHIE, 2)]
BREED = 1.4
GELEIDING = [((-4.5, d * 5.0), (-12.5, d * 7.6), BOEZEM, 1) for d in (-1, 1)] + [((95.4, d * 5.0), (103.4, d * 7.6), SCHIE, 2) for d in (-1, 1)]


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


def geleiding(k, a, b, peil, water):
    """Palen met liggende balken, schuin naar de deuren toe: wie scheef aankomt glijdt erlangs naar binnen."""
    p, e, lang = lijn(k.s, a, b)
    n = round(lang / 1.7)
    for i in range(n + 1):
        l = lang * i / n
        top = peil + (1.55 if i == n else 1.05)
        k.buis(PAAL, [p(l, -0.16, -2.2), p(l, -0.16, top)], 0.145, 16, water)
        k.buis("wit", [p(l, -0.16, top), p(l, -0.16, top + 0.05), p(l, -0.16, top + 0.09)], (0.155, 0.155, 0.06), 16)
    for h in (0.10, 0.42, 0.74):
        for i in range(n):
            k.balk(HOUT, p(lang * (i + 0.5) / n, 0.055, peil + h + k.r.uniform(-0.008, 0.008)), np.array((lang / n / 2 - 0.004, 0.10, 0.055))[:, None] * e, 0, water, 0.012)
    k.balk(PAAL, p(lang / 2, -0.03, peil + 0.94), np.array((lang / 2 + 0.05, 0.035, 0.16))[:, None] * e, 0, water, 0.01)
    for h in (1.18, 1.36):      # rode en witte band op de buitenste paal, die zie je ook in de schemering
        k.buis("rood", [p(lang, -0.16, peil + h), p(lang, -0.16, peil + h + 0.09)], 0.149, 16)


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


def bord(k, plek, y, op):
    """Blauw bord met een witte P op de wachtsteiger. op: de kant langs de kolk waar je vandaan komt."""
    l, d = plek
    k.pijp("zink", [(l, d, y), (l, d, y + 1.85)], 0.03, 10)
    for stof, half, dik in (("wit", 0.27, 0.008), ("blauw", 0.25, 0.011)):
        k.blok(stof, (l + op * 0.03 - dik, l + op * 0.03 + dik), (d - half, d + half), (y + 1.55 - half, y + 1.55 + half))
    letter_p(k, k.s.plek(l + op * 0.043, d, y + 1.55), k.e[2] * op, k.e[0] * op)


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
    from kade import steiger
    s = k.s
    nat = lambda q: all(min(max(abs(q[0] - (a[0] + b[0]) / 2) - abs(b[0] - a[0]) / 2, 0.0), 99) > 0.6 or q[1] > 0 for a, b, *_ in STEIGERS)
    for water, peil, punten in MUREN:
        muur(k, water, peil, punten, nat)
    for l, d, y in HOEKEN:
        k.blok(TEGEL, l, d, (y - 0.5, y), tint=0.5)
    for a, b, peil, water in STEIGERS:
        w = [s.plek(*q, 0)[[0, 2]] for q in (a, b)]
        steiger(k, w[0], w[1], BREED, peil, water)
        r = (np.array(b) - a) / np.linalg.norm(np.array(b) - a)
        kant = np.array([-r[1], r[0]]) * (BREED / 2 - 0.12)      # de kant van de muur
        kant = kant if kant[1] < 0 else -kant
        bord(k, (np.array(a) + b) / 2 + kant, peil + 0.45, -1 if a[0] < 40 else 1)
        for f in (0.12, 0.5, 0.88):      # klampen om je lijn op te leggen
            q = np.array(a) + (np.array(b) - a) * f - kant
            k.pijp("ijzer", [(*(q - r * 0.14), peil + 0.53), (*(q + r * 0.14), peil + 0.53)], 0.022, 8)
            k.pijp("ijzer", [(*q, peil + 0.44), (*q, peil + 0.53)], 0.03, 8)
    hekwerk(k)
    for g in GELEIDING:
        geleiding(k, *g)


def botsen(s):
    """Zet de steigers, de geleiding en het verlengde van de kolkmuur in "obstakels" van scene.json; wat er nog van een vorige keer staat gaat weg."""
    nieuw = [(a, b, BREED / 2) for a, b, *_ in STEIGERS] + [(a, b, 0.2) for a, b, *_ in GELEIDING]
    nieuw += [((s.lang + 3.9, d * (s.half + 0.3)), (s.lang + s.voorbij, d * (s.half + 0.3)), 0.3) for d in (-1, 1)]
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
        return max(d) < 30 and (-BIJ < min(l) and max(l) < -4.1 or s.lang + 3.8 < min(l) and max(l) < s.lang + BIJ)
    uit = [c for c in oud if not van_ons(c)] + rij
    if uit != oud:
        with open(pad, "w", encoding="utf-8", newline="") as f:
            f.write(tekst[:van] + json.dumps(uit, separators=(",", ":")) + tekst[van + lang:])
        print("%d vormen om tegenaan te varen bij de Bergsluis" % len(rij))
