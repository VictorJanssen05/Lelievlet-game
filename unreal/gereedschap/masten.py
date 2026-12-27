"""Zoekt de masten van de jachthavens op en schrijft waar ze staan naar zeilkern/spel/masten.h; daar hoor je de vallen tikken (klanken.cpp).
Nodig: numpy. Draai na gereedschap/jachten/maak_jachten.py: python3 unreal/gereedschap/masten.py"""
import json
import os
import struct

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "../LelievletUnreal/Bron")
UIT = os.path.join(HIER, "../zeilkern/spel/masten.h")
MAST = 6.0        # m: wat hoger komt, is een mast
GROEP = 45.0      # m: masten die zo dicht bij elkaar staan, klinken als een plek


def punten(pad):
    """Alle punten van een glb, zonder de verplaatsing van de delen (die is hier overal nul)."""
    with open(pad, "rb") as f:
        b = f.read()
    lang = struct.unpack("<I", b[12:16])[0]
    kop, data = json.loads(b[20:20 + lang]), b[28 + lang:]
    uit = []
    for m in kop["meshes"]:
        for q in m["primitives"]:
            a = kop["accessors"][q["attributes"]["POSITION"]]
            v = kop["bufferViews"][a["bufferView"]]
            stap = v.get("byteStride", 12) // 4
            ruw = np.frombuffer(data, np.float32, (a["count"] - 1) * stap + 3, v.get("byteOffset", 0) + a.get("byteOffset", 0))
            uit.append(np.stack([ruw[k::stap][:a["count"]] for k in range(3)], 1))
    return np.concatenate(uit)


def masten(pad):
    v = punten(pad)
    los, uit = np.unique(np.round(v[v[:, 1] > MAST][:, [0, 2]] / 3.0), axis=0) * 3.0, []
    while len(los):      # steeds de volste plek eerst
        tel = [(np.hypot(*(los - p).T) < GROEP).sum() for p in los]
        midden = los[int(np.argmax(tel))]
        bij = np.hypot(*(los - midden).T) < GROEP
        uit.append((*los[bij].mean(0), int(bij.sum())))
        los = los[~bij]
    return uit


if __name__ == "__main__":
    with open(UIT, "w", encoding="utf-8") as f:
        f.write("// Gemaakt uit jachtboten.glb met gereedschap/masten.py: waar de masten van de jachthavens staan. Niet met de hand veranderen.\n#pragma once\n\nnamespace vletspel {\n\nstruct Mastplek { int gebied; double x, z; int masten; };\ninline constexpr Mastplek MASTPLEKKEN[] = {\n")
        for gebied, naam in enumerate(("jachtboten.glb", "harderhaven/jachtboten.glb")):
            for x, z, n in masten(os.path.join(BRON, naam)):
                f.write("\t{%d, %.0f.0, %.0f.0, %d},\n" % (gebied, x, z, n))
        f.write("};\n\n}  // namespace vletspel\n")
