"""Kijkt of elk onderdeel in ANDERS (Content/Python/plas/deel.py) echt bestaat. Een verkeerde naam zou bij het bouwen stil overgeslagen worden."""
import json
import os
import sys
from unittest.mock import MagicMock

UNREAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal")
sys.dont_write_bytecode = True
sys.modules["unreal"] = MagicMock()      # buiten Unreal: alleen de lijsten zijn nodig
sys.modules["unreal"].Paths.convert_relative_path_to_full.return_value = UNREAL
sys.path.insert(0, os.path.join(UNREAL, "Content", "Python"))

import plas_bouw
from plas import deel

namen = set()
for gebied, _ in plas_bouw.GEBIEDEN:
    with open(os.path.join(UNREAL, "Bron", gebied, "scene.json"), encoding="utf-8") as f:
        namen |= {gebied + "|" + n for n in plas_bouw.onderdelen(gebied, json.load(f))}
fouten = ["ONBEKEND ONDERDEEL in ANDERS: versie %d, %s" % (v, n) for v, lijst in deel.ANDERS.items() for n in lijst if not any(deel.raakt((n,), m) for m in namen)]
print("\n".join(fouten) if fouten else "Elk onderdeel in ANDERS bestaat.")
sys.exit(1 if fouten else 0)
