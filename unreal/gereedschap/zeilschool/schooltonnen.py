"""Het tonnendepot van Rijkswaterstaat naast de zeilschool: honderden felgekleurde boeien in rijen, je herkent de haven er al van ver aan. Naar de luchtfoto van 2023."""
import numpy as np

from schoolgrond import foto
from schoolplek import KADE

# van, tot (punten op de foto), kleur, aantal, rijen, afstand tussen de rijen (m), hoogte (m)
RIJEN = [
    ((640, 1066), (592, 1090), "rood", 6, 2, 1.4, 2.5), ((582, 1094), (525, 1122), "rood", 8, 1, 1.4, 2.2), ((578, 1112), (522, 1140), "groen", 8, 1, 1.4, 2.2),
    ((534, 1146), (470, 1178), "groen", 9, 1, 1.4, 2.4), ((455, 1186), (412, 1206), "rood", 6, 1, 1.4, 2.4), ((384, 1222), (236, 1304), "geel", 18, 2, 1.5, 2.8),
    ((165, 1350), (112, 1376), "groen", 7, 2, 1.4, 2.2),
    ((492, 928), (440, 958), "geel", 7, 3, 1.1, 1.5), ((424, 968), (384, 992), "rood", 6, 3, 1.1, 1.6), ((372, 1000), (304, 1040), "geel", 9, 3, 1.1, 1.6),
    ((294, 1046), (276, 1058), "groen", 3, 4, 1.1, 1.6), ((264, 1064), (238, 1082), "rood", 4, 4, 1.1, 1.8), ((226, 1088), (204, 1102), "geel", 3, 3, 1.3, 2.2), ((192, 1108), (176, 1120), "groen", 3, 3, 1.3, 2.2),
    ((146, 1100), (96, 1062), "geel", 7, 4, 1.2, 1.8), ((86, 1050), (48, 1020), "rood", 6, 4, 1.2, 2.2), ((40, 1010), (12, 988), "groen", 4, 3, 1.2, 2.2)]
KANT = 1.1      # m verder van de kant dan op de foto: de toppen hangen daar over het riet
KLEUR = {"rood": "tonrood", "groen": "tongroen", "geel": "tongeel"}


def ton(t, x, z, kleur, hoog):
    """rood is stomp, groen spits, geel een bol met een kruis erop. Ze staan op hun voet: het deel dat anders onder water zit."""
    r = 0.17 * hoog
    if kleur == "rood":
        vorm = [(0.55, 0.0), (0.55, 0.10), (1.0, 0.16), (1.0, 0.46), (0.62, 0.50), (0.60, 0.97), (0.52, 1.0)]
    elif kleur == "groen":
        vorm = [(0.55, 0.0), (0.55, 0.10), (1.0, 0.16), (1.0, 0.46), (0.70, 0.52), (0.16, 0.98), (0.05, 1.0)]
    else:
        vorm = [(0.55, 0.0), (0.55, 0.10), (1.0, 0.16), (1.0, 0.46), (0.62, 0.52), (0.34, 0.80), (0.30, 0.84)]
    scheef = t.r.uniform(-0.03, 0.03, 2) * hoog
    p = lambda f: (x + scheef[0] * f, z + scheef[1] * f, KADE + f * hoog)
    t.pijp(KLEUR[kleur], [p(f) for _, f in vorm], [r * w for w, _ in vorm], 12)
    t.pijp("aanslag", [p(0.155), p(0.31)], (r * 1.004, r * 1.004), 12, dicht=False)      # vuil tot waar het water stond
    if kleur == "geel":
        for op in (-1, 1):
            a, b = p(0.84), p(1.0)
            t.pijp(KLEUR[kleur], [(a[0] - 0.12 * op, a[1], a[2]), (b[0] + 0.12 * op, b[1], b[2])], 0.022, 6)


def alles(t):
    g, nr, n = t.s.gebied, soort_nummers(), 0
    for van, tot, kleur, aantal, rijen, om, hoog in RIJEN:
        a, b = (np.array(foto(*q)) for q in (van, tot))
        e = (b - a) / np.linalg.norm(b - a)
        dwars = np.array([-e[1], e[0]])
        dwars *= np.sign(dwars @ (np.array(foto(250, 1190)) - a))      # naar het midden van het depot
        for rij in range(rijen):
            for i in range(aantal):
                p = a + (b - a) * (i + 0.5 * (rij % 2)) / max(aantal - 1, 1) + dwars * (om * rij + KANT) + t.r.uniform(-0.12, 0.12, 2)
                if int(g.op(g.soort, *p, 2)) in nr:      # niet op het gras of in de heg
                    continue
                t.s.zet(*p)
                ton(t, *p, kleur, hoog * t.r.uniform(0.95, 1.05))
                n += 1
    print(n, "tonnen")


def soort_nummers():
    from soortkaart import NR
    return {NR[n] for n in ("gras", "bosgrond", "planten", "klinkers", "sloot")}
