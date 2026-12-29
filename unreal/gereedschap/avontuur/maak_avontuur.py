"""Maakt het model van de Avontuur (alle Bron/avontuur_*.glb behalve wiel, handel, schroef, naalden, touw en man) naar Victors 3D-scan.

    python3 unreal/gereedschap/avontuur/maak_avontuur.py [andere map om alleen de modellen in te zetten]
Draai dit na export.gd, vlaggen.py, avontuur_maat.py en avontuur_mast.py; daarna onderwater.py, rompmeten.py en rompatlas.py. Nodig: numpy, scipy, shapely, matplotlib, mapbox_earcut.
Elk vlak is nieuw gemaakt; uit de scan komen alleen maten (vorm.json, meten.py). Zet ook de plek van de delen, bolders en het oog goed,
en maakt zeilkern/wal/avontuurvorm.h (boord, reling en dek, voor avontuurdek.cpp) en zeilkern/boten/avontuurdek_meting.json (hoogtes van het model, voor test_avontuur.cpp).
"""
import json
import os
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.dirname(HIER)]
import dekspullen      # noqa: E402
import losse_delen     # noqa: E402
import opbouw          # noqa: E402
import romp            # noqa: E402
import stoffen         # noqa: E402
import stuurhut        # noqa: E402
from doekrand import op_de_lijst      # noqa: E402

BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
KERN = os.path.join(HIER, "..", "..", "zeilkern")
DUN = ("staal", "touw", "groentouw", "olijftouw", "roodtouw", "oranje", "wit", "blauw")      # geen dingen waar je tegenaan loopt
STEIGER = 0.69      # m boven water
OOG = (-6.94, 2.74, 0.0)
MAST_PLAT = float(np.radians(80.0))      # hij helt al 6 graden: zo ligt hij boven de lichtkap
# waar de landvasten vastzitten, en waar ze over de reling gaan
LIJNEN = {"koplijn": ((9.97, -1.62), (11.50, 0.0)), "voorspring": ((9.58, 1.64), None), "achterspring": ((-10.20, 1.45), None), "achterlandvast": ((-10.20, -1.45), (-11.45, -0.55))}


def delen():
    vast = romp.maak()
    st = stoffen.maak()
    for d in (opbouw.maak(), stuurhut.onderkant(), stuurhut.binnen(st), dekspullen.maak()):
        vast.neem(d)
    mast, top = losse_delen.mast()
    uit = {"romp": vast, "roer": losse_delen.roer(), "mast": mast, "want": losse_delen.want(top), "pijp": losse_delen.pijp(),
           "stootblok_bb": losse_delen.stootblok(-1), "stootblok_sb": losse_delen.stootblok(1), "kussens": losse_delen.kussens(), "plank": losse_delen.plank(STEIGER), "wiel": losse_delen.wiel()}
    uit.update(stuurhut.maak())
    uit.update({"anker": dekspullen.anker(), "lier_boven": dekspullen.verhaalkop(True), "lier_onder": dekspullen.verhaalkop(False), "lier_ketting": dekspullen.kettingwiel(), "lier_hand": dekspullen.handwiel(), "schakel": dekspullen.schakel()})
    return uit, st


def beeld():
    """motorboot_beeld.json: de plek van elk deel."""
    pad = os.path.join(BRON, "motorboot_beeld.json")
    with open(pad, encoding="utf-8") as f:
        alles = json.load(f)
    b = next(b for b in alles["boten"] if b["sleutel"] == "avontuur")
    plek = {**stuurhut.plekken(), "roer": (losse_delen.ROER, 0.0, 0.0), "mast": losse_delen.MAST, "want": (0, 0, 0), "pijp": (0, 0, 0)}
    # het kettingwiel draait mee met de ketting, de rest van de lier via tandwielen; de schakels tekent het spel zelf
    los = [{"deel": "anker", "ouder": "romp", "plek": [0.0, 0.0, 0.0], "draai": [], "schuif": [{"langs": [0.0, -1.0, 0.0], "wat": "anker"}], "weg": "anker_weg"}]
    for naam, hart, maal in (("lier_ketting", dekspullen.KETTINGWIEL, -1.0), ("lier_onder", dekspullen.KOP_ONDER, 1.0), ("lier_boven", dekspullen.KOP_BOVEN, -1.7), ("lier_hand", dekspullen.HANDWIEL, 0.35)):
        los.append({"deel": naam, "ouder": "romp", "plek": list(hart), "draai": [{"as": [0.0, 0.0, 1.0], "maal": maal, "wat": "lier"}]})
    b["delen"] = [d for d in b["delen"] if d["deel"] not in {q["deel"] for q in los}] + los
    verschuif = "maat_scan" not in b      # wat uit het vorige model komt, schuift maar een keer
    for d in b["delen"]:
        naam = d["deel"]
        if naam in plek:
            d["plek"] = [float(q) for q in plek[naam]]
        elif verschuif and (naam in ("wiel", "handel", "man") or naam.startswith("naald")):
            d["plek"][0] += stuurhut.SCHUIF_VOOR
        if naam == "schroef":
            d["plek"][1] = romp.AS_Y
        if naam == "dak":
            d["schuif"][0]["langs"] = [stuurhut.DAK_VOORUIT, 0.0, 0.0]
        if naam == "mast":
            d["draai"][0]["maal"] = MAST_PLAT
    b["maat_scan"] = 1
    b["oog"] = list(OOG)
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(alles, f, indent="\t", ensure_ascii=False)
        f.write("\n")


def lijnen():
    pad = os.path.join(BRON, "motorboten.json")
    with open(pad, encoding="utf-8") as f:
        regels = f.read().strip()[1:-1].split(",\n")
    nr = next(i for i, r in enumerate(regels) if r.startswith('"avontuur":'))
    a = json.loads(regels[nr].split(":", 1)[1])
    for l in a["lijnen"]:
        (x, z), uit = LIJNEN[l["naam"]]
        l["bolder"] = [x, round(float(romp.lijn("reling", x)) + (0.12 if x > 0 else 0.09), 3), z]
        l["uit"] = list(l["bolder"]) if uit is None else [uit[0], round(float(romp.lijn("reling", np.sign(uit[0]) * 11.4)) + 0.03, 3), uit[1]]
    regels[nr] = '"avontuur": ' + json.dumps(a, separators=(",", ":"))
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write("{" + ",\n".join(regels) + "}\n")


def vorm():
    """Halve breedte, reling en dek om de 10 cm, waar je in het spel op loopt."""
    s = np.linspace(romp.S0, romp.S1, 4000)
    r = romp.plek(s, romp.lijn("reling", s))[0]
    x = np.arange(np.ceil(r[:, 0].min() * 10), np.floor(r[:, 0].max() * 10) + 1) / 10
    rijen = []
    for q in x:
        w = np.interp(q, r[:, 0], -r[:, 2]) if abs(q) < 8.5 else np.max(-r[:, 2][np.abs(r[:, 0] - q) < 0.03])
        hoog = r[:, 1][np.argmin(np.hypot(r[:, 0] - q, r[:, 2] + w))]
        rijen.append("{%.3f, %.3f, %.3f, %.3f}" % (w, hoog, romp.dek(q, 1.6), romp.dek(q, 0.0)))
    with open(os.path.join(KERN, "wal", "avontuurvorm.h"), "w", encoding="utf-8", newline="\n") as f:
        f.write("// Gemaakt door gereedschap/avontuur/maak_avontuur.py, niet met de hand wijzigen.\n// Om de 10 cm langs het schip: halve breedte, reling, dek langs het boord en dek op de middellijn (m, vanaf het water).\n#pragma once\n\nnamespace vletspel {\n\n")
        f.write("constexpr double VORM_VAN = %.1f, VORM_STAP = 0.1;\nconstexpr double AVONTUURVORM[][4] = {\n" % x[0])
        for i in range(0, len(rijen), 6):
            f.write("\t" + ", ".join(rijen[i:i + 6]) + ",\n")
        f.write("};\n\n}  // namespace vletspel\n")


def hoogtes(vast):
    """De hoogste plek van de vaste romp op een raster, zonder de dunne dingen: daar legt test_avontuur.cpp het dek van het spel naast."""
    d = np.concatenate([p for stof, k in vast.delen.items() if stof not in DUN for p, _, _ in k]).reshape(-1, 3, 3)
    uit = []
    for x in np.arange(-11.45, 11.5, 0.23):
        s = d[(d[:, :, 0].min(1) <= x) & (d[:, :, 0].max(1) >= x)]
        for z in np.arange(-1.86, 1.9, 0.124):
            a, b, c = s[:, 0][:, [0, 2]], s[:, 1][:, [0, 2]], s[:, 2][:, [0, 2]]
            m = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (b[:, 1] - a[:, 1])
            goed = np.abs(m) > 1e-9
            q = np.where(goed, m, 1.0)
            u = ((x - a[:, 0]) * (c[:, 1] - a[:, 1]) - (c[:, 0] - a[:, 0]) * (z - a[:, 1])) / q
            v = ((b[:, 0] - a[:, 0]) * (z - a[:, 1]) - (x - a[:, 0]) * (b[:, 1] - a[:, 1])) / q
            raak = goed & (u >= 0) & (v >= 0) & (u + v <= 1)
            y = s[:, 0, 1] + u * (s[:, 1, 1] - s[:, 0, 1]) + v * (s[:, 2, 1] - s[:, 0, 1])
            uit.append([round(float(x), 3), round(float(z), 3), round(float(y[raak].max()), 3) if raak.any() else None])
    with open(os.path.join(KERN, "boten", "avontuurdek_meting.json"), "w", encoding="utf-8", newline="\n") as h:
        h.write(json.dumps(uit, separators=(",", ":")) + "\n")


def main():
    doel = sys.argv[1] if len(sys.argv) > 1 else BRON
    modellen, st = delen()
    som = 0
    for naam, b in modellen.items():
        b.bewaar(doel, "avontuur_" + naam, st)
        som += b.driehoeken()
        print("avontuur_%-18s %2d stoffen %6d driehoeken" % (naam, len(b.delen), b.driehoeken()))
    print("samen", som)
    if doel == BRON:
        for naam in modellen:
            op_de_lijst("avontuur_" + naam)
        beeld()
        lijnen()
        vorm()
        vast = modellen["romp"]
        vast.neem(modellen["anker"])
        for naam, hart in (("lier_boven", dekspullen.KOP_BOVEN), ("lier_onder", dekspullen.KOP_ONDER), ("lier_ketting", dekspullen.KETTINGWIEL), ("lier_hand", dekspullen.HANDWIEL)):
            vast.neem(modellen[naam].schuif(hart))
        hoogtes(vast)


if __name__ == "__main__":
    main()
