#!/usr/bin/env python3
"""Zet de zeilberekening uit het Godot-spel (GDScript met vaste types) om naar gewone C++ in unreal/zeilkern/bron/.

    python3 unreal/gereedschap/gd2cpp.py

Een vertaler in plaats van overtypen: zo sluipen er geen tikfouten in 5000 regels rekenwerk, en verandert er nog iets in
de Godot-versie, dan is de C++ in een seconde weer gelijk. De uitkomst wordt getest met unreal/zeilkern/test.sh.
Wat er bewust niet meegaat (havens, bruggen, schade, wind van andere boten) staat in gd2cpp_delen/pleisters.py.
"""
import os

from gd2cpp_delen.klasse import alle_code, verzamel, vertaal
from gd2cpp_delen.lezen import lees_regels
from gd2cpp_delen.pleisters import pleisters
from gd2cpp_delen.typen import KENNIS, Klasse
from gd2cpp_delen.woorden import HEADER, KLASSEN, WORTEL


def main():
    werk = []
    for bestand, naam, headers in KLASSEN:
        with open(os.path.join(WORTEL, bestand)) as f:
            s = pleisters(bestand, f.read())
        kl = KENNIS[naam] = Klasse(naam)
        regels = lees_regels(s)
        verzamel(kl, regels)
        werk.append((bestand, kl, headers, regels))
    for w in werk:
        vertaal(*w)
        print(w[0], "->", HEADER[w[1].naam] + ".h/.cpp")


main()
