"""De man die overal in het spel zit (Joe, assets/personen): zijn punten, gewichten en gewrichten, in meters, +x links, +y omhoog, +z vooruit."""
import json
import os
import struct
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
JOE = os.path.join(HIER, "..", "..", "..", "assets", "personen", "joe")
sys.path.insert(0, os.path.join(HIER, "..", "grond"))
import glb  # noqa: E402

HAND, ROMP, OGEN, GEZICHT, HAARDOS, VOETEN, BENEN, MOND, SCHOENEN, BROEK, SHIRT, SHIRT_RAND, ZWEMVEST = range(13)      # als eigen::MensDeel in zeilkern/eigen/zeiler.h
BOTTEN = 27


def lees(naam):
    with open(os.path.join(BRON, naam), "rb") as f:
        return f.read()


class Deel:
    def __init__(self, p, n, uv, hoek, bot, gewicht):
        self.p, self.n, self.uv, self.hoek, self.bot, self.gewicht = p, n, uv, hoek, bot, gewicht

    def kopie(self):
        return Deel(*(a.copy() for a in (self.p, self.n, self.uv, self.hoek, self.bot, self.gewicht)))


def joe():
    """De twaalf delen, in de volgorde van te_voet.json."""
    kop, ruw = json.loads(lees("te_voet.json")), lees("te_voet.bin")
    n = sum(d["punten"] for d in kop["delen"])
    bot = np.frombuffer(ruw, "u1", n * 4, n * 32).reshape(-1, 4)
    gewicht = np.frombuffer(ruw, "u1", n * 4, n * 36).reshape(-1, 4)
    uit, i = [], 0
    for (_, p, hoek, norm, uv), d in zip(alles("vlet_te_voet.glb"), kop["delen"]):
        k = d["punten"]
        assert len(p) == k and np.allclose(p, np.frombuffer(ruw, "<f4", n * 3).reshape(-1, 3)[i:i + k]), "vlet_te_voet.glb en te_voet.bin horen niet bij elkaar"
        uit.append(Deel(p, norm, uv, hoek, bot[i:i + k].copy(), gewicht[i:i + k].copy()))
        i += k
    return uit


def alles(naam):
    """(stof, punten, hoeken, normalen, uv) per deel van een glb."""
    ruw = lees(naam)
    lang = struct.unpack("<I", ruw[12:16])[0]
    g, inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]

    def neem(nr):
        a = g["accessors"][nr]
        blik = g["bufferViews"][a["bufferView"]]
        breed = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        w = np.frombuffer(inhoud, {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]], a["count"] * breed, blik.get("byteOffset", 0) + a.get("byteOffset", 0))
        return w.reshape(-1, breed) if breed > 1 else w
    for prim in g["meshes"][0]["primitives"]:
        at = prim["attributes"]
        yield (g["materials"][prim["material"]]["name"], neem(at["POSITION"]).astype("f8"), neem(prim["indices"]).astype("i4").reshape(-1, 3),
               neem(at["NORMAL"]).astype("f8"), neem(at["TEXCOORD_0"]).astype("f4"))


def gewrichten():
    """Waar elk bot in rust draait."""
    with open(os.path.join(JOE, "joe.gltf")) as f:
        g = json.load(f)
    a = g["accessors"][g["skins"][0]["inverseBindMatrices"]]
    blik = g["bufferViews"][a["bufferView"]]
    with open(os.path.join(JOE, "joe.bin"), "rb") as f:
        ruw = f.read()
    m = np.frombuffer(ruw, "<f4", 16 * BOTTEN, blik.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, 4, 4).transpose(0, 2, 1)
    return np.linalg.inv(m)[:, :3, 3]


def normalen(p, hoek):
    """Gladde normalen; punten op dezelfde plek (naden in het plaatje) krijgen dezelfde."""
    _, zelfde = np.unique(np.round(p, 5), axis=0, return_inverse=True)
    zelfde = zelfde.ravel()
    v = np.cross(p[hoek[:, 1]] - p[hoek[:, 0]], p[hoek[:, 2]] - p[hoek[:, 0]])
    som = np.zeros((zelfde.max() + 1, 3))
    for i in range(3):
        np.add.at(som, zelfde[hoek[:, i]], v)
    som /= np.maximum(np.linalg.norm(som, axis=1, keepdims=True), 1e-12)
    return som[zelfde]


def zacht(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
