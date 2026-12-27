"""Maakt de weg door het Kralingseverlaat diep genoeg: past de vakjes "geul" (dieper dan in data/plas.json) in Bron/route.json aan.

In Godot sluiten de kolk en de vaargeul uit de kaart onder de Langepadbrug niet op elkaar aan. Het midden leest dan als ondiep, en de boot loopt
er vast. Hier krijgt de hele vaarlijn de afstand tot de wal; de muren en steigers zelf staan in "obstakels" (opmaat.py) en houden de boot tegen.
"""
import base64
import json
import os

import numpy as np

from maat import BRON, GODOT_LANG as L, TOT, sluizen

MAAT = 2400.0       # m, de kaart van de plas
# vaarlijn van (langs, dwars) naar (langs, dwars) in de assen van godot(), en hoe ver (m) opzij de wal ligt
LIJNEN = [((-42.0, 0.0), (-26.4, 0.0), 4.3), ((-26.4, 0.0), (-8.0, 1.3), 4.3), ((-8.0, 0.0), (L + TOT, 0.0), 4.05), ((L + TOT, 0.0), (L + TOT + 10.0, 1.8), 3.9)]


def vaargeul():
    s = sluizen()[0]
    with open(os.path.join(BRON, "..", "..", "..", "data", "plas.json"), encoding="utf-8") as f:
        kaart = json.load(f)
    n = int(kaart["n"])
    sdf = np.frombuffer(base64.b64decode(kaart["sdf"]), "<f4")
    pad = os.path.join(BRON, "route.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    oud = json.loads(tekst)["geul"]
    geul = {int(i): d for i, d in oud}
    cel = MAAT / n
    i = np.arange(n * n)
    w = np.stack([i % n, i // n], 1) * cel - MAAT / 2 + cel / 2
    e = s.godot()
    p = np.stack([(w - e.a) @ s.r, (w - e.a) @ s.q], 1)
    for a, b, ver in LIJNEN:
        a, b = np.array(a), np.array(b)
        t = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0.0, 1.0)
        diep = np.linalg.norm(p - a - t[:, None] * (b - a), axis=1) - ver
        for k in np.nonzero(diep < 0.5)[0]:
            if diep[k] < geul.get(int(k), float(sdf[k])) - 1e-3:
                geul[int(k)] = round(float(diep[k]), 3)
    rij = [[k, geul[k]] for k in sorted(geul)]
    if rij == sorted(oud):
        return
    van = tekst.index('"geul":[') + 7
    tot = tekst.index("]]", van) + 2
    with open(pad, "w", encoding="utf-8", newline="") as f:
        f.write(tekst[:van] + json.dumps(rij, separators=(",", ":")) + tekst[tot:])
    print("route.json: vaarlijn door het Kralingseverlaat uitgediept (%d vakjes)" % len(rij))
