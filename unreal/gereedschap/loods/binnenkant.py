"""De binnenkant van de botenloods: vloer, wanden, plafond, staal, ramen en deuren. Wat er staat en hangt, is van inboedel.py.

Plekken waar je tegenaan loopt (stijlen, werkbank, schragen, riemen, olievat) staan vast in zeilkern/helling/muren.cpp: verschuif die niet.
"""
import numpy as np

X0, X1, Z0, Z1, H = -20.54, -11.12, -9.54, 1.18, 2.76      # binnenmaat, m
DEUR = (-17.6, -13.8)                                      # de schuifdeuren, in Z1
PUI = -11.0                                                # hier ligt de houten pui aan de waterkant; ervoor het balkon
RAMEN = [(-4.10, -2.65, 0.75, 2.45), (-2.55, -1.10, 0.75, 2.45)]
GLASDEUR = (-5.65, -4.20, 0.05, 2.45)                      # nooduitgang met een ruit
DICHT = (-7.20, -5.75, 0.75, 2.45)                         # het raam achter de riemen: van buiten te zien, van binnen dichtgezet
GRENS = 0.95                                               # onder deze hoogte zijn de wanden grijs
STIJLEN, BALKEN = [(-13.66, -4.0), (-18.4, -4.0)], (-18.4, -16.03, -13.66)


def alles(b, glas):
    vloer(b)
    wanden(b)
    plafond(b)
    staal(b)
    for r in RAMEN:
        raam(b, glas, *r)
    raam(b, glas, *DICHT, binnen=False)
    glasdeur(b, glas)
    werkplaatsdeur(b)
    leidingen(b)


def vloer(b):
    """Gestort in vakken, met een voeg ertussen en een stalen drempel onder de schuifdeuren."""
    xs, zs = np.linspace(X0 - 0.1, X1 + 0.1, 4), np.linspace(Z0 - 0.1, Z1 + 0.12, 4)
    b.doos("loods_verf", "zwart", xs[0], xs[-1], 0.0, 0.044, zs[0], zs[-1])
    for x in zip(xs, xs[1:]):
        for z in zip(zs, zs[1:]):
            b.doos("loods_vloer", "vloer", x[0] + 0.005, x[1] - 0.005, 0.03, 0.05, z[0] + 0.005, z[1] - 0.005, 0.003, los=True)
    b.doos("loods_staal", "ijzer", *DEUR, 0.0, 0.056, Z1 + 0.10, Z1 + 0.20, 0.004)


def wanden(b):
    def stuk(x0, x1, y0, y1, z0, z1):
        for a, c, verf in ((y0, min(y1, GRENS), "grijs"), (max(y0, GRENS), y1, "wit")):
            if c > a:
                b.doos("loods_wand", verf, x0, x1, a, c, z0, z1, los=True)
    stuk(X0 - 0.04, X0, 0.05, H, Z0, Z1)
    stuk(X0, X1, 0.05, H, Z0 - 0.04, Z0)
    for v in ((X0, DEUR[0] - 2.0), (DEUR[1] + 2.0, X1)):
        stuk(*v, 0.05, H, Z1, Z1 + 0.04)
    # aan de waterkant: om de ramen en de glasdeur heen
    gaten = sorted([GLASDEUR, *RAMEN])
    z = Z0
    for g in gaten:
        stuk(X1, X1 + 0.05, 0.05, H, z, g[0])
        stuk(X1, X1 + 0.05, 0.05, g[2], g[0], g[1])
        stuk(X1, X1 + 0.05, g[3], H, g[0], g[1])
        z = g[1]
    stuk(X1, X1 + 0.05, 0.05, H, z, Z1)
    # rode bies op de overgang, en een plint
    for y0, y1, verf, dik in ((GRENS - 0.012, GRENS + 0.012, "rood", 0.003), (0.05, 0.14, "zwart", 0.012)):
        b.doos("loods_verf", verf, X0, X0 + dik, y0, y1, Z0, Z1)
        b.doos("loods_verf", verf, X0, X1, y0, y1, Z0, Z0 + dik)
        b.doos("loods_verf", verf, X1 - dik, X1, y0, y1, Z0, GLASDEUR[0] - 0.08)
        b.doos("loods_verf", verf, X1 - dik, X1, y0, y1, -1.0 if y0 > 0.5 else GLASDEUR[1] + 0.08, Z1)
    # naast de schuifdeuren kijk je tegen de achterkant van de gevelplanken aan, op stijlen
    for v in ((DEUR[0] - 2.0, DEUR[0] - 0.12), (DEUR[1] + 0.12, DEUR[1] + 2.0)):
        for i in range(17):
            b.doos("loods_delen", "delen_binnen", *v, 0.05 + i * 0.16, 0.05 + i * 0.16 + 0.153, Z1 + 0.01, Z1 + 0.035, 0.003)
        b.doos("loods_verf", "zwart", *v, 0.05, H, Z1 + 0.035, Z1 + 0.04)
        for t in (0.04, 0.5, 0.96):
            x = v[0] + (v[1] - v[0]) * t
            b.doos("loods_delen", "delen_binnen", x - 0.035, x + 0.035, 0.05, H, Z1 - 0.06, Z1 + 0.01, 0.004)
    for x in DEUR:
        s = -1 if x == DEUR[0] else 1
        b.doos("loods_staal", "rood", x + s * 0.12 if s < 0 else x, x if s < 0 else x + 0.12, 0.05, H + 0.08, Z1 - 0.06, Z1 + 0.15, 0.004)
    b.doos("loods_staal", "rood", *DEUR, 2.72, H + 0.08, Z1 - 0.02, Z1 + 0.12, 0.004)


def plafond(b):
    """Geverfde platen met latten over de naden."""
    b.doos("loods_verf", "zwart", X0 - 0.1, X1 + 0.1, H + 0.02, H + 0.03, Z0 - 0.1, Z1 + 0.1)
    xs, zs = np.linspace(X0, X1, 5), np.linspace(Z0, Z1, 10)
    for x in zip(xs, xs[1:]):
        for z in zip(zs, zs[1:]):
            b.doos("loods_wand", "creme", x[0] + 0.003, x[1] - 0.003, H, H + 0.018, z[0] + 0.003, z[1] - 0.003, 0.002, los=True)
    for z in zs[1:-1]:
        b.doos("loods_verf", "creme", X0, X1, H - 0.010, H, z - 0.022, z + 0.022, 0.003)


def h_profiel(b, p, q, hoog, breed, op):
    """Stalen H-balk: twee flenzen en een lijf."""
    p, q, op = (np.asarray(k, float) for k in (p, q, op))
    for s in (-1, 1):
        b.lat("loods_staal", "rood", p + op * s * (hoog / 2 - 0.005), q + op * s * (hoog / 2 - 0.005), breed, 0.010, op, 0.002)
    b.lat("loods_staal", "rood", p, q, 0.008, hoog - 0.02, op, 0.0)


def staal(b):
    h_profiel(b, (X0, H - 0.10, -4.0), (X1, H - 0.10, -4.0), 0.20, 0.10, (0, 1, 0))
    for x in BALKEN:
        for z in ((Z0, -4.05), (-3.95, Z1)):
            h_profiel(b, (x, H - 0.07, z[0]), (x, H - 0.07, z[1]), 0.14, 0.09, (0, 1, 0))
    for x, z in STIJLEN:
        h_profiel(b, (x, 0.06, z), (x, H - 0.20, z), 0.12, 0.12, (0, 0, 1))
        for y in (0.055, H - 0.206):
            b.doos("loods_staal", "rood", x - 0.10, x + 0.10, y - 0.006, y + 0.006, z - 0.10, z + 0.10, 0.002)
        for s in np.ndindex(2, 2):
            c = np.array([x + (s[0] - 0.5) * 0.155, 0.06, z + (s[1] - 0.5) * 0.155])
            b.rond("loods_verf", "ijzer", [c, c + (0, 0.022, 0)], 0.012, 6)


def raam(b, glas, z0, z1, y0, y1, binnen=True):
    """Houten raam met een middenstijl; van binnen een dagkant en een vensterbank."""
    x, br = PUI + 0.035, 0.085
    m = (z0 + z1) / 2
    for v in ((z0, z1, y0, y0 + br), (z0, z1, y1 - br, y1), (z0, z0 + br, y0 + br, y1 - br), (z1 - br, z1, y0 + br, y1 - br), (m - 0.03, m + 0.03, y0 + br, y1 - br)):
        b.doos("loods_hout", "kozijn", x - 0.045, x + 0.065, v[2], v[3], v[0], v[1], 0.006)
    glas.plaat("loods_glas", "wit", [(x, y0 + br, z0 + br), (x, y0 + br, z1 - br), (x, y1 - br, z1 - br), (x, y1 - br, z0 + br)], (1, 0, 0))
    b.doos("loods_verf", "zink", x + 0.03, x + 0.13, y0 - 0.02, y0, z0 - 0.04, z1 + 0.04, 0.003)
    if not binnen:
        b.doos("loods_verf", "zwart", PUI - 0.05, PUI - 0.045, y0, y1, z0, z1)
        return
    b.doos("loods_hout", "werkbank", X1 - 0.12, x - 0.04, y0 - 0.035, y0, z0 - 0.05, z1 + 0.05, 0.005)
    for v in ((z0 - 0.07, z0, y0, y1 + 0.07), (z1, z1 + 0.07, y0, y1 + 0.07), (z0, z1, y1, y1 + 0.07)):
        b.doos("loods_hout", "wit", X1 - 0.018, x - 0.045, v[2], v[3], v[0], v[1], 0.003)


def glasdeur(b, glas):
    z0, z1, y0, y1 = GLASDEUR
    x = PUI + 0.02
    for v in ((z0, z0 + 0.07, y0, y1), (z1 - 0.07, z1, y0, y1), (z0, z1, y1 - 0.07, y1)):
        b.doos("loods_hout", "kozijn", X1 - 0.02, PUI + 0.10, v[2], v[3], v[0], v[1], 0.005)
    a, c = z0 + 0.08, z1 - 0.08
    for v in ((a, a + 0.13, y0 + 0.01, y1 - 0.08), (c - 0.13, c, y0 + 0.01, y1 - 0.08), (a + 0.13, c - 0.13, y0 + 0.01, y0 + 0.25), (a + 0.13, c - 0.13, 0.98, 1.12), (a + 0.13, c - 0.13, y1 - 0.22, y1 - 0.08)):
        b.doos("loods_hout", "kozijn", x - 0.02, x + 0.025, v[2], v[3], v[0], v[1], 0.004)
    n = 8
    for i in range(n):      # paneel van staande delen
        w = (c - a - 0.26) / n
        b.doos("loods_hout", "kozijn", x - 0.008, x + 0.012, y0 + 0.25, 0.98, a + 0.13 + i * w + 0.002, a + 0.13 + (i + 1) * w - 0.002, 0.004)
    glas.plaat("loods_glas", "wit", [(x, 1.12, a + 0.13), (x, 1.12, c - 0.13), (x, y1 - 0.22, c - 0.13), (x, y1 - 0.22, a + 0.13)], (1, 0, 0))
    # duwstang, en het groene bordje erboven
    b.rond("loods_verf", "brandrood", [(X1 - 0.08, 1.05, a + 0.10), (X1 - 0.08, 1.05, c - 0.10)], 0.017, 12)
    for z in (a + 0.10, c - 0.10):
        b.doos("loods_verf", "ijzer", X1 - 0.10, x - 0.02, 1.01, 1.09, z - 0.03, z + 0.03, 0.006)
    bordje(b, X1 - 0.035, 2.60, (z0 + z1) / 2)


def bordje(b, x, y, z):
    b.doos("loods_verf", "wit", x - 0.01, x + 0.035, y - 0.085, y + 0.085, z - 0.18, z + 0.18, 0.004)
    b.foto("nooduit", [(x - 0.0115, y - 0.075, z - 0.17), (x - 0.0115, y - 0.075, z + 0.17), (x - 0.0115, y + 0.075, z + 0.17), (x - 0.0115, y + 0.075, z - 0.17)], (-1, 0, 0))


def werkplaatsdeur(b):
    """De dichte deur naar de werkplaats, aan de landkant."""
    z0, z1, y1 = -4.75, -3.75, 2.15
    for v in ((z0 - 0.07, z0, 0.05, y1 + 0.07), (z1, z1 + 0.07, 0.05, y1 + 0.07), (z0, z1, y1, y1 + 0.07)):
        b.doos("loods_hout", "rood", X0, X0 + 0.035, v[2], v[3], v[0], v[1], 0.005)
    b.doos("loods_hout", "bordgroen", X0, X0 + 0.012, 0.06, y1, z0, z1, 0.0)
    for v in ((z0 + 0.01, z0 + 0.13, 0.06, y1 - 0.01), (z1 - 0.13, z1 - 0.01, 0.06, y1 - 0.01), (z0 + 0.13, z1 - 0.13, 0.06, 0.26), (z0 + 0.13, z1 - 0.13, 0.98, 1.10), (z0 + 0.13, z1 - 0.13, y1 - 0.15, y1 - 0.01)):
        b.doos("loods_hout", "bordgroen", X0 + 0.012, X0 + 0.026, v[2], v[3], v[0], v[1], 0.004)
    z = z1 - 0.07
    b.doos("loods_verf", "alu", X0 + 0.026, X0 + 0.030, 0.98, 1.18, z - 0.02, z + 0.02, 0.002)
    b.rond("loods_verf", "alu", [(X0 + 0.028, 1.10, z), (X0 + 0.075, 1.10, z), (X0 + 0.075, 1.10, z - 0.12)], 0.009, 10, strak=True)


def leidingen(b):
    """Wat er in een echte loods aan de wand zit: buizen naar de lampen, schakelaars en stopcontacten."""
    def leiding(*p):
        b.rond("loods_verf", "kunststof", p, 0.010, 8, strak=True)
    for z in (-7.6, -2.2):
        leiding((X0 + 0.012, 1.25, z - 0.6), (X0 + 0.012, H - 0.02, z - 0.6), (X0 + 0.012, H - 0.02, z), (-14.6, H - 0.012, z))
        b.doos("loods_verf", "kunststof", X0, X0 + 0.045, 1.10, 1.26, z - 0.64, z - 0.56, 0.006)
        b.doos("loods_verf", "zwart", X0 + 0.045, X0 + 0.047, 1.13, 1.17, z - 0.62, z - 0.58)
    leiding((-19.2, 1.35, Z1 - 0.012), (-19.2, H - 0.02, Z1 - 0.012))
    for i in range(2):
        b.doos("loods_verf", "kunststof", -19.24 + i * 0.09, -19.16 + i * 0.09, 1.20, 1.34, Z1 - 0.04, Z1, 0.006)
