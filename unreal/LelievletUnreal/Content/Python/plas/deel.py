"""Alleen de onderdelen opnieuw bouwen die veranderd zijn, in een level dat er al staat. Dat scheelt een hele bouwronde."""
import os

import unreal

from .basis import MAP, eal, zeg
from .inlezen import KLAAR

# versie: welke onderdelen (zie onderdelen() in plas_bouw.py) in die versie anders zijn, als "gebied|naam".
# Staat een versie hier niet, dan wordt alles opnieuw gebouwd.
ANDERS = {
    40: ("|ondergrond", "|grond_ver", "|bomen"),
    41: ("|straat",),
    42: ("harderhaven|harderhaven/haven", "harderhaven|harderhaven/ponton_groot", "harderhaven|harderhaven/ponton_banden", "harderhaven|harderhaven/ponton_klein"),
}
# hoe de acteurs van een onderdeel in het level heten, als dat niet gewoon de naam van het onderdeel is
HEET = {"bomen": ("Bomen ",), "ondergrond": ("ondergrond", "grond"), "straat": ("Straat ",),
        "harderhaven/haven": ("harderhaven/haven", "harderhaven/haven_0", "harderhaven/haven_1")}      # was in twee stukken, met de pontons erin


def anders(van, tot):
    """Wat er tussen twee versies veranderd is, of None als alles opnieuw moet."""
    if van is None or van >= tot or any(v not in ANDERS for v in range(van + 1, tot + 1)):
        return None
    return {n for v in range(van + 1, tot + 1) for n in ANDERS[v]}


def modellen_houden():
    """Bomen staan in beide levels: gebruik de modellen die er al zijn, anders raakt het andere level de zijne kwijt."""
    for pad in eal.list_assets(MAP, recursive=True):
        naam = pad[len(MAP) + 1:].split("/")[0]
        if naam.startswith("boom_") and naam not in KLAAR:
            m = eal.load_asset(pad)
            if isinstance(m, unreal.StaticMesh):
                KLAAR[naam] = m


def haal_weg(namen):
    """Haal de oude acteurs van deze onderdelen uit het level dat open is."""
    acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    weg = []
    for a in acteurs.get_all_level_actors():
        label = a.get_actor_label()
        for n in namen:
            if any(label == h or (h.endswith(" ") and label.startswith(h)) for h in HEET.get(n, (n,))):
                weg.append(a)
                break
    acteurs.destroy_actors(weg)
    zeg("deelbouw: %d oude onderdelen weg voor %s" % (len(weg), ", ".join(os.path.basename(n) for n in namen)))
