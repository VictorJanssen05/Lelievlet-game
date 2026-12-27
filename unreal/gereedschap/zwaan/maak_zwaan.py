#!/usr/bin/env python3
"""Maakt Bron/zwaan.glb: de zwaan op ware grootte met botten in zijn hals, en zeilkern/spel/zwaan_botten.h waar die botten zitten.

Het model is "White Swan" van Mint (mint.gg/free-3d-models/white-swan), CC0 1.0: vrij te gebruiken, zonder naamsvermelding. Het staat hiernaast.
Net als bij de mens (mens_skelet.py) hangen alle botten los aan "wortel" en staan ze in rust in de oorsprong: het spel zegt waar elk punt heen gaat.
Assen zoals een boot: x vooruit, y omhoog, z naar rechts; y = 0 is het water.
"""
import json
import os
import struct

import numpy as np
from scipy.interpolate import CubicSpline

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron", "zwaan.glb")
KOP = os.path.join(HIER, "..", "..", "zeilkern", "spel", "zwaan_botten.h")
MAAT = 0.52                 # een knobbelzwaan is van snavel tot staart 1,4 tot 1,6 m lang met gestrekte hals; zwemmend is dat ongeveer een meter
DIEP = 0.12                 # m, zo diep ligt hij in het water
# het midden van de hals van opzij gezien, van de borst naar de kop, en daarna door de snavel (m vooruit, m boven het water)
HALS = [(0.40, 0.10), (0.33, 0.23), (0.24, 0.33), (0.12, 0.42), (0.085, 0.53), (0.115, 0.64), (0.18, 0.67)]
SNAVEL = [(0.28, 0.63), (0.41, 0.50)]
BORST = (0.42, -0.05)       # daarvoor buigt de borst nog een beetje mee
NAAD = [(-0.50, 0.60), (-0.02, 0.48), (0.035, 0.36), (0.125, 0.305), (0.21, 0.25), (0.33, 0.14), (0.36, -0.12)]      # daaronder zitten de vleugels en het lijf, die blijven staan
KIER = 0.15                 # m boven het water: hierboven is de hals los van de rug, daaronder groeit hij er geleidelijk aan vast
BUIS = (0.3, 4.3)           # van en tot welk punt van HALS de ronde achterkant loopt
BUIS_DIK = ((0.3, 1.0, 2.0, 3.0, 3.5, 4.3), (0.080, 0.074, 0.064, 0.053, 0.050, 0.040))      # m naar achteren
BUIS_BREED = ((0.3, 3.0, 3.6, 4.3), (0.078, 0.074, 0.072, 0.060))                            # m opzij
DIK = 0.045                 # m, van het midden tot de achterkant van de hals
GEWRICHTEN = 7              # de laatste is de kop


def lees(pad):
    with open(pad, "rb") as f:
        ruw = f.read()
    lang = struct.unpack("<I", ruw[12:16])[0]
    kop, inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]

    def rij(nr):
        a = kop["accessors"][nr]
        v = kop["bufferViews"][a["bufferView"]]
        soort, breed = {5126: "<f4", 5125: "<u4"}[a["componentType"]], {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        assert "byteStride" not in v
        return np.frombuffer(inhoud, soort, a["count"] * breed, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, breed)

    p = kop["meshes"][0]["primitives"][0]
    platen = [inhoud[(v := kop["bufferViews"][i["bufferView"]]).get("byteOffset", 0):][:v["byteLength"]] for i in kop["images"]]
    return *(rij(p["attributes"][n]) for n in ("POSITION", "NORMAL", "TEXCOORD_0")), rij(p["indices"]).reshape(-1, 3), platen


def langs(lijn, p):
    """Voor elk punt van opzij gezien: hoe ver langs de lijn hij zit, en hoe ver ernaast (+ = links van de looprichting)."""
    lijn, p = np.array(lijn), p[:, :2]
    beste, ver, naast = np.full(len(p), 9.0), np.zeros(len(p)), np.zeros(len(p))
    begin = 0.0
    for a, b in zip(lijn[:-1], lijn[1:]):
        lang = np.linalg.norm(b - a)
        r = (b - a) / lang
        s = np.clip((p - a) @ r, 0.0, lang)
        d = np.linalg.norm(p - a - s[:, None] * r, axis=1)
        dicht = d < beste
        beste, ver = np.where(dicht, d, beste), np.where(dicht, begin + s, ver)
        naast = np.where(dicht, d * np.sign(r[0] * (p - a)[:, 1] - r[1] * (p - a)[:, 0]), naast)
        begin += lang
    return ver, naast


def kier(p, drie, onder):
    """De rand van de knip, vanaf het midden van de rug langs links en langs rechts omlaag tot KIER."""
    _, heel = np.unique(np.round(p, 5), axis=0, return_inverse=True)      # punten op een naad van het plaatje horen bij elkaar
    heel = heel.ravel()
    eerste = {}
    for nr, h in enumerate(heel):
        eerste.setdefault(h, nr)

    def randen(d):
        return {(min(a, b), max(a, b)) for x in heel[d] for a, b in ((x[0], x[1]), (x[1], x[2]), (x[2], x[0]))}

    buren = {}
    for a, b in randen(drie[onder]) & randen(drie[~onder]):
        buren.setdefault(a, []).append(b)
        buren.setdefault(b, []).append(a)
    midden = max((h for h in buren if abs(p[eerste[h], 2]) < 0.02), key=lambda h: p[eerste[h], 1])
    kanten = []
    for h in buren[midden]:
        rij = [midden]
        while p[eerste[h], 1] > KIER:
            rij.append(h)
            h = next(b for b in buren[h] if b != rij[-2])
        kanten.append([eerste[k] for k in rij])
    return sorted(kanten, key=lambda k: p[k[-1], 2])


def knip(p, n, uv, drie):
    """Knipt de hals los van de rug en maakt de twee gaten dicht. Geeft ook terug welke punten bij het lijf horen."""
    hoog = p[drie].mean(1)
    onder = langs(NAAD, hoog)[1] < 0.0
    links, rechts = kier(p, drie, onder)
    aan_lijf = np.zeros(len(p), bool)
    aan_lijf[drie[onder]] = True
    aan_hals = np.zeros(len(p), bool)
    aan_hals[drie[~onder]] = True
    rand = np.flatnonzero(aan_lijf & aan_hals)      # deze punten twee keer: een voor het lijf, een voor de hals
    nieuw = np.arange(len(p))
    nieuw[rand] = len(p) + np.arange(len(rand))
    drie = np.where(onder[:, None], nieuw[drie], drie)
    lijf = np.concatenate([aan_lijf & ~aan_hals, np.ones(len(rand), bool)])
    p, n, uv = (np.concatenate([x, x[rand]]) for x in (p, n, uv))
    dek, i, j = [], 0, 0
    while i < len(links) - 1 or j < len(rechts) - 1:
        if j == len(rechts) - 1 or (i < len(links) - 1 and p[links[i + 1], 1] > p[rechts[j + 1], 1]):
            dek.append((links[i], rechts[j], links[i + 1]))
            i += 1
        else:
            dek.append((links[i], rechts[j], rechts[j + 1]))
            j += 1
    dek = np.array(dek)
    op = np.cross(p[dek[:, 1]] - p[dek[:, 0]], p[dek[:, 2]] - p[dek[:, 0]])[:, 1] < 0.0
    dek[op] = dek[op][:, ::-1]      # allemaal met de voorkant omhoog
    q = dek.reshape(-1)      # de rug wordt dicht gemaakt; achter in de hals komt de buis
    drie = np.concatenate([drie, len(p) + np.arange(len(q)).reshape(-1, 3)])
    p, n = np.concatenate([p, p[q]]), np.concatenate([n, np.tile([0.55, 0.83, 0.0], (len(q), 1))])
    uv = np.concatenate([uv, np.tile(uv[links[0]], (len(q), 1))])      # overal hetzelfde wit
    lijf = np.concatenate([lijf, np.ones(len(q), bool)])
    print("naad: %d punten, %d driehoeken erbij" % (len(rand), len(dek)))
    return p, n, uv, drie, lijf, uv[links[0]]


def slank(p, hals):
    """Onderaan hoorde de achterkant van de hals bij de rug: maak hem daar even dik als hogerop."""
    lijn = np.array([BORST] + HALS)
    a, b = lijn[:-1], lijn[1:]
    s = np.clip(np.einsum("nij,ij->ni", p[:, None, :2] - a, b - a) / ((b - a) ** 2).sum(1), 0.0, 1.0)
    bij = a + s[:, :, None] * (b - a)
    ver = np.linalg.norm(p[:, None, :2] - bij, axis=2)
    k = ver.argmin(1)
    bij, ver = bij[np.arange(len(p)), k], ver.min(1)
    achter = (p[:, 0] < bij[:, 0]) & hals & (p[:, 1] < 0.42) & (p[:, 1] > KIER)
    maal = np.where(achter & (ver > DIK), DIK / np.maximum(ver, 1e-6), 1.0)
    uit = p.copy()
    uit[:, :2] = bij + (p[:, :2] - bij) * maal[:, None]
    return uit


def buis():
    """Een ronde achterkant voor het onderste stuk van de hals. Bovenaan verdwijnt hij in de echte hals, onderaan tussen de vleugels in de borst."""
    lijn = CubicSpline(np.arange(len(HALS)), np.array(HALS))
    t = np.linspace(BUIS[0], BUIS[1], 22)
    m, r = lijn(t), lijn(t, 1)
    r /= np.linalg.norm(r, axis=1)[:, None]
    dwars = np.stack([-r[:, 1], r[:, 0]], axis=1)      # in het vlak van opzij, naar achteren
    dik, breed = np.interp(t, *BUIS_DIK), np.interp(t, *BUIS_BREED)
    hoek = np.linspace(-np.pi * 0.62, np.pi * 0.62, 17)
    c, s = np.cos(hoek), np.sin(hoek)
    p = np.concatenate([(m[:, None] + dwars[:, None] * (c[None] * dik[:, None])[:, :, None]), (s[None] * breed[:, None])[:, :, None]], axis=2)
    n = np.concatenate([dwars[:, None] * c[None, :, None], np.broadcast_to(s[None, :, None], (len(t), len(hoek), 1))], axis=2)
    nr = np.arange(len(t) * len(hoek)).reshape(len(t), -1)
    a, b, d, e = nr[:-1, :-1], nr[1:, :-1], nr[:-1, 1:], nr[1:, 1:]
    drie = np.concatenate([np.stack([a, b, d], -1).reshape(-1, 3), np.stack([b, e, d], -1).reshape(-1, 3)])
    p, n = p.reshape(-1, 3), n.reshape(-1, 3)
    if (np.cross(p[drie[0, 1]] - p[drie[0, 0]], p[drie[0, 2]] - p[drie[0, 0]]) @ n[drie[0, 0]]) < 0.0:
        drie = drie[:, ::-1]
    return p, n, drie


def main():
    p, n, uv, drie, platen = lees(os.path.join(HIER, "white-swan.glb"))
    draai = lambda v: np.stack([v[:, 2], v[:, 1], -v[:, 0]], axis=1)      # hij keek naar +z
    p, n = draai(p) * MAAT, draai(n)
    p[:, 1] -= p[:, 1].min() + DIEP
    p[:, 0] -= (p[:, 0].min() + p[:, 0].max()) * 0.5
    lijn = np.array(HALS)
    tot = np.concatenate([[0.0], np.cumsum(np.linalg.norm(np.diff(lijn, axis=0), axis=1))])
    stap = tot[-1] / (GEWRICHTEN - 1)
    plek = np.stack([np.interp(np.arange(GEWRICHTEN) * stap, tot, lijn[:, k]) for k in (0, 1)], axis=1)
    # hals en rug zitten aan elkaar: losknippen langs de naad
    p, n, uv, drie, lijf, wit = knip(p, n, uv, drie)
    p = slank(p, ~lijf)
    bp, bn, bd = buis()
    drie = np.concatenate([drie, bd + len(p)])
    p, n, uv, lijf = np.concatenate([p, bp]), np.concatenate([n, bn]), np.concatenate([uv, np.tile(wit, (len(bp), 1))]), np.concatenate([lijf, np.zeros(len(bp), bool)])
    # op welk bot zit elk punt: 0 is het lijf, en daarna elk stuk hals en de kop, vloeiend over drie botten
    voor = np.hypot(HALS[0][0] - BORST[0], HALS[0][1] - BORST[1])
    u = np.clip((langs([BORST] + HALS + SNAVEL, p)[0] - voor) / stap + 0.5, 0.0, GEWRICHTEN)
    zoom = np.clip((0.22 - p[:, 1]) / 0.10, 0.001, 1.0) * 0.10
    vast = np.clip(langs(NAAD, p)[1] / zoom, 0.0, 1.0)
    u = np.where(lijf, 0.0, u * np.where(p[:, 1] < 0.22, vast * vast * (3.0 - 2.0 * vast), 1.0))
    midden = np.floor(u + 0.5)
    d = u - midden
    delen = np.stack([0.5 * (0.5 - d) ** 2, 0.75 - d * d, 0.5 * (0.5 + d) ** 2], axis=1)
    bot = np.zeros((len(p), 4), np.uint8)
    bot[:, :3] = np.clip(midden[:, None] + [-1, 0, 1], 0, GEWRICHTEN) + 1      # 0 is de wortel
    zwaar = np.zeros((len(p), 4), np.uint8)
    zwaar[:, 0], zwaar[:, 2] = np.round(delen[:, 0] * 255), np.round(delen[:, 2] * 255)
    zwaar[:, 1] = 255 - zwaar[:, 0].astype(int) - zwaar[:, 2]
    schrijf("zwaan", p, n, uv, drie, bot, zwaar, platen)
    with open(KOP, "w") as f:
        f.write("// Gemaakt door gereedschap/zwaan/maak_zwaan.py: niet met de hand wijzigen.\n#pragma once\n\nnamespace vletspel {\n\n")
        f.write("/// De gewrichten in de hals van de zwaan in rust, van de borst naar de kop: m vooruit en m boven het water.\n")
        f.write("inline constexpr double ZWAAN_HALS[%d][2] = {%s};\n" % (GEWRICHTEN, ", ".join("{%.4f, %.4f}" % (a[0], a[1]) for a in plek)))
        snavel = p[np.argmax(np.where(p[:, 1] > 0.4, p[:, 0], -9.0))]
        f.write("inline constexpr double ZWAAN_SNAVEL[2] = {%.4f, %.4f};\n" % (snavel[0], snavel[1]))
        f.write("inline constexpr double ZWAAN_LANG = %.3f, ZWAAN_BREED = %.3f;      // m\n\n}  // namespace vletspel\n" % (np.ptp(p[:, 0]), np.ptp(p[p[:, 1] > 0.0][:, 2])))
    print("zwaan: %d punten, %d driehoeken, %.2f m lang, %.2f m breed, %.2f m boven water" % (len(p), len(drie), np.ptp(p[:, 0]), np.ptp(p[:, 2]), p[:, 1].max()))
    print("gewrichten", np.round(plek, 3).tolist())


def schrijf(naam, p, n, uv, drie, bot, zwaar, platen, gewrichten=GEWRICHTEN):
    """Bron/<naam>.glb met zijn botten, en zijn twee plaatjes ernaast. Ook voor de andere vogels (vogels/maak_vogels.py)."""
    data = bytearray()
    nieuw = {"asset": {"version": "2.0", "generator": "maak_zwaan.py"}, "scene": 0, "scenes": [{"nodes": [0, 1]}], "accessors": [], "bufferViews": []}

    def erbij(rij, soort, vorm, doel=None, **rest):
        blik(rij.tobytes(), doel)
        nieuw["accessors"].append({"bufferView": len(nieuw["bufferViews"]) - 1, "componentType": soort, "type": vorm, "count": len(rij), **rest})
        return len(nieuw["accessors"]) - 1

    def blik(stuk, doel=None):
        data.extend(b"\0" * (-len(data) % 4))
        nieuw["bufferViews"].append({"buffer": 0, "byteOffset": len(data), "byteLength": len(stuk), **({"target": doel} if doel else {})})
        data.extend(stuk)
        return len(nieuw["bufferViews"]) - 1

    p = p.astype("<f4")
    deel = {"attributes": {"POSITION": erbij(p, 5126, "VEC3", 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), "NORMAL": erbij(n.astype("<f4"), 5126, "VEC3", 34962),
                           "TEXCOORD_0": erbij(uv.astype("<f4"), 5126, "VEC2", 34962), "JOINTS_0": erbij(bot, 5121, "VEC4", 34962), "WEIGHTS_0": erbij(zwaar, 5121, "VEC4", 34962, normalized=True)},
            "indices": erbij(drie.astype("<u4").reshape(-1), 5125, "SCALAR", 34963), "material": 0, "mode": 4}
    aantal = gewrichten + 2      # de wortel, het lijf en de gewrichten
    los = np.tile(np.eye(4, dtype="<f4").reshape(1, 16), (aantal, 1))
    nieuw["skins"] = [{"name": naam, "skeleton": 1, "joints": list(range(1, aantal + 1)), "inverseBindMatrices": erbij(los, 5126, "MAT4")}]
    for wat, plaat in (("kleur", platen[0]), ("relief", platen[2])):      # Unreal maakt er zelf een materiaal van (plas/zwanen.py)
        with open(os.path.join(os.path.dirname(BRON), "%s_%s.jpg" % (naam, wat)), "wb") as f:
            f.write(plaat)
    nieuw["materials"] = [{"name": naam, "pbrMetallicRoughness": {"metallicFactor": 0.0, "roughnessFactor": 0.6}}]
    nieuw["meshes"] = [{"name": naam, "primitives": [deel]}]
    nieuw["nodes"] = [{"name": naam, "mesh": 0, "skin": 0}, {"name": "wortel", "children": list(range(2, aantal + 1))}] + [{"name": "bot_%d" % i} for i in range(aantal - 1)]
    data.extend(b"\0" * (-len(data) % 4))
    nieuw["buffers"] = [{"byteLength": len(data)}]
    tekst = json.dumps(nieuw, separators=(",", ":")).encode()
    tekst += b" " * (-len(tekst) % 4)
    with open(os.path.join(os.path.dirname(BRON), naam + ".glb"), "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(tekst) + len(data)) + struct.pack("<I4s", len(tekst), b"JSON") + tekst + struct.pack("<I4s", len(data), b"BIN\0") + data)


if __name__ == "__main__":
    main()
