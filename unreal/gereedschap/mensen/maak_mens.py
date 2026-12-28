#!/usr/bin/env python3
"""Maakt Bron/mens.glb (Joe met een skelet) en zijn plaatjes Bron/joe_*.jpg, uit het origineel dat Victor heeft gedeeld. Iedereen in het spel is Joe;
alleen de kleuren verschillen (zeilkern/eigen/zeiler.cpp). Draai dit na elke export van te_voet.gd.

    python3 gereedschap/mensen/maak_mens.py <joe-origineel.glb>

Het origineel staat op Sketchfab, zie assets/personen/LICENTIES.md. Vorm en plaatjes blijven zoals de maker ze heeft gemaakt; alleen de broek en
het haar worden grijs, zodat elke kleur erop kan (haarkleur.py). Hoe hard elk bot aan elk punt trekt komt van het lichtere model uit Godot, dat op dezelfde plek staat.

Alle botten hangen los aan "wortel" en staan in rust in de oorsprong: de standen in te_voet.bin, aan_boord.bin en gebaren.bin zeggen al waar elk punt
vanuit rust heen gaat (zeilkern/wal/lijf.cpp).
"""
import io
import json
import os
import struct
import sys
from types import SimpleNamespace

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

import haarkleur
from lijfmodel import BOTTEN, BRON, BROEK, GEZICHT, HAARDOS, SHIRT, SHIRT_RAND, Deel, joe

# de naam van elk deel in het origineel, in de volgorde van eigen::MensDeel
MATERIAAL = ["Hand", "Torso", "Eyes", "Face", "Hair", "Feet", "Legs", "Mouth", "Shoes", "Shorts", "T-shirt", "T-shirt_0"]
ERNAAST = 0.012      # m: zo ver mag het lichte model hooguit van het origineel af liggen
ONDER = 0.004        # m onder de stof
MEE = (-0.065, -0.006)      # m onder de rand van de kraag (min is erboven): vanaf waar de nek met het shirt meebeweegt, en waar helemaal
FLOAT, U8, U32 = 5126, 5121, 5125


class Origineel:
    def __init__(self, pad):
        with open(pad, "rb") as f:
            ruw = f.read()
        lang = struct.unpack("<I", ruw[12:16])[0]
        self.g, self.inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]
        self.plek = {}
        self.loop(self.g["scenes"][0]["nodes"][0], np.eye(4))

    def loop(self, nr, ouder):
        knoop = self.g["nodes"][nr]
        m = ouder @ (np.array(knoop["matrix"]).reshape(4, 4).T if "matrix" in knoop else np.eye(4))
        if "mesh" in knoop:
            self.plek[knoop["mesh"]] = m
        for kind in knoop.get("children", []):
            self.loop(kind, m)

    def lees(self, nr):
        a = self.g["accessors"][nr]
        blik = self.g["bufferViews"][a["bufferView"]]
        breed, soort = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]], {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        begin, maat = blik.get("byteOffset", 0) + a.get("byteOffset", 0), np.dtype(soort).itemsize * breed
        stap = blik.get("byteStride", maat)
        ruw = np.frombuffer(self.inhoud, "u1", stap * (a["count"] - 1) + maat, begin)
        return np.lib.stride_tricks.as_strided(ruw, (a["count"], maat), (stap, 1)).copy().view(soort).reshape(-1, breed)

    def deel(self, naam):
        """Punten, normalen, uv en driehoeken van een deel, rechtop en in meters."""
        for nr, mesh in enumerate(self.g["meshes"]):
            prim = mesh["primitives"][0]
            if self.g["materials"][prim["material"]]["name"] != naam:
                continue
            m, at = self.plek[nr], prim["attributes"]
            p = self.lees(at["POSITION"]).astype("f8") @ m[:3, :3].T + m[:3, 3]
            n = self.lees(at["NORMAL"]).astype("f8") @ np.linalg.inv(m[:3, :3])
            return p, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), self.lees(at["TEXCOORD_0"]), self.lees(prim["indices"]).astype("i4").reshape(-1, 3)
        raise RuntimeError("geen deel " + naam)

    def plaatje(self, naam, soort):
        stof = next(m for m in self.g["materials"] if m["name"] == naam)
        tex = stof.get("normalTexture") if soort == "relief" else stof["pbrMetallicRoughness"].get("baseColorTexture")
        if tex is None:
            return None
        blik = self.g["bufferViews"][self.g["images"][self.g["textures"][tex["index"]]["source"]]["bufferView"]]
        begin = blik.get("byteOffset", 0)
        return Image.open(io.BytesIO(self.inhoud[begin:begin + blik["byteLength"]]))


def per_bot(p, licht):
    """Hoe hard elk bot aan deze punten trekt, van de drie dichtstbijzijnde punten van een ander model."""
    ver, bij = cKDTree(licht.p).query(p, k=3)
    deel = 1.0 / np.maximum(ver, 1e-5) ** 2
    deel /= deel.sum(1, keepdims=True)
    uit = np.zeros((len(p), BOTTEN))
    for k in range(3):
        for j in range(4):
            np.add.at(uit, (np.arange(len(p)), licht.bot[bij[:, k], j]), deel[:, k] * licht.gewicht[bij[:, k], j])
    return uit


def vier(trekt):
    """Hooguit vier botten per punt."""
    bot = np.argsort(-trekt, axis=1)[:, :4]
    g = np.take_along_axis(trekt, bot, 1)
    return bot.astype("u1"), np.round(g / g.sum(1, keepdims=True) * 255.0)


def onder_shirt(huid, kleren):
    """De hals steekt bij Joe op een paar plekken door zijn kraag: wat onder het shirt hoort gaat er een paar millimeter onder,
    en beweegt met het shirt mee. Anders komt zijn nek er alsnog doorheen als hij bukt of omkijkt."""
    p, n, hoek = np.vstack([k.p for k in kleren]), np.vstack([k.n for k in kleren]), np.vstack([k.hoek + s for k, s in zip(kleren, (0, len(kleren[0].p)))])
    _, zelfde = np.unique(np.round(p, 5), axis=0, return_inverse=True)      # punten op dezelfde plek zijn een punt, anders is elke naad een rand
    kant = np.sort(zelfde.ravel()[np.vstack([hoek[:, [0, 1]], hoek[:, [1, 2]], hoek[:, [2, 0]]])], axis=1)
    kanten, keer = np.unique(kant, axis=0, return_counts=True)
    rand = np.isin(zelfde.ravel(), kanten[keer == 1])
    # fijner dan de driehoeken van het shirt, zodat ook midden op een driehoek klopt hoe hoog de stof ligt
    f = np.array([(a, b, 6 - a - b) for a in range(7) for b in range(7 - a)]) / 6.0
    fijn, richting = np.einsum("ka,nac->nkc", f, p[hoek]).reshape(-1, 3), np.einsum("ka,nac->nkc", f, n[hoek]).reshape(-1, 3)
    aan_rand = (np.einsum("ka,na->nk", f, rand[hoek].astype("f8")) > 0.99).ravel()
    ver, bij = cKDTree(fijn).query(huid.p)
    boven = np.einsum("nc,nc->n", huid.p - fijn[bij], richting[bij])
    diep = np.where((ver < 0.02) & ~aan_rand[bij], np.maximum(0.0, boven + ONDER), 0.0)
    ver_rand = cKDTree(p[rand]).query(huid.p)[0]
    mee = np.clip((np.where((boven < 0.0) & ~aan_rand[bij], ver_rand, -ver_rand) - MEE[0]) / (MEE[1] - MEE[0]), 0.0, 1.0)
    mee = (mee * mee * (3.0 - 2.0 * mee))[:, None]
    kleding = SimpleNamespace(p=p, bot=np.vstack([k.bot for k in kleren]), gewicht=np.vstack([k.gewicht / k.gewicht.sum(1, keepdims=True) for k in kleren]))
    zelf = np.zeros((len(huid.p), BOTTEN))
    np.add.at(zelf, (np.arange(len(zelf))[:, None], huid.bot), huid.gewicht / huid.gewicht.sum(1, keepdims=True))
    huid.bot, huid.gewicht = vier(zelf * (1.0 - mee) + per_bot(huid.p, kleding) * mee)
    huid.p = huid.p - zonder_vouw(huid, richting[bij] * diep[:, None])


def zonder_vouw(huid, duw):
    """Waar buurpunten verschillend verschuiven klapt een driehoek om, en dan zie je daar een zwart streepje. Die punten schuiven evenveel als hun buren."""
    _, een = np.unique(np.round(huid.p, 5), axis=0, return_inverse=True)
    hoek = een.ravel()[huid.hoek]
    aantal = np.zeros(hoek.max() + 1)
    np.add.at(aantal, hoek, 1.0)
    vlak = lambda p: np.cross(p[huid.hoek[:, 1]] - p[huid.hoek[:, 0]], p[huid.hoek[:, 2]] - p[huid.hoek[:, 0]])
    was = vlak(huid.p)
    for _ in range(40):
        om = np.einsum("nc,nc->n", vlak(huid.p - duw), was) < 0.2 * np.einsum("nc,nc->n", was, was)
        if not om.any():
            break
        som = np.zeros((len(aantal), 3))
        np.add.at(som, hoek, duw[huid.hoek].mean(1)[:, None])
        raak = np.isin(een.ravel(), hoek[om])
        duw = np.where(raak[:, None], (som / aantal[:, None])[een.ravel()], duw)
    return duw


def dicht_naad(p, n, uv, hoek):
    """Achter op Joe's hoofd zit een strook van 8 mm waarin het hele plaatje van zijn gezicht zijwaarts was samengeperst: een donkere streep in de nek.
    Die driehoeken lopen nu over de rand van het plaatje door, dat zich daar herhaalt."""
    breed = np.ptp(uv[hoek][:, :, 0], axis=1) > 0.5
    links = breed[:, None] & (uv[hoek][:, :, 0] % 1.0 < 0.5)
    oud, nieuw = np.unique(hoek[links], return_inverse=True)
    hoek = hoek.copy()
    hoek[links] = len(p) + nieuw.ravel()
    return np.vstack([p, p[oud]]), np.vstack([n, n[oud]]), np.vstack([uv, uv[oud] + np.array([1.0, 0.0], uv.dtype)]), hoek


def bouw(origineel):
    delen = []
    for naam, licht in zip(MATERIAAL, joe()):
        p, n, uv, hoek = origineel.deel(naam)
        assert cKDTree(p).query(licht.p)[0].max() < ERNAAST, naam + " staat ergens anders dan in Godot"
        if len(delen) == GEZICHT:
            p, n, uv, hoek = dicht_naad(p, n, uv, hoek)
        delen.append(Deel(p, n, uv, hoek, *vier(per_bot(p, licht))))
    onder_shirt(delen[GEZICHT], [delen[SHIRT], delen[SHIRT_RAND]])
    return delen


def plaatjes(origineel):
    """Kleur en reliëf per deel: joe_<nr>.jpg en joe_<nr>_relief.jpg. Alleen het haar heeft gaatjes en is dus een png. joe_3_haar.jpg is het haar dat op de hoofdhuid is geschilderd."""
    totaal = 0
    for i, naam in enumerate(MATERIAAL):
        for soort in ("kleur", "relief"):
            beeld = origineel.plaatje(naam, soort)
            if beeld is None:
                continue
            if i == BROEK and soort == "kleur":
                licht = np.asarray(beeld.convert("L")).astype("f4")
                beeld = Image.fromarray(np.clip(licht / np.percentile(licht, 90) * 255.0, 0, 255).astype("u1")).convert("RGB")
            pad = os.path.join(BRON, "joe_%d%s" % (i, "_relief" if soort == "relief" else ""))
            if i == HAARDOS:
                pad += ".png"
                haarkleur.licht_haar(beeld).save(pad)
                haarkleur.reliefplaat(beeld).save(os.path.join(BRON, "joe_%d_relief.jpg" % i), quality=93, subsampling=0)
            else:
                if i == GEZICHT and soort == "kleur":
                    beeld, haar = haarkleur.gezicht(beeld)
                    haar.save(pad + "_haar.jpg", quality=93, subsampling=0)
                pad += ".jpg"
                beeld.convert("RGB").save(pad, quality=93, subsampling=0)
            totaal += os.path.getsize(pad)
    return totaal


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
    g = {"asset": {"version": "2.0", "generator": "maak_mens.py"}, "scene": 0, "scenes": [{"nodes": [0, 1]}],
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
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    origineel = Origineel(sys.argv[1])
    delen = bouw(origineel)
    groot = schrijf(os.path.join(BRON, "mens.glb"), delen)
    print("mens.glb: %d punten, %d driehoeken, %d kB; plaatjes %d kB" % (sum(len(d.p) for d in delen), sum(len(d.hoek) for d in delen), groot // 1000, plaatjes(origineel) // 1000))


if __name__ == "__main__":
    main()
