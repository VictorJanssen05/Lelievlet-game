#!/usr/bin/env python3
"""Maakt Bron/mens.glb: de mens te voet met een skelet, zodat de videokaart hem beweegt. Draai dit na elke export van te_voet.gd.

De punten komen uit vlet_te_voet.glb, de botten en gewichten uit te_voet.bin. Alle botten hangen los aan "wortel" en staan in rust in de oorsprong:
de standen in te_voet.bin zeggen al waar elk punt vanuit rust heen gaat (zeilkern/wal/lijf.cpp). Zo hoeft er niets omgerekend te worden.
De plaatjes gaan niet mee: het model krijgt in Unreal de stoffen van vlet_te_voet (Python/plas/mensen.py).
"""
import json
import os
import struct

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Bron")
FLOAT, U8, U32 = 5126, 5121, 5125


def lees(naam):
    with open(os.path.join(BRON, naam), "rb") as f:
        return f.read()


def heel(gewicht):
    """Vier gewichten die samen precies 255 zijn."""
    g = list(gewicht)
    g[g.index(max(g))] += 255 - sum(g)
    return g


def main():
    ruw = lees("vlet_te_voet.glb")
    lang = struct.unpack("<I", ruw[12:16])[0]
    oud, inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]
    kop, bin_ = json.loads(lees("te_voet.json")), lees("te_voet.bin")
    n = sum(d["punten"] for d in kop["delen"])
    bot, gewicht = bin_[n * 32:n * 36], bin_[n * 36:n * 40]

    data = bytearray()
    nieuw = {"asset": {"version": "2.0", "generator": "mens_skelet.py"}, "scene": 0, "scenes": [{"nodes": [0, 1]}], "accessors": [], "bufferViews": []}

    def erbij(stuk, soort, vorm, aantal, doel=None, **rest):
        while len(data) % 4:
            data.append(0)
        blik = {"buffer": 0, "byteOffset": len(data), "byteLength": len(stuk)}
        if doel:
            blik["target"] = doel
        data.extend(stuk)
        nieuw["bufferViews"].append(blik)
        nieuw["accessors"].append({"bufferView": len(nieuw["bufferViews"]) - 1, "componentType": soort, "type": vorm, "count": aantal, **rest})
        return len(nieuw["accessors"]) - 1

    def neem(nr, doel):
        a = oud["accessors"][nr]
        blik = oud["bufferViews"][a["bufferView"]]
        stap = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]] * {FLOAT: 4, U32: 4, 5123: 2}[a["componentType"]]
        assert blik.get("byteStride", stap) == stap
        van = blik.get("byteOffset", 0) + a.get("byteOffset", 0)
        rest = {k: a[k] for k in ("min", "max") if k in a}
        return erbij(inhoud[van:van + stap * a["count"]], a["componentType"], a["type"], a["count"], doel, **rest)

    delen, plek = [], 0
    for prim, deel in zip(oud["meshes"][0]["primitives"], kop["delen"]):
        aantal = deel["punten"]
        assert oud["materials"][prim["material"]]["name"] == deel["materiaal"]
        a = oud["accessors"][prim["attributes"]["POSITION"]]
        van = oud["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        assert a["count"] == aantal and inhoud[van:van + aantal * 12] == bin_[plek * 12:(plek + aantal) * 12], "vlet_te_voet.glb en te_voet.bin horen niet bij elkaar"
        soort = {naam: neem(nr, 34962) for naam, nr in prim["attributes"].items()}
        botten, zwaar = bytearray(), bytearray()
        for i in range(plek, plek + aantal):
            g = heel(gewicht[i * 4:i * 4 + 4])
            zwaar.extend(g)
            botten.extend(b + 1 if w else 0 for b, w in zip(bot[i * 4:i * 4 + 4], g))      # 0 is de wortel
        soort["JOINTS_0"] = erbij(bytes(botten), U8, "VEC4", aantal, 34962)
        soort["WEIGHTS_0"] = erbij(bytes(zwaar), U8, "VEC4", aantal, 34962, normalized=True)
        delen.append({"attributes": soort, "indices": neem(prim["indices"], 34963), "material": prim["material"], "mode": 4})
        plek += aantal
    aantal = kop["botten"] + 1
    los = struct.pack("<16f", *(1.0 if i % 5 == 0 else 0.0 for i in range(16)))
    nieuw["skins"] = [{"name": "mens", "skeleton": 1, "joints": list(range(1, aantal + 1)), "inverseBindMatrices": erbij(los * aantal, FLOAT, "MAT4", aantal)}]
    nieuw["meshes"] = [{"name": "mens", "primitives": delen}]
    nieuw["nodes"] = [{"name": "mens", "mesh": 0, "skin": 0}, {"name": "wortel", "children": list(range(2, aantal + 1))}] + [{"name": "bot_%d" % i} for i in range(aantal - 1)]
    nieuw["materials"] = [{"name": s["name"], "doubleSided": True, "pbrMetallicRoughness": {"baseColorFactor": [1.0, 1.0, 1.0, 1.0], "metallicFactor": 0.0}} for s in oud["materials"]]
    while len(data) % 4:
        data.append(0)
    nieuw["buffers"] = [{"byteLength": len(data)}]
    tekst = json.dumps(nieuw, separators=(",", ":")).encode()
    tekst += b" " * (-len(tekst) % 4)
    with open(os.path.join(BRON, "mens.glb"), "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(tekst) + len(data)) + struct.pack("<I4s", len(tekst), b"JSON") + tekst + struct.pack("<I4s", len(data), b"BIN\0") + data)
    print("mens.glb: %d punten, %d botten, %d kB" % (n, aantal, (28 + len(tekst) + len(data)) // 1000))


main()
