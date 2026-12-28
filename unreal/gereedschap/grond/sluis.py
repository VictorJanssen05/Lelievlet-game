"""Past de grond aan bij de twee sluizen en langs de vaargeul: geen land in de kolk of onder de brug, en geen grond die door de beschoeiing steekt.

    python3 unreal/gereedschap/grond/sluis.py
Draai dit na maak_ondergrond.py en na de export van de route uit Godot. Nog een keer draaien kan geen kwaad. De maten staan in gereedschap/sluis/maat.py.
"""
import json
import os
import struct
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HIER, "..", "sluis"))
from brug import oeverlijnen      # noqa: E402
from maat import BRON, TOT, sluizen      # noqa: E402
from tuin import PRIEEL      # noqa: E402

MUUR = 1.25                    # m: tot hier is het achter de voorkant van de muur; daar liggen de dekstenen en de nis van de deur
DIEP = -2.6                    # m
IN_MUUR, ZAK = 0.43, 0.45      # m: zo ver achter de voorkant is de muur zeker dicht; m onder de kade
ACHTER_PRIEEL = (51.6, -12.6, 2.2)      # langs, dwars en hoogte (m)
STAM = 0.8                     # m: zo ver achter de kade staat een boom minstens
STROOK, ONDER_GRAS = 2.1, 0.25      # m: zo breed is de strook gras achter de beschoeiing, en zo hoog boven het water mag de grond eronder komen


def lees(naam):
    with open(os.path.join(BRON, naam), "rb") as f:
        b = f.read()
    n = struct.unpack("<I", b[12:16])[0]
    return json.loads(b[20:20 + n]), bytearray(b[28 + n:])


def schrijf(naam, j, d):
    k = json.dumps(j, separators=(",", ":"), ensure_ascii=False).encode()
    k += b" " * (-len(k) % 4)
    with open(os.path.join(BRON, naam), "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(k) + len(d), len(k), 0x4E4F534A) + k + struct.pack("<II", len(d), 0x004E4942) + d)


def kolk(v, s):
    """Alles tussen de muren gaat onder de bodem; de grond erachter loopt dan achter de muur omlaag."""
    w = v[:, [0, 2]] - s.a
    langs, dwars = w @ s.r, np.abs(w @ s.q)
    voorbij = TOT if s.nr == 0 else s.voorbij
    k = (langs > -s.voor) & (langs < s.lang + voorbij) & (dwars < s.half + np.where(langs > s.lang + s.voorbij, 0.45, MUUR)) & (v[:, 1] > DIEP)
    v[k, 1] = DIEP
    if s.nr:      # smalle kades: binnenin de muur zakt de grond maar weinig, anders zie je naast de kade een kuil
        k = (langs > -s.voor) & (langs < s.lang + s.voorbij) & (dwars > s.half + IN_MUUR) & (dwars < s.half + MUUR)
        v[k & (v[:, 1] < s.kade - ZAK - 0.01), 1] = s.kade - ZAK
    return int(k.sum())


def oever(v, lijnen):
    """Achter de beschoeiing blijft de grond onder de strook gras, en ervoor onder water."""
    n = 0
    for a, b, land, y in lijnen:
        r = b - a
        lang = np.linalg.norm(r)
        w = v[:, [0, 2]] - a
        langs, diep = w @ (r / lang), w @ land
        for k, hoog in (((diep > 0) & (diep < STROOK), y + ONDER_GRAS), ((diep <= 0) & (diep > -1.5), y - 0.9)):
            k = k & (langs > -0.05) & (langs < lang + 0.05) & (v[:, 1] > hoog)
            v[k, 1] = hoog
            n += int(k.sum())
    return n


def weg(naam, wat, keuze):
    """Driehoeken weghalen waar keuze(langs, dwars, hoogte) waar is; elk van de drie heeft een rij per driehoek."""
    j, d = lees(naam)

    def rij(i, k):
        q = j["accessors"][i]
        soort = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[q["componentType"]]
        return np.frombuffer(d, soort, q["count"] * k, j["bufferViews"][q["bufferView"]].get("byteOffset", 0) + q.get("byteOffset", 0)).reshape(-1, 3)
    n = 0
    for p in (p for m in j["meshes"] for p in m["primitives"] if not j["materials"][p["material"]]["name"].startswith("luchtfoto")):
        v, f = rij(p["attributes"]["POSITION"], 3), rij(p["indices"], 1)
        k = keuze(v[f]) & (f[:, 0] != f[:, 1])
        f[k] = f[k][:, :1]      # drie keer hetzelfde punt: die ziet Unreal niet
        n += int(k.sum())
    if n:
        schrijf(naam, j, d)
        print("%s: %d driehoeken van %s weg" % (naam, n, wat))


def binnen(s, v, langs, dwars):
    w = v[:, :, [0, 2]] - s.a
    l, d = w @ s.r, w @ s.q
    return ((l > langs[0]) & (l < langs[1]) & (d > dwars[0]) & (d < dwars[1])).all(1)


def dubbel_weg(kralingen, berg):
    """Wat uit Godot komt en nu mooier in gereedschap/sluis zit: het effen sluishuis met het bedieningshuisje, en de kades van de Bergsluis."""
    weg("stad_zw_0.glb", "het sluishuis", lambda v: (binnen(kralingen.godot(), v, (9, 18.5), (7, 17.5)) | binnen(kralingen.godot(), v, (1, 7), (3.4, 8.2))) & (v[:, :, 1].max(1) < 11))
    naast = berg.half + berg.breed[0] + 0.3
    weg("route_8.glb", "de oude kades", lambda v: binnen(berg, v, (-berg.voor - 0.5, berg.lang + berg.voorbij + 0.5), (-naast, naast)) & (v[:, :, 1].max(1) < 2.75))
    # rode klinkers achter de kades liggen er in het echt niet (luchtfoto): daar is het gras. Het huisje staat nu in gereedschap/sluis/bergkade.py.
    plat = lambda v: (v[:, :, 1].max(1) < 2.75) & (v[:, :, 1].min(1) > 1.7)
    weg("route_8.glb", "de klinkers", lambda v: plat(v) & (binnen(berg, v, (-41.9, 112.9), (-24.0, 25.0)) | binnen(berg, v, (90.0, 136.2), (20.5, 25.0))))
    weg("route_8.glb", "het oude huisje", lambda v: binnen(berg, v, (43.3, 48.2), (5.0, 8.4)))


def bomen(sl):
    """Schuift bomen die op de kade staan net erachter. Alleen die getallen in scene.json veranderen."""
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    tel = 0
    for t in json.loads(tekst)["route_bomen"]:
        for s in sl:
            v = np.array([t[1], t[3]]) - s.a
            langs, dwars = v @ s.r, v @ s.q
            rand = s.half + s.breed[int(dwars > 0)] + STAM
            if -s.voor < langs < s.lang + s.voorbij and abs(dwars) < rand - 0.02:
                x, z = s.a + s.r * langs + s.q * np.copysign(rand, dwars)
                oud, nieuw = (json.dumps(r, separators=(",", ":")) for r in (t, [t[0], round(float(x), 2), t[2], round(float(z), 2)] + t[4:]))
                assert tekst.count(oud) == 1, oud
                tekst = tekst.replace(oud, nieuw)
                tel += 1
    kralingen = sl[0].godot()
    for t in json.loads(tekst)["bomen"]:      # de boom op de plek van het prieel naast de Langepadbrug gaat naar de oever erachter
        v = np.array([t[1], t[3]]) - kralingen.a
        if max(abs(v @ kralingen.r - PRIEEL[0][0]), abs(v @ kralingen.q - PRIEEL[0][1])) < PRIEEL[1] + 1.5:
            x, z = kralingen.a + kralingen.r * ACHTER_PRIEEL[0] + kralingen.q * ACHTER_PRIEEL[1]
            oud, nieuw = (json.dumps(r, separators=(",", ":")) for r in (t, [t[0], round(float(x), 2), ACHTER_PRIEEL[2], round(float(z), 2)] + t[4:]))
            assert tekst.count(oud) == 1, oud
            tekst = tekst.replace(oud, nieuw)
            tel += 1
    if tel:
        with open(pad + ".nieuw", "w", encoding="utf-8", newline="") as f:
            f.write(tekst)
        os.replace(pad + ".nieuw", pad)
        print("%d bomen verzet" % tel)


def main():
    sl, lijnen = sluizen(), list(oeverlijnen())
    for naam in ["ondergrond.glb"] + sorted(n for n in os.listdir(BRON) if n.startswith("route_") and (n[6:-4].isdigit() or n == "route_rand.glb")):
        j, d = lees(naam)
        weg = 0
        for i, stof in {(p["attributes"]["POSITION"], j["materials"][p["material"]]["name"]) for m in j["meshes"] for p in m["primitives"]}:
            if naam != "ondergrond.glb" and not stof.startswith("luchtfoto"):
                continue
            q = j["accessors"][i]
            van = j["bufferViews"][q["bufferView"]].get("byteOffset", 0) + q.get("byteOffset", 0)
            v = np.frombuffer(d, "<f4", q["count"] * 3, van).reshape(-1, 3)
            weg += sum(kolk(v, s) for s in sl) + oever(v, lijnen)
            q.update(min=v.min(0).tolist(), max=v.max(0).tolist())
        if weg:
            schrijf(naam, j, d)
            print("%s: %d punten van de grond omlaag" % (naam, weg))
    dubbel_weg(*sl)
    bomen(sl)


if __name__ == "__main__":
    main()
