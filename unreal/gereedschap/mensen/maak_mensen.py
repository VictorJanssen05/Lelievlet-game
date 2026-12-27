#!/usr/bin/env python3
"""Maakt Bron/mens_0.glb tot mens_5.glb (zes mensen met skelet) en hun plaatjes. Draai dit na elke export van te_voet.gd.

    python3 gereedschap/mensen/maak_mensen.py

Alle zes hebben dezelfde dertien delen (lijfmodel.py) en dezelfde botten, dus elke houding en elke kleur past op iedereen. Alleen de vorm, het haar en
het plaatje van het gezicht verschillen. Alle botten hangen los aan "wortel" en staan in rust in de oorsprong: de standen in te_voet.bin en aan_boord.bin
zeggen al waar elk punt vanuit rust heen gaat (zeilkern/wal/lijf.cpp).
"""
import json
import os
import struct

import numpy as np

import haardos
import huidplaat
import zwemvest
from gezichten import Vorm
from lijfmodel import BOTTEN, BRON, GEZICHT, HAARDOS, SHIRT, SHIRT_RAND, joe, normalen, zacht

# naam, vorm, kapsel (None: dat van Joe), welk gezichtsplaatje
MENSEN = [
    ("man", dict(), None, "man"),
    ("jongen", dict(geslacht="male", kind=0.45, kracht=1.25, slank=0.90, schouder=0.012, fris=0.55), "kort", "jongen"),
    ("meisje met een staart", dict(geslacht="female", kind=0.25, kracht=1.10, slank=0.84, schouder=0.020, buste=0.016, fris=1.0), "paardenstaart", "meisje"),
    ("meisje met lang haar", dict(geslacht="female", kind=0.10, kracht=1.05, slank=0.88, schouder=0.018, buste=0.020, fris=0.85), "lang", "meisje"),
    ("jongste", dict(geslacht="male", kind=0.80, kracht=1.10, slank=0.84, schouder=0.020, fris=0.85), None, "jongen"),
    ("meisje met een vlecht", dict(geslacht="female", kind=0.60, kracht=1.10, slank=0.82, schouder=0.020, buste=0.008, fris=1.0), "vlecht", "meisje"),
]
LANG = ("paardenstaart", "lang", "vlecht")
FLOAT, U8, U32 = 5126, 5121, 5125


def bouw(nr):
    """De dertien delen van een mens."""
    _, vorm, kapsel, _ = MENSEN[nr]
    delen = joe()
    if vorm:
        v = Vorm(**vorm)
        for i, d in enumerate(delen):
            oud = normalen(d.p, d.hoek)
            nieuw = v.zet(i, d)
            verschil = normalen(nieuw, d.hoek) - oud      # zo blijven harde randen hard
            d.p, d.n = nieuw, d.n + verschil
            d.n /= np.maximum(np.linalg.norm(d.n, axis=1, keepdims=True), 1e-9)
        if kapsel:
            g = delen[GEZICHT]
            delen[HAARDOS] = haardos.maak(kapsel, v, (g.p, normalen(g.p, g.hoek)), dikte=0.6 if kapsel == "kort" else 1.0, pony=kapsel == "vlecht")
    # de hals steekt bij Joe op een paar plekken door zijn kraag
    g = delen[GEZICHT]
    onder = zacht(1.432, 1.415, g.p[:, 1]) * zacht(0.045, 0.065, np.abs(g.p[:, 0]))
    g.p = g.p - g.n * (0.007 * onder)[:, None]
    kleren = [delen[SHIRT], delen[SHIRT_RAND]]
    if kapsel in LANG:
        haardos.over_kleren(delen[HAARDOS], zwemvest.Romp(kleren), onder=1.33 if kapsel == "lang" else 1.20)      # los haar blijft boven het vest
    delen.append(zwemvest.maak(kleren))
    return delen


def schrijf(pad, delen):
    data, blikken, lezers = bytearray(), [], []

    def erbij(a, soort, vorm, doel=None, **rest):
        stuk = a.tobytes()
        while len(data) % 4:
            data.append(0)
        blikken.append({"buffer": 0, "byteOffset": len(data), "byteLength": len(stuk), **({"target": doel} if doel else {})})
        data.extend(stuk)
        lezers.append({"bufferView": len(blikken) - 1, "componentType": soort, "type": vorm, "count": len(a), **rest})
        return len(lezers) - 1
    prims = []
    for i, d in enumerate(delen):
        g = d.gewicht.astype("i4")
        g[np.arange(len(g)), g.argmax(1)] += 255 - g.sum(1)      # samen precies 255
        p = d.p.astype("<f4")
        at = {"POSITION": erbij(p, FLOAT, "VEC3", 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), "NORMAL": erbij(d.n.astype("<f4"), FLOAT, "VEC3", 34962),
              "TEXCOORD_0": erbij(d.uv.astype("<f4"), FLOAT, "VEC2", 34962), "JOINTS_0": erbij(np.where(g > 0, d.bot + 1, 0).astype("u1"), U8, "VEC4", 34962),
              "WEIGHTS_0": erbij(g.astype("u1"), U8, "VEC4", 34962, normalized=True)}
        prims.append({"attributes": at, "indices": erbij(d.hoek.astype("<u4").ravel(), U32, "SCALAR", 34963), "material": i, "mode": 4})
    aantal = BOTTEN + 1      # met de wortel
    los = np.tile(np.eye(4, dtype="<f4").reshape(1, 16), (aantal, 1))
    naam = os.path.splitext(os.path.basename(pad))[0]
    g = {"asset": {"version": "2.0", "generator": "maak_mensen.py"}, "scene": 0, "scenes": [{"nodes": [0, 1]}],
         "skins": [{"name": naam, "skeleton": 1, "joints": list(range(1, aantal + 1)), "inverseBindMatrices": erbij(los, FLOAT, "MAT4")}],
         "meshes": [{"name": naam, "primitives": prims}],
         "nodes": [{"name": naam, "mesh": 0, "skin": 0}, {"name": "wortel", "children": list(range(2, aantal + 1))}] + [{"name": "bot_%d" % i} for i in range(BOTTEN)],
         "materials": [{"name": "mat_%d" % i, "doubleSided": True, "pbrMetallicRoughness": {"metallicFactor": 0.0}} for i in range(len(delen))],
         "accessors": lezers, "bufferViews": blikken}
    while len(data) % 4:
        data.append(0)
    g["buffers"] = [{"byteLength": len(data)}]
    tekst = json.dumps(g, separators=(",", ":")).encode()
    tekst += b" " * (-len(tekst) % 4)
    with open(pad, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(tekst) + len(data)) + struct.pack("<I4s", len(tekst), b"JSON") + tekst + struct.pack("<I4s", len(data), b"BIN\0") + data)
    return 28 + len(tekst) + len(data)


def main():
    lijst = []
    for nr, (naam, _, kapsel, gezicht) in enumerate(MENSEN):
        delen = bouw(nr)
        groot = schrijf(os.path.join(BRON, "mens_%d.glb" % nr), delen)
        lijst.append({"naam": naam, "gezicht": gezicht, "haar": kapsel or "joe", "punten": [len(d.p) for d in delen]})
        print("mens_%d %s: %d punten, vest %d, haar %d, %d kB" % (nr, naam, sum(lijst[-1]["punten"]), lijst[-1]["punten"][-1], lijst[-1]["punten"][HAARDOS], groot // 1000))
    huid = huidplaat.van_joe(GEZICHT)
    huidplaat.zonder_baard(huid, False, 0.4).save(os.path.join(BRON, "mens_gezicht_jongen.png"))
    huidplaat.zonder_baard(huid, True, 0.8).save(os.path.join(BRON, "mens_gezicht_meisje.png"))
    for kapsel in sorted({m[2] for m in MENSEN if m[2]}):
        haardos.plaatje(kapsel).save(os.path.join(BRON, "mens_haar_%s.png" % kapsel))
    zwemvest.plaatje().save(os.path.join(BRON, "mens_zwemvest.png"))
    with open(os.path.join(BRON, "mensen.json"), "w") as f:
        json.dump(lijst, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
