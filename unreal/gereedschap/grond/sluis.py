"""Past de grond aan bij de sluis Kralingseverlaat: geen oeverland meer door de kolk en onder de brug, en echt gras op de randen naast de kades.

    python3 unreal/gereedschap/grond/sluis.py
Draai dit na maak_ondergrond.py en na gereedschap/export/route.gd. Nog een keer draaien kan geen kwaad.
De maten staan in scripts/world/route/sluis_bouw.gd; het gras krijgt zijn stof in Python/plas_bouw.py.
"""
import json
import os
import struct

import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "LelievletUnreal", "Bron")
VOOR, VOORBIJ = 5.0, 15.5      # m: zo ver steken de muren uit voor de deur aan de Boezem en voorbij die aan de plas
MUUR = 0.45                    # m: tot hier is het achter de voorkant van de muur, dat ziet niemand
DIEP = -2.6                    # m
GRAS, NAAM = (0.0079, 0.0163, 0.0031), "gras_sluis"      # het effen groen uit Godot


def lees(naam):
    with open(os.path.join(BRON, naam), "rb") as f:
        b = f.read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[28 + n:])


def schrijf(naam, j, d):
    k = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
    k += b" " * (-len(k) % 4)
    with open(os.path.join(BRON, naam), "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(k) + len(d), len(k), 0x4E4F534A) + k + struct.pack("<II", len(d), 0x004E4942) + d)


def kolk():
    """Alles tussen de muren gaat onder de bodem; de grond erachter loopt dan achter de muur omlaag."""
    with open(os.path.join(BRON, "route.json"), encoding="utf-8") as f:
        s = json.load(f)["sluizen"][0]
    a, b = np.array(s["a"]), np.array(s["b"])
    lang = np.linalg.norm(b - a)
    r = (b - a) / lang
    j, d = lees("ondergrond.glb")
    weg = 0
    for i in {p["attributes"]["POSITION"] for m in j["meshes"] for p in m["primitives"]}:
        q = j["accessors"][i]
        van = j["bufferViews"][q["bufferView"]].get("byteOffset", 0) + q.get("byteOffset", 0)
        v = np.frombuffer(d, "<f4", q["count"] * 3, van).reshape(-1, 3)
        w = v[:, [0, 2]] - a
        langs, dwars = w @ r, np.abs(w @ np.array([-r[1], r[0]]))
        k = (langs > -VOOR) & (langs < lang + VOORBIJ) & (dwars < s["half"] + MUUR) & (v[:, 1] > DIEP)
        v[k, 1] = DIEP
        q.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        weg += int(k.sum())
    schrijf("ondergrond.glb", j, d)
    return weg


def gras():
    j, d = lees("route_sluis.glb")
    raak = [m for m in j["materials"] if np.allclose(m["pbrMetallicRoughness"].get("baseColorFactor", [9] * 4)[:3], GRAS, atol=0.0005)]
    for m in raak:
        m["name"] = NAAM
    schrijf("route_sluis.glb", j, d)
    return len(raak)


if __name__ == "__main__":
    print("%d punten van de grond uit de kolk, %d keer gras" % (kolk(), gras()))
