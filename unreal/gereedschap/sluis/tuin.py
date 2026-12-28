"""De tuin achter het sluishuis en het groene prieel naast de Langepadbrug, naar de dronefoto van Victor en de luchtfoto (PDOK, 8 cm).

De schuur, de vlonder met zijn afdak, het terras en de oprit horen bij Bron/route_kade_0.glb (kade.py), het prieel en het gras tegen de brug bij Bron/route_sluis.glb (brug.py).
De hoogten van de daken komen uit de hoogtekaart (AHN). Hoe het onder de daken eruitziet is een aanname.
Alles staat in de assen van sluizen()[0].godot(): langs (l) en dwars (d), zoals het huis.
"""
import numpy as np

from sluisraster import hoogte

TEGEL, HOUT, PAAL, DEK = "sluis_tegel", "sluis_steigerhout", "sluis_paalhout", "sluis_deksteen"
VAK = 0.25                                            # m
TERRAS = ((-0.4, 10.0), (9.6, 14.4))                  # langs en dwars (m)
PAD = ((-3.6, -0.4), (10.9, 12.0))                    # van het terras naar het water
OPRIT = ((17.9, 27.6), (8.4, 12.6))
SCHUUR = ((0.4, 4.9), (14.5, 18.2), 1.9, 2.42)        # langs, dwars, grond en hoogte van het dak (m)
VLONDER = ((6.4, 10.1), (12.7, 16.3), 2.78)           # langs, dwars, bovenkant (m boven de plas)
PRIEEL = ((49.6, -7.4), 2.0, 1.75)                    # midden, half zo breed, vloer (m boven de plas)
TALUD = ((44.1, 45.9), (5.0, 11.4))                   # hier legde de gemeentekaart een stoep de helling af; in het echt is het gras


def grond(s, langs, dwars, stoffen=("",)):
    """Hoogte van ondergrond.glb op een raster van VAK m: (l, d, hoogte)."""
    l, d = (np.arange(a, b + VAK / 2, VAK) for a, b in (langs, dwars))
    L, D = np.meshgrid(l, d)
    p = s.a + L[..., None] * s.r + D[..., None] * s.q
    x0, z0 = np.floor(p.reshape(-1, 2).min(0) / 0.1).astype(int) - 2
    x1, z1 = np.ceil(p.reshape(-1, 2).max(0) / 0.1).astype(int) + 2
    top = hoogte(("ondergrond.glb",), stoffen, x0, z0, x1 - x0, z1 - z0, 0.1, 6.0)
    return l, d, top[np.floor(p[..., 1] / 0.1).astype(int) - z0, np.floor(p[..., 0] / 0.1).astype(int) - x0]


def kleed(k, stof, langs, dwars, op=0.03, kies=None):
    """Een laagje dat de grond volgt. kies: alleen vakjes waar dit masker (per hoekpunt) aan een van de hoeken waar is."""
    l, d, y = grond(k.s, langs, dwars)
    for i in range(len(d) - 1):
        for j in range(len(l) - 1):
            if kies is not None and not kies[i:i + 2, j:j + 2].any() or y[i:i + 2, j:j + 2].min() < -5:
                continue
            p = [k.s.plek(l[b], d[a], y[a, b] + op) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))]
            n = np.cross(p[3] - p[0], p[1] - p[0])
            k.vlak(stof, p, n * np.sign(n[1]) / np.linalg.norm(n), None if stof == "gras_sluis" else [(l[b], d[a]) for a, b in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j))], tint=0.5)


def rand(k, langs, dwars, kanten="ladb"):
    """Opsluitbanden langs een kleed; l en b zijn de kanten met de kleinste l en d."""
    (l0, l1), (d0, d1) = langs, dwars
    for kant, a, b in (("l", (l0, d0), (l0, d1)), ("a", (l1, d0), (l1, d1)), ("b", (l0, d0), (l1, d0)), ("d", (l0, d1), (l1, d1))):
        if kant not in kanten:
            continue
        a, b = np.array(a), np.array(b)
        n = max(1, round(np.linalg.norm(b - a)))
        q = a + (b - a) * np.arange(n + 1)[:, None] / n
        y = [float(grond(k.s, (u, u + 0.01), (v, v + 0.01))[2][0, 0]) for u, v in q]
        for i in range(n):
            v, w = k.s.plek(*q[i], y[i] + 0.04), k.s.plek(*q[i + 1], y[i + 1] + 0.04)
            r = (w - v) / 2
            opzij = np.cross(r, k.e[1])
            k.balk(DEK, (v + w) / 2 - k.e[1] * 0.10, [r * 0.994, k.e[1] * 0.12, opzij / np.linalg.norm(opzij) * 0.05], af=0.012)


def schuur(k):
    """Grijze schuur met een flauw lessenaarsdak van bitumen en een witte rand aan de kant van het terras."""
    (l0, l1), (d0, d1), y, hoog = SCHUUR
    n = round((d1 - d0) / 0.2)
    k.blok("zwart", (l0 + 0.04, l1 - 0.04), (d0 + 0.04, d1 - 0.04), (y - 0.5, y + hoog - 0.12))
    for l in (l0, l1 - 0.03):
        for i in range(n):
            k.blok("grijs", (l, l + 0.03), (d0 + (d1 - d0) * i / n + 0.004, d0 + (d1 - d0) * (i + 1) / n - 0.004), (y - 0.5, y + hoog - 0.1), af=0.005)
    n = round((l1 - l0) / 0.2)
    for d in (d0, d1 - 0.03):
        for i in range(n):
            k.blok("grijs", (l0 + (l1 - l0) * i / n + 0.004, l0 + (l1 - l0) * (i + 1) / n - 0.004), (d, d + 0.03), (y - 0.5, y + hoog - 0.1), af=0.005)
    k.blok("dakleer", (l0 - 0.12, l1 + 0.12), (d0 - 0.15, d1 + 0.15), (y + hoog - 0.12, y + hoog))
    for i in range(1, 4):
        k.blok("dakleer", (l0 + (l1 - l0) * i / 4 - 0.02, l0 + (l1 - l0) * i / 4 + 0.02), (d0 - 0.15, d1 + 0.15), (y + hoog, y + hoog + 0.02))
    for d in (d0 - 0.18, d1 + 0.15):
        k.blok("wit", (l0 - 0.15, l1 + 0.15), (d, d + 0.03), (y + hoog - 0.16, y + hoog + 0.04), af=0.006)
    m = (l0 + l1) / 2 + 0.8      # de deur, naar het terras
    k.blok("wit", (m - 0.52, m + 0.52), (d0 - 0.03, d0), (y - 0.05, y + 2.1), af=0.008)
    k.blok("groen", (m - 0.45, m + 0.45), (d0 - 0.05, d0), (y, y + 2.03), af=0.008)
    k.blok("wit", (l0 + 0.5, l0 + 1.6), (d0 - 0.04, d0), (y + 1.05, y + 1.85), af=0.006)
    k.blok("glas", (l0 + 0.57, l0 + 1.53), (d0 - 0.045, d0), (y + 1.12, y + 1.78))


def vlonder(k):
    """Houten vlonder tegen het huis, met een licht afdak en twee treden naar het terras."""
    (l0, l1), (d0, d1), y = VLONDER
    n = round((d1 - d0) / 0.145)
    for i in range(n):
        k.blok(HOUT, (l0, l1), (d0 + (d1 - d0) * i / n + 0.003, d0 + (d1 - d0) * (i + 1) / n - 0.003), (y - 0.028, y), nerf=0, af=0.004)
    for l, d in (((l0 - 0.02, l0 + 0.02), (d0, d1)), ((l0, l1), (d0 - 0.02, d0 + 0.02)), ((l0, l1), (d1 - 0.02, d1 + 0.02))):
        k.blok(PAAL, l, d, (y - 0.75, y - 0.03), nerf=2 if l[1] - l[0] < 1 else 0)
    k.blok(HOUT, (l0 + 0.5, l0 + 2.1), (d0 - 0.32, d0 - 0.02), (y - 0.36, y - 0.18), nerf=0, af=0.008)
    a0, b0, b1, t = l1 - 2.3, d0 + 1.5, d1 - 0.1, y + 2.35
    for l, h in ((a0, t), (l1 - 0.06, t + 0.18)):
        for d in (b0, b1):
            k.blok("wit", (l - 0.04, l + 0.04), (d - 0.04, d + 0.04), (y, h))
        k.blok("wit", (l - 0.04, l + 0.04), (b0 - 0.1, b1 + 0.1), (h, h + 0.09), af=0.008)
    for i in range(5):
        d = b0 + (b1 - b0) * i / 4
        k.balk("wit", k.s.plek((a0 + l1) / 2, d, t + 0.19), [k.e[0] * (l1 - a0) / 2 + k.e[1] * 0.09, k.e[1] * 0.03, k.e[2] * 0.025])
    k.balk("glas", k.s.plek((a0 + l1) / 2 - 0.1, (b0 + b1) / 2, t + 0.235), [k.e[0] * ((l1 - a0) / 2 + 0.12) + k.e[1] * 0.095, k.e[1] * 0.008, k.e[2] * ((b1 - b0) / 2 + 0.12)])
    m, c = (l0 + 1.0, d0 + 2.3), "zwart"      # een ronde tafel met vier krukken
    k.pijp(c, [(*m, y), (*m, y + 0.72)], 0.03, 10)
    k.pijp(c, [(*m, y + 0.70), (*m, y + 0.73)], 0.5, 24)
    for h in np.arange(4) * np.pi / 2 + 0.6:
        q = (m[0] + 0.78 * np.cos(h), m[1] + 0.78 * np.sin(h))
        k.pijp(c, [(*q, y), (*q, y + 0.44)], 0.02, 8)
        k.pijp(HOUT, [(*q, y + 0.42), (*q, y + 0.46)], 0.18, 16)


def tuin(k):
    kleed(k, TEGEL, *TERRAS)
    rand(k, *TERRAS, "ld")
    kleed(k, TEGEL, *PAD)
    rand(k, *PAD, "bd")
    kleed(k, TEGEL, *OPRIT)
    rand(k, *OPRIT, "bd")
    schuur(k)
    vlonder(k)


def talud(k):
    stoep = grond(k.s, *TALUD, ("stoep",))[2]
    kleed(k, "gras_sluis", *TALUD, kies=stoep > grond(k.s, *TALUD)[2] - 0.01)


def prieel(k):
    """Vierkant prieel van groen zeildoek, een kwartslag gedraaid, op een houten vloer aan de waterkant."""
    (l, d), r, y = PRIEEL
    m, s = np.array((l, d)), k.s
    u, v = np.array((1, 1)) / np.sqrt(2), np.array((-1, 1)) / np.sqrt(2)
    U, V = (k.e[0] * q[0] + k.e[2] * q[1] for q in (u, v))
    p = lambda a, b, h: s.plek(*(m + u * a + v * b), y + h)
    n = round(2 * (r + 0.35) / 0.15)
    for i in range(n):
        b = -(r + 0.35) + (i + 0.5) * 2 * (r + 0.35) / n
        k.balk(HOUT, p(0, b, -0.02), [U * (r + 0.35), k.e[1] * 0.02, V * ((r + 0.35) / n - 0.003)], 0, 2)
    for a in (-r - 0.2, 0, r + 0.2):
        k.balk(PAAL, p(a, 0, -0.13), [U * 0.04, k.e[1] * 0.09, V * (r + 0.3)], 2, 2)
        for b in (-r - 0.1, 0, r + 0.1):
            k.buis(PAAL, [p(a, b, -y - 1.2), p(a, b, -0.05)], 0.07, 10, 2)
    for a, W in ((-1, V), (1, V), (-1, U), (1, U)):      # planken onder de vloer, tot op de grond
        N = U if W is V else V
        for i in range(8):
            k.balk(PAAL, s.plek(*m, y - 0.14 - 0.19 * i) + N * a * (r + 0.33), [W * (r + 0.35), k.e[1] * 0.092, N * 0.014], 0, 2, 0.006)
    hoog, kap, top = 2.52, 2.72, 2.92
    for q, (N, W) in enumerate(((U, V), (V, -U), (-U, -V), (-V, U))):
        c = p(0, 0, 0)
        w = lambda o, h, x: c + N * x + W * o + k.e[1] * h      # x: van het midden af
        h = np.linspace(-r, r, 25)
        x = r + 0.025 * np.cos(h * np.pi * 3)      # het doek hangt in flauwe plooien
        for i in range(24):
            f = [w(h[i], 0.02, x[i]), w(h[i + 1], 0.02, x[i + 1]), w(h[i + 1], hoog, x[i + 1]), w(h[i], hoog, x[i])]
            helling = (x[i + 1] - x[i]) / (h[i + 1] - h[i])
            k.vlak("tentdoek", f, (N - W * helling) / np.hypot(1, helling), tint=0.5)
        k.buis("zink", [w(r, 0, r), w(r, hoog, r)], 0.03, 10)
        R = r + 0.14
        for h0, x0, h1, x1 in ((hoog - 0.02, R, kap, 0.95), (kap + 0.05, 1.05, top, 0.0)):
            f = [w(-x0, h0, x0), w(x0, h0, x0)] + ([w(x1, h1, x1), w(-x1, h1, x1)] if x1 else [w(0, h1, 0)])
            nn = N * (h1 - h0) + k.e[1] * (x0 - x1)
            k.vlak("tentdak", f, nn / np.linalg.norm(nn), tint=0.5)
        k.balk("tentdak", w(0, hoog - 0.12, R), [W * R, k.e[1] * 0.11, N * 0.006])      # de rand die omlaag hangt
        k.balk("tentdak", w(0, kap + 0.02, 1.05), [W * 1.05, k.e[1] * 0.035, N * 0.006])


def bij_de_brug(k):
    s, k.s = k.s, k.s.godot()
    talud(k)
    prieel(k)
    k.s = s
