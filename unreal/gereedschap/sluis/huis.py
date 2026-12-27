"""Het sluishuis bij het Kralingseverlaat: grijs met een oranje pannendak en witte kozijnen (foto's van Victor). Komt in Bron/route_kade_0.glb.

De omtrek en de hoogten zijn die van het huis in de kaart (3D BAG); het effen huis uit de stad gaat weg in gereedschap/grond/sluis.py.
"""
import numpy as np

GEVEL, DAK = "sluis_gevel", "sluis_dakpannen"
GROND = 2.12                                       # m boven de plas
L0, L1, D0, D1 = 10.2, 17.5, 8.15, 13.9            # hoofdhuis: langs en dwars
GOOT, NOK, MIDDEN = 7.86, 9.56, 11.02
V1, VD, VGOOT = 13.4, 17.05, 5.91                  # aanbouw aan de achterkant, onder hetzelfde dakvlak
OVER = 0.32                                        # m overstek


def _muur(k, p, n):
    """Vlakke muur met hoekpunten (l, d, y) en een richting naar buiten (l, d)."""
    p = [k.s.plek(*q) for q in p]
    n = k.e[0] * n[0] + k.e[2] * n[1]
    langs = np.cross(n, [0, 1, 0])
    k.vlak(GEVEL, p, n, [(q @ langs, -q[1]) for q in p], tint=0.5)


def _dakvlak(k, l0, l1, laag, hoog):
    """laag en hoog: (d, y). Pannen op een plaat met een witte boeirand."""
    lengte = np.hypot(laag[0] - hoog[0], laag[1] - hoog[1])
    langs = (k.e[2] * (hoog[0] - laag[0]) + k.e[1] * (hoog[1] - laag[1])) / lengte
    n = np.cross(k.e[0], langs)
    n = n if n[1] > 0 else -n
    m = k.s.plek((l0 + l1) / 2, (laag[0] + hoog[0]) / 2, (laag[1] + hoog[1]) / 2)
    k.balk("wit", m - n * 0.02, [k.e[0] * (l1 - l0) / 2, langs * lengte / 2, n * 0.05])
    h = [k.s.plek(l, d, y) + n * 0.055 for l, (d, y) in ((l0, laag), (l1, laag), (l1, hoog), (l0, hoog))]
    k.vlak(DAK, h, n, [(l0, 0), (l1, 0), (l1, -lengte), (l0, -lengte)])


def raam(k, as_, vast, uit, van, tot, onder, boven, ruiten=1, roede=0.0):
    """Raam in een muur. as_: 0 langs de kolk, 1 dwars. vast: plek van de muur, uit: kant waar buiten is. roede: hoogte van het bovenlicht."""
    def deel(stof, u, h, dik, **r):
        v = sorted((vast - uit * 0.02, vast + uit * dik))
        k.blok(stof, u if as_ == 0 else v, v if as_ == 0 else u, h, **r)
    deel("glas", (van, tot), (onder, boven), 0.012)
    for u in ((van, van + 0.07), (tot - 0.07, tot)):
        deel("wit", u, (onder, boven), 0.05)
    for h in ((onder, onder + 0.07), (boven - 0.07, boven)):
        deel("wit", (van, tot), h, 0.05)
    for i in range(1, ruiten):
        m = van + (tot - van) * i / ruiten
        deel("wit", (m - 0.035, m + 0.035), (onder, boven), 0.05)
    if roede:
        deel("wit", (van, tot), (boven - roede - 0.025, boven - roede + 0.025), 0.045)
    deel("sluis_deksteen", (van - 0.06, tot + 0.06), (onder - 0.09, onder), 0.10, af=0.01)


def huis(k):
    g = GROND - 0.2
    # muren; de zijgevels lopen door tot onder de pannen
    _muur(k, [(L0, D0, g), (L1, D0, g), (L1, D0, GOOT), (L0, D0, GOOT)], (0, -1))
    _muur(k, [(V1, D1, g), (L1, D1, g), (L1, D1, GOOT), (V1, D1, GOOT)], (0, 1))
    _muur(k, [(L0, D0, g), (L0, VD, g), (L0, VD, VGOOT), (L0, D1, GOOT), (L0, MIDDEN, NOK), (L0, D0, GOOT)], (-1, 0))
    _muur(k, [(L1, D0, g), (L1, D1, g), (L1, D1, GOOT), (L1, MIDDEN, NOK), (L1, D0, GOOT)], (1, 0))
    _muur(k, [(V1, D1 - 0.3, g), (V1, VD, g), (V1, VD, VGOOT), (V1, D1 - 0.3, GOOT + 0.18)], (1, 0))
    _muur(k, [(L0, VD, g), (V1, VD, g), (V1, VD, VGOOT), (L0, VD, VGOOT)], (0, 1))
    k.blok("zwart", (L0 - 0.02, L1 + 0.02), (D0 - 0.02, D0 + 0.05), (g, GROND + 0.35))      # donkere plint
    helling = (NOK - GOOT) / (MIDDEN - D0)
    laag = lambda d, y, op: (d + op * OVER, y - OVER * helling)
    _dakvlak(k, L0 - OVER, L1 + OVER, laag(D0, GOOT + 0.05, -1), (MIDDEN, NOK + 0.06))
    _dakvlak(k, V1, L1 + OVER, laag(D1, GOOT + 0.05, 1), (MIDDEN, NOK + 0.06))
    _dakvlak(k, L0 - OVER, V1 + 0.2, laag(VD, VGOOT + 0.05, 1), (MIDDEN, NOK + 0.06))
    for i in range(round((L1 - L0 + 2 * OVER) / 0.4)):      # nokvorsten
        l = L0 - OVER + i * 0.4
        k.pijp("terracotta", [(l, MIDDEN, NOK + 0.08), (l + 0.41, MIDDEN, NOK + 0.08)], (0.125, 0.112), 10)
    for d, y, van, tot in ((D0 - OVER - 0.06, GOOT - 0.16, L0 - OVER, L1 + OVER), (VD + OVER + 0.06, VGOOT - 0.16, L0 - OVER, V1 + 0.2)):
        k.pijp("zink", [(van, d, y), (tot, d, y)], 0.065, 10)
    for l in (L0 + 0.15, L1 - 0.15):
        k.pijp("zink", [(l, D0 - OVER - 0.06, GOOT - 0.2), (l, D0 - 0.06, GOOT - 0.5), (l, D0 - 0.06, GROND)], 0.04, 10, strak=True)
    # schoorsteen
    k.blok("sluis_baksteen", (16.15, 17.05), (10.76, 11.38), (NOK - 1.0, 10.45), tint=0.5)
    k.blok("sluis_deksteen", (16.09, 17.11), (10.70, 11.44), (10.45, 10.54), af=0.015)
    for l in (16.4, 16.8):
        k.pijp("terracotta", [(l, 11.07, 10.5), (l, 11.07, 10.8)], (0.10, 0.085), 12)
    # kant van de sluis: witte deur, erker met luifel, ramen boven
    k.blok("wit", (11.0, 12.05), (D0 - 0.05, D0), (GROND, GROND + 2.35), af=0.01)
    k.blok("wit", (11.12, 11.93), (D0 - 0.075, D0), (GROND + 0.05, GROND + 2.05), af=0.01)
    k.blok("glas", (11.27, 11.78), (D0 - 0.082, D0), (GROND + 1.1, GROND + 1.9))
    k.blok("sluis_deksteen", (10.9, 12.15), (D0 - 0.6, D0), (GROND - 0.05, GROND + 0.08), af=0.015)
    e0, e1, ed = 12.9, 15.9, D0 - 0.62
    k.blok("wit", (e0, e1), (ed, D0), (GROND, GROND + 0.62), af=0.01)
    k.blok("glas", (e0 + 0.03, e1 - 0.03), (ed + 0.03, D0), (GROND + 0.6, GROND + 2.35))
    raam(k, 0, ed + 0.03, -1, e0, e1, GROND + 0.62, GROND + 2.35, 5, 0.45)
    for l, op in ((e0 + 0.03, -1), (e1 - 0.03, 1)):
        raam(k, 1, l, op, ed, D0, GROND + 0.62, GROND + 2.35, 1, 0.45)
    k.blok("wit", (10.7, e1 + 0.25), (ed - 0.28, D0), (GROND + 2.38, GROND + 2.56), af=0.02)
    k.blok("dakleer", (10.74, e1 + 0.21), (ed - 0.24, D0), (GROND + 2.56, GROND + 2.57))
    for van, tot, n in ((10.9, 12.3, 2), (13.5, 15.3, 3)):
        raam(k, 0, D0, -1, van, tot, GROND + 3.55, GROND + 4.95, n)
    # gevel naar de Boezem: drie ramen onder de nok, twee beneden
    raam(k, 1, L0, -1, 9.9, 12.1, GROND + 3.7, GROND + 4.9, 3)
    raam(k, 1, L0, -1, 9.0, 10.6, GROND + 0.9, GROND + 2.25, 2, 0.4)
    raam(k, 1, L0, -1, 12.2, 13.2, GROND + 0.9, GROND + 2.25, 1, 0.4)
    # gevel naar de plas
    raam(k, 1, L1, 1, 10.4, 11.7, GROND + 3.7, GROND + 4.9, 2)
    raam(k, 1, L1, 1, 9.3, 10.5, GROND + 0.9, GROND + 2.25, 2, 0.4)
    raam(k, 1, L1, 1, 11.8, 12.8, GROND + 0.9, GROND + 2.25, 1, 0.4)
