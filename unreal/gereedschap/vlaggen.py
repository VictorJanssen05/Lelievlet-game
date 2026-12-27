"""Haalt de stilstaande vlaggen uit de modellen, maakt de vaantjes op de masten kleiner en rimpelbaar, en tekent de vlaggen.

    python3 unreal/gereedschap/vlaggen.py
Draai dit na gereedschap/export.gd: dat bakt de vlaggen stil in de haven, de pontons en de Avontuur. Nog een keer draaien kan geen kwaad.
Waar de vlaggen hangen en hoe ze waaien staat in zeilkern/spel/vlaggen.cpp; tekenen doen VletVlaggen.cpp en Python/plas/vlaggen.py.
"""
import json
import os
import struct

import numpy as np
from PIL import Image

from zeildoek import BRON, FIJN, MAAT, Doek

# model: de materialen van zijn vlaggen, met hun begin en, als die namen ook iets anders kunnen zijn, hun kleur (lineair rood)
WEG = {"haven_0": ("vlag_",), "haven_1": ("vlag_",), "haven_2": ("vlag_",), "harderhaven/haven": ("vlag_",),
       "harderhaven/ponton_groot": ("vlag_",), "harderhaven/ponton_banden": ("vlag_",), "harderhaven/ponton_klein": ("vlag_",)}
AVONTUUR = (0.423, 0.823, 0.015)      # rood, wit en blauw van zijn vlag, alle drie met ruwheid 0,82
VAANTJES = ("vlet_vaan", "schouw_vaan", "haven_vlet_blauw")
VAAN_ROOD, VAANDOEK = 0.89, "vaandoek"
NU, NV = 16, 4      # vakjes in een vaantje
KLEINER, LAGER = 0.65, 0.17      # het vaantje van Godot is te groot en staat te hoog (m) boven de mast
STOKJES = ("vlet_mast", "schouw_mast")      # daar zit het stokje aan de mast; in de afgemeerde vlet zit alles in een model


def lees(pad):
    b = open(pad, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[28 + n:])


def schrijf(pad, j, d):
    d += b"\0" * (-len(d) % 4)
    j["buffers"][0]["byteLength"] = len(d)
    k = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
    k += b" " * (-len(k) % 4)
    with open(pad, "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(k) + len(d), len(k), 0x4E4F534A) + k + struct.pack("<II", len(d), 0x004E4942) + d)


def rij(j, d, i):
    a = j["accessors"][i]
    v = j["bufferViews"][a["bufferView"]]
    t, k = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]], {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    return np.frombuffer(bytes(d), t, a["count"] * k, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, k)


def erbij(j, d, a, soort, doel):
    d += b"\0" * (-len(d) % 4)
    a = np.ascontiguousarray(a, "<u4" if soort == "SCALAR" else "<f4")
    j["bufferViews"].append(dict(buffer=0, byteOffset=len(d), byteLength=a.nbytes, target=doel))
    q = dict(bufferView=len(j["bufferViews"]) - 1, componentType=5125 if soort == "SCALAR" else 5126, count=len(a), type=soort)
    if soort == "VEC3":
        q.update(min=a.min(0).tolist(), max=a.max(0).tolist())
    j["accessors"].append(q)
    d += a.tobytes()
    return len(j["accessors"]) - 1


def zonder_vlag(j, d, hoort):
    """Laat de delen met deze materialen weg. De materialen blijven staan: de nummers van de andere mogen niet verschuiven."""
    weg = 0
    for m in j["meshes"]:
        houd = [p for p in m["primitives"] if not hoort(j["materials"][p["material"]])]
        weg += len(m["primitives"]) - len(houd)
        m["primitives"] = houd
    return weg


def rimpelbaar(j, d):
    """Het doek van een vaantje is een enkel vlak: maak er een fijn net van, met u van 0 bij het stokje tot 1 aan het eind."""
    if any(m["name"] == VAANDOEK for m in j["materials"]):
        return 0
    for m in j["meshes"]:
        for p in list(m["primitives"]):
            stof = j["materials"][p["material"]]
            if abs(stof["pbrMetallicRoughness"]["baseColorFactor"][0] - VAAN_ROOD) > 0.002:
                continue
            punten, hoeken = rij(j, d, p["attributes"]["POSITION"]), rij(j, d, p["indices"]).reshape(-1, 3)
            lang = np.max([np.linalg.norm(punten[hoeken[:, a]] - punten[hoeken[:, b]], axis=1) for a, b in ((0, 1), (1, 2), (2, 0))], axis=0)
            doek = hoeken[lang > 0.15]      # de rest is het dopje op het stokje
            if len(doek) != 2:
                raise SystemExit("Het doek van een vaantje is geen vlak met vier hoeken: %d driehoeken" % len(doek))
            v = punten[np.unique(doek)]
            hart = np.array([0.0, 0.0]) if abs(v[:, [0, 2]]).max() < 0.5 else punten[hoeken[lang <= 0.15]][:, :, [0, 2]].reshape(-1, 2).mean(0)
            v = v[np.argsort(np.linalg.norm(v[:, [0, 2]] - hart, axis=1))]      # de eerste twee zitten aan het stokje
            a, b = (sorted(q, key=lambda w: -w[1]) for q in (v[:2], v[2:]))
            u, w = (g.reshape(-1, 1) for g in np.meshgrid(np.linspace(0, 1, NU + 1), np.linspace(0, 1, NV + 1)))
            net = (a[0] * (1 - w) + a[1] * w) * (1 - u) + (b[0] * (1 - w) + b[1] * w) * u
            n = np.cross(b[0] - a[0], a[1] - a[0])
            n = np.repeat([n / np.linalg.norm(n)], len(net), 0)
            vak = np.array([(r * (NU + 1) + k) for r in range(NV) for k in range(NU)])
            f = np.concatenate([np.c_[vak, vak + 1, vak + NU + 1], np.c_[vak + 1, vak + NU + 2, vak + NU + 1]])
            richting = np.cross(net[f[0][1]] - net[f[0][0]], net[f[0][2]] - net[f[0][0]])
            f = f if richting @ n[0] > 0 else f[:, ::-1]
            j["materials"].append(dict(stof, name=VAANDOEK, doubleSided=True))
            m["primitives"].append(dict(attributes=dict(POSITION=erbij(j, d, net, "VEC3", 34962), NORMAL=erbij(j, d, n, "VEC3", 34962), TEXCOORD_0=erbij(j, d, np.c_[u, w], "VEC2", 34962)),
                                        indices=erbij(j, d, f.reshape(-1, 1), "SCALAR", 34963), material=len(j["materials"]) - 1))
            if len(doek) == len(hoeken):
                m["primitives"].remove(p)
            else:
                p["indices"] = erbij(j, d, hoeken[lang <= 0.15].reshape(-1, 1), "SCALAR", 34963)
            return 1
    raise SystemExit("Geen vaantje gevonden")


def verklein(j, d, naam):
    """Vaantje, draad en stokje kleiner en lager. In vlet_vaan ligt de bovenkant van het stokje op 0, in de andere modellen bovenaan de mast."""
    if j["asset"].get("extras", {}).get("vaantje"):
        return False
    top = 0.0
    delen = {p["attributes"]["POSITION"] for m in j["meshes"] for p in m["primitives"] if j["materials"][p["material"]]["name"] == VAANDOEK}
    if not naam.endswith("_vaan"):
        # het stokje: het enige zonder naam dat tot boven de mast komt en daar dun is
        hoogst = {p["attributes"]["POSITION"]: rij(j, d, p["attributes"]["POSITION"]) for m in j["meshes"] for p in m["primitives"]}
        mast = max(v[:, 1].max() for i, v in hoogst.items() if i not in delen and np.ptp(v[:, 1]) > 3.0)
        delen |= {i for i, v in hoogst.items() if v[:, 1].max() > mast + 0.1}
        stok = max((hoogst[i] for i in delen), key=lambda v: np.ptp(v[:, 1]))
        top, hart = stok[:, 1].max(), stok[stok[:, 1] < mast][:, [0, 2]].mean(0)
    else:
        delen, hart, mast = {p["attributes"]["POSITION"] for m in j["meshes"] for p in m["primitives"]}, np.zeros(2), -9.0
    for i in delen:
        v = rij(j, d, i).copy()
        boven = v[:, 1] > mast
        v[boven, 1] = top - LAGER + (v[boven, 1] - top) * KLEINER
        opzij = v[:, [0, 2]] - hart
        v[:, [0, 2]] = hart + opzij * np.where(np.linalg.norm(opzij, axis=1) > 0.012, KLEINER, 1.0)[:, None]      # het stokje zelf blijft even dik
        a = j["accessors"][i]
        w = j["bufferViews"][a["bufferView"]]
        begin = w.get("byteOffset", 0) + a.get("byteOffset", 0)
        d[begin:begin + v.nbytes] = v.astype("<f4").tobytes()
        a.update(min=v.min(0).tolist(), max=v.max(0).tolist())
    j["asset"].setdefault("extras", {})["vaantje"] = KLEINER
    return True


def teken(naam, lang, hoog, banen, lelie=False):
    """Een vlag met een zoom rondom en een broeking van wit band aan de stok; alfa is hoeveel licht erdoor komt, net als bij de zeilen."""
    d = Doek(lang, banen[0])
    boven = d.maat      # het vel is vierkant: de vlag ligt bovenaan
    for i, k in enumerate(banen):
        y = boven - hoog * i / len(banen)
        d.vlak([np.array(q) for q in ((0, y), (lang, y), (lang, y - hoog / len(banen)), (0, y - hoog / len(banen)))], kleur=k)
    if lelie:
        d.lelie(np.array([lang * 0.5, boven - hoog * 0.5]), hoog * 0.95, False)
    links, rechts, onder = np.array([0.0, 0.0]), np.array([lang, 0.0]), boven - hoog
    d.strook(np.array([0.012, onder]), np.array([0.012, boven]), 0.030, kleur=(236, 234, 226), licht=110)
    d.strook(rechts + [-0.008, onder], rechts + [-0.008, boven], 0.016, licht=150)
    for y in (boven - 0.006, onder + 0.006):
        d.strook(links + [0.0, y], rechts + [0.0, y], 0.012, licht=150)
    maat = (0, 0, MAAT * FIJN, round(MAAT * FIJN * hoog / lang))
    rgb, licht = (b.crop(maat).resize((1024, 640), Image.BOX) for b in d.beelden[:2])
    rgb.putalpha(licht)
    rgb.save(os.path.join(BRON, "vlag_%s.png" % naam))


def main():
    for naam, begin in WEG.items():
        pad = os.path.join(BRON, naam + ".glb")
        j, d = lees(pad)
        n = zonder_vlag(j, d, lambda s: s["name"].startswith(begin))
        if n:
            schrijf(pad, j, d)
        print("%s: %d stukken vlag weg" % (naam, n))
    pad = os.path.join(BRON, "avontuur_romp.glb")
    j, d = lees(pad)
    n = zonder_vlag(j, d, lambda s: abs(s["pbrMetallicRoughness"]["roughnessFactor"] - 0.82) < 0.001
                    and any(abs(s["pbrMetallicRoughness"].get("baseColorFactor", [9.0])[0] - r) < 0.002 for r in AVONTUUR))
    if n:
        schrijf(pad, j, d)
    print("avontuur_romp: %d stukken vlag weg" % n)
    for naam in VAANTJES:
        pad = os.path.join(BRON, naam + ".glb")
        j, d = lees(pad)
        if rimpelbaar(j, d) + verklein(j, d, naam):
            schrijf(pad, j, d)
            print(naam + ": vaantje kan rimpelen en is kleiner")
    for naam in STOKJES:
        pad = os.path.join(BRON, naam + ".glb")
        j, d = lees(pad)
        if verklein(j, d, naam):
            schrijf(pad, j, d)
            print(naam + ": stokje van het vaantje korter")
    rood, wit, blauw = (174, 28, 40), (242, 242, 238), (33, 70, 139)
    teken("nederland", 1.7, 1.054, (rood, wit, blauw))
    teken("scouting", 1.5, 0.93, ((31, 47, 122),), True)
    teken("blauwwit", 1.8, 1.116, ((29, 79, 145), wit, (29, 79, 145)))


if __name__ == "__main__":
    main()
