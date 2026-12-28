"""Zet de gegevens van de losse versie klaar zonder Unreal, met de echte gegevens_mee() -> <map>. Hoort bij test_gegevens.sh.

Kijkt ook of elk bestand dat de Unreal-kant bij naam opent erbij zit.
"""
import os
import re
import sys
import types

UNREAL = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
PROJECT = os.path.join(UNREAL, "LelievletUnreal")


def klaarzetten(doel):
    """gegevens_mee() schrijft altijd naar <project>/Content/Data; hier wijst die naar een eigen map."""
    bestand = os.path.join(PROJECT, "Content", "Python", "plas", "gegevens.py")
    with open(bestand, encoding="utf-8") as f:
        tekst = f.read()
    regel = 'doel = os.path.join(PROJECT, "Content", "Data")'
    if regel not in tekst:
        sys.exit("gegevens.py is veranderd: pas zet_gegevens_klaar.py aan")
    tekst = tekst.replace(regel, "doel = DOEL").replace("from .basis import BRON, PROJECT", "")
    module = types.ModuleType("gegevens")
    module.__dict__.update(DOEL=doel, PROJECT=PROJECT, BRON=os.path.join(PROJECT, "Bron"))
    exec(compile(tekst, bestand, "exec"), module.__dict__)
    module.gegevens_mee()


def ontbreekt(doel):
    """Namen achter GegevensPad en LeesTekst in de code van Unreal, plus de lijst van Lees(...) met .bin, .json, .glb, .png of .ttf."""
    namen = set()
    for map_, _, bestanden in os.walk(os.path.join(PROJECT, "Source")):
        for naam in bestanden:
            if naam.endswith((".cpp", ".h")):
                with open(os.path.join(map_, naam), encoding="utf-8") as f:
                    namen |= set(re.findall(r'"([\w/]+\.(?:bin|json|glb|ttf))"', f.read()))
    return sorted(n for n in namen if not os.path.exists(os.path.join(doel, n)))


if __name__ == "__main__":
    klaarzetten(sys.argv[1])
    mis = ontbreekt(sys.argv[1])
    if mis:
        sys.exit("ONTBREEKT in de losse versie: " + ", ".join(mis))
