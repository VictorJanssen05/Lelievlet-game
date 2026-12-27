"""Wat er op het haventerrein staat en wat je vanaf het water ziet, naar de luchtfoto's van 2023 en later (PDOK)."""
import numpy as np

from terreinplek import DEK, KADE

HOUT, PAAL = "sluis_steigerhout", "sluis_paalhout"
TAFELS = [(-5.6, -1.9, 65.0), (-5.6, 39.2, 0.0), (-8.6, 41.4, 90.0)]      # d, a, draaiing: Stella Maris en het terras van de watersportvereniging
BANKEN = [(-1.7, 17.3, 0.0), (-3.6, 27.2, 0.0)]                          # langs het haventje en op het gras; je kijkt over het water
VUUR = (-4.3, -7.8)
# soort (nummer in boomsoorten van scene.json), d, a, hoogte, breedte: de struiken op de grens met Stella Maris
STRUIKEN = [(6, -7.4, 1.2, 0.24, 0.26), (7, -5.6, 1.35, 0.20, 0.24), (6, -3.9, 1.1, 0.17, 0.21), (7, -2.4, 1.3, 0.13, 0.17)]


def veranda(t):
    """Houten vlonder voor het gebouw van Stella Maris, met een wit hek eromheen."""
    d0, d1, a0, a1, y = -9.95, -7.75, -18.4, -10.1, KADE + 0.32
    n = round((a1 - a0) / 0.15)
    for i in range(n):
        t.blok(HOUT, (d0, d1), (a0 + (a1 - a0) * i / n + 0.003, a0 + (a1 - a0) * (i + 1) / n - 0.003), (y - 0.04, y + t.r.uniform(-0.003, 0.0)), nerf=0)
    t.blok(PAAL, (d1 - 0.06, d1 - 0.01), (a0, a1), (KADE - 0.02, y - 0.04), nerf=2)
    for a in (a0 + 0.01, a1 - 0.06):
        t.blok(PAAL, (d0, d1), (a, a + 0.05), (KADE - 0.02, y - 0.04), nerf=0)
    trap = (-13.6, -12.0)      # hier loop je naar binnen
    for x, w in ((d1, 0.35), (d1 + 0.34, 0.0)):
        t.blok(HOUT, (x, x + 0.34), (*trap,), (KADE, KADE + 0.16 if w else KADE + 0.02), nerf=2)
    stukken = [((d1 - 0.05, a0 + 0.05), (d1 - 0.05, trap[0])), ((d1 - 0.05, trap[1]), (d1 - 0.05, a1 - 0.05)), ((d0 + 0.1, a0 + 0.05), (d1 - 0.05, a0 + 0.05)), ((d0 + 0.1, a1 - 0.05), (d1 - 0.05, a1 - 0.05))]
    for van, tot in stukken:
        van, tot = np.array(van), np.array(tot)
        lang = np.linalg.norm(tot - van)
        n = max(1, round(lang / 1.4))
        for i in range(n + 1):
            p = van + (tot - van) * i / n
            t.blok("wit", (p[0] - 0.035, p[0] + 0.035), (p[1] - 0.035, p[1] + 0.035), (y, y + 1.0))
        for h, dik in ((0.96, 0.045), (0.60, 0.03), (0.28, 0.03)):
            p, q = np.minimum(van, tot), np.maximum(van, tot)
            t.blok("wit", (p[0] - dik * 0.6, q[0] + dik * 0.6), (p[1] - dik * 0.6, q[1] + dik * 0.6), (y + h - dik, y + h + dik))


def balkbank(t, d, a, graden, lang=2.2, stof=PAAL):
    """Een zware plank op twee blokken."""
    h = np.radians(graden)
    t.scheef(stof, (d, a, KADE + 0.43), (lang / 2, 0.035, 0.15), graden, nerf=0, af=0.01)
    for l in (-lang * 0.36, lang * 0.36):
        t.scheef(PAAL, (d + l * np.cos(h), a + l * np.sin(h), KADE + 0.195), (0.10, 0.20, 0.13), graden, nerf=1)


def vuurplaats(t):
    """Banken om de vuurplaats van Stella Maris (de stenen zitten in haven_0.glb), as en een stapel hout."""
    d, a = VUUR
    for hoek, straal in ((62, 2.15), (118, 2.15), (8, 2.35)):
        h = np.radians(hoek)
        balkbank(t, d + straal * np.cos(h), a + straal * np.sin(h), hoek + 90)
    rond = np.linspace(0, 2 * np.pi, 15)[:-1]
    t.vlak("as", [t.s.plek(d + 0.62 * np.cos(q), a + 0.62 * np.sin(q), KADE + 0.035) for q in rond], (0, 1, 0))
    for i in range(6):
        h = np.radians(i * 60 + t.r.uniform(-15, 15))
        t.pijp("kool", [(d + 0.42 * np.cos(h), a + 0.42 * np.sin(h), KADE + 0.07), (d + 0.05 * np.cos(h), a + 0.05 * np.sin(h), KADE + 0.34)], 0.045, 7)
    houtstapel(t, -8.3, -9.4, 1.5, 0.75)


def houtstapel(t, d, a, lang, hoog):
    """Haardhout tussen twee paaltjes, met de koppen naar het water."""
    for z in (-lang / 2, lang / 2):
        t.blok(PAAL, (d - 0.04, d + 0.04), (a + z - 0.04, a + z + 0.04), (KADE, KADE + hoog + 0.1), nerf=1)
    y, rij = KADE + 0.07, 0
    while y < KADE + hoog:
        for z in np.arange(-lang / 2 + 0.11 + 0.07 * (rij % 2), lang / 2 - 0.1, 0.142):
            x = t.r.uniform(-0.03, 0.03)
            t.pijp(PAAL, [(d - 0.2 + x, a + z, y), (d + 0.2 + x, a + z, y)], t.r.uniform(0.058, 0.070), 8)
        y += 0.122
        rij += 1


def balken(t, d, a, lang=4.0):
    """Stapel lange balken op klossen, in de noordhoek."""
    for x in (-1.3, 1.3):
        t.blok(PAAL, (d - 0.5, d + 0.5), (a + x - 0.05, a + x + 0.05), (KADE, KADE + 0.10), nerf=0)
    for laag in range(3):
        for i in range(5 - laag):
            m = d - 0.38 + i * 0.19 + laag * 0.08
            v = t.r.uniform(-0.25, 0.25)
            t.blok(HOUT, (m - 0.08, m + 0.08), (a - lang / 2 + v, a + lang / 2 + v), (KADE + 0.10 + laag * 0.125, KADE + 0.22 + laag * 0.125), nerf=2, af=0.008)


def pallets(t, d, a, aantal, graden):
    h = np.radians(graden)
    p = lambda l, z: (d + l * np.cos(h) - z * np.sin(h), a + l * np.sin(h) + z * np.cos(h))
    for i in range(aantal):
        y, g = KADE + i * 0.145, graden + t.r.uniform(-3, 3)
        for z in (-0.35, 0.0, 0.35):
            t.scheef(HOUT, (*p(0, z), y + 0.055), (0.60, 0.05, 0.045), g, nerf=0)
        for l in np.linspace(-0.55, 0.55, 7):
            t.scheef(HOUT, (*p(l, 0), y + 0.118), (0.05, 0.011, 0.40), g, nerf=2)


def kuipen(t):
    """Witte bakken en een krat bij de kade van Maasgroep 18."""
    for d, a, g, l, b, h in ((-2.3, 3.3, 8, 0.60, 0.40, 0.50), (-1.35, 4.0, -12, 0.42, 0.42, 0.62)):
        t.scheef("wit", (d, a, KADE + h / 2), (l, h / 2, b), g, af=0.05)
        t.scheef("grijs", (d, a, KADE + h + 0.02), (l + 0.02, 0.025, b + 0.02), g, af=0.015)
    pallets(t, -1.5, 13.9, 1, 4)
    for i, (d, a) in enumerate(((-1.75, 13.75), (-1.2, 14.0))):      # kratten met lijnen en zwemvesten
        t.scheef("blauw" if i else "grijs", (d, a, KADE + 0.145 + 0.14), (0.24, 0.14, 0.19), 4 + i * 9, af=0.012)
        for j in range(5):
            q = np.linspace(0, 2 * np.pi, 13)
            t.pijp("touw" if i else "oranje", [(d + 0.13 * np.cos(w) + 0.02 * j, a + 0.10 * np.sin(w), KADE + 0.44 + 0.012 * j) for w in q], 0.018, 6)


def banden(t):
    """Drie autobanden bij de rand van de kade: daar leg je een boot tegenaan."""
    for d, a in ((-0.95, -18.7), (-0.98, -17.6), (-1.02, -16.3)):
        q = np.linspace(0, 2 * np.pi, 19)
        t.pijp("band", [(d + 0.22 * np.cos(w), a + 0.22 * np.sin(w), KADE + 0.085) for w in q], 0.085, 10, dicht=False)


def boei(t, d, a, y):
    """Reddingsboei op een rood-witte paal, naar het water gekeerd."""
    for i in range(6):
        t.pijp("rood" if i % 2 == 0 else "wit", [(d, a, y + i * 0.25), (d, a, y + (i + 1) * 0.25)], 0.038, 12)
    h = np.arange(25) / 24 * 2 * np.pi
    for i in range(8):
        t.pijp("wit" if i % 2 else "oranje", [(d + 0.10, a + 0.25 * np.cos(z), y + 1.12 + 0.25 * np.sin(z)) for z in h[i * 3:i * 3 + 4]], 0.055, 10, dicht=False)


def boeien(t):
    """Waar de steigers beginnen, en op de hoek van de kop van de onderste steiger, zoals op de luchtfoto."""
    boei(t, -0.70, -14.0, KADE)
    boei(t, -0.85, 14.9, KADE)
    boei(t, 38.25, 12.75, DEK)


def alles(t):
    veranda(t)
    vuurplaats(t)
    balken(t, -1.75, -30.6)
    pallets(t, -6.9, 0.55, 5, 78)
    kuipen(t)
    banden(t)
    boeien(t)
