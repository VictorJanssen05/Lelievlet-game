"""Paden, het bouwverslag en korte namen voor Unreal."""
import os
import traceback

import unreal


PROJECT = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir())
BRON = os.path.join(PROJECT, "Bron")
GELUID = os.path.normpath(os.path.join(PROJECT, "..", "..", "assets", "geluid"))
MAP = "/Game/Plas"
NIVEAU = MAP + "/Kralingse_Plas"
LOG = os.path.join(PROJECT, "bouwverslag.txt")

eal = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary
MP = unreal.MaterialProperty


def zeg(tekst):
    unreal.log("[proef] " + tekst)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(tekst + "\n")


def probeer(wat, functie, *a):
    """Een onderdeel dat mislukt houdt de rest niet tegen; het staat dan wel in het verslag."""
    try:
        return functie(*a)
    except Exception:
        zeg("MISLUKT: " + wat + "\n" + traceback.format_exc())
        return None
