"""Zoekt plaatselijke namen in de C++ van het spel die een lid van AVletPawn verbergen. Unreal bouwt dan niet (C4458), en dat merk je pas op de pc."""
import glob
import os
import re
import sys

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Source", "LelievletUnreal")
OUDERS = {"Controller", "InputComponent", "RootComponent", "Owner", "Instigator", "Tags", "Children", "PlayerState", "InitialLifeSpan", "CustomTimeDilation"}      # van APawn en AActor
SOORT = r"(?:^|[(;,{]|\bconst\b|\bstatic\b)\s*[A-Za-z_][\w:]*(?:<[^;=()]*>)?[*&]?\s+"      # het soort van een nieuwe naam, zoals "const FVector& "


def leden():
    tekst = re.sub(r"//.*", "", open(os.path.join(BRON, "VletPawn.h"), encoding="utf-8").read())
    tekst = tekst[tekst.index("class AVletPawn") if "class AVletPawn" in tekst else tekst.index("AVletPawn :"):]
    uit = set(OUDERS)
    for regel in re.sub(r"UPROPERTY\([^)]*\)", "", tekst).split(";"):
        regel = re.sub(r"\{[^{}]*\}", "", regel.split("\n")[-1])
        while re.search(r"<[^<>]*>", regel):
            regel = re.sub(r"<[^<>]*>", "", regel)
        if "(" in regel.split("=")[0]:
            continue
        m = re.match(r"\s*(?:const |static )*[\w:]+[\s*&]+(.+)", regel)
        if m:
            uit.update(n.group(1) for n in (re.match(r"[\s*&]*(\w+)", d) for d in m.group(1).split(",")) if n)
    return uit


def controleer():
    namen, fouten = leden(), []
    for pad in sorted(glob.glob(os.path.join(BRON, "*.cpp"))):
        binnen = False
        for nr, regel in enumerate(open(pad, encoding="utf-8"), 1):
            regel = re.sub(r"//.*|\"[^\"]*\"", "", regel)
            if regel[:1] not in ("", " ", "\t", "\n", "{", "}", "#") and "(" in regel:
                binnen = "AVletPawn::" in regel
            if not binnen or "struct " in regel:
                continue
            for m in re.finditer(SOORT + r"(\w+)\s*(?=[=({;,:)])", regel):
                if m.group(1) in namen and not re.match(r"\s*(return|else|case|new|delete)\b", m.group(0)):
                    fouten.append("%s:%d: %s bestaat al als lid van AVletPawn" % (os.path.basename(pad), nr, m.group(1)))
    return namen, fouten


if __name__ == "__main__":
    namen, fouten = controleer()
    print("\n".join(fouten) if fouten else "Geen naam verbergt een van de %d leden van AVletPawn." % len(namen))
    sys.exit(1 if fouten else 0)
