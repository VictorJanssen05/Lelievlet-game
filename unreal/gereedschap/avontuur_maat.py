"""Brengt de Avontuur op zijn echte maat: 23,47 x 3,89 m (meetbrief, ENI 02304822; bron: binnenvaart.eu en maasgroep18.nl).

In Godot is hij 25,2 x 4,7 m, en dan past hij niet in het Kralingseverlaat. Draai dit na export.gd, vlaggen.py en rompmeten.py:
    python3 unreal/gereedschap/avontuur_maat.py
De romp krimpt in de lengte en de breedte. Wat rond of draaiend is (stuurwiel, schroef, meters, de stuurman) houdt zijn vorm en schuift mee.
De stootblokken langs het voorschip worden losse delen, want in de sluis moeten ze omhoog. De getallen van Godot blijven bewaard onder
"in_godot" in motorboten.json: daar rekent test_avontuur.cpp mee. Nog een keer draaien kan geen kwaad.
"""
import copy
import glob
import json
import os
import struct
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "sluis"))
from maak_sluis import meld      # noqa: E402

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "LelievletUnreal", "Bron")
LANG, BREED = 23.47, 3.89                # m, echt
KX, KZ = LANG / 25.215, BREED / 4.712    # de romp in Godot, zonder roer en stootblokken
OPZIJ = 4.712 / 2 * (1 - KZ)             # m dat het boord naar binnen komt
HEEL = ("wiel", "handel", "schroef", "roer", "man", "touw")      # houden hun vorm
LESSENAAR = ((-6.05, 1.0, 0.44), (-5.38, 2.3, 1.24))             # de kast met de ronde meters, in de maten van Godot
VOET = np.array([-5.41, 1.14, 0.0])      # hij blijft tegen de voorwand en op de vloer staan
BLOK = "mat_92"                          # het touw van de stootblokken
BLOK_BIJ = ((2.6, 0.2, 2.2), (4.7, 1.4, 2.6))
OP, IN = 0.90, 0.42                      # m omhoog en naar binnen: dan ligt het blok op het gangboord


def lees(pad):
    with open(pad, "rb") as f:
        ruw = f.read()
    n = struct.unpack("<I", ruw[12:16])[0]
    return json.loads(ruw[20:20 + n]), bytearray(ruw[28 + n:])


def schrijf(pad, j, d):
    d = bytes(d) + b"\0" * (-len(d) % 4)
    j["buffers"][0]["byteLength"] = len(d)
    kop = json.dumps(j, separators=(",", ":")).encode()
    kop += b" " * (-len(kop) % 4)
    with open(pad, "wb") as f:
        f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(kop) + len(d)) + struct.pack("<I4s", len(kop), b"JSON") + kop + struct.pack("<I4s", len(d), b"BIN\0") + d)


def rij(j, d, nr):
    a = j["accessors"][nr]
    v = j["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]
    soort = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
    return np.frombuffer(d, soort, a["count"] * n, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)


def zet(j, d, nr, w):
    a = j["accessors"][nr]
    v = j["bufferViews"][a["bufferView"]]
    begin = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    ruw = w.astype("<f4").tobytes()
    d[begin:begin + len(ruw)] = ruw
    if "min" in a:
        a.update(min=w.min(0).tolist(), max=w.max(0).tolist())


def eenheid(v):
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)


def stukken(p, f):
    """Bij welk los stuk hoort elk punt?"""
    _, plek = np.unique(p.round(4), axis=0, return_inverse=True)
    plek = plek.ravel()
    ouder = np.arange(plek.max() + 1)
    kant = np.concatenate([plek[f][:, :2], plek[f][:, 1:]])
    while True:
        laag = np.minimum(ouder[kant[:, 0]], ouder[kant[:, 1]])
        nieuw = ouder.copy()
        np.minimum.at(nieuw, kant[:, 0], laag)
        np.minimum.at(nieuw, kant[:, 1], laag)
        nieuw = nieuw[nieuw]
        if (nieuw == ouder).all():
            return ouder[plek]
        ouder = nieuw


def binnen(p, doos):
    return (p >= np.array(doos[0])).all(1) & (p <= np.array(doos[1])).all(1)


def krimp(j, d, romp):
    for m in j["meshes"]:
        for q in m["primitives"]:
            at = q["attributes"]
            p, n = rij(j, d, at["POSITION"]).astype(float), rij(j, d, at["NORMAL"]).astype(float)
            maal = np.tile([KX, 1.0, KZ], (len(p), 1))
            vast = np.zeros((len(p), 3))
            if romp:
                nr = stukken(p, rij(j, d, q["indices"]).reshape(-1, 3))
                goed = binnen(p, LESSENAAR)
                heel = np.isin(nr, np.setdiff1d(nr[goed], nr[~goed]))      # stukken die helemaal bij de lessenaar horen
                maal[heel] = KZ
                vast[heel] = VOET * [KX - KZ, 1 - KZ, 0]
            zet(j, d, at["POSITION"], p * maal + vast)
            zet(j, d, at["NORMAL"], eenheid(n / maal))
            if "TANGENT" in at:
                t = rij(j, d, at["TANGENT"]).astype(float)
                zet(j, d, at["TANGENT"], np.c_[eenheid(t[:, :3] * maal), t[:, 3]])


def blokken(j, d):
    """De stootblokken uit de romp, een model per kant; ze houden hun dikte en komen met het boord mee naar binnen."""
    q = next(q for m in j["meshes"] for q in m["primitives"] if j["materials"][q["material"]]["name"] == BLOK)
    f = rij(j, d, q["indices"]).reshape(-1, 3)
    p = rij(j, d, q["attributes"]["POSITION"])
    midden = p[f].mean(1)
    over = np.ones(len(f), bool)
    for naam, kant in (("bb", -1.0), ("sb", 1.0)):
        hier = binnen(midden * [1, 1, kant], BLOK_BIJ)
        assert hier.sum() > 50, "geen stootblokken gevonden"
        over &= ~hier
        nrs, idx = np.unique(f[hier], return_inverse=True)
        los, data = copy.deepcopy(j), bytearray()
        los.update(accessors=[], bufferViews=[], materials=[j["materials"][q["material"]]])
        for k in ("images", "textures", "samplers"):
            los.pop(k, None)

        def erbij(w, soort, code, doel):
            los["bufferViews"].append(dict(buffer=0, byteOffset=len(data), byteLength=w.nbytes, target=doel))
            los["accessors"].append(dict(bufferView=len(los["bufferViews"]) - 1, componentType=code, count=len(w), type=soort))
            if soort == "VEC3":
                los["accessors"][-1].update(min=w.min(0).tolist(), max=w.max(0).tolist())
            data.extend(w.tobytes())
            return len(los["accessors"]) - 1

        at = {}
        for wat, nr in q["attributes"].items():
            w = rij(j, d, nr)[nrs].copy()
            if wat == "POSITION":
                w = w - np.array([w[:, 0].mean() * (1 - KX), 0.0, kant * OPZIJ], "<f4")
            at[wat] = erbij(w.astype("<f4"), j["accessors"][nr]["type"], 5126, 34962)
        los["meshes"] = [dict(primitives=[dict(attributes=at, indices=erbij(idx.reshape(-1, 1).astype("<u4"), "SCALAR", 5125, 34963), material=0)])]
        for k in los["nodes"]:
            k["name"] = k["name"].replace("avontuur_romp", "avontuur_stootblok_" + naam)
        schrijf(os.path.join(BRON, "avontuur_stootblok_%s.glb" % naam), los, data)
    a = j["accessors"][q["indices"]]
    v = j["bufferViews"][a["bufferView"]]
    begin = v.get("byteOffset", 0) + a.get("byteOffset", 0)
    ruw = f[over].tobytes()
    d[begin:begin + len(ruw)] = ruw
    a["count"] = int(over.sum()) * 3


def modellen():
    for pad in sorted(glob.glob(os.path.join(BRON, "avontuur_*.glb"))):
        naam = os.path.basename(pad)[9:-4]
        j, d = lees(pad)
        if j["asset"].get("extras", {}).get("maat") or naam in HEEL or naam.startswith(("naald", "stootblok")):
            continue
        if naam in ("plank", "kussens"):      # tussen schip en steiger: even dik, maar op hun nieuwe plek
            for m in j["meshes"]:
                for q in m["primitives"]:
                    p, nr = rij(j, d, q["attributes"]["POSITION"]).astype(float), stukken(rij(j, d, q["attributes"]["POSITION"]), rij(j, d, q["indices"]).reshape(-1, 3))
                    for i in np.unique(nr):
                        hart = p[nr == i, 0].mean() if naam == "kussens" else -6.335
                        p[nr == i, 0] -= hart * (1 - KX)
                    p[:, 2] -= OPZIJ
                    zet(j, d, q["attributes"]["POSITION"], p)
        else:
            if naam == "romp":
                blokken(j, d)
            krimp(j, d, naam == "romp")
        j["asset"].setdefault("extras", {})["maat"] = [LANG, BREED]
        schrijf(pad, j, d)


def getallen():
    """motorboten.json: een regel per boot, en alleen die van de Avontuur verandert."""
    pad = os.path.join(BRON, "motorboten.json")
    with open(pad, encoding="utf-8") as f:
        regels = f.read().strip()[1:-1].split(",\n")
    nr = next(i for i, r in enumerate(regels) if r.startswith('"avontuur":'))
    a = json.loads(regels[nr].split(":", 1)[1])
    if "in_godot" in a:
        return
    a["in_godot"] = dict(copy.deepcopy({k: a[k] for k in ("vorm", "lijnen")}), kx=KX, kz=KZ)
    v = a["vorm"]
    for k in ("len", "lwl", "lcb_x", "x_clr", "rudder_x", "a_lat_uw", "wind_a_lat_up", "wind_a_lat_dn", "wind_x_ce_up", "wind_x_ce_dn", "my"):
        v[k] *= KX
    for k in ("bwl", "wind_a_front_up", "wind_a_front_dn"):
        v[k] *= KZ
    v["myr"] *= KX ** 2                   # hefboom erbij, en bij jz nog een keer
    v["jz"] *= KX ** 3
    v["vol_uw"] *= KX * KZ
    diep = 2 * v["draft_body"]
    v["wet_s"] *= KX * (v["bwl"] + diep) / (v["bwl"] / KZ + diep)
    v["hull_pts"] = [[x * KX, z * KZ] for x, z in v["hull_pts"]]
    v["strips"] = [[x * KX, dx * KX, a1, a2] for x, dx, a1, a2 in v["strips"]]
    v["wind_strips"] = [[x * KX, a1 * KX, a2 * KX] for x, a1, a2 in v["wind_strips"]]
    for l in a["lijnen"]:
        for k in ("bolder", "uit"):
            l[k] = [l[k][0] * KX, l[k][1], l[k][2] * KZ]
        l["wal"][2] -= OPZIJ              # het schip ligt dichter bij de steiger
    r = a["romp"]
    r.update(x0=r["x0"] * KX, w=r["w"] * KX, breedte=r["breedte"] * KZ)
    regels[nr] = '"avontuur": ' + json.dumps(a, separators=(",", ":"))
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write("{" + ",\n".join(regels) + "}\n")


def beeld():
    pad = os.path.join(BRON, "motorboot_beeld.json")
    with open(pad, encoding="utf-8") as f:
        alles = json.load(f)
    b = next(b for b in alles["boten"] if b["sleutel"] == "avontuur")
    if any(d["deel"].startswith("stootblok") for d in b["delen"]):
        return
    for d in b["delen"]:
        p = np.array(d["plek"], float)
        op_kast = d["deel"].startswith("naald")
        d["plek"] = (p * KZ + VOET * [KX - KZ, 1 - KZ, 0] if op_kast else p * [KX, 1, KZ]).tolist()
        for s in d.get("schuif", []):
            s["langs"] = (np.array(s["langs"]) * [KX, 1, KZ]).tolist()
    for naam, kant in (("bb", -1.0), ("sb", 1.0)):
        b["delen"].append({"deel": "stootblok_" + naam, "ouder": "romp", "plek": [0, 0, 0], "draai": [],
                           "schuif": [{"langs": [0.0, OP, 0.0], "wat": "blok_op"}, {"langs": [0.0, 0.0, -IN * kant], "wat": "blok_in"}]})
    b["oog"][0] *= KX
    straal = b["vorm"][2] * KZ
    eind = LANG / 2 - straal
    b["vorm"] = [-eind, eind, straal]
    x, z, koers = b["ligplaats"]          # stuurboord tegen de steiger; koers rechtsom vanaf het noorden
    b["ligplaats"] = [x + np.cos(koers) * OPZIJ, z + np.sin(koers) * OPZIJ, koers]
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(alles, f, indent="\t", ensure_ascii=False)
        f.write("\n")


def in_de_haven():
    """Zijn vaste vorm bij de botsvormen van scene.json. Het spel haalt die weg zodra hij zelf vaart, en zoekt hem op plek en breedte."""
    with open(os.path.join(BRON, "motorboot_beeld.json"), encoding="utf-8") as f:
        b = next(b for b in json.load(f)["boten"] if b["sleutel"] == "avontuur")
    x, z, koers = b["ligplaats"]
    achter, voor, straal = b["vorm"]
    langs = np.array([np.sin(koers), -np.cos(koers)])
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    rij = json.loads(tekst)["obstakels"]
    nu = [o for o in rij if abs(o[4] - 2.3) < 0.01 and np.hypot((o[0] + o[2]) / 2 - x, (o[1] + o[3]) / 2 - z) < 1.0]
    if not nu:
        return
    a, e = np.array([x, z]) + langs * voor, np.array([x, z]) + langs * achter
    if np.hypot(*(a - nu[0][:2])) > np.hypot(*(e - nu[0][:2])):
        a, e = e, a
    oud = json.dumps(nu[0], separators=(",", ":"))
    assert len(nu) == 1 and tekst.count(oud) == 1, oud
    nieuw = json.dumps([round(float(v), 3) for v in (*a, *e, straal)] + nu[0][5:], separators=(",", ":"))
    with open(pad, "w", encoding="utf-8", newline="") as f:
        f.write(tekst.replace(oud, nieuw))


if __name__ == "__main__":
    modellen()
    getallen()
    beeld()
    in_de_haven()
    meld(["avontuur_stootblok_" + naam for naam in ("bb", "sb")])      # anders komen ze niet in Unreal
