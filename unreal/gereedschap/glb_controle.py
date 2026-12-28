"""Kijkt of elk model in Bron de soorten getallen heeft die glTF voorschrijft. Klopt er een niet, dan leest Unreal het model zonder foutmelding
in met nul driehoeken en is het in het spel onzichtbaar.  python3 unreal/gereedschap/glb_controle.py (draait mee in controle.sh)"""
import glob
import json
import os
import struct
import sys

SOORT = {"POSITION": ("VEC3",), "NORMAL": ("VEC3",), "TANGENT": ("VEC4",), "TEXCOORD_0": ("VEC2",), "TEXCOORD_1": ("VEC2",), "COLOR_0": ("VEC3", "VEC4"), "JOINTS_0": ("VEC4",), "WEIGHTS_0": ("VEC4",)}
BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Bron")

fouten = []
for pad in sorted(glob.glob(os.path.join(BRON, "**", "*.glb"), recursive=True)):
    with open(pad, "rb") as f:
        j = json.loads(f.read(struct.unpack("<I", f.read(20)[12:16])[0]))
    for deel in (p for m in j.get("meshes", []) for p in m["primitives"]):
        for wat, nr in deel["attributes"].items():
            soort = j["accessors"][nr]["type"]
            if soort not in SOORT.get(wat, (soort,)):
                fouten.append("FOUT MODEL: %s: %s is %s, dat moet %s zijn" % (os.path.relpath(pad, BRON), wat, soort, " of ".join(SOORT[wat])))
print("\n".join(fouten) if fouten else "Elk model heeft de goede soorten getallen.")
sys.exit(1 if fouten else 0)
