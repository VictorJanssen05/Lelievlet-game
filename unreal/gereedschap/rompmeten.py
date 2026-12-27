"""Meet de rompen van de RIB en de Avontuur uit hun model, want die hebben in Godot geen gat in het water.

Draai dit na export.gd en meet_motorboten.gd, en daarna rompatlas.py:  python3 unreal/gereedschap/rompmeten.py
Maakt Bron/<boot>_rompbreedte.png en zet bij die boot "romp" in Bron/motorboten.json: hetzelfde als _romp in meet_motorboten.gd.
"""
import json
import os
import struct

import numpy as np
from PIL import Image

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Bron")
CEL = 0.04      # m
# per boot: delen van het model die bij de huid horen (begin van de naam van het materiaal), van en tot waar in de lengte en hoogte, en hoe breed wit is (m)
BOTEN = {
    "rib": (("rib_doek", "rib_3"), (-0.98, 1.66), (-0.20, 0.56), 1.0),      # achter de spiegel ligt tussen de drijvers gewoon water
    "avontuur": (("",), (-12.6, 12.6), (-1.40, 1.50), 2.6),
}


def vlakken(naam, delen):
    """Alle driehoeken van deze delen: aantal x 3 hoeken x (x, y, z)."""
    with open(os.path.join(BRON, naam + "_romp.glb"), "rb") as f:
        ruw = f.read()
    lang = struct.unpack("<I", ruw[12:16])[0]
    kop, bak = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]

    def lees(nr):
        a = kop["accessors"][nr]
        v = kop["bufferViews"][a["bufferView"]]
        soort = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        return np.frombuffer(bak, soort, a["count"] * (3 if a["type"] == "VEC3" else 1), v.get("byteOffset", 0) + a.get("byteOffset", 0))

    uit = []
    for m in kop["meshes"]:
        for p in m["primitives"]:
            if kop["materials"][p["material"]].get("name", "").startswith(delen):
                uit.append(lees(p["attributes"]["POSITION"]).reshape(-1, 3)[lees(p["indices"])].reshape(-1, 3, 3))
    return np.concatenate(uit).astype(float)


def breedtes(d, lengte, hoogte):
    """Per vak in de lengte en de hoogte de grootste afstand van de huid tot het midden: elke driehoek wordt een raster van punten."""
    nx, ny = (int(np.ceil((b - a) / CEL)) for a, b in (lengte, hoogte))
    uit = np.zeros((nx, ny))
    zijde = np.linalg.norm(d - np.roll(d, 1, axis=1), axis=2).max(axis=1)
    for n in np.unique(np.ceil(zijde / (CEL * 0.4)).astype(int)):
        stuk = d[np.ceil(zijde / (CEL * 0.4)).astype(int) == n]
        u, v = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
        u, v = (w[u + v <= n] / max(n, 1) for w in (u, v))
        for i in range(0, len(stuk), 2000):
            s = stuk[i:i + 2000]
            p = (s[:, None, 0] * (1 - u - v)[None, :, None] + s[:, None, 1] * u[None, :, None] + s[:, None, 2] * v[None, :, None]).reshape(-1, 3)
            x, y = ((p[:, 0] - lengte[0]) / CEL).astype(int), ((p[:, 1] - hoogte[0]) / CEL).astype(int)
            in_beeld = (p[:, 0] >= lengte[0]) & (p[:, 1] >= hoogte[0]) & (x < nx) & (y < ny)
            np.maximum.at(uit, (x[in_beeld], y[in_beeld]), np.abs(p[in_beeld, 2]))
    return uit


def main():
    pad = os.path.join(BRON, "motorboten.json")
    with open(pad, encoding="utf-8") as f:
        tekst = f.read()
    regels = [r for r in tekst.strip()[1:-1].split(",\n") if not r.startswith('"rib":')]      # een regel per boot
    for naam, (delen, lengte, hoogte, breed) in BOTEN.items():
        b = breedtes(vlakken(naam, delen), lengte, hoogte)
        Image.fromarray(np.round(np.clip(b / breed, 0.0, 1.0) * 255.0).astype(np.uint8).T).save(os.path.join(BRON, naam + "_rompbreedte.png"))
        romp = {"x0": lengte[0], "y0": hoogte[0], "w": round(b.shape[0] * CEL, 3), "h": round(b.shape[1] * CEL, 3), "breedte": breed}
        for i, r in enumerate(regels):
            if r.startswith('"%s":' % naam):
                boot = json.loads(r.split(":", 1)[1])
                oud = ',"romp":' + json.dumps(boot["romp"], separators=(",", ":")) if "romp" in boot else ""
                regels[i] = (r.replace(oud, "") if oud else r)[:-1] + ',"romp":' + json.dumps(romp, separators=(",", ":")) + "}"
                break
        else:
            regels.append('"%s": %s' % (naam, json.dumps({"romp": romp}, separators=(",", ":"))))
        print(naam, romp)
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write("{" + ",\n".join(regels) + "}\n")


main()
