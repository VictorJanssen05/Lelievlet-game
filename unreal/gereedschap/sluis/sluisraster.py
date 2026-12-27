"""Hoe hoog de modellen uit Bron/ liggen, op een raster van bovenaf gezien. Voor lopen.py en voor het hek in voorhaven.py."""
import json
import os
import struct

import numpy as np

from maat import BRON

NIKS = -9.0      # hier ligt niets
GROND = ("luchtfoto", "palet")


def driehoeken(naam, stoffen=("",)):
    with open(os.path.join(BRON, naam), "rb") as f:
        b = f.read()
    n = struct.unpack_from("<I", b, 12)[0]
    j, d = json.loads(b[20:20 + n]), b[28 + n:]

    def lees(i, soort, breed):
        a = j["accessors"][i]
        v = j["bufferViews"][a["bufferView"]]
        return np.frombuffer(d, soort, a["count"] * breed, v.get("byteOffset", 0) + a.get("byteOffset", 0))
    for m in j["meshes"]:
        for p in m["primitives"]:
            if not j["materials"][p["material"]]["name"].startswith(stoffen):
                continue
            q = lees(p["attributes"]["POSITION"], "<f4", 3).reshape(-1, 3)
            i = lees(p["indices"], {5121: "u1", 5123: "<u2", 5125: "<u4"}[j["accessors"][p["indices"]]["componentType"]], 1)
            yield q[i.astype(int)].reshape(-1, 3, 3)


def hoogte(modellen, stoffen, x0, z0, breed, diep, vak, hoogst):
    """De hoogste plek (m) in het midden van elk vakje: diep rijen van breed vakjes vanaf vakje (x0, z0). Wat hoger is dan hoogst telt niet mee."""
    x1, z1 = x0 + breed, z0 + diep
    X, Z = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(z0, z1) + 0.5)
    top = np.full(X.shape, NIKS)
    for naam in modellen:
        for t in driehoeken(naam, stoffen):
            t = t.astype(float)
            q = t[:, :, [0, 2]] / vak
            k = (q.max(1) > (x0, z0)).all(1) & (q.min(1) < (x1, z1)).all(1) & (t[:, :, 1].max(1) < hoogst)
            for (a, b, c), y in zip(q[k], t[k][:, :, 1]):
                det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
                if abs(det) < 1e-6:
                    continue
                i0, j0 = np.maximum(np.floor(np.min((a, b, c), 0)).astype(int) - (x0, z0), 0)
                i1, j1 = np.minimum(np.ceil(np.max((a, b, c), 0)).astype(int) - (x0, z0) + 1, (x1 - x0, z1 - z0))
                px, pz = X[j0:j1, i0:i1] - a[0], Z[j0:j1, i0:i1] - a[1]
                u, v = (px * (c[1] - a[1]) - (c[0] - a[0]) * pz) / det, ((b[0] - a[0]) * pz - px * (b[1] - a[1])) / det
                h = np.where((u >= -1e-6) & (v >= -1e-6) & (u + v <= 1.000001), y[0] + u * (y[1] - y[0]) + v * (y[2] - y[0]), NIKS)
                np.maximum(top[j0:j1, i0:i1], h, out=top[j0:j1, i0:i1])
    return top
