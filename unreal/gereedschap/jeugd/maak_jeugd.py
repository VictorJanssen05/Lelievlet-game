"""Het jeugdbestuursbootje in het spel zetten, vanaf Victors model (bron.glb, van twee foto's nagebouwd).

Maakt Bron/jeugd_*.glb, Bron/jeugd_rompbreedte.png en zet de boot in motorboten.json, motorboot_beeld.json en scene.json. Opnieuw draaien mag altijd.
Draai dit na export.gd, meet_motorboten.gd of thor.py, en daarna rompatlas.py:  python3 unreal/gereedschap/jeugd/maak_jeugd.py

In het model: +Z vooruit, +X bakboord, 0 is de waterlijn. In het spel: +X vooruit, +Z stuurboord, 0 is het zwaartepunt op de waterlijn.
Lengte en gewicht zijn van Victor (2026-12-29); de breedte volgt uit de verhouding van het model. De motor en de riemen houden hun eigen maat.
Verandert LENGTE, reken dan ook de plekken na in spel/riemen.cpp, zitjes.cpp, vlet_sleep.cpp en meerlijnen.cpp.
"""
import json
import os
import struct

import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
MODEL = (3.5, 1.5)                         # m, zo groot is bron.glb, geschat van de foto's
LENGTE = 3.2                               # m
BREEDTE = round(MODEL[1] * LENGTE / MODEL[0], 2)
LEEG = 200.0                               # kg met motor, tank en riemen, zonder mensen
WATER, G = 1000.0, 9.81
DEK = 3.4                                  # m2 dek, schotten en vloer die niet bij de huid horen
RAND = 15.0                                # kg, de buis en het stootrubber rondom
MOTOR, TANK, MAN = 20.0, 8.0, 75.0         # kg: een 5 pk tweetakt, tank met riemen, en de stuurman
MAN_PLEK = (-0.95, 0.0, 0.0)               # m in het model, waar de stuurman zit
PLAATS = (26.3, 2.75, 1.99676661990394)    # m langs en uit de kade (assen van motorboot_beeld.json), en koers: naast de Baldur
SCHAAL = np.array([LENGTE / MODEL[0], LENGTE / MODEL[0], BREEDTE / MODEL[1]])
OP = 1.15                                  # rad, zo ver kantelt de motor uit het water (uit het model)
# deel in het spel: de delen van het model, en het punt waar het om draait
DELEN = {
    "romp": (("romp", "binnen", "rand", "strook", "beslag", "naam_bb", "naam_sb", "motor_beugel"), None),
    "motor": (("motor_helmstok", "motor_kap", "motor_letters_bb", "motor_letters_sb", "motor_staart"), "motor_stuur"),
    "schroef": (("motor_schroef_blad",), "motor_schroef"),
    "riem_bb": (("riem_bb_hout",), "riem_bb"),
    "riem_sb": (("riem_sb_hout",), "riem_sb"),
}


def naar_spel(p):
    return np.stack([p[..., 2], p[..., 1], -p[..., 0]], -1)


def lees():
    """Per deel van het model: [(materiaal, punten, normalen, hoeken)] in de assen van het spel maar nog met de 0 van het model; en waar elk knooppunt staat."""
    with open(os.path.join(HIER, "bron.glb"), "rb") as f:
        ruw = f.read()
    n = struct.unpack("<I", ruw[12:16])[0]
    j, bak = json.loads(ruw[20:20 + n]), ruw[28 + n:]

    def getallen(nr):
        a = j["accessors"][nr]
        v = j["bufferViews"][a["bufferView"]]
        soort, breed = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]], {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        return np.frombuffer(bak, soort, a["count"] * breed, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, breed)

    vast, plek = {}, {}

    def loop(nr, bij):
        k = j["nodes"][nr]
        if "matrix" in k or k.get("scale", [1, 1, 1]) != [1, 1, 1] or np.abs(np.array(k.get("rotation", [0, 0, 0, 1])) - (0, 0, 0, 1)).max() > 1e-6:
            raise SystemExit("bron.glb: %s is gedraaid of geschaald, dat kan maak_jeugd.py niet lezen" % k["name"])
        bij = bij + np.array(k.get("translation", [0, 0, 0]), float)
        plek[k["name"]] = naar_spel(bij)
        if "mesh" in k:
            vast[k["name"]] = [(j["materials"][p["material"]], naar_spel(getallen(p["attributes"]["POSITION"]).astype(float) + bij), naar_spel(getallen(p["attributes"]["NORMAL"]).astype(float)),
                                getallen(p["indices"]).ravel().astype(int)) for p in j["meshes"][k["mesh"]]["primitives"]]
        for c in k.get("children", []):
            loop(c, bij)
    for w in j["scenes"][j.get("scene", 0)]["nodes"]:
        loop(w, np.zeros(3))
    return vast, plek


def schrijf_glb(naam, vakken):
    """vakken: materiaal, punten, normalen en hoeken; een vak per materiaal."""
    bak, kijk, tel, stof, stukken = bytearray(), [], [], [], []

    def erbij(r, soort, doel, **meer):
        kijk.append({"buffer": 0, "byteOffset": len(bak), "byteLength": r.nbytes, "target": doel})
        bak.extend(r.tobytes())
        tel.append({"bufferView": len(kijk) - 1, "componentType": 5126 if r.dtype == np.float32 else 5125, "count": len(r), "type": soort, **meer})
        return len(tel) - 1
    per = {}
    for m, p, n, i in vakken:
        per.setdefault(m["name"], (m, []))[1].append((p, n, i))
    for m, lijst in per.values():
        begin = np.cumsum([0] + [len(q[0]) for q in lijst])
        p, n = (np.concatenate([q[k] for q in lijst]).astype("<f4") for k in (0, 1))
        i = np.concatenate([q[2] + b for q, b in zip(lijst, begin)]).astype("<u4")
        stof.append(m)
        stukken.append({"attributes": {"POSITION": erbij(p, "VEC3", 34962, min=p.min(0).tolist(), max=p.max(0).tolist()), "NORMAL": erbij(n, "VEC3", 34962)},
                        "indices": erbij(i.reshape(-1, 1), "SCALAR", 34963), "material": len(stof) - 1, "mode": 4})
    j = {"asset": {"generator": "maak_jeugd.py", "version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": naam}],
         "meshes": [{"name": naam, "primitives": stukken}], "materials": stof, "buffers": [{"byteLength": len(bak)}], "bufferViews": kijk, "accessors": tel}
    k = json.dumps(j, separators=(",", ":")).encode()
    k += b" " * (-len(k) % 4)
    with open(os.path.join(BRON, naam + ".glb"), "wb") as f:
        f.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(k) + len(bak), len(k), 0x4E4F534A) + k + struct.pack("<II", len(bak), 0x004E4942) + bak)


def fijn(t, maat):
    """Driehoeken delen tot geen zijde langer is dan maat."""
    while True:
        r = np.linalg.norm(t - np.roll(t, -1, 1), axis=2)
        k, g = r.argmax(1), r.max(1) > maat
        if not g.any():
            return t
        i = np.arange(len(t))[g]
        a, b, c = (t[i, (k[g] + n) % 3] for n in range(3))
        q = (a + b) / 2
        t = np.concatenate([t[~g], np.stack([a, q, c], 1), np.stack([q, b, c], 1)])


def panelen(huid):
    """De huid in ongeveer 150 vlakken met hun oppervlak als vector naar buiten, zoals schrijf() in tools/build_bijboten.py."""
    t = fijn(huid, 0.04)
    v, c = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) / 2, t.mean(1)
    a = np.linalg.norm(v, axis=1)
    c, v, a = (q[a > 1e-9] for q in (c, v, a))
    onder = c[:, 1].min()
    bodem = v[:, 1] < -0.72 * a
    achter = (v[:, 0] < -0.5 * a) & ~bodem
    rij = np.where(achter, 9, np.where(bodem, (np.abs(c[:, 2]) > 0.30).astype(int), 2 + np.clip((c[:, 1] - onder - 0.10) // 0.12, 0, 3).astype(int)))
    uit, vak = [], np.stack([np.floor(c[:, 0] / 0.31).astype(int), rij, (c[:, 2] > 0).astype(int)], 1)
    for s in np.unique(vak, axis=0):
        q = (vak == s).all(1)
        o = a[q].sum()
        if o > 0.0015:
            uit.append([*(c[q] * a[q, None]).sum(0) / o, *v[q].sum(0)])
    return np.array(uit)


def drijft(p, kg, x0):
    """Waterlijn (m, in het model) en hoe ver de boeg omhoog wijst (rad) als hij stil ligt."""
    y, hoek = 0.0, 0.0
    for _ in range(6000):
        d = np.maximum(y - (p[:, 1] + (p[:, 0] - x0) * np.tan(hoek)), 0)
        f = WATER * d * -p[:, 4]
        y -= (f.sum() - kg) * 0.00008
        hoek += (f * (p[:, 0] - x0)).sum() * 0.0002
    return y, hoek


def rompbreedte(huid, maat):
    """Hetzelfde plaatje als rompmeten.py: per vakje van 4 cm hoe ver de huid van het midden is."""
    t, cel = fijn(huid, 0.02), 0.04
    p = np.concatenate([t.reshape(-1, 3), t.mean(1)])
    nx, ny = (int(round(maat[k] / cel)) for k in ("w", "h"))
    x, y = ((p[:, 0] - maat["x0"]) / cel).astype(int), ((p[:, 1] - maat["y0"]) / cel).astype(int)
    goed = (p[:, 0] >= maat["x0"]) & (p[:, 1] >= maat["y0"]) & (x < nx) & (y < ny)
    uit = np.zeros((nx, ny))
    np.maximum.at(uit, (x[goed], y[goed]), np.abs(p[goed, 2]))
    Image.fromarray(np.round(np.clip(uit.T / maat["breedte"], 0, 1) * 255).astype("u1")).save(os.path.join(BRON, "jeugd_rompbreedte.png"))


def rond(v):
    return [round(float(q), 6) for q in v]


def main():
    vast, plek = lees()
    for naam in DELEN["romp"][0]:      # alleen de romp krijgt de echte lengte en breedte
        if naam != "motor_beugel":
            vast[naam] = [(m, p * SCHAAL, n, i) for m, p, n, i in vast[naam]]
    for naam in ("motor", "motor_stuur", "motor_schroef", "riem_bb", "riem_sb", "punt_sleep"):
        plek[naam + "_model"] = plek[naam]
    # Unreal tekent alleen de voorkant van een vlak, en in het model wijzen de dekken omlaag: het binnenwerk krijgt twee kanten
    vast["binnen"] += [(m, p, -n, i.reshape(-1, 3)[:, ::-1].ravel()) for m, p, n, i in vast["binnen"]]
    spiegel = np.array([(MODEL[0] - LENGTE) / 2, plek["motor"][1] * (SCHAAL[1] - 1), 0])      # de motor schuift met de spiegel mee
    for naam in ("motor", "motor_stuur", "motor_schroef"):
        plek[naam] = plek[naam] + spiegel
    plek["riem_bb"], plek["riem_sb"], plek["punt_sleep"] = (plek[k] * SCHAAL for k in ("riem_bb", "riem_sb", "punt_sleep"))

    huid = np.concatenate([p[i].reshape(-1, 3, 3) for m, p, n, i in vast["romp"]])
    opp = np.linalg.norm(np.cross(huid[:, 1] - huid[:, 0], huid[:, 2] - huid[:, 0]), axis=1) / 2
    schaal = SCHAAL[0] * SCHAAL[2]
    staal = (LEEG - MOTOR - TANK - RAND * SCHAAL[0]) / (opp.sum() + DEK * schaal)      # kg per m2
    gewicht = [(opp.sum() * staal, (huid.mean(1)[:, 0] * opp).sum() / opp.sum()), (DEK * schaal * staal, 0.0), (RAND * SCHAAL[0], 0.0),
               (MOTOR, plek["motor_stuur"][0]), (TANK, -0.3), (MAN, MAN_PLEK[0] * SCHAAL[0])]
    kg = sum(g for g, _ in gewicht)
    x0 = sum(g * x for g, x in gewicht) / kg
    p = panelen(huid)
    wl, stil = drijft(p, kg, x0)
    print("plaat van %.1f mm;" % (staal / 7.85), "leeg %.0f kg, met stuurman %.0f kg; zwaartepunt x %.2f; waterlijn %+.0f mm van die in het model; boeg %.1f graden omhoog; %d panelen" % (kg - MAN, kg, x0, wl * 1000, np.degrees(stil), len(p)))
    nul = np.array([x0, wl, 0.0])
    lang, begin = np.ptp(huid[..., 0]), huid[..., 0].min() - x0

    for deel, (namen, om) in DELEN.items():
        midden = plek[om + "_model"] if om else nul
        extra = spiegel if deel == "romp" else 0.0
        schrijf_glb("jeugd_" + deel, [(m, q - midden + (extra if naam == "motor_beugel" else 0.0), n, i) for naam in namen for m, q, n, i in vast[naam]])

    maat = dict(x0=round(float(begin) - 0.06, 3), y0=round(float(huid[..., 1].min() - wl) - 0.04, 3), w=round(float(np.ceil((lang + 0.12) / 0.08)) * 0.08, 3), h=0.80, breedte=1.0)
    rompbreedte(huid - nul, maat)
    # de motor: om de beugel kantelen, dan sturen, en de schroef daaraan. Hij draait om zijn stuuras, dus bij het kantelen schuift hij een stukje mee
    spil, stuur, schroef = plek["motor"] - nul, plek["motor_stuur"] - plek["motor"], plek["motor_schroef"] - plek["motor_stuur"]
    c, s = np.cos(-OP), np.sin(-OP)
    gekanteld = np.array([c * stuur[0] - s * stuur[1], s * stuur[0] + c * stuur[1], stuur[2]])
    pan = [rond([*(q[:3] - nul), *q[3:6]]) for q in p]
    boot = dict(massa_kg=round(kg, 1), lang=round(float(lang), 3), breed=BREEDTE, x0=round(float(begin), 4), stil=round(float(stil), 5), panelen=pan, romp=maat,
                traagheid=[round(kg * (0.29 * BREEDTE)**2, 1), round(kg * (0.25 * LENGTE)**2, 1), round(kg * (0.24 * LENGTE)**2, 1)],
                schroef=rond(spil + stuur + schroef), spil=rond(spil), op=OP, vermogen=3730.0, statisch=390.0, schroef_eta=0.50, golf_lang=round(LENGTE * 0.93, 2), golf_deel=1.0,
                c_grip=0.1, c_schuin=8.0, c_wrijf=0.0036, c_zij=1.0, c_zuig=0.5, kantel_vrij=-0.05, lucht=0.6, poot=0.03, staart=0.003, rem_los=0.0, uitloop=0.0, lang_demp=0.0, vin=[], vinnen=False,
                dol=rond(plek["riem_sb"] - nul), roeier=rond(np.array([-0.85 * SCHAAL[0], 0.285 * SCHAAL[1], 0.0]) - nul), man=rond(np.array([MAN_PLEK[0] * SCHAAL[0], 0.285 * SCHAAL[1] + 0.315, 0.0]) - nul),
                sleep=dict(beting=rond(np.array([-1.66 * SCHAAL[0], 0.46 * SCHAAL[1], 0.0]) - nul), hek_x=round(float(spil[0]) - 0.35, 3), ea=20000.0, slip=350.0, hoogstens=2))
    zet_regel("motorboten.json", "jeugd", boot)

    def draai(as_, maal, wat):
        return {"as": as_, "maal": maal, "wat": wat}
    y, z = [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]
    delen = [dict(deel="romp", ouder="", plek=[0, 0, 0], draai=[]),
             dict(deel="motor", ouder="romp", plek=rond(spil + stuur), draai=[draai(z, -OP, "trim"), draai(y, 1.0, "roer")], schuif=[dict(langs=rond(gekanteld - stuur), wat="trim")]),
             dict(deel="schroef", ouder="motor", plek=rond(schroef), draai=[draai([1.0, 0.0, 0.0], 1.0, "schroef")])]
    # de riemen: in hun dol, of naast elkaar aan stuurboord op het achterdek en het voordek
    for kant, naam in ((-1.0, "riem_bb"), (1.0, "riem_sb")):
        dol = plek[naam] - nul
        ligt = np.array([-0.62, 0.34, 0.585 if kant > 0 else 0.485]) * SCHAAL - np.array([x0, wl, 0.0])
        delen.append(dict(deel=naam, ouder="romp", plek=rond(dol), schuif=[dict(langs=rond(ligt - dol), wat="riem_weg")],
                          draai=[draai(y, kant * np.pi / 2, "riem_weg"), draai(y, kant * 1.0, "riem_hoek"), draai([1.0, 0.0, 0.0], kant * 1.0, naam)]))
    delen.append(dict(deel="man", ouder="romp", plek=[0, 0, 0], draai=[draai([1.0, 0.0, 0.0], 1.6, "hang")]))
    pad = os.path.join(BRON, "motorboot_beeld.json")
    with open(pad, encoding="utf-8") as f:
        beeld = json.load(f)
    plaats = np.array(beeld["nul"]) + PLAATS[0] * np.array(beeld["langs"]) + PLAATS[1] * np.array(beeld["uit"])
    half = BREEDTE / 2
    beeld["boten"] = [b for b in beeld["boten"] if b["sleutel"] != "jeugd"]
    beeld["boten"].append(dict(delen=delen, kijk=7.0, ligplaats=[*rond(plaats), PLAATS[2]], naam="Jeugdbestuur", oog=rond(np.array([MAN_PLEK[0] * SCHAAL[0], 0.285 * SCHAAL[1] + 0.765, -0.29]) - nul), sleutel="jeugd",
                               vorm=[round(float(begin + half), 4), round(float(begin + lang - 0.45), 4), half]))
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        json.dump(beeld, f, indent="\t", ensure_ascii=False)
        f.write("\n")
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8") as f:
        tekst = f.read()
    for deel in DELEN:
        if '"jeugd_%s":' % deel not in tekst:
            tekst = tekst.replace('{"bestanden":{', '{"bestanden":{"jeugd_%s":["jeugd_%s"],' % (deel, deel), 1)
    json.loads(tekst)
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write(tekst)


def zet_regel(bestand, sleutel, waarde):
    """Een boot per regel, zoals het bestand al was; deze komt achteraan."""
    pad = os.path.join(BRON, bestand)
    with open(pad, encoding="utf-8") as f:
        regels = f.read().strip()[1:-1].split("\n")
    regels = [r.rstrip().rstrip(",") for r in regels if not r.startswith('"%s":' % sleutel)]
    tekst = "{" + ",\n".join(regels + ['"%s": %s' % (sleutel, json.dumps(waarde, separators=(",", ":")))]) + "}\n"
    json.loads(tekst)
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write(tekst)


main()
