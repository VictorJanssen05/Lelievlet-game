"""Haalt uit de romp van de vlet en de schouw wat los moet kunnen: de wrikriem (zeilkern/spel/wrikker.cpp), en de puts om mee te
hozen (zeilkern/spel/hozer.cpp). Die worden een eigen model, net als een losse stootwil (zeilkern/spel/stootwillen.cpp).

    python3 unreal/gereedschap/wrikriem.py
Draai dit na gereedschap/export.gd en gereedschap/spullen.py. Nog een keer draaien kan geen kwaad. Het nulpunt van de riem is het handvat, en x
wijst van het blad daarheen; dat van de puts is het midden van zijn bodem, en dat van de stootwil het eind van zijn touwtje.
"""
import copy
import os

import numpy as np

from doekrand import op_de_lijst
from schoot import los_stuk
from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

HANDVAT = dict(vlet=(1.374, 0.414, 0.576), schouw=(1.25, 0.405, 0.55))      # waar hij ligt; dezelfde getallen staan in wrikker.cpp
LANG = 3.1                          # m: alleen de riem zelf ligt hier en is zo lang
STOOTWIL = (-1.0, 0.53, -0.878)      # het eind van zijn touwtje; ook in stootwillen.cpp
PUTS = dict(vlet=(0.23, -0.1163, -0.33), schouw=(-0.60, -0.2150, -0.42))      # waar spullen.py hem neerzet; waar hij in het spel staat, staat in hozer.cpp


def is_riem(p, plek):
    midden = (p.min(0) + p.max(0)) / 2.0
    return abs(np.ptp(p[:, 0]) - LANG) < 0.1 and abs(p[:, 0].max() - plek[0]) < 0.02 and np.hypot(*(midden - plek)[1:]) < 0.03


def is_puts(p, plek):
    """De puts met zijn hengsel; ook het eind touw dat erin lag, dat mag weg."""
    los = p - plek
    return abs(los[:, 0]).max() < 0.24 and abs(los[:, 2]).max() < 0.24 and los[:, 1].min() > -0.02 and los[:, 1].max() < 0.30


def neem(boot, naam, plek, hoort, weg=()):
    """Alle losse stukken waarvan hoort ja zegt gaan uit de romp naar een eigen model. weg: stoffen die niet meegaan."""
    pad = os.path.join(BRON, boot + "_romp.glb")
    j, d = lees(pad)
    los, ld = copy.deepcopy(j), bytearray()
    los.update(accessors=[], bufferViews=[], images=[], textures=[], materials=[], nodes=[dict(children=[1], name=naam), dict(mesh=0, name=naam + "2")])
    stukken, plaat = [], {}
    for deel in (p for m in j["meshes"] for p in m["primitives"]):
        punten, hoeken = rij(j, d, deel["attributes"]["POSITION"]), rij(j, d, deel["indices"]).reshape(-1, 3)
        dichtbij = (abs(punten[hoeken].mean(1) - plek) < LANG + 0.2).all(1)
        if not dichtbij.any():
            continue
        stuk = los_stuk(punten, hoeken)
        begin = np.argsort(stuk, kind="stable")
        grens = np.flatnonzero(np.diff(stuk[begin])) + 1
        raak = np.zeros(len(hoeken), bool)
        for deze in np.split(begin, grens):
            raak[deze] = hoort(punten[hoeken[deze]].reshape(-1, 3), np.array(plek))
        if not raak.any():
            continue
        stof = copy.deepcopy(j["materials"][deel["material"]])
        if not stof["name"].startswith(tuple(weg)) or not weg:
            for t in [t for t in (stof.get("normalTexture"), stof.get("occlusionTexture"), *stof["pbrMetallicRoughness"].values()) if isinstance(t, dict)]:
                if t["index"] not in plaat:      # alleen de plaatjes van deze stoffen gaan mee
                    oud = j["textures"][t["index"]]
                    b = j["images"][oud["source"]]
                    v = j["bufferViews"][b["bufferView"]]
                    ld += b"\0" * (-len(ld) % 4)
                    los["bufferViews"].append(dict(buffer=0, byteOffset=len(ld), byteLength=v["byteLength"]))
                    ld += d[v.get("byteOffset", 0):v.get("byteOffset", 0) + v["byteLength"]]
                    los["images"].append(dict(b, bufferView=len(los["bufferViews"]) - 1))
                    los["textures"].append(dict(oud, source=len(los["images"]) - 1))
                    plaat[t["index"]] = len(los["textures"]) - 1
                t["index"] = plaat[t["index"]]
            nodig, om = np.unique(hoeken[raak], return_inverse=True)
            waar = {}
            for wat, nr in deel["attributes"].items():
                a = rij(j, d, nr)[nodig]
                waar[wat] = erbij(los, ld, a - np.array(plek) if wat == "POSITION" else a, "VEC2" if a.shape[1] == 2 else "VEC3", 34962)
            los["materials"].append(stof)
            stukken.append(dict(material=len(los["materials"]) - 1, attributes=waar, indices=erbij(los, ld, om.reshape(-1, 1), "SCALAR", 34963)))
        if raak.all():
            deel["weg"] = True
        else:
            deel["indices"] = erbij(j, d, hoeken[~raak].reshape(-1, 1), "SCALAR", 34963)
        print(naam, stof["name"], int(raak.sum()), "driehoeken")
    if not stukken:
        return print(naam, "was er al uit")
    for m in j["meshes"]:
        m["primitives"] = [p for p in m["primitives"] if not p.pop("weg", False)]
    for k in ("images", "textures"):
        if not los[k]:
            del los[k]
    los["meshes"] = [dict(name=naam, primitives=stukken)]
    schrijf(os.path.join(BRON, naam + ".glb"), los, ld)
    schrijf(pad, j, d)


def stootwil():
    """Een van de vier stootwillen (export/stootwillen.gd) als eigen model, zodat iemand hem over het boord kan tillen."""
    j, d = lees(os.path.join(BRON, "vlet_stoot_buiten.glb"))
    los, ld = copy.deepcopy(j), bytearray()
    los.update(accessors=[], bufferViews=[], nodes=[dict(children=[1], name="vlet_stootwil"), dict(mesh=0, name="vlet_stootwil2")])
    stukken = []
    for deel in (p for m in j["meshes"] for p in m["primitives"]):
        punten, hoeken = rij(j, d, deel["attributes"]["POSITION"]), rij(j, d, deel["indices"]).reshape(-1, 3)
        hier = (abs(punten[hoeken].mean(1) - STOOTWIL)[:, [0, 2]] < 0.2).all(1)
        nodig, om = np.unique(hoeken[hier], return_inverse=True)
        waar = {}
        for wat, nr in deel["attributes"].items():
            a = rij(j, d, nr)[nodig]
            waar[wat] = erbij(los, ld, a - np.array(STOOTWIL) if wat == "POSITION" else a, "VEC2" if a.shape[1] == 2 else "VEC3", 34962)
        stukken.append(dict(material=deel["material"], attributes=waar, indices=erbij(los, ld, om.reshape(-1, 1), "SCALAR", 34963)))
        print("vlet_stootwil", int(hier.sum()), "driehoeken")
    los["meshes"] = [dict(name="vlet_stootwil", primitives=stukken)]
    schrijf(os.path.join(BRON, "vlet_stootwil.glb"), los, ld)


def main():
    for boot, plek in HANDVAT.items():
        neem(boot, boot + "_riem", plek, is_riem)
    for boot, plek in PUTS.items():      # in allebei is het dezelfde puts
        neem(boot, "vlet_puts", plek, is_puts, ("touw_",))
    stootwil()
    for naam in ("vlet_riem", "schouw_riem", "vlet_puts", "vlet_stootwil"):
        op_de_lijst(naam)


if __name__ == "__main__":
    main()
