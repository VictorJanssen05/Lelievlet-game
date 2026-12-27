"""Tekent het doek van alle zeilen: banen, naden, tape, ogen, lelie en zeilnummer, met een kaart van het reliëf.

    python3 unreal/gereedschap/zeildoek.py [voorbeeld|alleen_cijfers]
Draai dit na gereedschap/export.gd, dat zet er de oude tekening uit Godot neer (scripts/render/sail_art.gd). De maten zijn hier dezelfde.
Bron/<zeil>.png         kleur, en in alfa hoeveel licht het doek doorlaat: 255 is één laag, een naad minder, een metalen oog bijna niets
Bron/<zeil>_nr<nr>.png  hetzelfde met het nummer van een boot; "nr" is nodig, want een naam op _1528 ziet Unreal als tegel (UDIM)
Bron/<zeil>_relief.jpg   de bobbels als normaalkaart, voor de bakboordkant
Bron/cijfers.bin         losse cijfers, waarmee het spel jouw eigen nummer op het zeil zet (zeilkern/eigen/zeilnummer.cpp)
Er zitten geen gaatjes voor een bindrif in: gereefd wordt er door de giek te rollen. De nummers komen uit zeilkern/boten/vloot.h.
"""
import os
import re
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "LelievletUnreal", "Bron")
VLOOT = os.path.join(HIER, "..", "zeilkern", "boten", "vloot.h")
MAAT, FIJN = 2048, 2                     # beeldpunten van een plaatje; zoveel keer groter getekend en dan verkleind
TAPE, ZOOM, OGEN = 0.030, 0.022, 0.28      # m: tape en zoom langs de rand, afstand tussen de ogen
LEUVER = {"zeil": 8, "schouw": 9}      # zoveel leuvers houden de fok aan de voorstag, elk door een oog; ook in zeilkern/spel/doekrand.h
NADEN = {4: (0.163, 0.189), 3: (0.20, 0.23)}      # opgemeten op een foto van echte vletten: hoogte van de onderste naad langs het achterlijk en de afstand tot de volgende, in delen; grootzeil en fok
LATTEN = ((0.247, 0.44), (0.483, 0.55), (0.741, 0.42))      # idem: hoogte langs het achterlijk en lengte in m
WIT, ZWART, RVS = (247, 240, 230), (12, 13, 15), (196, 199, 203)
CIJFERS = ((0.41, 0.15), (0.35, 0.09))      # m: hoogte van een nummer en ruimte ertussen, bij minder dan vier cijfers en bij vier
ROOD, WITDOEK = (125, 31, 36), (240, 239, 234)
# maat: zoveel meter is het plaatje; hoeken in delen van het plaatje, van linksonder (zoals uv_front in vlet.json en schouw.json): hals, schoothoorn, top, klauw
ZEILEN = {
    "zeil_groot": (4.580, [(0.58294, 0.0), (0.0, 0.0), (0.20972, 0.98039), (0.58294, 0.57023)]),
    "zeil_fok": (4.081, [(0.0, 0.0), (0.48975, 0.0), (0.31072, 0.98039)]),
    "schouw_zeil_groot": (5.436, [(0.61079, 0.0), (0.0, 0.0), (0.38837, 0.98039), (0.61079, 0.90825)]),
    "schouw_zeil_fok": (4.505, [(0.0, 0.0), (0.48072, 0.0), (0.51217, 0.98039)]),
}


def donker(k, f):
    return tuple(round(q * (1.0 - f)) for q in k)


def eenheid(v):
    return v / max(np.hypot(*v), 1e-9)


class Doek:
    """Een kant van een zeil. Alles in meters, met y omhoog; kleur, licht (alfa) en dikte (reliëf) worden samen getekend."""

    def __init__(self, maat, kleur):
        n = MAAT * FIJN
        self.maat, self.kleur, self.wit = maat, kleur, kleur == WITDOEK
        self.inkt, self.tape = (ZWART, donker(kleur, 0.03)) if self.wit else (WIT, ZWART)
        self.beelden = [Image.new("RGB", (n, n), kleur), Image.new("L", (n, n), 255), Image.new("L", (n, n), 0)]
        self.pen = [ImageDraw.Draw(b) for b in self.beelden]
        self.per_m = n / maat

    def px(self, p):
        return (p[0] * self.per_m, MAAT * FIJN - p[1] * self.per_m)

    def vlak(self, punten, kleur=None, licht=None, dikte=None):
        q = [self.px(p) for p in punten]
        for pen, w in zip(self.pen, (kleur, licht, dikte)):
            if w is not None:
                pen.polygon(q, fill=w)

    def strook(self, a, b, breed, **wat):
        n = np.array([-(b - a)[1], (b - a)[0]])
        n = eenheid(n) * breed * 0.5
        self.vlak([a + n, b + n, b - n, a - n], **wat)

    def stiksel(self, a, b, kleur=None):
        """Een rij steken van 6 mm: van dichtbij los te zien, van ver een dunne lijn."""
        e, lang = eenheid(b - a), np.hypot(*(b - a))
        for s in np.arange(0.0, lang, 0.009):
            self.strook(a + e * s, a + e * min(s + 0.006, lang), 0.0022, kleur=kleur or donker(self.kleur, 0.05 if self.wit else 0.30), dikte=20)

    def schijf(self, p, r, **wat):
        self.vlak([p + r * np.array([np.cos(h), np.sin(h)]) for h in np.linspace(0, 2 * np.pi, 32)], **wat)

    def oog(self, p, r):
        self.schijf(p, r * 1.05, kleur=donker(RVS, 0.45), licht=40, dikte=150)
        self.schijf(p, r * 0.95, kleur=RVS, dikte=230)
        self.schijf(p, r * 0.55, kleur=(24, 24, 27), dikte=40)

    def rand(self, a, b, binnen, breed, kleur, licht, dikte):
        self.vlak([a - binnen * breed, b - binnen * breed, b + binnen * breed, a + binnen * breed], kleur=kleur, licht=licht, dikte=dikte)
        for d in (0.12, 0.88):
            self.stiksel(a + binnen * breed * d, b + binnen * breed * d, donker(kleur, 0.35) if kleur != ZWART else (46, 47, 50))

    def getapet(self, a, b, binnen, ogen=0):
        self.rand(a, b, binnen, TAPE, self.tape, 150 if self.wit else 60, 110)
        n = ogen + 1 if ogen else max(2, int(np.ceil(np.hypot(*(b - a)) / OGEN)))
        for i in range(n + 1):
            self.oog(a + (b - a) * i / n + binnen * TAPE * 0.5, 0.011 if 0 < i < n else 0.018)

    def banen(self, schoot, top, eerste, verder):
        """Banen dwars op het achterlijk, elke rol doek een tikje anders van kleur, met een smalle naad die nauwelijks donkerder is."""
        dwars, lang = eenheid(top - schoot), np.hypot(*(top - schoot))
        langs = np.array([dwars[1], -dwars[0]])
        for i in range(-1, 6):
            m = schoot + dwars * lang * (eerste + verder * i)
            a, b, baan = m - langs * 5.0, m + langs * 5.0, dwars * lang * verder
            self.vlak([a, b, b + baan, a + baan], kleur=donker(self.kleur, 0.010 + 0.008 * np.sin(2.4 * i)))
            self.strook(a, b, 0.012, kleur=donker(self.kleur, 0.05), licht=215, dikte=35)
            self.stiksel(a, b, donker(self.kleur, 0.07 if self.wit else 0.22))

    def hoeklap(self, h, p1, p2, l1, l2):
        """Een extra laag doek in de hoek, l1 en l2 m langs de randen; vooral te zien als het licht erdoor valt."""
        r1, r2 = eenheid(p1 - h) * l1, eenheid(p2 - h) * l2
        boog = [h + r1 * np.cos(f) + r2 * np.sin(f) for f in np.linspace(0, np.pi / 2, 20)]
        self.vlak([h] + boog, kleur=donker(self.kleur, 0.015 if self.wit else 0.10), licht=170, dikte=50)
        for a, b in zip(boog, boog[1:]):
            self.stiksel(a + (h - a) * 0.02, b + (h - b) * 0.02)

    def latzak(self, a, b):
        """Een zak van hetzelfde doek, dus een tint donkerder en niet zwart."""
        self.strook(a, b, 0.045, kleur=donker(self.kleur, 0.03 if self.wit else 0.28), licht=150, dikte=110)
        n = eenheid(np.array([-(b - a)[1], (b - a)[0]])) * 0.019
        for d in (n, -n):
            self.stiksel(a + d, b + d, donker(self.kleur, 0.10 if self.wit else 0.45))

    def label(self, p):
        x, y = np.array([0.080, 0.0]), np.array([0.0, 0.042])
        self.vlak([p - x - y, p + x - y, p + x + y, p - x + y], kleur=WIT, licht=150, dikte=60)
        for hoogte, k in ((0.024, (170, 30, 32)), (-0.024, (32, 56, 140))):
            self.strook(p - x + [0.0, hoogte], p + x + [0.0, hoogte], 0.018, kleur=k)

    def lelie(self, p, hoog, met_v):
        """De lelie van Scouting, met op een vlet de V eronder. Nagetekend van een foto; hoog is het hele teken, p het midden."""
        onder = -54 if met_v else -4
        s, inkt = hoog / (126 - onder), dict(kleur=self.inkt, licht=170, dikte=45)
        c = np.array([p[0], p[1] - s * (126 + onder) / 2])
        midden = [(0, 126), (8, 106), (13, 84), (12, 62), (6, 36), (5, 18), (-5, 18), (-6, 36), (-12, 62), (-13, 84), (-8, 106)]
        blad = [(3, 30), (9, 52), (20, 70), (34, 74), (44, 62), (44, 46), (35, 36), (27, 40), (33, 45), (32, 55), (25, 54), (19, 40), (13, 26), (4, 20)]
        staart = [(-1, 22), (7, 20), (7, 12), (14, 15), (17, 8), (11, 4), (5, 7), (3, -1), (-1, -4)]
        for vorm, rond in ((midden, 3), (blad, 3), (staart, 2)):
            for _ in range(rond):      # hoeken afronden
                vorm = [tuple(np.array(a) * (1 - f) + np.array(b) * f) for a, b in zip(vorm, vorm[1:] + vorm[:1]) for f in (0.2, 0.8)]
            for k in (-1, 1):
                self.vlak([c + s * np.array([1.15 * q[0] * k, q[1]]) for q in vorm], **inkt)
        if met_v:
            self.vlak([c + s * np.array(q) for q in ((-52, 30), (0, -22), (52, 30), (52, 1), (0, -54), (-52, 1))], **inkt)

    def kopie(self):
        ander = Doek.__new__(Doek)
        ander.__dict__.update(self.__dict__)
        ander.beelden = [b.copy() for b in self.beelden]
        ander.pen = [ImageDraw.Draw(b) for b in ander.beelden]
        return ander

    def nummer(self, p, tekst, hoog, tussen, spiegel):
        """Ronde cijfers met ruimte ertussen: de hoekige 95 uit Godot leek van ver op een hakenkruis. Elke kant van het doek is in het
        plaatje gespiegeld; de stuurboordkant wordt bij het bewaren omgedraaid, dus daar staat het nummer hier juist goed om."""
        letter = ImageFont.truetype(os.path.join(BRON, "menu", "fredoka-600.ttf"), 900)
        delen = []
        for c in tekst:
            x0, y0, x1, y1 = letter.getbbox(c)
            d = Image.new("L", (x1 - x0, y1 - y0))
            ImageDraw.Draw(d).text((-x0, -y0), c, 255, font=letter)
            h = round(hoog * self.per_m)
            delen.append(d.resize((round(d.width * h / d.height), h), Image.LANCZOS))
        gat = round(tussen * self.per_m)
        uit = Image.new("L", (sum(d.width for d in delen) + gat * (len(delen) - 1), delen[0].height))
        x = 0
        for d in delen:
            uit.paste(d, (x, 0))
            x += d.width + gat
        uit = uit.transpose(Image.FLIP_LEFT_RIGHT) if spiegel else uit
        mx, my = self.px(p)
        plek = (round(mx - uit.width / 2), round(my - uit.height / 2))
        self.beelden[0].paste(self.inkt, plek, uit)
        self.beelden[1].paste(170, plek, uit)

    def bewaar(self, naam, omdraaien):
        rgb, licht = (b.resize((MAAT, MAAT), Image.BOX) for b in self.beelden[:2])
        rgb.putalpha(licht)
        (rgb.transpose(Image.FLIP_LEFT_RIGHT) if omdraaien else rgb).save(os.path.join(BRON, naam + ".png"))

    def relief(self, naam, hoeken):
        """De dikte van het doek in mm, met kreukels: vage bobbels overal en plooien die uit de hoeken lopen."""
        dik = np.asarray(self.beelden[2].resize((MAAT, MAAT), Image.BOX).filter(ImageFilter.GaussianBlur(1.0)), np.float32) / 255 * 2.2
        rng = np.random.default_rng(7)
        for stap, hoog in ((0.45, 5.0), (0.16, 1.3), (0.06, 0.30)):      # m en mm
            n = max(4, round(self.maat / stap))
            ruis = Image.fromarray(rng.standard_normal((n, n)).astype(np.float32)).resize((MAAT, MAAT), Image.BICUBIC)
            dik += np.asarray(ruis) * hoog
        y, x = np.mgrid[0:MAAT, 0:MAAT].astype(np.float32) / MAAT * self.maat
        midden = np.mean(hoeken, axis=0)
        for h in hoeken:
            dx, dy = x - h[0], (self.maat - y) - h[1]
            r, naar = np.hypot(dx, dy), np.arctan2(*(midden - h)[::-1])
            hoek = np.angle(np.exp(1j * (np.arctan2(dy, dx) - naar)))
            dik += 3.0 * np.minimum(r / 0.25, 1.0) * np.exp(-r / 0.55) * np.cos(hoek * 17.0 + 2.0 * np.sin(hoek * 5.0))
        gy, gx = np.gradient(dik / 1000.0, self.maat / MAAT)
        n = np.dstack([-gx, -gy, np.ones_like(gx)])      # zoals Unreal: groen wijst in het plaatje omlaag
        n /= np.linalg.norm(n, axis=2, keepdims=True)
        Image.fromarray(((n * 0.5 + 0.5) * 255 + 0.5).astype(np.uint8)).save(os.path.join(BRON, naam + "_relief.jpg"), quality=88, subsampling=0)


def teken(zeil, kleur):
    maat, delen = ZEILEN[zeil]
    h = [np.array(q) * maat for q in delen]
    midden, schouw = np.mean(h, axis=0), zeil.startswith("schouw")
    d = Doek(maat, kleur)

    def binnen(a, b):
        n = eenheid(np.array([-(b - a)[1], (b - a)[0]]))
        return n if np.dot(n, midden - a) > 0 else -n

    def zoom(a, b):
        d.rand(a, b, binnen(a, b), ZOOM, donker(kleur, 0.04 if d.wit else 0.12), 130, 90)
    d.banen(h[1], h[2], *NADEN[len(h)])
    if len(h) == 3:
        hals, schoot, top = h
        for q in ((hals, schoot, top, 0.24, 0.24), (schoot, hals, top, 0.36, 0.30), (top, hals, schoot, 0.26, 0.26)):
            d.hoeklap(*q)
        zoom(hals, schoot)
        zoom(schoot, top)
        d.getapet(hals, top, binnen(hals, top), LEUVER["schouw" if schouw else "zeil"])
        d.oog(schoot + eenheid(midden - schoot) * 0.05, 0.016)
        d.label(hals + eenheid(schoot - hals) * 0.36 + binnen(hals, schoot) * 0.12)
        return d, h, None
    hals, schoot, top, klauw = h
    for q in ((hals, schoot, klauw, 0.20, 0.20), (schoot, hals, top, 0.75, 0.42), (top, klauw, schoot, 0.24, 0.24), (klauw, top, hals, 0.20, 0.30)):
        d.hoeklap(*q)
    if not schouw:      # de schouw heeft geen latten
        dwars = eenheid(top - schoot)
        for f, lang in LATTEN:      # net als de naden dwars op het achterlijk
            a = schoot + (top - schoot) * f
            d.latzak(a, a + np.array([dwars[1], -dwars[0]]) * lang)
    d.label(hals + [-0.27, 0.20])
    if d.wit:
        zoom(schoot, top)
    else:
        d.rand(schoot, top, binnen(schoot, top), ZOOM, d.tape, 60, 90)
    if schouw:      # losse broek: het onderlijk heeft een gewone zoom
        zoom(hals, schoot)
    else:
        d.getapet(hals, schoot, binnen(hals, schoot))
    d.getapet(hals, klauw, binnen(hals, klauw))
    d.getapet(klauw, top, binnen(klauw, top))

    def op(y, deel):
        voor = hals[0] if y <= klauw[1] else klauw[0] + (top - klauw)[0] * (y - klauw[1]) / (top - klauw)[1]
        achter = schoot[0] + (top - schoot)[0] * (y - schoot[1]) / (top - schoot)[1]
        return np.array([voor + (achter - voor) * deel, y])
    hoog = top[1]
    d.lelie(op(hoog * (0.60 if schouw else 0.72), 0.5), 0.90 if schouw else 0.66, not schouw)
    return d, h, op(hoog * (0.46 if schouw else 0.585), 0.5 if schouw else 0.55)


def losse_cijfers():
    """Per hoogte (minder dan vier cijfers, en vier) de cijfers 0 tot en met 9: breedte, hoogte en dan de punten."""
    letter = ImageFont.truetype(os.path.join(BRON, "menu", "fredoka-600.ttf"), 900)
    with open(os.path.join(BRON, "cijfers.bin"), "wb") as f:
        for hoog, _ in CIJFERS:
            h = round(hoog * MAAT / ZEILEN["zeil_groot"][0])
            for c in "0123456789":
                x0, y0, x1, y1 = letter.getbbox(c)
                d = Image.new("L", (x1 - x0, y1 - y0))
                ImageDraw.Draw(d).text((-x0, -y0), c, 255, font=letter)
                d = d.resize((round(d.width * h / d.height), h), Image.LANCZOS)
                f.write(bytes(d.size) + d.tobytes())


def main():
    losse_cijfers()
    if "alleen_cijfers" in sys.argv:
        return
    with open(VLOOT, encoding="utf-8") as f:
        vloot = f.read()
    boten = re.findall(r'\{"\w+", "(\d+)"(.*)\}', vloot)
    bootjes = re.findall(r'\{"Bootje \w+", "(\d+)"', vloot)
    for zeil in ZEILEN:
        schouw = zeil.startswith("schouw")
        for voor, kleur in (("", ROOD), ("harderhaven/bootje_", WITDOEK)):      # de Bootjes van de zeilschool hebben witte zeilen
            if schouw and voor:
                continue
            doek, hoeken, plek = teken(zeil, kleur)
            if not voor:
                doek.relief(zeil, hoeken)
            nummers = [] if plek is None else bootjes if voor else [nr for nr, rest in boten if ("true" in rest) == schouw]
            for kant in ("bb", "sb"):
                doek.bewaar("%s%s_%s" % (voor, zeil, kant), kant == "sb")
                for nr in nummers:
                    met = doek.kopie()
                    met.nummer(plek, nr, *CIJFERS[len(nr) >= 4], kant == "bb")
                    met.bewaar("%s%s_%s_nr%s" % (voor, zeil, kant, nr), kant == "sb")
            print(voor + zeil, nummers, flush=True)
            if "voorbeeld" in sys.argv:
                return


if __name__ == "__main__":
    main()
