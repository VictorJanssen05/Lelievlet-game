"""Maakt de mast van de Avontuur strijkbaar: de bruggen naar de Coolhaven zijn 2 tot 4 m hoog, en zijn mast is 8 m.

Draai dit na avontuur_maat.py, en daarna avontuur/maak_avontuur.py:
    python3 unreal/gereedschap/avontuur_mast.py
Uit de romp komen drie losse delen: de mast boven zijn koker (klapt naar achteren op de kajuit), de kachelpijp naast de stuurhut (zakt weg) en het want
met de vlaggenstok (weg zolang de mast plat ligt). Wanneer dat gebeurt staat in zeilkern/spel/vlet_avontuur.cpp. Nog een keer draaien kan geen kwaad.
"""
import copy
import json
import os

import numpy as np

from avontuur_maat import BRON, lees, rij, schrijf, stukken
from maak_sluis import meld

DRAAIPUNT = [6.63, 2.40, 0.0]            # bovenkant van de koker
PLAT = np.radians(87.0)
ZAKT = 1.55                              # m: dan is de pijp niet hoger dan de reling
# deel: (stof, doos waar het hele stuk in moet liggen, zo hoog komt het minstens)
DELEN = {
    "mast": ((None, (6.45, 2.0, -0.6), (7.0, 8.2, 0.6), 2.7),),
    "want": (("mat_69", (5.5, 1.9, -1.6), (11.6, 8.2, 1.6), 7.0), (None, (-11.9, 1.4, -0.1), (-10.8, 4.0, 0.1), 3.6)),
    "pijp": ((None, (-4.9, 0.7, 1.0), (-4.4, 4.0, 1.4), 3.0),),
}


def knip(j, d, deel, nul):
    """De stukken van een deel uit de romp halen en als eigen model wegschrijven, met nul als oorsprong."""
    los, data, prims = copy.deepcopy(j), bytearray(), []
    los.update(accessors=[], bufferViews=[])

    def erbij(w, soort, code, doel):
        los["bufferViews"].append(dict(buffer=0, byteOffset=len(data), byteLength=w.nbytes, target=doel))
        los["accessors"].append(dict(bufferView=len(los["bufferViews"]) - 1, componentType=code, count=len(w), type=soort))
        if soort == "VEC3":
            los["accessors"][-1].update(min=w.min(0).tolist(), max=w.max(0).tolist())
        data.extend(w.tobytes())
        return len(los["accessors"]) - 1

    for q in (q for m in j["meshes"] for q in m["primitives"]):
        p, f = rij(j, d, q["attributes"]["POSITION"]), rij(j, d, q["indices"]).reshape(-1, 3)
        if not len(f):
            continue
        nr, stof = stukken(p, f), j["materials"][q["material"]]["name"]
        gebruikt = np.unique(f)
        weg = np.zeros(len(f), bool)
        for wil, laag, hoog, top in DELEN[deel]:
            if wil not in (None, stof):
                continue
            goed = (p >= np.array(laag)).all(1) & (p <= np.array(hoog)).all(1)
            for i in np.unique(nr[gebruikt][goed[gebruikt]]):
                k = gebruikt[nr[gebruikt] == i]
                if goed[k].all() and p[k, 1].max() >= top:
                    weg |= nr[f[:, 0]] == i
        if not weg.any():
            continue
        nrs, idx = np.unique(f[weg], return_inverse=True)
        at = {}
        for wat, a in q["attributes"].items():
            w = rij(j, d, a)[nrs].copy()
            if wat == "POSITION":
                w = w - np.array(nul, "<f4")
            at[wat] = erbij(w.astype("<f4"), j["accessors"][a]["type"], 5126, 34962)
        prims.append(dict(attributes=at, indices=erbij(idx.reshape(-1, 1).astype("<u4"), "SCALAR", 5125, 34963), material=q["material"]))
        a = j["accessors"][q["indices"]]
        begin = j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        ruw = f[~weg].tobytes()
        d[begin:begin + len(ruw)] = ruw
        a["count"] = int((~weg).sum()) * 3
    assert prims, deel
    # alleen de stoffen die erin zitten, zonder foto's
    nodig = sorted({q["material"] for q in prims})
    los["materials"] = [los["materials"][i] for i in nodig]
    for q in prims:
        q["material"] = nodig.index(q["material"])
    assert not any("Texture" in json.dumps(m) for m in los["materials"]), "een stof met een foto"
    for k in ("images", "textures", "samplers"):
        los.pop(k, None)
    los["meshes"] = [dict(primitives=prims)]
    for k in los["nodes"]:
        k["name"] = k["name"].replace("avontuur_romp", "avontuur_" + deel)
    schrijf(os.path.join(BRON, "avontuur_%s.glb" % deel), los, data)
    print("avontuur_%s: %d stoffen, %d driehoeken" % (deel, len(prims), sum(los["accessors"][q["indices"]]["count"] for q in prims) // 3))


def beeld():
    pad = os.path.join(BRON, "motorboot_beeld.json")
    with open(pad, encoding="utf-8") as f:
        alles = json.load(f)
    b = next(b for b in alles["boten"] if b["sleutel"] == "avontuur")
    b["delen"] = [d for d in b["delen"] if d["deel"] not in DELEN] + [
        {"deel": "mast", "ouder": "romp", "plek": DRAAIPUNT, "draai": [{"as": [0.0, 0.0, 1.0], "maal": float(PLAT), "wat": "mast"}]},
        {"deel": "pijp", "ouder": "romp", "plek": [0, 0, 0], "draai": [], "schuif": [{"langs": [0.0, -ZAKT, 0.0], "wat": "mast"}]},
        {"deel": "want", "ouder": "romp", "plek": [0, 0, 0], "draai": [], "weg": "want_weg"}]
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(alles, f, indent="\t", ensure_ascii=False)
        f.write("\n")


if __name__ == "__main__":
    romp = os.path.join(BRON, "avontuur_romp.glb")
    j, d = lees(romp)
    if not j["asset"].get("extras", {}).get("mast"):
        for deel in DELEN:
            knip(j, d, deel, DRAAIPUNT if deel == "mast" else [0, 0, 0])
        j["asset"].setdefault("extras", {})["mast"] = 1
        schrijf(romp, j, d)
    beeld()
    meld(["avontuur_" + deel for deel in DELEN])
