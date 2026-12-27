"""Tekent de kaart van de plas voor het scherm waarop je zelf een parkoers maakt: python3 unreal/gereedschap/plaskaart.py
Uit data/plas.json (oever en grondgebruik) komt Bron/menu/plaskaart.png: 2400 x 2400 m, noorden boven, in de kleuren van course_editor_map.gd.
Daarnaast de kleine kaartjes tijdens het varen (zeilkern/spel/minikaart.cpp): minikaart_plas.png en minikaart_harderhaven.png.
Opnieuw draaien als data/plas.json of data/harderhaven/kaart.json verandert."""
import base64
import json
import os

import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
BREED = 2048                    # punten; ruim 1 m per punt
WATER, DIEP, RAND = (0.16, 0.33, 0.47), (0.10, 0.22, 0.36), (0.55, 0.70, 0.78)
LAND = ((0.15, 0.27, 0.14), (0.15, 0.27, 0.14), (0.28, 0.44, 0.20), (0.44, 0.43, 0.41), (0.59, 0.57, 0.51), (0.77, 0.71, 0.52), (0.67, 0.35, 0.24))      # per soort grond


def vloeiend(raster, n):
    """Vergroot een raster van vakmiddens naar n x n, vloeiend ertussenin."""
    plek = np.clip((np.arange(n) + 0.5) * raster.shape[0] / n - 0.5, 0, raster.shape[0] - 1)
    a = np.minimum(plek.astype(int), raster.shape[0] - 2)
    f = (plek - a).astype(np.float32)
    f = f.reshape((-1,) + (1,) * (raster.ndim - 1))
    rijen = raster[a] * (1 - f) + raster[a + 1] * f
    f = f.reshape((1, -1) + (1,) * (raster.ndim - 2))
    return rijen[:, a] * (1 - f) + rijen[:, a + 1] * f


def teken(bron, breed, naam, half=None):
    """Een kaart van breed x breed punten. half: m van het midden tot de rand, standaard alles."""
    with open(os.path.join(HIER, "../../data", bron), encoding="utf-8") as f:
        plas = json.load(f)
    n = plas["n"]
    heel = breed if half is None else int(round(breed * plas["size"] / (2.0 * half)))
    oever = np.frombuffer(base64.b64decode(plas["sdf"]), "<f4").reshape(n, n)
    grond = np.minimum(np.frombuffer(base64.b64decode(plas["lu"]), np.uint8).reshape(n, n), len(LAND) - 1)
    s = vloeiend(oever, heel)[..., None]                                    # m tot de oever, onder 0 is water
    land = vloeiend(np.array(LAND, np.float32)[grond], heel)
    diep = np.clip(-s / 120.0, 0.0, 1.0)
    water = np.array(WATER) * (1 - diep) + np.array(DIEP) * diep
    ondiep = np.clip(1.0 + s / 6.0, 0.0, 1.0) * 0.5                         # lichter vlak bij de kant: daar kan geen boei
    water = water * (1 - ondiep) + np.array(RAND) * ondiep
    is_land = np.clip(s / (plas["size"] / heel) + 0.5, 0.0, 1.0)            # zachte rand van een punt breed
    begin = (heel - breed) // 2
    kleur = (water * (1 - is_land) + land * is_land)[begin:begin + breed, begin:begin + breed]
    beeld = Image.fromarray(np.uint8(np.round(kleur * 255.0)), "RGB")
    beeld.quantize(192, dither=Image.Dither.NONE).convert("RGB").save(os.path.join(HIER, "../LelievletUnreal/Bron/menu", naam), optimize=True)


teken("plas.json", BREED, "plaskaart.png")
teken("plas.json", 768, "minikaart_plas.png", 760.0)                        # zelfde maten als in zeilkern/spel/vlet_spel.cpp
teken("harderhaven/kaart.json", 768, "minikaart_harderhaven.png", 1180.0)
