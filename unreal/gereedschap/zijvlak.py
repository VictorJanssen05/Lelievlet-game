"""Meet wat de motorboten opzij aan water en wind laten zien, per stuk van hun lengte. Zet het in motorboten.json (zijvlak); boten/zijvlak.cpp rekent ermee.

    python3 unreal/gereedschap/zijvlak.py
Draai dit na avontuur/onderwater.py, en na elke verandering aan een van de rompen.
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "avontuur"))
from onderwater import BRON, GEEN_WIND, HUT, driehoeken, punten  # noqa: E402

DX, DY = 0.1, 0.03
SCHEPEN = {"avontuur": True, "thor": True, "baldur": False, "rib": False, "whaly": False, "animal": False, "jeugd": False, "aphrodite": True}      # False: alleen de wind, zijn romp onder water rekent al per plaat
SMAL = 0.20                                             # m, halve breedte: smaller is een vin (scheg, loefbijter), breder is romp
STUURMAN = 0.6, 0.9                                     # m2 en m hoog: wie er in een open boot aan het stuur staat of zit


def water(p):
    """[x, lengte, diepte romp, diepte vin] per stuk van 4 vakken."""
    p = p[(p[:, 1] < 0) & (p[:, 1] > -1.0)]
    x0 = np.floor(p[:, 0].min() / DX) * DX
    nx, ny = int((p[:, 0].max() - x0) / DX) + 1, 34
    z = np.zeros((nx, ny))
    np.maximum.at(z, (((p[:, 0] - x0) / DX).astype(int), np.clip(((p[:, 1] + ny * DY) / DY).astype(int), 0, ny - 1)), np.abs(p[:, 2]))
    x = x0 + (np.arange(nx) + 0.5) * DX
    romp = z > SMAL
    body, vin = romp.sum(1) * DY, ((z > 1e-4) & ~romp).sum(1) * DY
    n = 4 if nx > 100 else 2
    return [[x[i:i + n].mean(), len(x[i:i + n]) * DX, body[i:i + n].mean(), vin[i:i + n].mean()] for i in range(0, nx, n) if (body + vin)[i:i + n].any()]


def lucht(delen, lang):
    """[x, m2 met de stuurhut omhoog, m2 omlaag, m hoog] per stuk, en van voren [m2 omhoog, m2 omlaag, m hoog]."""
    vak = 0.1
    zij, voor = np.zeros((2, 280, 60), bool), np.zeros((2, 60, 60), bool)
    for naam, p in delen.items():
        p = p[(p[:, 1] > 0) & (p[:, 1] < 6)]
        laag = 1 if naam.startswith(HUT) else 0
        zij[laag, ((p[:, 0] + 14.0) / vak).astype(int), (p[:, 1] / vak).astype(int)] = True
        voor[laag, ((p[:, 2] + 3.0) / vak).astype(int), (p[:, 1] / vak).astype(int)] = True
    for m in (zij, voor):                   # dicht: wat tussen twee geraakte vakken boven elkaar zit, vangt ook wind
        for laag in m:
            for rij in laag:
                w = np.where(rij)[0]
                if len(w) and w[0] < 8:
                    rij[:w[0]] = True
    x, y = -14.0 + vak * (np.arange(280) + 0.5), vak * (np.arange(60) + 0.5)
    op, neer = zij[0] | zij[1], zij[0]
    n, uit = max(1, lang), []
    for i in range(0, 280, n):
        a = op[i:i + n]
        if a.any():
            uit.append([(a.sum(1) @ x[i:i + n]) / a.sum(), a.sum() * vak * vak, neer[i:i + n].sum() * vak * vak, (a.sum(0) @ y) / a.sum()])
    v = voor[0] | voor[1]
    return uit, [v.sum() * vak * vak, voor[0].sum() * vak * vak, (v.sum(0) @ y) / v.sum()]


def vinnen(stroken):
    """De loefbijter (voor) en de scheg (achter), elk een plaat: [m2, m diep, x voorkant, x achterkant]."""
    uit = []
    for kant in (1, -1):
        s = [q for q in stroken if q[0] * kant > 0 and q[3] > 0.05]
        opp = sum(q[1] * q[3] for q in s)
        if opp > 0.05:
            uit.append([opp, max(q[3] for q in s), max(q[0] + q[1] / 2 for q in s), min(q[0] - q[1] / 2 for q in s)])
    return uit


def main():
    with open(os.path.join(BRON, "motorboot_beeld.json"), encoding="utf-8") as f:
        boten = {b["sleutel"]: b["delen"] for b in json.load(f)["boten"]}
    with open(os.path.join(BRON, "harderhaven", "motorboot_beeld.json"), encoding="utf-8") as f:
        boten = {**{b["sleutel"]: b["delen"] for b in json.load(f)["boten"]}, **boten}
    pad = os.path.join(BRON, "motorboten.json")
    with open(pad, encoding="utf-8") as f:
        regels = f.read().strip()[1:-1].split(",\n")
    for schip, water_ook in SCHEPEN.items():
        plek = {}
        for d in boten[schip]:
            plek[d["deel"]] = np.array(d["plek"], float) + plek.get(d["ouder"], 0.0)
        p = {}
        for n, q in plek.items():
            if not n.startswith(GEEN_WIND):
                p[n] = punten(driehoeken(n, q, schip))
        wind, voor = lucht(p, 7 if schip == "avontuur" else 5)
        if not water_ook:
            wind.insert(1, [plek["man"][0], STUURMAN[0], STUURMAN[0], STUURMAN[1]])
            voor = [voor[0] + STUURMAN[0], voor[1] + STUURMAN[0], voor[2]]
        onder = water(p["romp"]) if water_ook else []
        maat = {"onder": onder, "vinnen": vinnen(onder), "wind": wind, "wind_voor": voor}
        maat = json.loads(json.dumps(maat), parse_float=lambda t: round(float(t), 4))
        nr = next(i for i, r in enumerate(regels) if r.startswith('"%s":' % schip))
        a = json.loads(regels[nr].split(":", 1)[1])
        a["zijvlak"] = maat
        regels[nr] = '"%s": ' % schip + json.dumps(a, separators=(",", ":"))
        opp = sum(q[1] for q in wind)
        print("%-9s wind %.1f m2, midden x %.2f, %.2f m hoog; van voren %.1f m2" % (schip, opp, sum(q[0] * q[1] for q in wind) / opp, sum(q[3] * q[1] for q in wind) / opp, voor[0]))
        if onder:
            m = sum(q[1] * (q[2] + q[3]) for q in onder)
            print("%-9s water %.2f m2, midden x %.2f, vinnen %s" % ("", m, sum(q[0] * q[1] * (q[2] + q[3]) for q in onder) / m, [[round(float(t), 2) for t in q] for q in maat["vinnen"]]))
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write("{" + ",\n".join(regels) + "}\n")


if __name__ == "__main__":
    main()
