"""Zet de zeeschouw Aphrodite klaar voor Unreal, uit het model dat Victor deelde (aphrodite.glb in deze map).

    python3 unreal/gereedschap/aphrodite/maak_aphrodite.py      (opnieuw na export.gd, want die schrijft die drie json-bestanden opnieuw; daarna rompatlas.py en zijvlak.py)

Maakt Bron/aphrodite_romp.glb, _roer.glb en _schroef.glb: zoals zij op de motor vaart, met opgedoekte zeilen, de zwaarden op en de boegspriet omhoog.
Wat beweegt als ze zeil zet is een los deel (tuigdelen.py). Ook
Bron/aphrodite_rompbreedte.png (waar geen water hoort), en haar deel van motorboten.json (varen.py), motorboot_beeld.json en scene.json (in_bron.py).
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
import in_bron  # noqa: E402
import tuigdelen  # noqa: E402
import varen  # noqa: E402
import zeilplan  # noqa: E402

BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
NAAM = "aphrodite"
MASSA = 6000.0        # kg. Zusterschip Puts (zelfde ontwerp en maten, ssrp.nl/stamboek/schepen/puts-2198): 5500 leeg zonder mast en zwaarden. Victor koos 6 ton, dus dieper
PLEK, KOERS = (6.2, 2.0), (-1.0, 0.0)      # m op het terrein van Maasgroep 18 (helling/terrein.h): langs de kade, met de boeg naar de vaargeul
STUURPLEK = (-2.68, 0.181, -0.16)      # m: de vloer net voor het eind van de helmstok (spel/zitjes.cpp: waar je hand is)
MEE, MEE_OPZIJ, MEE_BOOG = 0.45, -0.65, -0.55      # zo loop je met de helmstok mee: rad per rad, m per rad, en m per rad in het kwadraat naar achteren
CEL = 0.04            # m: vakje van het plaatje met de breedte van de romp
WEG = {"water_masker", "grootzeil", "fok", "kluiver"}      # het water houdt rompen.cpp uit de boot; de zeilen liggen opgedoekt
DOEK = {"vlag_rood", "wit", "vlag_blauw"}                    # van de twee vlaggen: vlaggen.cpp laat de grote wapperen, het geusje gaat binnen de haven weg
OPEN = {"klimnet", "kajuit", "kuip", "dek", "interieur", "verschansing", "mast_hout", "grootzeil_beslagen", "patrijspoorten"}      # dunne vlakken: ook een achterkant
LIJNEN = (            # van punt lp_a naar lp_b, straal in m, stof; het lopend want tekent het spel (tuigdelen.LOPEND)
    ("steven", "hommer", 0.007, "staal"), ("want1_sb", "hom_sb", 0.007, "staal"), ("want1_bb", "hom_bb", 0.007, "staal"), ("want2_sb", "hom_sb", 0.007, "staal"),
    ("want2_bb", "hom_bb", 0.007, "staal"), ("bak_sb", "hom_sb", 0.005, "staal"), ("bak_bb", "hom_bb", 0.005, "staal"))

ACHTER = (0.815, 0.85, -3.57)      # de kikker achterop aan bakboord (m in het model)


HART = (-0.323, 0.0)      # m: hoogte en opzij van de schroefas, van de naaf in het model


def bladen(p):
    """Welke punten van de scheg bij de schroef horen: de drie bladen zitten in deze plak, en verder niets."""
    return (p[:, 0] > -3.4705) & (p[:, 0] < -3.4025) & (p[:, 1] > -0.52) & (p[:, 1] < -0.13)


def zonder_los(naam, p, n, uv, f):
    """Punten waar geen driehoek meer aan vastzit weg."""
    er, nr = np.unique(f, return_inverse=True)
    return naam, p[er], n[er], uv[er], nr.reshape(-1, 3)

def draai(as_, hoek):
    c, s = np.cos(hoek), np.sin(hoek)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]] if as_ == "x" else [[c, 0, s], [0, 1, 0], [-s, 0, c]])


def quaternion(q):
    x, y, z, w = q
    return np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                     [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])


class Model:
    """Het model van Victor, met de delen in de stand van een afgemeerde boot."""

    def __init__(self, pad, sprietneer=False):
        self.sprietneer = sprietneer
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
        if k["name"] == "boegspriet" and not self.sprietneer:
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


def rond(q, n=4):
    if isinstance(q, dict):
        return {k: rond(v, n) for k, v in q.items()}
    return [rond(v, n) for v in q] if isinstance(q, (list, tuple, np.ndarray)) else round(float(q), n) if isinstance(q, (float, np.floating)) else q


def main():
    m = Model(os.path.join(HIER, "aphrodite.glb"))
    los = {naam: np.concatenate([p[f] for _, p, _, _, f in m.delen(naam)]).astype(float) for naam in ("romp", "scheg", "roerblad")}
    diep = zakt(np.concatenate([los["romp"], los["scheg"]]))
    los = {k: d - (0.0, diep, 0.0) for k, d in los.items()}
    kont = float(min(p[bladen(p)][:, 0].min() for _, p, _, _, _ in m.delen("scheg")))
    s = varen.spanten(los["romp"], los["scheg"], kont)
    cg = float((s[:, 0] * s[:, 1]).sum() / s[:, 1].sum())      # daar ligt haar zwaartepunt, anders lag ze niet recht
    nul = np.array([cg, diep, 0.0])
    los = {k: d - (cg, 0.0, 0.0) for k, d in los.items()}
    s = varen.spanten(los["romp"], los["scheg"], kont - cg)
    roer_as, roer_plek = om((m.waar["roer"][0] @ (0.0, 1.0, 0.0))[None])[0], om(m.waar["roer"][1][None])[0]
    schroef = np.concatenate([p[bladen(p)] for _, p, _, _, _ in m.delen("scheg")])
    schroef_plek = np.array([schroef[:, 0].mean(), *HART])
    schroef_d = 2.0 * float(np.hypot(*(schroef - schroef_plek)[:, 1:].T).max())
    plek = tuigdelen.plekken(m, om, nul)
    draait = {**plek, "roer": roer_plek, "schroef": schroef_plek, "romp": nul}
    stof, wind = {deel: {} for deel in ("romp", "roer", "schroef", *plek)}, []

    def erbij(deel, naam, p, n, uv, f):
        stof[deel].setdefault(naam, []).append((p - draait[deel], n, uv, f))
    for k in m.knopen:
        if "mesh" not in k or k["name"] in WEG:
            continue
        for naam, p, n, uv, f in m.delen(k["name"]):
            if k["name"] in ("vlag", "geusje") and naam in DOEK:
                continue
            wind.append(p[f] - nul)
            deel = "roer" if k["name"] in ("roerblad", "helmstok") else tuigdelen.DEEL.get(k["name"], "romp")
            if k["name"] == "scheg":
                b = bladen(p)[f].all(1)
                erbij("schroef", naam, p, n, uv, f[b])
                f = f[~b]
            erbij(deel, naam, p, n, uv, f)
            if k["name"] in OPEN:
                erbij(deel, naam, p, -n, uv, f[:, ::-1])
    for a, b, r, naam in LIJNEN:
        erbij("romp", "lijn_aphrodite_" + naam, *buis(m.punt(a), m.punt(b), r))
    neer = Model(os.path.join(HIER, "aphrodite.glb"), True)
    for a, b, r in tuigdelen.STAGEN:
        erbij("stagen", "lijn_aphrodite_staal", *buis(neer.punt(a), neer.punt(b), r))

    def doek_van(naam):
        return np.concatenate([p[f] for _, p, _, _, f in m.delen(naam)]).astype(float) - nul
    kleuren = {}
    for q in m.j["materials"]:
        k = q["pbrMetallicRoughness"]
        kleuren[q["name"]] = (k.get("baseColorFactor", (1.0, 1.0, 1.0, 1.0))[:3], k.get("metallicFactor", 1.0), k.get("roughnessFactor", 1.0))
    for naam in ("staal", "touw"):
        kleuren["lijn_aphrodite_" + naam] = kleuren[naam]
    for deel, stoffen in stof.items():
        delen = []
        for naam, stukken in sorted(stoffen.items()):
            tel = np.cumsum([0] + [len(q[0]) for q in stukken])
            delen.append(zonder_los(naam, *(np.concatenate([q[i] for q in stukken]) for i in range(3)), np.concatenate([q[3] + t for q, t in zip(stukken, tel)])))
        groot = glb.schrijf(os.path.join(BRON, "%s_%s.glb" % (NAAM, deel)), "%s_%s" % (NAAM, deel), delen, kleuren)
        print("%s: %d driehoeken, %d kB" % (deel, sum(len(d[4]) for d in delen), groot // 1024))

    doek = np.concatenate([p for naam, p, _, _, _ in m.delen("vlag") if naam in DOEK]) - nul
    stok = next(p for naam, p, _, _, _ in m.delen("vlag") if naam not in DOEK) - nul
    top, voet = stok[stok[:, 1].argmax()], stok[stok[:, 1].argmin()]
    vlag = [voet + (top - voet) * (y - voet[1]) / (top[1] - voet[1]) for y in (doek[:, 1].max(), doek[doek[:, 0] > doek[:, 0].max() - 0.02][:, 1].min())]
    alles, op = np.concatenate([los["romp"], los["scheg"]]).reshape(-1, 3), s[s[:, 2] > 0.3]
    midden = float(los["romp"][:, :, 0].min() + los["romp"][:, :, 0].max()) / 2
    maat = {"massa": MASSA, "dieper_dan_getekend": diep, "diepgang": -alles[:, 1].min(), "lengte": 8.2, "breed": 3.0, "midden": midden, "lwl": float(np.ptp(op[:, 0])) + varen.OM,
            "bwl": s[:, 2].max(), "nat": sum(varen.natte_romp(los[k]) for k in los), "scheg_x": kont - cg, "boeg_x": float(op[-2][0]), "zwaartepunt": varen.ZWAARTEPUNT, "om": varen.OM, "spanten": s,
            "roer": varen.roer(los["roerblad"], schroef_plek[1] - diep, schroef_d), "schroef": {"d": schroef_d, "x": schroef_plek[0] - cg, "y": schroef_plek[1] - diep},
            "wind": varen.wind(np.concatenate(wind), [(m.punt(a) - nul, m.punt(b) - nul, r) for a, b, r, *_ in LIJNEN + tuigdelen.LOPEND[:4]]),
            "romp": breedte(los["romp"]), "vlag": vlag, "vlag_lang": float(np.ptp(doek[:, 0])),
            "sleep": {"beting": [ACHTER[2] - cg - 1.85, 0.70, 0.0], "hek_x": -5.0 - cg, "ea": 1.0e5, "slip": 3000.0, "hoogstens": 4}}
    maat["zeilen"] = {"grootzeil": zeilplan.zeil(doek_van("grootzeil"), om(m.waar["mast"][1][None])[0][0] - cg), "fok": zeilplan.zeil(doek_van("fok")), "kluiver": zeilplan.zeil(doek_van("kluiver")),
                      "zwaard": zeilplan.zwaard(doek_van("zwaard_sb_blad"), om(m.waar["zwaard_sb"][1][None])[0] - nul, om((m.waar["zwaard_sb"][0] @ (1.0, 0.0, 0.0))[None])[0],
                                                m.knopen[m.nr["zwaard_sb"]]["extras"]["zak_rad"])}
    in_bron.maten(rond(maat))
    recht = {"ouder": "romp", "draai": []}
    delen = [{"deel": "romp", "ouder": "", "plek": [0, 0, 0], "draai": []},
             {**recht, "deel": "schroef", "plek": rond(schroef_plek - nul), "draai": [{"as": [1.0, 0.0, 0.0], "maal": 1.0, "wat": "schroef"}]},
             {**recht, "deel": "roer", "plek": rond(roer_plek - nul), "draai": [{"as": rond(roer_as, 6), "maal": 1.0, "wat": "roer"}]},
             {**recht, "deel": "man", "plek": rond([STUURPLEK[0] - cg, *STUURPLEK[1:]]), "draai": [{"as": [0.0, 1.0, 0.0], "maal": MEE, "wat": "roer"}],
              "schuif": [{"langs": [0.0, 0.0, MEE_OPZIJ], "wat": "roer"}, {"langs": [MEE_BOOG, 0.0, 0.0], "wat": "roer2"}]}] + tuigdelen.delen(m, om, plek, nul, rond)
    tuigdelen.zeilen(m, om, plek, nul, rond)
    tuigdelen.plaatjes(m)
    ligt = in_bron.beeld({"sleutel": NAAM, "naam": "Aphrodite", "delen": delen, "oog": rond([STUURPLEK[0] - cg + 0.08, STUURPLEK[1] + 1.62, STUURPLEK[2]]), "kijk": 14.0,
                          "vorm": rond([midden - 2.6, midden + 2.6, 1.5])}, PLEK, KOERS, cg)
    print("ligplaats", np.round(ligt, 2), "zwaartepunt %.3f m voor het midden van het model" % cg)
    in_bron.scene(["%s_%s" % (NAAM, deel) for deel in stof])
    print(json.dumps({k: v for k, v in rond(maat).items() if k != "spanten"}))


if __name__ == "__main__":
    main()
