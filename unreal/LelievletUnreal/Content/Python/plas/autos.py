"""Geparkeerde auto's langs de vaarroute, op de plekken uit Bron/autos.json (gereedschap/grond/parkeren.py). Hoort bij het onderdeel straat.

De modellen komen uit City Sample Vehicles van Epic en staan alleen op de pc: ze mogen niet in de openbare GitHub. Zonder die map staan er geen auto's.
"""
import json
import os

import unreal

from .basis import BRON, eal, probeer, zeg
from .neerzetten import groep

MAPPEN = ("/Game/Vehicle", "/Game/CitySampleVehicles")      # waar het pakket zijn bestanden neerzet; nakijken na het toevoegen
NIET = ("taxi", "bus", "truck", "semi", "garbage", "trailer", "pickup", "police", "wheel", "glass", "door", "damage", "interior")
LANG, BREED, HOOG = (350.0, 620.0), (150.0, 260.0), (115.0, 290.0)      # cm: van kleine auto tot bestelbusje


def _past(m):
    d = m.get_bounding_box()
    x, y, z = d.max.x - d.min.x, d.max.y - d.min.y, d.max.z - d.min.z
    return LANG[0] < max(x, y) < LANG[1] and BREED[0] < min(x, y) < BREED[1] and HOOG[0] < z < HOOG[1]


def modellen():
    """Hele auto's in het pakket, op naam gesorteerd zodat elke bouw dezelfde keuze maakt."""
    paden = [p.split(".")[0] for map_ in MAPPEN if eal.does_directory_exist(map_) for p in eal.list_assets(map_, True, False)]
    uit = []
    for pad in sorted(set(paden)):
        if any(q in pad.rsplit("/", 1)[1].lower() for q in NIET):
            continue
        if eal.find_asset_data(pad).asset_class_path.asset_name != "StaticMesh":
            continue
        m = eal.load_asset(pad)
        if m and _past(m):
            uit.append(m)
    return uit


def autos(assen):
    met = modellen()
    if not met:
        zeg("geen auto's: City Sample Vehicles staat niet in Content (of er zit geen los model van een hele auto in)")
        return
    with open(os.path.join(BRON, "autos.json"), encoding="utf-8") as f:
        rijen = json.load(f)["autos"]
    for i, m in enumerate(met):
        deel = [q for q in rijen if int(q[4] * len(met)) == i]
        if deel:
            probeer("auto " + m.get_name(), _zet, m, deel, assen)


def _zet(m, rijen, assen):
    d = m.get_bounding_box()
    draai = 0.0 if d.max.x - d.min.x > d.max.y - d.min.y else -90.0      # de neus hoort naar +x te wijzen
    comp = groep("Auto " + m.get_name(), m)
    punten = []
    for x, y, z, hoek, _ in rijen:
        p = assen.punt([x, y, z])
        punten.append(unreal.Transform(unreal.Vector(p.x, p.y, p.z - d.min.z), unreal.Rotator(roll=0.0, pitch=0.0, yaw=draai - hoek), unreal.Vector(1.0, 1.0, 1.0)))
    comp.add_instances(punten, False, True)
    zeg("%s: %d" % (m.get_name(), len(rijen)))
