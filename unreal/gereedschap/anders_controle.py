"""Kijkt of elk onderdeel in ANDERS (Content/Python/plas/deel.py) echt bestaat. Een verkeerde naam zou bij het bouwen stil overgeslagen worden.
En of elk model in Bron gebouwd wordt: het staat onder "bestanden" in scene.json, of de Python-bouw noemt het zelf. Anders is het in het spel onzichtbaar."""
import glob
import json
import os
import re
import sys
from unittest.mock import MagicMock

UNREAL = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal")
sys.dont_write_bytecode = True
sys.modules["unreal"] = MagicMock()      # buiten Unreal: alleen de lijsten zijn nodig
sys.modules["unreal"].Paths.convert_relative_path_to_full.return_value = UNREAL
sys.path.insert(0, os.path.join(UNREAL, "Content", "Python"))

import plas_bouw
from plas import deel

GROEPEN = ("straat_", "wieken_", "boom_", "groei_")      # deze zoekt de Python-bouw op soort

namen = set()
for gebied, _ in plas_bouw.GEBIEDEN:
    with open(os.path.join(UNREAL, "Bron", gebied, "scene.json"), encoding="utf-8") as f:
        namen |= {gebied + "|" + n for n in plas_bouw.onderdelen(gebied, json.load(f))}
fouten = ["ONBEKEND ONDERDEEL in ANDERS: versie %d, %s" % (v, n) for v, lijst in deel.ANDERS.items() for n in lijst if not any(deel.raakt((n,), m) for m in namen)]
python = ""
for pad in glob.glob(os.path.join(UNREAL, "Content", "Python", "**", "*.py"), recursive=True):
    with open(pad, encoding="utf-8") as f:
        python += f.read()
for gebied, _ in plas_bouw.GEBIEDEN:
    with open(os.path.join(UNREAL, "Bron", gebied, "scene.json"), encoding="utf-8") as f:
        lijst = {n for l in json.load(f)["bestanden"].values() for n in l}
    for pad in glob.glob(os.path.join(UNREAL, "Bron", gebied, "*.glb")):
        naam = os.path.basename(pad)[:-4]
        stam = re.escape(re.sub(r"_(\d+|[a-c])$", "", naam))      # "beschoeiing_%d"
        if naam not in lijst and not naam.startswith(GROEPEN) and not re.search(r'["/]%s(_?%%|["_.])' % stam, python):
            fouten.append("WORDT NIET GEBOUWD: Bron/%s staat niet onder bestanden in scene.json (zie op_de_lijst in doekrand.py)" % os.path.join(gebied, naam + ".glb"))
print("\n".join(fouten) if fouten else "Elk onderdeel in ANDERS bestaat, en elk model wordt gebouwd.")
sys.exit(1 if fouten else 0)
