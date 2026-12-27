"""De kolk van een sluis: muren met nissen voor de deuren, dekstenen, touwen, ladders, bolders en peilschalen. Bron/sluis_kolk_<nr>.glb.

De C++-code zet dit model neer en vertelt de stenen hoe hoog het water staat (VletSluis.cpp), dan worden de muren nat en weer droog.
"""
import numpy as np

from bouw import Bouw
from maat import BODEM, DEKSTEEN, KAS

MUUR, DEK = "sluis_muur", "sluis_deksteen"
DIK = 0.60                 # m muur achter de voorkant
VRIJ = 0.02                # m: zo ver steekt de deksteen over


class Kolk(Bouw):
    def __init__(self, s):
        super().__init__(23 + s.nr)
        self.s, self.e = s, s.assen()

    def blok(self, stof, l, d, y, **k):
        """Blok van (l0, l1), (d0, d1), (y0, y1) in de assen van de sluis."""
        h = np.array([l[1] - l[0], y[1] - y[0], abs(d[1] - d[0])]) / 2
        k.setdefault("langs", self.e[0])
        self.balk(stof, self.s.plek((l[0] + l[1]) / 2, (d[0] + d[1]) / 2, (y[0] + y[1]) / 2), h[:, None] * self.e, **k)

    def pijp(self, stof, punten, straal, hoeken=8, **k):
        self.buis(stof, [self.s.plek(*p) for p in punten], straal, hoeken, **k)

    def water(self, l):
        return 1 if l < 0 else 2 if l > self.s.lang else 0


def stukken(s):
    """De muur in stukken van (van, tot, extra diep): bij een open deur ligt hij verder terug, en bij elke deur begint ander water."""
    knik = sorted({-s.voor, s.lang + s.voorbij, 0.0, s.lang, *(q for n in s.nissen() for q in n)})
    return [(a, b, KAS if any(n[0] - 0.01 <= a and b <= n[1] + 0.01 for n in s.nissen()) else 0.0) for a, b in zip(knik, knik[1:]) if b - a > 0.01]


def muren(k):
    s = k.s
    onder = s.kade - DEKSTEEN + 0.02
    k.blok(DEK, (-s.voor, s.lang + s.voorbij), (-s.half - 1, s.half + 1), (BODEM - 0.3, BODEM))
    for kant in (-1, 1):
        for a, b, diep in stukken(s):
            v = s.half + diep
            k.blok(MUUR, (a, b), (kant * v, kant * (s.half + KAS + DIK)), (BODEM, onder), water=k.water((a + b) / 2), tint=0.5)
        # dekstenen van een meter, met een kier en elk een tikje scheef
        i = 0
        for a, b, diep in samen(stukken(s)):
            n = max(1, round((b - a) / 1.05))
            for j in range(n):
                l0, l1 = a + (b - a) * j / n + 0.004, a + (b - a) * (j + 1) / n - 0.004
                hoog = s.kade + 0.028 + k.r.uniform(-0.006, 0.006)
                v = s.half + diep - VRIJ + k.r.uniform(-0.004, 0.004)
                k.blok(DEK, (l0, l1), (kant * v, kant * (s.half + KAS + 0.26)), (onder, hoog), af=0.022, water=k.water((a + b) / 2))
                i += 1


def samen(st):
    """Stukken met dezelfde diepte achter elkaar vormen een rand."""
    uit = []
    for a, b, d in st:
        if uit and uit[-1][2] == d and abs(uit[-1][1] - a) < 0.01:
            uit[-1] = (uit[-1][0], b, d)
        else:
            uit.append((a, b, d))
    return uit


def vrij(s):
    """Het stuk muur tussen de nissen, waar de touwen en ladders zitten."""
    n = s.nissen()
    return (0.6, n[1][0] - 0.5) if s.hoog < 0 else (n[0][1] + 0.5, s.lang - 0.6)


def touwen(k, om=2.65, zak=0.36):
    """Touw in bogen langs de muur, van ring naar ring: daar houd je je boot aan vast."""
    s = k.s
    van, tot = vrij(s)
    n = round((tot - van) / om)
    y = s.kade - 0.42
    for kant in (-1, 1):
        d = kant * (s.half - 0.055)
        lijn = []
        for i in range(n + 1):
            l = van + (tot - van) * i / n
            k.pijp("ijzer", [(l, kant * (s.half + 0.05), y), (l, kant * (s.half - 0.03), y)], 0.028, 8)
            h = np.arange(13) / 12 * 2 * np.pi
            k.pijp("ijzer", [(l + 0.055 * np.sin(q), d, y - 0.02 + 0.055 * np.cos(q)) for q in h], 0.010, 6)
            if i:
                z = zak * k.r.uniform(0.75, 1.2)
                lijn += [(l - (tot - van) / n * (1 - f), d, y - 0.05 - 4 * z * f * (1 - f)) for f in np.linspace(0, 1, 13)[:12 if i < n else 13]]
        k.pijp("touw", lijn, 0.019, 7)
        k.pijp("touw", [lijn[0], (lijn[0][0] - 0.02, d, y - 0.30), (lijn[0][0] - 0.01, d, y - 0.62)], (0.019, 0.017, 0.012), 7)      # het losse eind


def ladders(k):
    s = k.s
    van, tot = vrij(s)
    plekken = [van + 3.3, tot - 3.3] if tot - van < 40 else list(np.linspace(van + 6, tot - 6, 4))
    for kant in (-1, 1):
        for l in plekken:
            d = kant * (s.half - 0.13)
            for dl in (-0.19, 0.19):
                k.pijp("zink", [(l + dl, d, -1.0), (l + dl, d, s.kade - 0.02), (l + dl, kant * (s.half - 0.02), s.kade + 0.09), (l + dl, kant * (s.half + 0.30), s.kade + 0.09), (l + dl, kant * (s.half + 0.34), s.kade)], 0.021, 9, strak=True)
                for y in (-0.6, 0.8, s.kade - 0.3):
                    k.pijp("zink", [(l + dl, d, y), (l + dl, kant * (s.half + 0.02), y)], 0.014, 6)
            for y in np.arange(-0.85, s.kade - 0.02, 0.28):
                k.pijp("zink", [(l - 0.19, d, y), (l + 0.19, d, y)], 0.015, 7)


def bolders(k):
    """Om de vier meter een bolder. Dezelfde plekken als Sluizen::bolder in zeilkern/route/sluizen.cpp, want daar gaan je landvasten omheen."""
    s = k.s
    n = round(s.lang / 4.1)
    for kant in (-1, 1):
        for i in range(n):
            l, d, y = s.lang * (i + 0.72) / (n + 0.44), kant * (s.half + 1.02), s.kade
            k.pijp("ijzer", [(l, d, y - 0.02), (l, d, y + 0.025)], 0.17, 18)
            k.pijp("ijzer", [(l, d, y), (l, d, y + 0.05), (l, d, y + 0.20), (l, d, y + 0.27), (l, d, y + 0.31), (l, d, y + 0.345)], (0.105, 0.082, 0.078, 0.115, 0.112, 0.07), 18)


def peilschalen(k):
    """Wit bord met zwarte blokken van tien centimeter en een dikke streep bij elke meter, buiten elke deur en in de kolk."""
    s = k.s
    van, tot = vrij(s)
    for l, kant in ((-s.voor + 0.5, 1), (van + 0.9, 1), (tot - 0.9, -1), (s.lang + s.voorbij - 0.5, -1)):
        d = lambda q: kant * (s.half - q)
        k.blok("wit", (l - 0.075, l + 0.075), (d(0), d(0.018)), (-0.6, s.kade - 0.2))
        for i, y in enumerate(np.arange(-0.6, s.kade - 0.31, 0.1)):
            if i % 2 == 0:
                k.blok("zwart", (l - 0.07, l - 0.005), (d(0.010), d(0.021)), (y, y + 0.1))
            if abs(y - round(y)) < 0.05:
                k.blok("rood", (l - 0.07, l + 0.07), (d(0.010), d(0.023)), (y - 0.012, y + 0.012))


def kolk(s):
    k = Kolk(s)
    muren(k)
    touwen(k)
    ladders(k)
    bolders(k)
    peilschalen(k)
    k.bewaar("sluis_kolk_%d" % s.nr)
