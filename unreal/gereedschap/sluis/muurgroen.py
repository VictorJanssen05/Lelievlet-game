"""Varens en graspollen in de voegen van de kolkmuren: Bron/sluisgroen.json, voor groen() in Python/plas/sluis.py.

    python3 unreal/gereedschap/sluis/muurgroen.py      (na maak_sluis.py)
Ze staan alleen boven de hoogste waterstand, want eronder groeien alleen algen. Waar een deur openklapt, een ladder hangt of een peilschaal zit groeit niets.
Per plant: plek (x, y, z), omhoog (x, y, z), opzij (x, y, z), breedte, hoogte. Dat ze er staan is een aanname; hoeveel is klein gehouden.
"""
import json
import os

import numpy as np

from kolk import vrij
from maat import BRON, DEKSTEEN, KAS, sluizen

LAAG = 0.2        # m van voeg tot voeg op de foto van de muur (sluismuur); er ligt er een op hoogte 0
SOORTEN = (("wijfjesvaren", 0.5, (0.13, 0.26), (0.75, 1.0)), ("kropaar", 0.5, (0.12, 0.24), (0.9, 1.3)))      # soort, hoe vaak, hoogte (m), breedte keer de hoogte
UIT_KOLK = 0.13   # m: verder steken ze in de kolk niet uit, want de Avontuur past er maar net in


def ladders(s):
    """Dezelfde plekken als ladders() in kolk.py."""
    van, tot = vrij(s)
    return [van + 3.3, tot - 3.3] if tot - van < 40 else list(np.linspace(van + 6, tot - 6, 4))


def bezet(s, l):
    van, tot = vrij(s)
    borden = (-s.voor + 0.5, van + 0.9, tot - 0.9, s.lang + s.voorbij - 0.5)
    return any(a - 0.3 < l < b + 0.3 for a, b in s.nissen()) or any(abs(l - q) < 0.45 for q in ladders(s)) or any(abs(l - q) < 0.3 for q in borden)


def planten(s, r):
    uit = {q[0]: [] for q in SOORTEN}
    for kant in (-1, 1):
        l = -s.voor + r.uniform(0.2, 1.5)
        while l < s.lang + s.voorbij - 0.2:
            soort, _, hoog, breed = SOORTEN[int(r.random() > SOORTEN[0][1])]
            water = s.buiten[0] if l < 0 else s.buiten[1] if l > s.lang else max(s.buiten)
            boven = s.kade - DEKSTEEN
            for _ in range(1 if r.random() < 0.6 else 2):      # ze staan vaak met twee bij elkaar
                p = l + r.uniform(-0.18, 0.18)
                if bezet(s, p) or boven - water < 0.25:
                    continue
                y = LAAG * (np.floor(boven / LAAG + 0.01) - int(r.triangular(0, 0, max(1.0, (boven - water - 0.1) / LAAG))))
                h = r.uniform(*hoog)
                b = h * r.uniform(*breed)
                scheef = r.uniform(0.55, 0.95)      # rad uit het lood, van de muur af
                h *= min(1.0, UIT_KOLK / (h * np.sin(scheef))) if 0 < p < s.lang else 1.0
                a = s.assen()
                op = a[1] * np.cos(scheef) - a[2] * kant * np.sin(scheef) + a[0] * r.uniform(-0.2, 0.2)
                op /= np.linalg.norm(op)
                zij = a[0] - op * (a[0] @ op)
                zij /= np.linalg.norm(zij)
                plek = s.plek(p, kant * (s.half + 0.01), y)
                uit[soort].append([round(float(q), 3) for q in (*plek, *op, *zij, b, h)])
            l += r.exponential(1.6) + 0.35
    return uit


def op_de_kade(s, r):
    """Kleine pollen gras in de naad tussen de dekstenen en de tegels, en aan de achterkant van de kade, waar niemand loopt."""
    uit = []
    a = s.assen()
    for kant in (-1, 1):
        for d, om, hoog in ((s.half + KAS + 0.27, 3.2, (0.03, 0.08)), (s.half + s.breed[int(kant > 0)] - 0.03, 1.1, (0.05, 0.16))):
            l = -s.voor + r.exponential(om)
            while l < s.lang + s.voorbij:
                h, om_as = r.uniform(*hoog), r.uniform(0, 2 * np.pi)
                zij = a[0] * np.cos(om_as) + a[2] * np.sin(om_as)
                uit.append([round(float(q), 3) for q in (*s.plek(l, kant * d, s.kade), *a[1], *zij, h * r.uniform(0.9, 1.4), h)])
                l += r.exponential(om) + 0.15
    return uit


def main():
    r = np.random.default_rng(52)
    alles = {q[0]: [] for q in SOORTEN}
    for s in sluizen():
        for soort, rijen in planten(s, r).items():
            alles[soort] += rijen
            print("sluis %d: %d %s" % (s.nr, len(rijen), soort))
        alles["kropaar"] += op_de_kade(s, r)
    with open(os.path.join(BRON, "sluisgroen.json"), "w", encoding="utf-8") as f:
        json.dump(alles, f, separators=(",", ":"))


if __name__ == "__main__":
    main()
