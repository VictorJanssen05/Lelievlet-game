"""Geeft de sleper en de kajuitboot van Stella Maris de kleuren van hun vletten: donkerblauwe band met de naam, rode randen, verder grijs.

    python3 unreal/gereedschap/stella_schepen.py
Draai dit na gereedschap/export.gd en stella_maris.py. Nog een keer draaien kan geen kwaad. Wat geverfd is, krijgt in haven_boten.glb en
jachtboten.glb het vak stella_schip met een eigen plaatje (Bron/stella_schepen.png); het materiaal maakt Python/plas/stella.py.
Langs de romp loopt het plaatje mee met de rand van het dek, dus de band ook.
"""
import json
import os
import re

import numpy as np
from PIL import Image

from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

VAK = "stella_schip"
BREED, HOOG, PER_M, STROOK = 4096, 2048, 560, 480      # beeldpunten: het plaatje, per meter, en de hoogte van een strook romp
ACHTER, BOVEN = -3.40, 0.03                            # m: waar een strook begint, en hoe ver hij boven de rand uitsteekt
BAND = 0.29                                            # m: hoe hoog de blauwe band is
NAAM = {"sleper": (-1.55, 1.50), "kajuit": (-2.25, 1.36)}      # m: het midden van de naam, en hoe lang hij is; tussen spiegel en stootwil
KAJUIT = (-552.4784, -78.0799, 155.6)                  # waar hij ligt en waar zijn boeg heen wijst, zoals in haven_schepen
WIT, OPBOUW = 0.72, 0.8388                              # lineair: de letters, en hoe licht dek en opbouw in Godot zijn
VLAKKEN = ("ROOD", "BINNEN", "GRIJS", "BLAUW")         # onderaan het plaatje, elk een vakje


def kleuren():
    """Dezelfde lineaire kleuren als de vletten (Python/plas/stella.py)."""
    with open(os.path.join(BRON, "..", "Content", "Python", "plas", "stella.py"), encoding="utf-8") as f:
        namen, waarden = re.search(r"^(BLAUW, .*?) = (\(.*\))$", f.read(), re.M).groups()
    return dict(zip(namen.split(", "), (np.array(v) for v in json.loads("[%s]" % waarden.replace("(", "[").replace(")", "]")))))


def plaatje():
    k = kleuren()
    lin = np.zeros((HOOG, BREED, 3), np.float32)
    naam = Image.open(os.path.join(BRON, "stella_maris.png")).convert("L")
    for nr, (midden, lang) in enumerate(q for q in NAAM.values() for _ in (0, 1)):
        y0 = nr * STROOK
        lin[y0:y0 + STROOK] = k["GRIJS"]
        lin[y0:y0 + round((BOVEN + BAND) * PER_M)] = k["BLAUW"]
        maat = (round(lang * PER_M), round(lang * PER_M * 0.165 / 1.16))
        a = np.asarray(naam.resize(maat, Image.LANCZOS), np.float32)[..., None] / 255.0
        if nr % 2 == 0:      # bakboord: daar loopt de romp van rechts naar links
            a = a[:, ::-1]
        x, y = round((midden - lang / 2 - ACHTER) * PER_M), y0 + round((BOVEN + BAND / 2) * PER_M - maat[1] / 2)
        vak = lin[y:y + maat[1], x:x + maat[0]]
        vak[:] = vak * (1.0 - a) + WIT * a
    for i, n in enumerate(VLAKKEN):
        lin[4 * STROOK:, i * BREED // len(VLAKKEN):(i + 1) * BREED // len(VLAKKEN)] = k[n]
    srgb = np.where(lin <= 0.0031308, lin * 12.92, 1.055 * np.maximum(lin, 1e-9) ** (1 / 2.4) - 0.055)
    Image.fromarray((srgb * 255.0 + 0.5).astype(np.uint8)).save(os.path.join(BRON, "stella_schepen.png"))


def effen(n, naam):
    return np.tile([[(VLAKKEN.index(naam) + 0.5) / len(VLAKKEN), (4 * STROOK + HOOG) / 2 / HOOG]], (n, 1))


def strook(p, nr, rand):
    """Plek in het plaatje voor de hoekpunten van driehoeken van de romp; rand: hoe hoog de rand is op elke lengte."""
    t = np.interp(p[:, 0], *rand) + BOVEN - p[:, 1]
    kant = np.repeat(p[:, 2].reshape(-1, 3).mean(1) > 0.0, 3)      # per driehoek: punten op de kiel horen bij beide kanten
    boven = (nr * 2 + kant) * STROOK
    return np.stack([np.clip((p[:, 0] - ACHTER) * PER_M, 2, BREED - 2) / BREED, (boven + np.clip(t * PER_M, 2, STROOK - 3)) / HOOG], 1)


def in_de_boot(p, plek):
    """Van de plek in de haven naar de assen van de boot: x naar de boeg, z naar stuurboord."""
    x, z, h = p[:, 0] - plek[0], p[:, 2] - plek[1], np.radians(plek[2])
    return np.stack([x * np.cos(h) - z * np.sin(h), p[:, 1], x * np.sin(h) + z * np.cos(h)], 1)


def verf(j, d, mesh, deel, keuze, uv):
    """Haal de driehoeken van keuze (bool per driehoek) uit deel en zet ze in het vak stella_schip, met uv per hoekpunt van die driehoeken."""
    if not keuze.any():
        return
    hoeken = rij(j, d, deel["indices"]).reshape(-1, 3)
    vak = next((i for i, m in enumerate(j["materials"]) if m["name"] == VAK), None)
    if vak is None:
        vak = len(j["materials"])
        j["materials"].append(dict(name=VAK, pbrMetallicRoughness=dict(baseColorFactor=[0.3, 0.3, 0.3, 1.0], metallicFactor=0.0, roughnessFactor=0.4)))
    i = hoeken[keuze].ravel()
    nieuw = {}
    for naam, a in deel["attributes"].items():
        if naam != "TEXCOORD_0":
            nieuw[naam] = erbij(j, d, rij(j, d, a)[i], j["accessors"][a]["type"], 34962)
    nieuw["TEXCOORD_0"] = erbij(j, d, uv, "VEC2", 34962)
    mesh["primitives"].append(dict(attributes=nieuw, indices=erbij(j, d, np.arange(len(i)).reshape(-1, 1), "SCALAR", 34963), material=vak))
    houd(j, d, mesh, deel, ~keuze)


def houd(j, d, mesh, deel, keuze):
    if keuze.any():
        deel["indices"] = erbij(j, d, rij(j, d, deel["indices"]).reshape(-1, 3)[keuze].reshape(-1, 1), "SCALAR", 34963)
    else:
        mesh["primitives"].remove(deel)


def sleper(j, d, plek):
    mesh = j["meshes"][0]

    def vak(begin, licht=False):      # de nummers verschuiven bij een nieuwe export; licht: het vak met de kleur van de opbouw
        q = next(q for q in mesh["primitives"] for m in [j["materials"][q["material"]]] if m["name"].startswith(begin)
                 and (not licht or abs(m["pbrMetallicRoughness"]["baseColorFactor"][0] - OPBOUW) < 0.001))
        i = rij(j, d, q["indices"]).ravel()
        return q, in_de_boot(rij(j, d, q["attributes"]["POSITION"])[i], plek), in_de_boot(rij(j, d, q["attributes"]["NORMAL"])[i] + [plek[0], 0.0, plek[1]], plek)

    hout, p, _ = vak("doft_")
    m = p.reshape(-1, 3, 3).mean(1)
    x = np.arange(-3.2, 4.0, 0.2)
    rubber = p[(p[:, 1] > 0.5) & (np.abs(p[:, 2]) > 0.02)]
    buiten = [rubber[np.abs(rubber[:, 0] - v) < 0.15] for v in x]
    buiten = [b[np.abs(b[:, 2]) > np.abs(b[:, 2]).max() - 0.03] for b in buiten]
    rand = (x, np.array([(b[:, 1].min() + b[:, 1].max()) / 2 for b in buiten]) - 0.077)      # de onderkant van de houten stootrand
    breed = np.interp(m[:, 0], x, [np.abs(b[:, 2]).max() for b in buiten])
    hoog = m[:, 1] - np.interp(m[:, 0], *rand)
    stootrand = (hoog > -0.02) & (hoog < 0.18) & ((np.abs(m[:, 2]) > breed - 0.13) | (m[:, 0] > 3.2))
    bord = (np.abs(m[:, 0] - 0.165) < 0.33) & (np.abs(m[:, 1] - 1.135) < 0.10) & (np.abs(m[:, 2]) > 1.05)      # de naam Thor hoort hier niet
    verf(j, d, mesh, hout, stootrand, effen(stootrand.sum() * 3, "ROOD"))
    houd(j, d, mesh, hout, ~bord[~stootrand])
    print("sleper: stootrand", stootrand.sum(), "naambord weg", bord.sum())

    lak, p, n = vak("lak_")
    m, nm = p.reshape(-1, 3, 3).mean(1), n.reshape(-1, 3, 3).mean(1)
    hoog = m[:, 1] - np.interp(m[:, 0], *rand)
    boven = hoog > 0.10
    binnen = ~boven & (nm[:, 2] * np.sign(m[:, 2]) < 0.1) & (nm[:, 0] > -0.5) & (m[:, 0] < 3.3)
    uv = strook(p, 0, rand)
    uv[np.repeat(boven, 3)] = effen(1, "ROOD")
    uv[np.repeat(binnen, 3)] = effen(1, "BINNEN")
    verf(j, d, mesh, lak, np.ones(len(m), bool), uv)
    print("sleper: romp", (~boven & ~binnen).sum(), "dolboord", boven.sum(), "binnen", binnen.sum())
    for begin, kleur in (("antislip_", "GRIJS"), ("mat_", "BINNEN")):      # het dek en de opbouw
        q, p, _ = vak(begin, True)
        verf(j, d, mesh, q, np.ones(len(p) // 3, bool), effen(len(p), kleur))


def kajuitboot(j, d):
    mesh = j["meshes"][0]
    deel = mesh["primitives"][0]
    i = rij(j, d, deel["indices"]).ravel()
    p, uv0 = in_de_boot(rij(j, d, deel["attributes"]["POSITION"])[i], KAJUIT), rij(j, d, deel["attributes"]["TEXCOORD_0"])[i]
    hier = ((np.abs(p[:, 0]) < 4.0) & (np.abs(p[:, 2]) < 1.4) & (p[:, 1] < 1.8)).reshape(-1, 3).all(1)

    def is_vak(u, v):      # welk vakje van het palet uit Godot
        return (np.abs(uv0 - [u, v]).max(1) < 0.002).reshape(-1, 3).all(1) & hier
    romp, wil, bies, dek = is_vak(0.7891, 0.7109), is_vak(0.5703, 0.6484), is_vak(0.8047, 0.1953), is_vak(0.7266, 0.8672)
    q = p[np.repeat(romp, 3)]
    x = np.unique(q[:, 0].round(2))
    top = np.array([[v, q[np.abs(q[:, 0] - v) < 0.02][:, 1].max()] for v in x])
    top = top[top[:, 1] > 0.65]      # alleen de bovenste rij van de romp
    uv = strook(p, 1, (top[:, 0], top[:, 1] - 0.06))      # onder de bies
    for keuze, kleur in ((wil, "BLAUW"), (bies, "ROOD"), (dek, "BINNEN")):
        uv[np.repeat(keuze, 3)] = effen(1, kleur)
    keuze = romp | wil | bies | dek
    print("kajuitboot: romp", romp.sum(), "stootwillen", wil.sum(), "bies", bies.sum(), "dek", dek.sum())
    verf(j, d, mesh, deel, keuze, uv[np.repeat(keuze, 3)])


def main():
    plaatje()
    with open(os.path.join(BRON, "scene.json"), encoding="utf-8") as f:
        _, x, _, z, koers = json.load(f)["haven_schepen"][0]
    for bestand, werk in (("haven_boten", lambda j, d: sleper(j, d, (x, z, koers))), ("jachtboten", kajuitboot)):
        pad = os.path.join(BRON, bestand + ".glb")
        j, d = lees(pad)
        if any(m["name"] == VAK for m in j["materials"]):
            continue
        werk(j, d)
        schrijf(pad, j, d)


if __name__ == "__main__":
    main()
