"""De delen van Aphrodite die bewegen als ze zeil zet, en haar drie zeilen als doek dat van vorm verandert.

maak_aphrodite.py roept dit aan. Maakt Bron/aphrodite_zeilen.json (zeilkern/spel/zeilbeeld.cpp leest dat) en Bron/zeil_aphrodite_*.png/.jpg (plas/zeildoek.py).
Hoe alles beweegt komt uit aphrodite.js: de zeilen hebben in het model een vorm "bol" (naar lij) en een vorm "neer" (gestreken).
"""
import io
import json
import os

import numpy as np
from PIL import Image

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "LelievletUnreal", "Bron")
# knoop in het model: deel in het spel. Wat hier niet in staat hoort bij de romp of het roer
DEEL = {"giek_hout": "giek", "grootzeil_beslagen": "groot_doek", "gaffel_hout": "gaffel", "boegspriet_hout": "spriet", "klimnet": "spriet", "geusje": "spriet", "kluiver_beslagen": "spriet_doek", "fok_beslagen": "fok_doek",
        "zwaard_bb_blad": "zwaard_bb", "zwaard_sb_blad": "zwaard_sb"}
OM = {"giek": "giek", "groot_doek": "giek", "gaffel": "gaffel", "spriet": "boegspriet", "spriet_doek": "boegspriet", "fok_doek": None, "zwaard_bb": "zwaard_bb", "zwaard_sb": "zwaard_sb", "stagen": None}
STAGEN = (("nok", "top", 0.006), ("nok", "water", 0.007), ("nok", "boeg_sb", 0.006), ("nok", "boeg_bb", 0.006))      # alleen met de boegspriet omlaag
LOPEND = (            # touw dat meebeweegt: van, naar, straal, wanneer (kant: alleen aan lij, + = stuurboord)
    ("gieknok", "top", 0.006, 0, None), ("piek", "val", 0.007, 0, None), ("klauw", "klauwval", 0.007, 0, None), ("schoot_giek", "schoot_dek", 0.009, 0, None),
    ("fok_hoek", "foks_sb", 0.008, 1, "fok"), ("fok_hoek", "foks_bb", 0.008, -1, "fok"), ("kluiver_hoek", "kluivs_sb", 0.007, 1, "kluiver"), ("kluiver_hoek", "kluivs_bb", 0.007, -1, "kluiver"),
    ("zwaard_sb", "zwaard_sb_val", 0.007, 0, None), ("zwaard_bb", "zwaard_bb_val", 0.007, 0, None))
LICHT = 140           # hoeveel zon er door het doek komt (alfa), zoals het bruine doek van de vletten


def plekken(m, om, nul):
    """Waar elk deel om draait, in de assen van de boot."""
    return {deel: om(m.waar[knoop][1][None])[0] if knoop else nul for deel, knoop in OM.items()}


def _as(m, om, knoop):
    return om((m.waar[knoop][0] @ (1.0, 0.0, 0.0))[None])[0]


def delen(m, om, plek, nul, rond):
    """De delen voor motorboot_beeld.json; de waarden (wat) rekent zeilbeeld.cpp uit."""
    e = {k: m.knopen[m.nr[k]].get("extras", {}) for k in ("gaffel", "boegspriet", "zwaard_bb", "zwaard_sb")}

    def deel(naam, ouder="romp", draai=(), **meer):
        van = nul if ouder == "romp" else plek[ouder]
        return {"deel": naam, "ouder": ouder, "plek": rond(plek[naam] - van), "draai": [{"as": rond(a, 6), "maal": rond(float(w), 6), "wat": wat} for a, w, wat in draai], **meer}
    return [deel("giek", draai=[((0.0, 1.0, 0.0), 1.0, "giek")]), deel("groot_doek", "giek", weg="groot_op"),
            deel("gaffel", "giek", draai=[(_as(m, om, "gaffel"), 1.0, "gaffel")], schuif=[{"langs": rond([0.0, -e["gaffel"]["dicht_y"], 0.0]), "wat": "gaffel_op"}]),
            deel("spriet", draai=[(_as(m, om, "boegspriet"), -e["boegspriet"]["op_rad"], "spriet_neer")]), deel("spriet_doek", "spriet", weg="kluiver_op"),
            deel("fok_doek", weg="fok_op"), deel("stagen", weg="spriet_op")] + [
            deel(k, draai=[(_as(m, om, k), e[k]["zak_rad"], k)]) for k in ("zwaard_bb", "zwaard_sb")]


def _doek(m, om, naam, waar, rond):
    p = m.j["meshes"][m.knopen[m.nr[naam]]["mesh"]]["primitives"][0]
    r = m.waar[naam][0]
    vorm = [om(m.rij(i) @ r.T) for i in (p["attributes"]["POSITION"], p["targets"][0]["POSITION"], p["targets"][1]["POSITION"])]
    vorm[0] = vorm[0] + waar
    uv = m.rij(p["attributes"]["TEXCOORD_0"])
    schoot = np.flatnonzero(uv[:, 0] > 0.99)
    hoek = int(schoot[vorm[0][schoot, 1].argmin()])
    return {"naam": naam, "punten": rond(vorm[0].ravel()), "bol": rond(vorm[1].ravel()), "neer": rond(vorm[2].ravel()), "uv": rond(uv.ravel()), "driehoeken": m.rij(p["indices"]).ravel().astype(int).tolist(), "hoek": hoek}


def zeilen(m, om, plek, nul, rond):
    """Het doek, het grootzeil in de assen van de giek en de fok en kluiver in die van de boot, en het lopend want."""
    doeken = [_doek(m, om, naam, om(m.waar[naam][1][None])[0] - (plek["giek"] if naam == "grootzeil" else nul), rond) for naam in ("grootzeil", "fok", "kluiver")]

    def punt(naam):
        if naam in ("fok_hoek", "kluiver_hoek"):
            return {"zeil": 1 if naam == "fok_hoek" else 2}
        deel = {"gieknok": "giek", "schoot_giek": "giek", "piek": "gaffel", "klauw": "gaffel", "zwaard_sb": "zwaard_sb", "zwaard_bb": "zwaard_bb"}.get(naam, "")
        return {"deel": deel, "plek": rond(m.punt(naam) - (plek[deel] if deel else nul))}
    g = m.knopen[m.nr["gaffel"]]["extras"]
    uit = {"gaffel_op": g["hoek_op"], "gaffel_neer": g["hoek_neer"], "doeken": doeken,
           "lijnen": [{"van": punt(a), "naar": punt(b), "straal": r, "kant": kant, "zeil": {"fok": 1, "kluiver": 2}.get(zeil, -1)} for a, b, r, kant, zeil in LOPEND]}
    with open(os.path.join(BRON, "aphrodite_zeilen.json"), "w", encoding="utf-8", newline="") as f:
        f.write(json.dumps(uit, separators=(",", ":")) + "\n")


def plaatjes(m):
    """Het doek uit het model, met naden en rifbanden; allebei de kanten zien er hetzelfde uit."""
    b = m.j["bufferViews"][m.j["images"][0]["bufferView"]]
    doek = Image.open(io.BytesIO(m.d[b.get("byteOffset", 0):b.get("byteOffset", 0) + b["byteLength"]])).convert("RGB").resize((1024, 1024), Image.LANCZOS)
    doek.putalpha(LICHT)
    for kant in ("bb", "sb"):
        doek.save(os.path.join(BRON, "zeil_aphrodite_%s.png" % kant))
    Image.new("RGB", (64, 64), (128, 128, 255)).save(os.path.join(BRON, "zeil_aphrodite_relief.jpg"), quality=95)
