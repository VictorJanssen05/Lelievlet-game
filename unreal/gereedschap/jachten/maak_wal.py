"""Vervangt de boten van Godot die op de kant staan: op stempels, schragen en trailers, en de zwaardboten op de vlonder van de RWV.

Draai dit na gereedschap/jachten/maak_jachten.py. Plek, lengte en richting blijven zoals ze waren, want daar horen de obstakels bij. In
Bron/haven_*.glb zitten ze samen in het vak "palet"; dat gaat eruit en Bron/jachtboten_wal.glb komt erbij. Nog een keer draaien kan geen kwaad.
"""
import glob
import json
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "grond"), os.path.join(HIER, "..")]
import motorboten as M
import onderstel as O
import vlaggen
import zeilboten as Z
from glb import delen, schrijf
from maak_jachten import BREED, BRON, VAK, keuze
from vormen import A, Boot, Romp

NAAM = "jachtboten_wal"
PUNTEN = {"m": 1516, "v": 1018, "o": 1149, "d": 638}      # van een boot van Godot in haven_*.glb
BOK, VLONDER = 126, 0.69


def zwaardboot(bt, l, b, k, g):
    """Zwaardboot van ruim vier meter, meestal onder een dekzeil dat strak om de rand zit, soms met de mast erop."""
    r = Romp(l, b, 0.30, 0.76, 0.10, 2.3, 0.07, 0.15)
    r.bouw(bt, k["romp"], k["romp"], None, k["streep"], "rgrijs", 0.012)
    open_ = g.random() < 0.18
    r.dekvlak(bt, "dekwit", (0.08, 0.50, 0.06, 0.24 * b) if open_ else None, "dekgrijs", "wit")
    mast = open_ or g.random() < 0.35
    if not open_:
        t, s = np.linspace(-0.004, 1, 15)[:, None], np.concatenate([[-1.0], np.linspace(-1, 1, 7), [1.0]])[None]
        zak = g.uniform(0.03, 0.13)
        p = np.stack(np.broadcast_arrays(r.x(t), r.dek(t) + 0.045 + zak * np.sin(np.clip(t * 1.1, 0, 1) * np.pi) * (1 - np.abs(s) ** 1.6), s * (r.half(t) + 0.02)), -1).copy()
        p[:, [0, -1], 1] -= 0.13 + 0.02 * np.sin(np.arange(15) * 2.3)[:, None]
        bt.net(p, k["doek"], p * [1, 1, 0] - [0, 1, 0])
        bt.vlak([p[0, 1] * [1, 1, 0], *p[0, 1:-1]], k["doek"], A([0, 0.2, 0]))
        for u in (0.28, 0.62):      # de banden onder de romp door
            h = np.linspace(float(r.dek(u)) - 0.10, -r.kiel, 5)
            q = r.punten(np.full(5, u), h) + [0, 0, 0.008]
            bt.buis(np.concatenate([q, (q * [1, 1, -1])[::-1]]), 0.007, "rzwart", 3)
    if mast:
        x = 0.20 * l
        bt.buis([[x, 0.2, 0], [x - 0.02, 2.6, 0], [x - 0.10, l * 1.38, 0]], [0.034, 0.030, 0.018], "alu", 7, True)
        if open_:
            bt.buis([[x - 0.05, 0.92, 0], [x - 0.60 * l, 0.80, 0]], 0.028, "alu", 6, True)
    else:      # de rondhouten liggen op het zeil
        y = float(r.dek(0.5)) + 0.10 + (0 if open_ else zak)
        bt.buis([[-0.44 * l, y, 0.07], [0.42 * l, y, 0.05]], 0.027, "alu", 6, True)
    return r


def op_de_kant(bt, soort, l, b, k, g):
    """Een boot met alles wat onder water hoort, en waar hij op staat. Geeft hoe diep de grond onder de waterlijn ligt."""
    if soort == "zwaardboot":
        r = zwaardboot(bt, l, b, k, g)
        grond = -r.kiel - 0.27
        O.strandwagen(bt, r, grond, -r.kiel)
        return grond
    romp, was = [], Romp.bouw

    def onthoud(r, *a, **q):
        romp.append(r)
        return was(r, *a, **q)
    Romp.bouw = onthoud      # de soorten maken hun eigen romp; die is hier nodig voor de kiel en de stempels
    try:
        bouw = {"m": M.staalkruiser, "v": Z.valk, "o": Z.sloep, "d": Z.onder_zeil}[soort]
        bouw(bt, l, b, k, g)
    finally:
        Romp.bouw = was
    r, kleur = romp[0], str(g.choice(["blauw", "rood", "grijs", "groen"]))
    if soort in "vo" or l < 5.9:
        if g.random() < 0.55:
            grond = -r.kiel - 0.50
            O.trailer(bt, r, grond, -r.kiel)
        else:
            grond = -r.kiel - 0.62
            O.schragen(bt, r, grond, (0.22, 0.66))
        return grond
    diep, x0, x1 = O.vinkiel(bt, r, k, r.kiel + 0.09 * l) if soort == "d" and g.random() < 0.6 else O.lange_kiel(bt, r, k)
    grond = -diep - 0.30
    O.blokken(bt, grond, -diep, x0, x1, 4 if x1 - x0 > 3 else 2)
    O.stempels(bt, r, grond, (0.16, 0.44, 0.74) if l > 8 else (0.20, 0.68), kleur)
    return grond


def main():
    with open(os.path.join(HIER, "..", "..", "..", "data", "havens.json"), encoding="utf-8") as f:
        lijst = [b for b in json.load(f)["boten"] if b[7]]
    for pad in sorted(glob.glob(os.path.join(BRON, "haven_[0-9].glb"))):
        oud = delen(pad)
        palet = [d for d in oud if d[0] == "palet"]
        if palet:
            break
    else:
        print("de boten op de wal zijn al vervangen")
        return
    op_wal = [b for b in lijst if b[7] == 1]
    p, n = palet[0][1], sum(PUNTEN[b[0]] for b in lijst)
    if len(p) != n + BOK * len(op_wal):
        raise SystemExit("in %s zit meer dan de boten op de wal: %d punten, verwacht %d" % (pad, len(p), n + BOK * len(op_wal)))
    bokken = p[n:].reshape(-1, BOK, 3)
    stuk, tel, punten = [], {}, 0
    for soort, px, pz, yaw, l, _, _, wal in lijst:
        g = np.random.default_rng([int(abs(px) * 100), int(abs(pz) * 100)])
        _, k = keuze(g, soort, l)
        k["wil"] = None
        if wal == 2:
            soort, hoog = "zwaardboot", VLONDER
            k.update(romp=str(g.choice(["wit", "creme", "lichtgrijs", "lichtblauw", "rood", "geel"], p=[0.55, 0.12, 0.12, 0.09, 0.07, 0.05])),
                     doek=str(g.choice(["dgrijs", "dcreme", "dblauw", "dmarine", "drood", "dgroen"], p=[0.34, 0.2, 0.2, 0.14, 0.07, 0.05])))
        else:
            i = np.hypot(*(bokken[:, :, [0, 2]].mean(1) - [px, pz]).T).argmin()
            hoog = float(bokken[i, :, 1].min())
        bt = Boot()
        grond = op_de_kant(bt, soort, l, l * BREED["d" if wal == 2 else soort], k, g)
        v, m, uv, waar, f = bt.klaar()
        draai = A([[np.cos(yaw), 0, -np.sin(yaw)], [0, 1, 0], [np.sin(yaw), 0, np.cos(yaw)]])
        nul = np.zeros((len(v), 2))
        stuk.append([(v - [0, grond, 0]) @ draai + [px, hoog, pz], m @ draai, uv, f + punten, nul, nul + [0, g.random()], waar])
        punten += len(v)
        tel[soort] = tel.get(soort, 0) + 1
    nieuw = [np.concatenate([d[q] for d in stuk]) for q in range(7)]
    maat = schrijf(os.path.join(BRON, NAAM + ".glb"), NAAM, [(VAK, *nieuw)])
    j, d = vlaggen.lees(pad)
    vlaggen.zonder_vlag(j, d, lambda m: m["name"] == "palet")
    vlaggen.schrijf(pad, j, d)
    with open(os.path.join(BRON, "scene.json"), encoding="utf-8") as f:
        s = json.load(f)
    s["bestanden"][NAAM] = [NAAM]
    with open(os.path.join(BRON, "scene.json"), "w", encoding="utf-8") as f:
        json.dump(s, f, separators=(",", ":"))
    print(tel, "punten", punten, "driehoeken", len(nieuw[3]), "MB %.1f" % (maat / 1e6))


if __name__ == "__main__":
    main()
