"""De stuurhut van de Avontuur in losse delen: vaste onderkant, ramen die plat kunnen, zijwanden die zakken, deuren, en het dak met zonnepanelen.

Buiten komt alles uit de scan. Van binnen is er geen scan: stuurstand, meters en kastjes zijn die van het vorige model (binnen.npz), op hun plek geschoven.
"""
import os

import numpy as np
from shapely.geometry import Polygon, box

from opbouw import BASIS
from vormen import Bak, draai, rond

HIER = os.path.dirname(os.path.abspath(__file__))
VOOR, ACHTER, BREED = -5.73, -7.75, 1.06      # m, buitenkant van de wanden
RAAM, TOP = 2.19, 3.28                        # onderkant van de ramen en bovenkant van de wanden
DEUR = (-7.03, -6.48)
MIDDEN = (VOOR + ACHTER) / 2
DIK = 0.035
SCHUIF_VOOR, SCHUIF_ACHTER = -0.78, -0.54     # zover staat het binnenwerk naar achteren tegenover het vorige model
DAK = (MIDDEN, 3.28, 0.0)
DAK_VOORUIT = 3.52                            # m: met de hut omlaag ligt het hele dak op het beige dak van de kajuit, net voor de platte voorruit; hoe hoog staat in zeilkern/spel/vlet_avontuur.cpp
PLEK = {"voorraam": (VOOR, RAAM, 0.0), "achterraam": (ACHTER, RAAM, 0.0), "dak": DAK}
ONDER, BOVEN = "hutrood", "hutbruin"


def spiegel(g):
    return Polygon([(-x, y) for x, y in g.exterior.coords], [[(-x, y) for x, y in i.coords] for i in g.interiors])


def paneel(b, ruiten, glas, vlak, nul, u, stof=BOVEN, dik=DIK):
    """Wand met ramen in rubber; nul en u leggen (x, y) op de buitenkant, y is omhoog."""
    nul, u, v = np.asarray(nul, float), np.asarray(u, float), np.array((0.0, 1.0, 0.0))
    n = np.cross(u, v)
    for r in ruiten:
        vlak = vlak.difference(r)
    b.plaat(stof, vlak, nul, u, v, dik=dik)
    for r in ruiten:
        b.plaat("rubber", r.buffer(0.026).difference(r.buffer(-0.012)), nul + n * 0.010, u, v, dik=dik + 0.018)
        glas.plaat("ruit", r, nul - n * 0.012, u, v)


def ruit(x0, x1):
    return rond(x0, 2.35 - RAAM, x1, 3.215 - RAAM, 0.085)


def wanden():
    """Voorraam en achterraam, scharnierend aan de onderkant; hun oorsprong ligt op de rand van de onderbouw."""
    uit = {}
    hoog = TOP - RAAM
    for naam, u in (("voorraam", (0, 0, -1)), ("achterraam", (0, 0, 1))):
        b, glas = Bak(), Bak()
        paneel(b, [ruit(-0.93, -0.42), ruit(-0.255, 0.255), ruit(0.42, 0.93)], glas, box(-BREED + 0.036, 0, BREED - 0.036, hoog), (0, 0, 0), u)
        if naam == "achterraam":
            b.tekst("wit", "4822BROTT1930", (-0.004, 0.022, -0.70), u, (0, 1, 0), 0.105, 1.36, vet="Serif-Bold")
            for z in (-0.36, 0.27):
                b.doos("hutrood", (-0.055, 0.86, z - 0.025), (0, 1.05, z + 0.025))
        uit[naam], uit[naam + "_glas"] = b, glas
    return uit


def zijden():
    uit = {}
    hoog = TOP - RAAM
    for k, kant in (("bb", -1), ("sb", 1)):
        b, glas = Bak(), Bak()      # oorsprong: midden van de hut, onderkant van de ramen
        u = (kant, 0, 0)
        zet = (lambda g: g) if kant > 0 else spiegel
        vlak = box(ACHTER - MIDDEN, 0, VOOR - MIDDEN, hoog).difference(box(DEUR[0] - MIDDEN, -1, DEUR[1] - MIDDEN, hoog - 0.03))
        paneel(b, [zet(ruit(-7.66 - MIDDEN, -7.15 - MIDDEN)), zet(ruit(-6.40 - MIDDEN, -5.84 - MIDDEN))], glas, zet(vlak), (0, 0, 0), u)
        uit["zijwand_" + k], uit["zijwand_" + k + "_glas"] = b, glas
        b, glas = Bak(), Bak()      # oorsprong: het scharnier, op de hoogte van het water
        lang = DEUR[1] - DEUR[0]
        paneel(b, [zet(rond(-lang + 0.075, 2.35, -0.075, 3.215, 0.085))], glas, zet(box(-lang + 0.004, RAAM + 0.004, -0.004, TOP - 0.035)), (0, 0, 0), u, dik=0.03)
        uit["bovendeur_" + k], uit["bovendeur_" + k + "_glas"] = b, glas
        b = Bak()
        b.plaat(ONDER, zet(box(-lang + 0.004, BASIS + 0.03, -0.004, RAAM - 0.002)), (0, 0, 0), u, (0, 1, 0), dik=0.03)
        b.doos("wit", (-lang + 0.035, 2.09, 0.0), (-lang + 0.075, 2.13, 0.045 * kant), 0.012)
        for y in (1.45, 2.02):
            b.draaivorm("hutrood", [(y - 0.045, 0.0), (y - 0.045, 0.012), (y + 0.045, 0.012), (y + 0.045, 0.0)], (0.0, 0, 0.008 * kant), hoeken=8)
        uit["deur_" + k] = b
    return uit


def onderkant():
    """De vaste rode wanden, de vloer en wat er binnen staat; hoort bij de romp."""
    b = Bak()
    for kant in (-1, 1):
        zet = (lambda g: g) if kant > 0 else spiegel
        for x0, x1 in ((ACHTER, DEUR[0]), (DEUR[1], VOOR)):
            b.plaat(ONDER, zet(box(x0, 1.0, x1, RAAM)), (0, 0, BREED * kant), (kant, 0, 0), (0, 1, 0), dik=0.03)
        b.doos("zwart", (DEUR[0], 1.0, (BREED - 0.035) * kant), (DEUR[1], BASIS + 0.025, (BREED + 0.01) * kant))
        b.doos(ONDER, (-6.44, BASIS, (BREED - 0.002) * kant), (-6.42, RAAM, (BREED + 0.006) * kant), 0.002)
    b.plaat(ONDER, box(-BREED + 0.03, 1.0, BREED - 0.03, RAAM), (VOOR, 0, 0), (0, 0, -1), (0, 1, 0), dik=0.03)
    b.plaat(ONDER, box(-BREED + 0.03, 1.0, BREED - 0.03, RAAM), (ACHTER, 0, 0), (0, 0, 1), (0, 1, 0), dik=0.03)
    b.net(ONDER, np.array([[(ACHTER - 0.002, 2.10, z), (ACHTER - 0.13, 1.72, z)] for z in (-BREED, BREED)]))      # schuine voet achter
    for z in (-BREED, BREED):      # en de zijkanten daarvan
        b.erbij(ONDER, [(ACHTER, 2.10, z), (ACHTER - 0.13, 1.72, z), (ACHTER, 1.72, z)], [[0, 1, 2] if z > 0 else [2, 1, 0]])
    b.doos(ONDER, (VOOR, 1.95, -0.30), (VOOR + 0.05, 1.98, 0.05))
    b.doos(ONDER, (VOOR, 1.42, -0.26), (VOOR + 0.03, 1.95, 0.01))
    return b


def binnen(stoffen):
    """Stuurstand, lessenaar, meters en kastjes uit het vorige model, met hun eigen kleuren."""
    b = Bak()
    d = np.load(os.path.join(HIER, "binnen.npz"))
    for naam in [k[2:] for k in d.files if k.startswith("p_")]:
        b.delen[naam] = [(d["p_" + naam].astype(float), d["n_" + naam].astype(float), np.zeros((len(d["p_" + naam]), 2)))]
        if "k_" + naam not in d:      # een stof die het schip al heeft
            continue
        kleur = d["k_" + naam]
        stoffen[naam] = dict(pbrMetallicRoughness=dict(baseColorFactor=[float(q) for q in kleur[:3]] + [1.0], roughnessFactor=float(kleur[3]), metallicFactor=float(kleur[4])))
    return b


def dak():
    """Dak onder grijs zeildoek, met vijf zonnepanelen, een balk met lampen en twee eindjes touw. Oorsprong: DAK."""
    b = Bak()
    x0, x1, z1 = -7.93 - MIDDEN, -5.36 - MIDDEN, 1.17
    b.doos(BOVEN, (x0 + 0.10, -0.004, -BREED - 0.02), (x1 - 0.12, 0.05, BREED + 0.02))
    u, t = np.linspace(0, 1, 25), np.linspace(-1, 1, 21)
    rng = np.random.default_rng(5)
    vouw = rng.random((21, 25)) * 0.008
    x, z = np.meshgrid(x0 + (x1 - x0) * u, z1 * t)
    rand = np.maximum(np.abs(t)[:, None] * np.ones(25), np.abs(2 * u - 1)[None, :] * np.ones((21, 1)))
    y = 0.075 + 0.035 * (1 - t[:, None] ** 2) + vouw - 0.045 * np.clip((rand - 0.93) / 0.07, 0, 1) ** 2
    b.net("zeil", np.stack([x, y, z], -1), om=True)
    b.net("zeil", np.stack([x, y - 0.03, z], -1))
    kader = [(0, k) for k in range(25)] + [(j, 24) for j in range(21)] + [(20, k) for k in range(24, -1, -1)] + [(j, 0) for j in range(20, -1, -1)]
    g = np.array([(x[q], y[q], z[q]) for q in kader])
    b.net("zeil", np.stack([g, g - (0, 0.03, 0)]))
    # panelen: midden (x, z), lang, breed, hoek
    for mx, mz, lang, breed, hoek in ((-5.88, -0.47, 1.30, 0.60, 83), (-6.93, -0.27, 1.32, 0.67, 6), (-7.13, 0.55, 0.78, 0.64, 2), (-6.13, 0.62, 1.30, 0.62, 3)):
        c, s = np.cos(np.radians(hoek)), np.sin(np.radians(hoek))
        a, e = np.array((c, 0, -s)), np.array((s, 0, c))
        hoog = 0.128 + 0.018 * (hoek == 83)
        nul = np.array((mx - MIDDEN, hoog, mz))
        m = np.stack([a, (0, 1, 0), e], 1)
        b.doos("staal", nul - (lang / 2, 0.028, breed / 2), nul + (lang / 2, -0.001, breed / 2), 0.003, m=m, om=nul)
        q = np.array([nul - a * lang / 2 - e * breed / 2, nul - a * lang / 2 + e * breed / 2, nul + a * lang / 2 + e * breed / 2, nul + a * lang / 2 - e * breed / 2])
        b.erbij("zonnepaneel", q, [[0, 1, 2], [0, 2, 3]], uv=[(0, 1), (1, 1), (1, 0), (0, 0)])
    q = np.linspace(0, 1, 14)
    b.buis("touw", np.stack([-6.55 - MIDDEN + 0.42 * q, 0.13 + 0 * q, -0.98 + 0.16 * np.sin(q * 5)], 1), 0.020, 8)
    b.buis("touw", np.stack([-7.55 - MIDDEN + 0.45 * q, 0.125 + 0 * q, -0.60 - 0.20 * q ** 2], 1), 0.020, 8)
    bx = -8.03 - MIDDEN      # balk achter het dak
    b.buis("hutrood", [(bx, 0.10, -0.92), (bx, 0.09, 0.78)], 0.024, 8)
    for z in (-0.35, 0.30):
        b.doos("hutrood", (bx - 0.02, -0.03, z - 0.025), (x0 + 0.16, 0.08, z + 0.025))
    for z, h in ((-0.79, 0.16), (-0.51, 0.18)):
        b.draaivorm("zwart", [(0.0, 0.0), (0.0, 0.030), (h * 0.5, 0.030), (h * 0.55, 0.042), (h * 0.9, 0.042), (h, 0.0)], (bx, 0.11, z), hoeken=12)
    b.draaivorm("wit", [(0.0, 0.0), (0.0, 0.034), (0.07, 0.034), (0.085, 0.0)], (bx, 0.12, -0.15), hoeken=12)
    b.buis("wit", [(bx, 0.10, 0.27), (bx - 0.01, 0.80, 0.275)], [0.007, 0.003], 6)
    return b


def maak():
    return {**wanden(), **zijden(), "dak": dak()}


def plekken():
    """Waar de oorsprong van elk deel zit, in het schip of in zijn ouder."""
    uit = dict(PLEK)
    for k, kant in (("bb", -1), ("sb", 1)):
        uit["zijwand_" + k] = (MIDDEN, RAAM, BREED * kant)
        uit["deur_" + k] = (DEUR[1], 0.0, BREED * kant)
        uit["bovendeur_" + k] = (DEUR[1] - MIDDEN, -RAAM, 0.0)
    return uit
