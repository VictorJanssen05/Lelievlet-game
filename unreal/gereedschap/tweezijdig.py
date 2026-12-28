"""Geeft dunne delen van een model ook een achterkant: Unreal tekent van een vlak alleen de voorkant, en dan kijk je er van de andere kant doorheen.
Elk vlak van het genoemde materiaal komt er omgekeerd nog eens bij. Twee keer draaien mag: het model onthoudt dat het al gebeurd is.

  python3 unreal/gereedschap/tweezijdig.py        na een nieuwe export van de boten of de parasols
"""
import json
import os
import struct

import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Bron")
# model: de materialen die een achterkant nodig hebben (None is alles)
WELKE = {"straat_parasol": None, "straat_parasol_rood": None, "vlet_dol": None, "thor_roer": None, "baldur_hendel": None, "vlet_roer": None, "rib_romp": ("rib_3",)}
SOORT = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}
BREED = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def lees(pad):
    with open(pad, "rb") as f:
        b = f.read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[28 + n:])


def reeks(j, d, nr):
    a = j["accessors"][nr]
    v = j["bufferViews"][a["bufferView"]]
    t, c = np.dtype(SOORT[a["componentType"]]), BREED[a["type"]]
    return np.ndarray((a["count"], c), t, bytes(d), v.get("byteOffset", 0) + a.get("byteOffset", 0), (v.get("byteStride", 0) or t.itemsize * c, t.itemsize)).copy()


def erbij(j, d, r, oud, doel):
    d.extend(b"\0" * (-len(d) % 4))
    j["bufferViews"].append({"buffer": 0, "byteOffset": len(d), "byteLength": r.nbytes, "target": doel})
    d.extend(r.tobytes())
    a = {k: v for k, v in oud.items() if k in ("componentType", "type", "normalized", "min", "max")}
    j["accessors"].append(dict(a, bufferView=len(j["bufferViews"]) - 1, count=len(r)))
    return len(j["accessors"]) - 1


def maak(naam, stoffen):
    pad = os.path.join(BRON, naam + ".glb")
    j, d = lees(pad)
    if j["asset"].get("extras", {}).get("tweezijdig"):
        return print(naam, "had al achterkanten")
    erbij_n = 0
    for p in (p for m in j["meshes"] for p in m["primitives"]):
        if stoffen and j["materials"][p["material"]].get("name") not in stoffen:
            continue
        n = j["accessors"][p["attributes"]["POSITION"]]["count"]
        for wat, nr in list(p["attributes"].items()):
            r = reeks(j, d, nr)
            om = r.copy()
            if wat == "NORMAL":
                om = -om
            elif wat == "TANGENT":
                om[:, 3] = -om[:, 3]
            p["attributes"][wat] = erbij(j, d, np.concatenate([r, om]), j["accessors"][nr], 34962)
        i = reeks(j, d, p["indices"]).ravel().astype("<u4") if "indices" in p else np.arange(n, dtype="<u4")
        alles = np.concatenate([i, i.reshape(-1, 3)[:, ::-1].ravel() + n]).astype("<u4").reshape(-1, 1)
        p["indices"] = erbij(j, d, alles, {"componentType": 5125, "type": "SCALAR"}, 34963)
        erbij_n += len(i) // 3
    j["asset"].setdefault("extras", {})["tweezijdig"] = True
    d.extend(b"\0" * (-len(d) % 4))
    j["buffers"][0]["byteLength"] = len(d)
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    with open(pad, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(t) + len(d)) + struct.pack("<I4s", len(t), b"JSON") + t + struct.pack("<I4s", len(d), b"BIN\0") + d)
    print(naam, erbij_n, "driehoeken erbij")


for naam_, stoffen_ in WELKE.items():
    maak(naam_, stoffen_)
