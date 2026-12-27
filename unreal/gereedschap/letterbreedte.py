#!/usr/bin/env python3
"""Maakt zeilkern/spel/letterbreedte.h: hoe breed elke letter van Fredoka is, zodat de zeilkern zelf regels kan afbreken.

    pip install fonttools; python3 unreal/gereedschap/letterbreedte.py
"""
import os

from fontTools.ttLib import TTFont

HIER = os.path.dirname(os.path.abspath(__file__))
f = TTFont(os.path.join(HIER, "..", "LelievletUnreal", "Bron", "menu", "fredoka-600.ttf"))
em, namen, maten = f["head"].unitsPerEm, f.getBestCmap(), f["hmtx"]
rij = [round(1000 * maten[namen[c]][0] / em) if c in namen else 0 for c in range(32, 256)]
with open(os.path.join(HIER, "..", "zeilkern", "spel", "letterbreedte.h"), "w") as uit:
    uit.write("// Gemaakt met gereedschap/letterbreedte.py: breedte van teken 32 tot en met 255 van Fredoka, in duizendsten van de letterhoogte.\n"
              "#pragma once\n\nnamespace vletspel {\n\nconstexpr short LETTER_BREED[224] = {\n")
    for i in range(0, 224, 16):
        uit.write("\t" + ", ".join(map(str, rij[i:i + 16])) + ",\n")
    uit.write("};\n\n}  // namespace vletspel\n")
