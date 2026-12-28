"""Haalt de wrikriem uit de romp van de vlet en de schouw en maakt er een los model van: daarmee wrik je (zeilkern/spel/wrikker.cpp).

    python3 unreal/gereedschap/wrikriem.py
Draai dit na gereedschap/export.gd. Nog een keer draaien kan geen kwaad. Het nulpunt is het handvat; x wijst van het blad naar het handvat.
"""
import copy
import os

import numpy as np

from schoot import los_stuk
from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

HANDVAT = dict(vlet=(1.374, 0.414, 0.576), schouw=(1.25, 0.405, 0.55))      # waar hij ligt; dezelfde getallen staan in wrikker.cpp
LANG = 3.1      # m: alleen de riem zelf ligt hier en is zo lang


def main():
    for boot, plek in HANDVAT.items():
        pad = os.path.join(BRON, boot + "_romp.glb")
        j, d = lees(pad)
        for deel in (p for m in j["meshes"] for p in m["primitives"]):
            punten, hoeken = rij(j, d, deel["attributes"]["POSITION"]), rij(j, d, deel["indices"]).reshape(-1, 3)
            stuk = los_stuk(punten, hoeken)
            riem = np.zeros(len(hoeken), bool)
            for s in np.unique(stuk):
                p = punten[hoeken[stuk == s]].reshape(-1, 3)
                midden = (p.min(0) + p.max(0)) / 2.0
                riem |= (stuk == s) & (abs(np.ptp(p[:, 0]) - LANG) < 0.1) & (abs(p[:, 0].max() - plek[0]) < 0.02) & (np.hypot(*(midden - plek)[1:]) < 0.03)
            if riem.any():
                break
        else:
            print(boot, "de riem was er al uit")
            continue
        stof, los, ld = copy.deepcopy(j["materials"][deel["material"]]), copy.deepcopy(j), bytearray()
        platen = [t for t in (stof.get("normalTexture"), stof.get("occlusionTexture"), *stof["pbrMetallicRoughness"].values()) if isinstance(t, dict)]
        los.update(accessors=[], bufferViews=[], images=[], textures=[], materials=[stof])
        plaat = {}
        for t in platen:      # alleen de plaatjes van dit hout gaan mee
            if t["index"] not in plaat:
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
        nodig, om = np.unique(hoeken[riem], return_inverse=True)
        waar = {}
        for naam, nr in deel["attributes"].items():
            a = rij(j, d, nr)[nodig]
            waar[naam] = erbij(los, ld, a - np.array(plek) if naam == "POSITION" else a, "VEC2" if a.shape[1] == 2 else "VEC3", 34962)
        los["meshes"] = [dict(name=boot + "_riem", primitives=[dict(material=0, attributes=waar, indices=erbij(los, ld, om.reshape(-1, 1), "SCALAR", 34963))])]
        los["nodes"] = [dict(children=[1], name=boot + "_riem"), dict(mesh=0, name=boot + "_riem2")]
        schrijf(os.path.join(BRON, boot + "_riem.glb"), los, ld)
        deel["indices"] = erbij(j, d, hoeken[~riem].reshape(-1, 1), "SCALAR", 34963)
        schrijf(pad, j, d)
        print(boot, int(riem.sum()), "driehoeken naar de riem")


if __name__ == "__main__":
    main()
