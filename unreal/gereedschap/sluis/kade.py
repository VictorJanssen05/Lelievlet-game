"""De kades naast de kolk en wat erop staat, naar de foto's van Victor: Bron/route_kade_<nr>.glb.

Kralingseverlaat: groen bedieningshuisje, kas, bloembakken, hek, roze reddingsboei op een rood-witte paal en hoge lichtmasten.
De plekken van de steigers zijn die uit scripts/world/route/sluis_bouw.gd, want daar loop je en leg je aan (Bron/loopkaart.bin, route.bin).
"""
import numpy as np

import bergkade
import huisjes
from bouw import Bouw
from huis import huis
from kolk import DEK, DIK, MUUR, Kolk
from maat import BOEZEM, KAS, PLAS, STEIGER, STEIGER_BREED
from tuin import tuin
from voorhaven import voorhaven

TEGEL, PAAL, BAKSTEEN = "sluis_tegel", "sluis_paalhout", "sluis_baksteen"


def kades(k):
    """Tegels van de dekstenen tot de buitenrand, met een bandje erlangs; de kopse kant aan het water krijgt een houten stootrand met palen."""
    s = k.s
    binnen = s.half + KAS + 0.26
    a, b = -s.voor, s.lang + s.voorbij
    for kant, breed in ((-1, s.breed[0]), (1, s.breed[1])):
        uit = s.half + breed
        k.blok(TEGEL, (a, b), (kant * (binnen + 0.004), kant * (uit - 0.10)), (s.kade - 0.14, s.kade + 0.012), tint=0.5)
        n = round((b - a) / 1.0)
        for i in range(n):
            k.blok(DEK, (a + (b - a) * i / n + 0.004, a + (b - a) * (i + 1) / n - 0.004), (kant * (uit - 0.10), kant * uit), (s.kade - 0.2, s.kade + 0.02), af=0.01)
        k.blok(MUUR, (a, b), (kant * (uit - 0.24), kant * (uit - 0.02)), (-1.6, s.kade - 0.1), water=1, tint=0.5)
        einden = [(a, 1)] + ([(b, 2)] if s.nr else [])      # bij het Kralingseverlaat sluit de brug aan
        for l, water in einden:
            op = -1 if l < 0 else 1
            k.blok(MUUR, (l, l - op * 0.4), (kant * (s.half + KAS + DIK - 0.1), kant * (uit - 0.02)), (-1.6, s.kade - 0.12), water=water, tint=0.5)
            k.blok(PAAL, (l + op * 0.02, l + op * 0.16), (kant * (s.half + 0.1), kant * uit), (s.kade - 0.75, s.kade - 0.47), water=water, nerf=2, af=0.015)
            for d in (s.half + 0.3, uit - 0.3):
                k.pijp(PAAL, [(l + op * 0.28, kant * d, -2.0), (l + op * 0.28, kant * d, s.kade + 0.26), (l + op * 0.28, kant * d, s.kade + 0.30)], (0.14, 0.135, 0.11), 14, water=water)


def lampen(k):
    """Palen met de seinen: het spel zet er een rood licht boven en een groen licht onder in (VletSluis.cpp)."""
    s = k.s
    for l in (-1.2 if s.nr else -2.6, s.lang + 1.2):      # SEIN in vlet_sluis.cpp
        for kant in (-1, 1):
            d, y = kant * (s.half + 0.55), s.deur_boven + 2.5
            k.pijp("zink", [(l, d, s.kade), (l, d, y - 0.42)], 0.05, 12)
            k.pijp("zink", [(l, d, s.kade + 0.01), (l, d, s.kade + 0.05)], 0.11, 12)
            k.blok("zwart", (l - 0.10, l + 0.10), (d - 0.21, d + 0.21), (y - 0.42, y + 0.42), af=0.02)
            for op in (-1, 1):
                k.blok("wit", (l + op * 0.094, l + op * 0.106), (d - 0.235, d + 0.235), (y - 0.445, y + 0.445))      # wit randje achter het sein
                k.blok("zwart", (l + op * 0.104, l + op * 0.112), (d - 0.20, d + 0.20), (y - 0.41, y + 0.41))
                for dy in (-0.19, 0.19):      # kapje boven elk licht
                    k.vlak_kap(l + op * 0.10, d, y + dy, op)


class Kade(Kolk):
    def vlak_kap(self, l, d, y, op):
        h = np.linspace(0.12, np.pi - 0.12, 9)
        for a, b in zip(h, h[1:]):
            p = [self.s.plek(l + op * u, d + 0.185 * np.cos(q), y + 0.185 * np.sin(q)) for u, q in ((0, a), (0, b), (0.17, b), (0.17, a))]
            n = self.e[2] * np.cos((a + b) / 2) + self.e[1] * np.sin((a + b) / 2)
            self.vlak("zwart", p, n)
            self.vlak("zwart", p, -n)


def masten(k, plekken, hoog=5.4):
    for l, d in plekken:
        y = k.s.kade
        op = -np.sign(d)
        k.pijp("zink", [(l, d, y), (l, d, y + 1.0)], 0.07, 12)
        k.pijp("zink", [(l, d, y + 1.0), (l, d, y + hoog)], (0.05, 0.036), 12)
        k.pijp("zink", [(l, d, y + hoog - 0.05), (l, d + op * 0.25, y + hoog + 0.04), (l, d + op * 0.5, y + hoog + 0.06)], 0.022, 8)
        k.blok("zink", (l - 0.12, l + 0.12), (d + op * 0.42, d + op * 1.0), (y + hoog + 0.03, y + hoog + 0.10), af=0.02)
        k.blok("wit", (l - 0.09, l + 0.09), (d + op * 0.5, d + op * 0.95), (y + hoog + 0.02, y + hoog + 0.032))


def boei(k, l, d):
    """Roze kast met een reddingsboei op een rood-wit gestreepte paal."""
    y = k.s.kade
    for i in range(5):
        k.pijp("rood" if i % 2 == 0 else "wit", [(l, d, y + i * 0.25), (l, d, y + (i + 1) * 0.25)], 0.045, 14)
    k.blok("roze", (l - 0.34, l + 0.34), (d - 0.04, d + 0.10), (y + 1.12, y + 1.86), af=0.05)
    op = -np.sign(d)
    h = np.arange(25) / 24 * 2 * np.pi
    for i in range(8):
        q = h[i * 3:i * 3 + 4]
        k.pijp("wit" if i % 2 else "oranje", [(l + 0.22 * np.cos(z), d + 0.03 + op * 0.11, y + 1.49 + 0.22 * np.sin(z)) for z in q], 0.055, 10, dicht=False)


def bedieningskast(k, l, d, op):
    """Knop voor de schipper: een gele kast met een rode en een groene knop."""
    y = k.s.kade
    k.pijp("zwart", [(l, d, y), (l, d, y + 1.05)], 0.045, 12)
    k.blok("geel", (l - 0.13, l + 0.13), (d - 0.08, d + 0.08), (y + 1.0, y + 1.42), af=0.015)
    for dy, stof in ((0.12, "rood"), (-0.06, "groen")):
        k.pijp(stof, [(l, d + op * 0.08, y + 1.22 + dy), (l, d + op * 0.115, y + 1.22 + dy)], 0.038, 14)


def deurkasten(k):
    """Bij elke deur een kast met de besturing van de cilinder."""
    s = k.s
    for l0 in (0.0, s.lang):
        l = l0 - s.hoog * 0.75
        for kant in (-1, 1):
            d = kant * (s.half + 1.05)
            k.blok("wit", (l - 0.42, l + 0.42), (d - 0.27, d + 0.27), (s.kade + 0.06, s.kade + 0.92), af=0.02)
            k.blok("zink", (l - 0.46, l + 0.46), (d - 0.31, d + 0.31), (s.kade + 0.92, s.kade + 0.96), af=0.01)
            k.blok(DEK, (l - 0.5, l + 0.5), (d - 0.35, d + 0.35), (s.kade - 0.02, s.kade + 0.06), af=0.012)
            for i in range(4):
                k.blok("zink", (l - 0.25, l + 0.25), (d - kant * 0.274, d - kant * 0.268), (s.kade + 0.62 + i * 0.05, s.kade + 0.645 + i * 0.05))


CILINDER = (2.2, 2.0)         # m van het scharnier tot het achterste punt, langs en dwars; KAST_LANGS en KAST_AF in zeilkern/spel/vlet_sluis.cpp


def cilinder():
    """De witte cilinder die een deur van het Kralingseverlaat duwt, naar de lucht- en dronefoto: hij draait om x = 0 en ligt naar -x. De stang is sluis_stang."""
    b = Bouw(62)
    p = lambda x, y=0.0, z=0.0: np.array([x, y, z], float)
    b.buis("wit", [p(-1.86), p(-0.16)], 0.085, 22)
    for x0, x1, r, stof in ((-1.98, -1.84, 0.098, "zink"), (-0.18, -0.06, 0.098, "zink"), (-2.02, -1.97, 0.055, "zwart")):
        b.buis(stof, [p(x0), p(x1)], r, 22)
    b.buis("ijzer", [p(0, -0.055), p(0, 0.055)], 0.05, 14)
    b.balk("ijzer", p(-0.05), [(0.05, 0, 0), (0, 0.03, 0), (0, 0, 0.03)])
    b.balk("wit", p(-0.42, 0.13), [(0.20, 0, 0), (0, 0.055, 0), (0, 0, 0.055)], af=0.01)      # de motor en het oliebakje erbovenop
    b.buis("zwart", [p(-0.30, 0.16, 0.05), p(-0.16, 0.12, 0.12), p(0.02, -0.02, 0.13), p(0.08, -0.12, 0.13)], 0.011, 7)      # de slang de kade in
    b.bewaar("sluis_cilinder")


def cilindervoeten(k):
    """Een stalen stoel op een betonnen blok onder het draaipunt van elke cilinder."""
    s = k.s
    for l0 in (0.0, s.lang):
        for kant in (-1, 1):
            l, d, y = l0 + s.hoog * CILINDER[0], kant * (s.half + CILINDER[1]), s.kade
            k.blok(DEK, (l - 0.22, l + 0.22), (d - 0.22, d + 0.22), (y - 0.02, y + 0.05), af=0.015)
            k.pijp("ijzer", [(l, d, y + 0.04), (l, d, y + 0.11)], 0.06, 14)
            k.pijp("ijzer", [(l, d, y + 0.10), (l, d, y + 0.24)], 0.02, 10)


def hek(k, van, tot, d, hoog=1.2, om=1.5):
    n = round((tot - van) / om)
    y = k.s.kade
    for i in range(n + 1):
        l = van + (tot - van) * i / n
        k.pijp("groen", [(l, d, y - 0.05), (l, d, y + hoog)], 0.022, 8)
    for dy in (0.12, hoog - 0.03):
        k.pijp("groen", [(van, d, y + dy), (tot, d, y + dy)], 0.014, 7)
    for l in np.arange(van + 0.12, tot, 0.12):
        k.pijp("groen", [(l, d, y + 0.12), (l, d, y + hoog - 0.03)], 0.005, 4, dicht=False)


def steiger(k, van, tot, breed, peil, water):
    """Aanlegsteiger met losse planken, liggers en palen met een witte kop."""
    a, b = np.array(van), np.array(tot)
    lang = np.linalg.norm(b - a)
    r = (b - a) / lang
    q = np.array([r[1], -r[0]])
    e = np.array([[r[0], 0, r[1]], [0, 1, 0], [q[0], 0, q[1]]])
    p = lambda l, d, y: np.array([*(a + r * l + q * d), y])[[0, 2, 1]]
    y = peil + 0.45
    n = round(lang / 0.155)
    for i in range(n):
        los = k.r.uniform(-0.012, 0.012)
        k.balk("sluis_steigerhout", p((i + 0.5) * lang / n, los, y - 0.022 - k.r.random() * 0.004), np.array([[lang / n / 2 - 0.004], [0.022], [breed / 2]]) * e, 2, water, 0.004)
    for d in (-breed / 2 + 0.05, 0.0, breed / 2 - 0.05):
        k.balk(PAAL, p(lang / 2, d, y - 0.135), np.array([[lang / 2 - 0.02], [0.09], [0.04]]) * e, 0, water)
    m = max(1, round(lang / 4.5))
    for i in range(m + 1):
        l = np.clip(lang * i / m, 0.16, lang - 0.16)
        for d in (-1, 1):
            o = d * (breed / 2 + 0.07)
            k.buis(PAAL, [p(l, o, peil - 1.8), p(l, o, y + 0.42)], 0.11, 14, water)
            k.buis("wit", [p(l, o, y + 0.42), p(l, o, y + 0.46), p(l, o, y + 0.49)], (0.118, 0.118, 0.05), 14)


def kade(s):
    k = Kade(s)
    kades(k)
    lampen(k)
    if s.nr == 0:
        deurkasten(k)
        cilindervoeten(k)
        huisjes.alles(k)
        k.s = s.godot()      # het huis blijft op zijn plek
        huis(k)
        tuin(k)
        k.s = s
        masten(k, ((1.5, -(s.half + 1.5)), (s.lang - 1.6, -(s.half + 1.5)), (s.lang * 0.55, s.half + 4.3)))
        boei(k, s.lang - 3.4, s.half + 1.5)
        hek(k, 6.0, 30.0, -(s.half + s.breed[0] - 0.06))
        for l, d, op in ((-3.6, s.half + 0.9, -1), (s.lang + 1.9, s.half + 0.9, -1)):
            bedieningskast(k, l, d, op)
        for van, tot, breed, peil, water in (((-852.0, 134.2), (-850.3, 130.0), 1.1, BOEZEM, 1),
                                             ((-850.3, 130.0), (-846.6, 131.5), 1.1, BOEZEM, 1), ((-792.5, 137.8), (-773.0, 138.7), 1.2, PLAS, 2)):
            steiger(k, van, tot, breed, peil, water)
        p = [s.godot().plek(*q, 0)[[0, 2]] for q in STEIGER]
        for a, b in zip(p, p[1:]):
            steiger(k, a, b, STEIGER_BREED, BOEZEM, 1)
    else:
        bergkade.alles(k)
        masten(k, bergkade.MASTEN, 6.0)
        for i in (0.2, 0.7):
            boei(k, s.lang * i, s.half + 2.3)
        for l, op in ((-2.4, -1), (s.lang + 2.4, -1)):
            bedieningskast(k, l, s.half + 1.5, op)
        voorhaven(k)
    k.bewaar("route_kade_%d" % s.nr)
