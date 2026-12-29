"""Zet Aphrodite in de gegevens van het spel: motorboten.json (varen), motorboot_beeld.json (delen en ligplaats) en scene.json (wat er gebouwd wordt)."""
import json
import os

import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "LelievletUnreal", "Bron")
NAAM = "aphrodite"


def lijst_in(tekst, sleutel, nieuw):
    """Verander een lijst in de tekst van een groot json-bestand; de rest blijft letterlijk staan."""
    kop = '"%s":' % sleutel
    van = tekst.index(kop) + len(kop)
    oud, lang = json.JSONDecoder().raw_decode(tekst[van:].lstrip())
    van += len(tekst[van:]) - len(tekst[van:].lstrip())
    return tekst[:van] + json.dumps(nieuw(oud), separators=(",", ":"), ensure_ascii=False) + tekst[van + lang:]


def open_bestand(naam):
    with open(os.path.join(BRON, naam), encoding="utf-8", newline="") as f:
        return f.read()


def bewaar(naam, tekst):
    with open(os.path.join(BRON, naam), "w", encoding="utf-8", newline="") as f:
        f.write(tekst)


def beeld(boot, plek, koers, vooruit):
    """Haar delen en haar ligplaats in motorboot_beeld.json. Altijd achteraan: het nummer van een boot telt mee bij samen zeilen.
    plek en koers op het terrein (langs de kade, naar het water); vooruit: m van het midden van het model naar haar zwaartepunt."""
    t = json.loads(open_bestand("motorboot_beeld.json"))
    langs, uit = np.array(t["langs"]), np.array(t["uit"])
    voor = langs * koers[0] + uit * koers[1]
    p = np.array(t["nul"]) + langs * plek[0] + uit * plek[1] + voor * vooruit
    boot["ligplaats"] = [round(float(q), 4) for q in (*p, np.arctan2(voor[0], -voor[1]))]
    t["boten"] = [b for b in t["boten"] if b["sleutel"] != NAAM] + [boot]
    bewaar("motorboot_beeld.json", json.dumps(t, indent="\t", ensure_ascii=False) + "\n")
    return p


def maten(maat):
    regels = open_bestand("motorboten.json").strip()[1:-1].split(",\n")
    regels = [q for q in regels if not q.startswith('"%s":' % NAAM)] + ['"%s": ' % NAAM + json.dumps(maat, separators=(",", ":"))]
    bewaar("motorboten.json", "{" + ",\n".join(regels) + "}\n")


def scene(modellen):
    """De modellen in de lijst van wat er gebouwd wordt."""
    tekst = open_bestand("scene.json")
    tekst = lijst_in(tekst, "bestanden", lambda oud: {**oud, **{q: [q] for q in modellen}})
    bewaar("scene.json", tekst)
