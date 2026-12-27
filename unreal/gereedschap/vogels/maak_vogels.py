#!/usr/bin/env python3
"""Maakt Bron/eend.glb, gans.glb en reiger.glb: de andere vogels op ware grootte met botten in hun hals, en zeilkern/spel/vogel_botten.h.

De modellen zijn "Mallard Duck", "Canada Goose" en "Grey Heron" van Mint (mint.gg/free-3d-models), CC0 1.0: vrij te gebruiken, zonder
naamsvermelding. Ze staan hiernaast. Assen en botten zoals bij de zwaan (zwaan/maak_zwaan.py); y = 0 is het water, bij de reiger de grond.
"""
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HIER, "..", "zwaan"))
from maak_zwaan import langs, lees, schrijf  # noqa: E402

KOP = os.path.join(HIER, "..", "..", "zeilkern", "spel", "vogel_botten.h")
# maat: van het model naar meters. diep: hoe hoog zijn waterlijn boven zijn tenen is, poten: daaronder valt alles weg (allebei m, 0 = hij staat).
# hals: de gewrichten van de borst naar de kop, snavel: de punt (m vooruit en m boven zijn tenen).
# los: tussen deze hoogtes gaat de hals over in het lijf; dik: tot hoe ver van het midden van de hals een punt daar nog meebuigt (m);
# vol: hierboven hoort alles bij de hals en de kop, ook een kuif.
SOORTEN = {
    "eend": dict(bestand="mallard-duck", maat=0.265, diep=0.145, poten=0.085,      # een wilde eend is 0,50 tot 0,60 m lang
                 hals=[(0.105, 0.265), (0.100, 0.315), (0.100, 0.360), (0.115, 0.400)], snavel=(0.248, 0.365), los=(0.250, 0.330), dik=(0.045, 0.090), vol=(0.310, 0.350)),
    "gans": dict(bestand="canada-goose", maat=0.45, diep=0.260, poten=0.170,       # een Canadese gans is 0,75 tot 1,10 m lang
                 hals=[(0.250, 0.440), (0.228, 0.545), (0.225, 0.650), (0.255, 0.755)], snavel=(0.425, 0.742), los=(0.42, 0.57), dik=(0.070, 0.125), vol=(0.53, 0.60)),
    "reiger": dict(bestand="grey-heron", maat=0.5, diep=0.0, poten=0.0,            # een blauwe reiger staat 0,85 tot 1,00 m hoog
                   hals=[(0.165, 0.560), (0.205, 0.665), (0.180, 0.775), (0.110, 0.815), (0.100, 0.865), (0.140, 0.900)], snavel=(0.327, 0.885), los=(0.50, 0.66), dik=(0.040, 0.070), vol=(0.70, 0.76)),
}


def zacht(x):
    x = np.clip(x, 0.0, 1.0)
    return x * x * (3.0 - 2.0 * x)


def maak(naam, bestand, maat, diep, poten, hals, snavel, los, dik, vol):
    p, n, uv, drie, platen = lees(os.path.join(HIER, bestand + ".glb"))
    draai = lambda v: np.stack([v[:, 2], v[:, 1], -v[:, 0]], axis=1)      # hij keek naar +z
    p, n = draai(p) * maat, draai(n)
    p[:, 1] -= p[:, 1].min()
    if poten > 0.0:      # onder water zie je ze niet, en stilstaand staan ze verkeerd
        drie = drie[p[drie][:, :, 1].min(1) > poten]
        houd = np.unique(drie)
        nieuw = np.zeros(len(p), int)
        nieuw[houd] = np.arange(len(houd))
        p, n, uv, drie = p[houd], n[houd], uv[houd], nieuw[drie]
    # op welk bot zit elk punt: 0 is het lijf, dan elk gewricht, vloeiend over de grens; de gewrichten liggen niet even ver uit elkaar
    lijn = np.array(hals + [snavel])
    tot = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(lijn, axis=0), axis=1))])
    ver = langs(lijn, p)[0]
    af = np.linalg.norm(p[:, None, :2] - (lijn[None, :-1] + np.clip(np.einsum("nij,ij->ni", p[:, None, :2] - lijn[:-1], np.diff(lijn, axis=0)) / (np.diff(lijn, axis=0) ** 2).sum(1), 0, 1)[:, :, None] * np.diff(lijn, axis=0)), axis=2).min(1)
    hoog = zacht((p[:, 1] - los[0]) / (los[1] - los[0]))
    mee = hoog * np.maximum(zacht((p[:, 1] - vol[0]) / (vol[1] - vol[0])), zacht((dik[1] - af) / (dik[1] - dik[0])))
    u = np.interp(ver, tot[:-1], np.arange(len(hals)) + 0.5)
    u = np.clip(np.where(ver <= 0.0, 0.5, u), 0.0, len(hals)) * mee
    u = np.where(ver > tot[-2], np.maximum(u, len(hals) * mee), u)
    laag = np.floor(u).astype(int)
    rest = zacht(u - laag)
    bot, zwaar = np.zeros((len(p), 4), np.uint8), np.zeros((len(p), 4), np.uint8)
    bot[:, 0], bot[:, 1] = laag + 1, np.minimum(laag + 1, len(hals)) + 1      # 0 is de wortel
    zwaar[:, 1] = np.round(rest * 255)
    zwaar[:, 0] = 255 - zwaar[:, 1].astype(int)
    bot[zwaar == 0] = 0
    p[:, 1] -= diep
    schrijf(naam, p, n, uv, drie, bot, zwaar, platen, len(hals))
    print("%s: %d punten, %d driehoeken, %.2f m lang, %.2f m breed, %.2f m hoog" % (naam, len(p), len(drie), *(np.ptp(p[:, k]) for k in (0, 2)), p[:, 1].max()))
    return [(x, y - diep) for x, y in hals], (snavel[0], snavel[1] - diep), np.ptp(p[:, 0]), np.ptp(p[:, 2])


def main():
    regels = ["// Gemaakt door gereedschap/vogels/maak_vogels.py: niet met de hand wijzigen.", "#pragma once", "", "namespace vletspel {", "",
              "/// De gewrichten in hun hals in rust, van de borst naar de kop, en de punt van hun snavel: m vooruit en m boven het water (reiger: de grond)."]
    for naam, soort in SOORTEN.items():
        hals, snavel, lang, breed = maak(naam, **soort)
        groot = naam.upper()
        regels += ["inline constexpr double %s_HALS[%d][2] = {%s};" % (groot, len(hals), ", ".join("{%.4f, %.4f}" % g for g in hals)),
                   "inline constexpr double %s_SNAVEL[2] = {%.4f, %.4f};" % (groot, *snavel),
                   "inline constexpr double %s_LANG = %.3f, %s_BREED = %.3f;      // m" % (groot, lang, groot, breed)]
    with open(KOP, "w") as f:
        f.write("\n".join(regels + ["", "}  // namespace vletspel", ""]))


main()
