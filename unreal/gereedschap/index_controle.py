"""Kijkt of elke functie in de tabel van INDEX.md echt in het bestand ernaast staat, en of elk bestand bovenaan zegt waar het over gaat."""
import os
import re
import sys

HIER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
MAPPEN = {"Laadscherm/": "LelievletUnreal/Source/LelievletLaadscherm/", "Source/": "LelievletUnreal/Source/LelievletUnreal/", "Python/": "LelievletUnreal/Content/Python/", "data/": "../data/"}
MAPPEN.update({m + "/": "zeilkern/" + m + "/" for m in ("spel", "lessen", "wedstrijd", "wal", "boten", "route", "net", "eigen", "helling", "server")})


def pad(naam):
    for kort, lang in MAPPEN.items():
        if naam.startswith(kort):
            return os.path.join(HIER, lang + naam[len(kort):])
    return os.path.join(HIER, naam)


def functies(regels):
    mis = []
    for regel in regels:
        vak = [v.strip() for v in regel.split("|")[1:-1]]
        if len(vak) != 3 or vak[0] == "Onderwerp" or vak[0].startswith(("-", "`", "C++")):      # de tabel met vertaalde bestanden heeft geen functies
            continue
        namen = [n for n in re.findall(r"`([^`]+)`", vak[1]) if re.search(r"\.(cpp|h|py|gd)$", n)]
        weg = [n for n in namen if not os.path.exists(pad(n))]
        mis += ["BESTAAT NIET: %s (bij %s)" % (n, vak[0]) for n in weg]
        tekst = "".join(open(pad(n), encoding="utf-8").read() for n in namen if n not in weg)
        for f in re.findall(r"`(\w+)`", vak[2]):
            if namen and not re.search(r"\b%s\b" % f, tekst):
                mis.append("STAAT ER NIET IN: %s in %s (bij %s)" % (f, ", ".join(namen), vak[0]))
    return mis


def koppen():
    mis = []
    for map_ in ("gereedschap", "zeilkern", "LelievletUnreal/Source", "LelievletUnreal/Content/Python"):
        for hier, onder, bestanden in os.walk(os.path.join(HIER, map_)):
            if "enet" in onder:
                onder.remove("enet")      # niet zelf geschreven
            for b in bestanden:
                if not b.endswith((".cpp", ".h", ".py", ".gd")) or b.startswith("Kern_") or b == "__init__.py":
                    continue
                regels = open(os.path.join(hier, b), encoding="utf-8").read().split("\n")[:4]
                if not any(re.match(r'\s*(//|#[^i!]|##|"""|\'\'\')', r) for r in regels):
                    mis.append("GEEN UITLEG BOVENAAN: " + os.path.relpath(os.path.join(hier, b), HIER))
    return mis


fouten = functies(open(os.path.join(HIER, "INDEX.md"), encoding="utf-8").read().split("\n")) + koppen()
print("\n".join(fouten) if fouten else "Elke functie uit de index is te vinden.")
sys.exit(1 if fouten else 0)
