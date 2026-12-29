"""Zet de zeeschouw Aphrodite klaar voor Unreal, uit het model dat Victor deelde (aphrodite.glb in deze map).

    python3 unreal/gereedschap/aphrodite/maak_aphrodite.py      (opnieuw na export.gd, want die schrijft scene.json opnieuw; daarna rompatlas.py)

Maakt Bron/haven_aphrodite.glb: zoals zij aan de kade ligt, met opgedoekte zeilen, de zwaarden op en de boegspriet omhoog. Ook Bron/aphrodite.json
(gewicht, romp, vlag) en Bron/aphrodite_rompbreedte.png (waar geen water hoort), en haar plek in "haven_vletten" en "obstakels" van scene.json.
Hoe de delen draaien komt uit aphrodite.js, dat Victor bij het model leverde.
Assen van het model: +Z vooruit, +Y omhoog, +X bakboord. Assen van het spel: +X vooruit, +Y omhoog, +Z stuurboord. Hoogte 0 wordt het water.
"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HIER, "..", "grond"))
import glb  # noqa: E402

BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
NAAM = "haven_aphrodite"
MASSA = 6000.0        # kg. Zusterschip Puts (zelfde ontwerp en maten, ssrp.nl/stamboek/schepen/puts-2198): 5500 leeg zonder mast en zwaarden. Victor koos 6 ton, dus dieper
PLEK, KOERS = (6.2, 2.0), (-1.0, 0.0)      # m op het terrein van Maasgroep 18 (helling/terrein.h): langs de kade, met de boeg naar de vaargeul
MERK = 3.0            # zesde getal in "obstakels": een boot (> 0,5), en van dit script
CEL = 0.04            # m: vakje van het plaatje met de breedte van de romp
WEG = {"water_masker", "grootzeil", "fok", "kluiver"}      # het water houdt rompen.cpp uit de boot; de zeilen liggen opgedoekt
DOEK = {"vlag_rood", "wit", "vlag_blauw"}                    # van de twee vlaggen: vlaggen.cpp laat de grote wapperen, het geusje gaat binnen de haven weg
OPEN = {"klimnet", "kajuit", "kuip", "dek", "interieur", "verschansing", "mast_hout", "grootzeil_beslagen", "patrijspoorten"}      # dunne vlakken: ook een achterkant
LIJNEN = (            # van punt lp_a naar lp_b, straal in m, stof; de lijnen naar de nok van de boegspriet zijn los als die omhoog staat
    ("steven", "hommer", 0.007, "staal"), ("want1_sb", "hom_sb", 0.007, "staal"), ("want1_bb", "hom_bb", 0.007, "staal"), ("want2_sb", "hom_sb", 0.007, "staal"),
    ("want2_bb", "hom_bb", 0.007, "staal"), ("bak_sb", "hom_sb", 0.005, "staal"), ("bak_bb", "hom_bb", 0.005, "staal"), ("gieknok", "top", 0.006, "touw"),
    ("piek", "val", 0.007, "touw"), ("klauw", "klauwval", 0.007, "touw"), ("schoot_giek", "schoot_dek", 0.009, "touw"),
    ("zwaard_sb", "zwaard_sb_val", 0.007, "touw"), ("zwaard_bb", "zwaard_bb_val", 0.007, "touw"))

# landvasten: kikker aan bakboord (m in het model), bolder op de kade (langs de kade; ze staan op d = -0.3) en hoeveel hij doorhangt (m)
VOOR, MIDDEN, ACHTER = (1.17, 1.16, 1.87), (1.04, 0.93, -2.33), (0.815, 0.85, -3.57)
LANDVASTEN = ((VOOR, 3.1, 0.03), (ACHTER, 8.6, 0.03), (MIDDEN, 8.6, 0.02))      # geen lange springen: die gaan door het zwaard
BOLDER_D, BOLDER_H = -0.30, 0.93


def draai(as_, hoek):
    c, s = np.cos(hoek), np.sin(hoek)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]] if as_ == "x" else [[c, 0, s], [0, 1, 0], [-s, 0, c]])


def quaternion(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


class Model:
    """Het model van Victor, met de delen in de stand van een afgemeerde boot."""

    def __init__(self, pad):
        with open(pad, "rb") as f:
            b = f.read()
        n = struct.unpack("<I", b[12:16])[0]
        self.j, self.d = json.loads(b[20:20 + n]), b[28 + n:]
        self.knopen = self.j["nodes"]
        self.nr = {k["name"]: i for i, k in enumerate(self.knopen)}
        self.waar = {}
        kinderen = {c for k in self.knopen for c in k.get("children", ())}
        for i in range(len(self.knopen)):
            if i not in kinderen:
                self._zet(i, np.eye(3), np.zeros(3))

    def _zet(self, i, r, t):
        k = self.knopen[i]
        plek, stand, extra = np.array(k.get("translation", (0.0, 0.0, 0.0))), quaternion(k.get("rotation", (0.0, 0.0, 0.0, 1.0))), k.get("extras", {})
        if k["name"] == "boegspriet":
            stand = stand @ draai("x", extra["op_rad"])
        elif k["name"] == "gaffel":      # gezakt tot op de giek
            plek = plek + (0.0, extra["dicht_y"], 0.0)
            stand = stand @ draai("x", extra["hoek_neer"] - extra["hoek_op"])
        t, r = t + r @ plek, r @ stand
        self.waar[k["name"]] = (r, t)
        for c in k.get("children", ()):
            self._zet(c, r, t)

    def rij(self, i):
        a = self.j["accessors"][i]
        soort, k = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]], {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        van = self.j["bufferViews"][a["bufferView"]].get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(self.d, soort, a["count"] * k, van).reshape(-1, k)

    def delen(self, naam):
        """(stof, punten, normalen, uv, driehoeken) in de assen van het spel."""
        r, t = self.waar[naam]
        for p in self.j["meshes"][self.knopen[self.nr[naam]]["mesh"]]["primitives"]:
            a = p["attributes"]
            yield (self.j["materials"][p["material"]]["name"], om(self.rij(a["POSITION"]) @ r.T + t), om(self.rij(a["NORMAL"]) @ r.T),
                   self.rij(a["TEXCOORD_0"]) if "TEXCOORD_0" in a else np.zeros((self.j["accessors"][a["POSITION"]]["count"], 2)),
                   self.rij(p["indices"]).reshape(-1, 3).astype(int))

    def punt(self, naam):
        return om(self.waar["lp_" + naam][1][None])[0]


def om(p):
    return np.stack([p[:, 2], p[:, 1], -p[:, 0]], axis=1)


def buis(a, b, r, n=6):
    langs = (b - a) / np.linalg.norm(b - a)
    e = np.cross(langs, (0.0, 0.0, 1.0) if abs(langs[2]) < 0.9 else (1.0, 0.0, 0.0))
    e /= np.linalg.norm(e)
    h = np.arange(n) * 2.0 * np.pi / n
    k = np.cos(h)[:, None] * e + np.sin(h)[:, None] * np.cross(langs, e)
    i, v = np.arange(n), (np.arange(n) + 1) % n
    return np.concatenate([a + k * r, b + k * r]), np.concatenate([k, k]), np.zeros((2 * n, 2)), np.concatenate([np.stack([i, v, v + n], 1), np.stack([i, v + n, i + n], 1)])


def onder_water(d, h):
    """Inhoud (m3) van de romp onder hoogte h: elke driehoek afgeknipt op het water, en dan de stelling van Gauss."""
    uit = 0.0
    for q in d[d[:, :, 1].min(1) < h]:
        rand = []
        for a, b in zip(q, np.roll(q, -1, axis=0)):
            if a[1] <= h:
                rand.append(a)
            if (a[1] <= h) != (b[1] <= h):
                rand.append(a + (b - a) * (h - a[1]) / (b[1] - a[1]))
        for i in range(1, len(rand) - 1):
            uit += np.cross(rand[i] - rand[0], rand[i + 1] - rand[0])[1] * 0.5 * ((rand[0][1] + rand[i][1] + rand[i + 1][1]) / 3.0 - h)
    return uit


def zakt(d):
    """Hoeveel hoger dan de getekende waterlijn het water staat (m) bij dit gewicht."""
    van, tot = -0.3, 0.5
    for _ in range(30):
        h = 0.5 * (van + tot)
        van, tot = (van, h) if onder_water(d, h) * 1000.0 > MASSA else (h, tot)
    return h


def breedte(d):
    """Per vakje in de lengte en hoogte de halve breedte van de romp, zoals in rompmeten.py."""
    lo, hoog = d.reshape(-1, 3).min(0), d.reshape(-1, 3).max(0)
    nx, ny = (int(np.ceil((hoog[i] - lo[i]) / CEL)) for i in (0, 1))
    uit, breed = np.zeros((nx, ny)), 1.5
    for q in d:
        n = int(np.ceil(np.linalg.norm(q - np.roll(q, 1, 0), axis=1).max() / (CEL * 0.4)))
        u, v = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
        u, v = (w[u + v <= n] / n for w in (u, v))
        p = q[0] * (1 - u - v)[:, None] + q[1] * u[:, None] + q[2] * v[:, None]
        x, y = (np.minimum(((p[:, i] - lo[i]) / CEL).astype(int), m - 1) for i, m in ((0, nx), (1, ny)))
        np.maximum.at(uit, (x, y), np.abs(p[:, 2]))
    Image.fromarray(np.round(np.clip(uit / breed, 0.0, 1.0) * 255.0).astype(np.uint8).T).save(os.path.join(BRON, "aphrodite_rompbreedte.png"))
    return {"x0": round(float(lo[0]), 3), "y0": round(float(lo[1]), 3), "w": round(nx * CEL, 3), "h": round(ny * CEL, 3), "breedte": breed}


def in_scene(half_lang, half_breed):
    """Haar plek en waar je tegenaan vaart. Alleen die twee lijsten in het bestand veranderen."""
    with open(os.path.join(BRON, "motorboot_beeld.json"), encoding="utf-8") as f:
        t = json.load(f)
    langs, uit = np.array(t["langs"]), np.array(t["uit"])
    p, voor = np.array(t["nul"]) + langs * PLEK[0] + uit * PLEK[1], langs * KOERS[0] + uit * KOERS[1]
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()

    def ruil(tekst, sleutel, nieuw):
        kop = '"%s":' % sleutel
        van = tekst.index(kop) + len(kop)
        oud, lang = json.JSONDecoder().raw_decode(tekst[van:])
        return tekst[:van] + json.dumps(nieuw(oud), separators=(",", ":")) + tekst[van + lang:]

    tekst = ruil(tekst, "haven_vletten", lambda oud: [v for v in oud if v[0] != NAAM] + [[NAAM, round(p[0], 3), 0.0, round(p[1], 3), round(float(np.degrees(np.arctan2(-voor[1], voor[0]))), 3)]])
    e = voor * (half_lang - half_breed)
    tekst = ruil(tekst, "obstakels", lambda oud: [c for c in oud if len(c) < 6 or c[5] != MERK] + [[round(float(q), 3) for q in (*(p - e), *(p + e), half_breed, MERK)]])
    with open(pad, "w", encoding="utf-8", newline="") as f:
        f.write(tekst)
    return p


def main():
    m = Model(os.path.join(HIER, "aphrodite.glb"))
    romp = np.concatenate([p[f] for naam in ("romp", "scheg") for _, p, _, _, f in m.delen(naam)]).astype(float)
    diep = zakt(romp)
    stof = {}

    def erbij(naam, p, n, uv, f):
        stof.setdefault(naam, []).append((p - (0.0, diep, 0.0), n, uv, f))
    for k in m.knopen:
        if "mesh" not in k or k["name"] in WEG:
            continue
        for naam, p, n, uv, f in m.delen(k["name"]):
            if k["name"] in ("vlag", "geusje") and naam in DOEK:
                continue
            erbij(naam, p, n, uv, f)
            if k["name"] in OPEN:
                erbij(naam, p, -n, uv, f[:, ::-1])
    for a, b, r, naam in LIJNEN:
        erbij("lijn_aphrodite_" + naam, *buis(m.punt(a), m.punt(b), r))
    for kikker, langs, zak in LANDVASTEN:
        a, b = om(np.array([kikker]))[0], np.array([PLEK[0] - langs, BOLDER_H + diep, BOLDER_D - PLEK[1]])      # boeg naar -a, dus stuurboord is de waterkant
        s = np.linspace(0.0, 1.0, 9)[:, None]
        p = a + (b - a) * s - np.array([0.0, 4.0 * zak, 0.0]) * s * (1.0 - s)
        for i in range(8):
            erbij("lijn_aphrodite_touw", *buis(p[i], p[i + 1], 0.010))
    delen = []
    for naam, stukken in sorted(stof.items()):
        tel = np.cumsum([0] + [len(s[0]) for s in stukken])
        delen.append((naam, *(np.concatenate([s[i] for s in stukken]) for i in range(3)), np.concatenate([s[3] + t for s, t in zip(stukken, tel)])))
    kleuren = {}
    for s in m.j["materials"]:
        q = s["pbrMetallicRoughness"]
        kleuren[s["name"]] = (q.get("baseColorFactor", (1.0, 1.0, 1.0, 1.0))[:3], q.get("metallicFactor", 1.0), q.get("roughnessFactor", 1.0))
    for naam in ("staal", "touw"):
        kleuren["lijn_aphrodite_" + naam] = kleuren[naam]
    groot = glb.schrijf(os.path.join(BRON, NAAM + ".glb"), NAAM, delen, kleuren)
    romp[:, :, 1] -= diep
    doek = np.concatenate([p for naam, p, _, _, _ in m.delen("vlag") if naam in DOEK]) - (0.0, diep, 0.0)
    stok = next(p for naam, p, _, _, _ in m.delen("vlag") if naam not in DOEK) - (0.0, diep, 0.0)
    top, voet = stok[stok[:, 1].argmax()], stok[stok[:, 1].argmin()]
    vlag = [[round(float(q), 3) for q in voet + (top - voet) * (y - voet[1]) / (top[1] - voet[1])] for y in (doek[:, 1].max(), doek[doek[:, 0] > doek[:, 0].max() - 0.02][:, 1].min())]
    lo, hoog = romp.reshape(-1, 3).min(0), romp.reshape(-1, 3).max(0)
    maat = {"massa_kg": MASSA, "dieper_dan_getekend": round(diep, 3), "diepgang": round(float(-lo[1]), 3), "lengte": 8.2, "breed": round(float(2.0 * hoog[2]), 3), "vlag": vlag,
            "vlag_lang": round(float(np.ptp(doek[:, 0])), 2), "romp": breedte(np.concatenate([p[f] for _, p, _, _, f in m.delen("romp")]) - (0.0, diep, 0.0))}
    with open(os.path.join(BRON, "aphrodite.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump(maat, f, separators=(",", ":"))
        f.write("\n")
    plek = in_scene(4.25, 1.5)
    print("%s: %d driehoeken, %d kB, plek %s" % (NAAM, sum(len(d[4]) for d in delen), groot // 1024, plek.round(2)))
    print(json.dumps(maat))


if __name__ == "__main__":
    main()
