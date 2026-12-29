"""Meet het vaargedrag-deel van het model van de Avontuur: gewicht, onderwaterschip, roer, windvang en omtrek. Zet het in motorboten.json (avontuur, vorm).

    python3 unreal/gereedschap/avontuur/onderwater.py
Draai dit na maak_avontuur.py. Zelfde sommen als scripts/physics/avontuur_vorm.gd, maar op het model naar Victors 3D-scan. "in_godot" blijft zoals het was.
"""
import json
import os

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
RHO = 1000.0
DX, DY = 0.1, 0.03
# wat zakt als de stuurhut omlaag gaat, en wat geen wind vangt
HUT = ("dak", "voorraam", "achterraam", "zijwand", "bovendeur")
GEEN_WIND = ("schroef", "wiel", "handel", "naald", "man", "plank", "kussens", "want", "touw")
BREED = 3.89                     # m, uit de meetbrief: zo breed botst hij, de rubberen lijsten geven mee


def driehoeken(naam, erbij, schip="avontuur"):
    """Alle driehoeken van een model, in de assen van het schip."""
    pad = os.path.join(BRON, "%s_%s.glb" % (schip, naam))
    with open(pad if os.path.exists(pad) else os.path.join(BRON, "harderhaven", os.path.basename(pad)), "rb") as f:
        b = f.read()
    n = int.from_bytes(b[12:16], "little")
    kop, data = json.loads(b[20:20 + n]), b[28 + n:]

    def lees(nr):
        a = kop["accessors"][nr]
        w = kop["bufferViews"][a["bufferView"]]
        soort = {5126: "<f4", 5125: "<u4", 5123: "<u2", 5121: "u1"}[a["componentType"]]
        breed = 3 if a["type"] == "VEC3" else 1
        return np.frombuffer(data, soort, a["count"] * breed, w.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, breed)

    uit = []
    for m in kop["meshes"]:
        for p in m["primitives"]:
            v = lees(p["attributes"]["POSITION"]).astype(float) + erbij
            uit.append(v[lees(p["indices"])[:, 0]] if "indices" in p else v)
    return np.concatenate(uit).reshape(-1, 3, 3)


def punten(d, om=0.025):
    """Punten op de driehoeken, hooguit om m uit elkaar."""
    lang = np.linalg.norm(d - np.roll(d, 1, 1), axis=2).max(1)
    uit = [d.reshape(-1, 3)]
    for n in range(1, 9):
        n = 2 ** n
        s = d[(lang > om * n / 2) & (lang <= om * n)] if n < 256 else d[lang > om * n / 2]
        i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
        g = (i + j) <= n
        a, b = i[g] / n, j[g] / n
        for k in range(0, len(s), 200):
            t = s[k:k + 200]
            uit.append((t[:, None, 0] * (1 - a - b)[None, :, None] + t[:, None, 1] * a[None, :, None] + t[:, None, 2] * b[None, :, None]).reshape(-1, 3))
    return np.concatenate(uit)


def onderwater(p):
    p = p[(p[:, 1] < 0) & (p[:, 1] > -1.0)]
    x0, nx, ny = -12.0, 240, 34
    z = np.zeros((nx, ny))                                   # halve breedte per vak, y van onder naar boven
    np.maximum.at(z, (np.clip(((p[:, 0] - x0) / DX).astype(int), 0, nx - 1), np.clip(((p[:, 1] + ny * DY) / DY).astype(int), 0, ny - 1)), np.abs(p[:, 2]))
    x = x0 + (np.arange(nx) + 0.5) * DX
    y = (np.arange(ny) + 0.5 - ny) * DY
    onder = float(p[:, 1].min())
    hoog = np.clip(y + DY / 2 - onder, 0, DY)                # de onderste laag telt maar voor een deel
    romp = z > 0.20
    body, vin = (romp * hoog).sum(1), ((z > 1e-4) & ~romp) @ hoog
    vol = 2 * z * romp * hoog * DX
    dz = np.abs(np.diff(z, axis=1))
    vooraan = np.argmax(romp, 1)
    omtrek = np.array([2 * z[i, vooraan[i]] + 2 * np.hypot(DY, dz[i, vooraan[i]:]).sum() if romp[i].any() else 0.0 for i in range(nx)]) + 2 * vin
    tot = body + vin
    my = RHO * DX * (0.5 * np.pi * body ** 2 * 0.9 + np.pi * np.maximum(tot ** 2 - body ** 2, 0) * 0.65)
    vlak = np.where(z.max(1) > 0.35)[0]
    lwl, bwl, diep = (vlak[-1] - vlak[0] + 1) * DX, 2 * z.max(), float(body.max())
    v = {"lwl": lwl, "bwl": bwl, "draft_body": diep, "draft_max": -onder, "vol_uw": vol.sum(), "cb": vol.sum() / (lwl * bwl * diep), "lcb_x": (vol.sum(1) @ x) / vol.sum(),
         "wet_s": omtrek.sum() * DX, "a_lat_uw": tot.sum() * DX, "x_clr": (tot @ x) / tot.sum(), "my": my.sum(), "myr": my @ x, "jz": my @ x ** 2,
         "grootspant": float(vol.sum(1).max() / DX), "massa": RHO * vol.sum()}
    v["strips"] = [[float(x[i:i + 4].mean()), 4 * DX, float(body[i:i + 4].mean()), float(vin[i:i + 4].mean())] for i in range(0, nx, 4) if tot[i:i + 4].any()]
    return v


def roer(p):
    p = p[p[:, 1] < 0]
    m = np.zeros((60, 40), bool)
    m[((p[:, 0] + 13.0) / 0.04).astype(int), (-p[:, 1] / 0.04).astype(int)] = True
    a = m.sum() * 0.04 ** 2
    ar = -p[:, 1].min() / (a / -p[:, 1].min())
    return {"rudder_a": a, "rudder_x": -13.0 + 0.04 * (np.where(m)[0].mean() + 0.5), "rudder_ar": ar, "rudder_lift": 6.13 * ar / (ar + 2.25)}


def wind(delen):
    zij, voor = np.zeros((2, 72, 60), bool), np.zeros((2, 50, 60), bool)
    for naam, p in delen.items():
        p = p[(p[:, 1] > 0) & (p[:, 1] < 6)]
        laag = 1 if naam.startswith(HUT) else 0
        zij[laag, ((p[:, 0] + 12.6) / 0.35).astype(int), (p[:, 1] / 0.1).astype(int)] = True
        voor[laag, ((p[:, 2] + 2.5) / 0.1).astype(int), (p[:, 1] / 0.1).astype(int)] = True
    op, neer = (zij[0] | zij[1]).sum(1) * 0.035, zij[0].sum(1) * 0.035
    x = -12.6 + 0.35 * (np.arange(72) + 0.5)
    v = {"wind_a_lat_up": op.sum(), "wind_x_ce_up": op @ x / op.sum(), "wind_a_lat_dn": neer.sum(), "wind_x_ce_dn": neer @ x / neer.sum(),
         "wind_a_front_up": (voor[0] | voor[1]).sum() * 0.01, "wind_a_front_dn": voor[0].sum() * 0.01}
    v["wind_strips"] = [[float(x[i:i + 2].mean()), float(op[i:i + 2].sum()), float(neer[i:i + 2].sum())] for i in range(0, 72, 2) if op[i:i + 2].any()]
    return v


def omtrek(p):
    """Twee aan twee (stuurboord, bakboord) langs de rand, van de kont naar de kop."""
    p = p[(p[:, 1] > -0.2) & (p[:, 1] < 1.85)]
    lo, hi = float(p[:, 0].min()), float(p[:, 0].max())
    uit = []
    for x in np.r_[lo, lo + 0.12, lo + 0.4, np.linspace(lo + 0.9, hi - 0.9, 11), hi - 0.4, hi - 0.12, hi]:
        b = float(np.clip(np.abs(p[np.abs(p[:, 0] - x) < 0.06, 2]).max(), 0.05, BREED / 2))
        uit += [[float(x), b], [float(x), -b]]
    return {"hull_pts": uit, "len": hi - lo}


def main():
    with open(os.path.join(BRON, "motorboot_beeld.json"), encoding="utf-8") as f:
        delen = next(b for b in json.load(f)["boten"] if b["sleutel"] == "avontuur")["delen"]
    plek = {}
    for d in delen:
        plek[d["deel"]] = np.array(d["plek"], float) + plek.get(d["ouder"], 0.0)
    p = {n: punten(driehoeken(n, q)) for n, q in plek.items() if not n.startswith(GEEN_WIND)}
    s = driehoeken("schroef", np.zeros(3))
    vorm = {**onderwater(p["romp"]), **roer(p["roer"]), **wind(p), **omtrek(p["romp"]), "prop_d": 2 * float(np.hypot(s[..., 1], s[..., 2]).max())}
    vorm = {k: q if isinstance(q, list) else round(float(q), 5) for k, q in vorm.items()}
    pad = os.path.join(BRON, "motorboten.json")
    with open(pad, encoding="utf-8") as f:
        regels = f.read().strip()[1:-1].split(",\n")
    nr = next(i for i, r in enumerate(regels) if r.startswith('"avontuur":'))
    a = json.loads(regels[nr].split(":", 1)[1])
    for k, q in vorm.items():
        if not isinstance(q, list):
            print("%-16s %12.3f   was %s" % (k, q, a["vorm"].get(k)))
    a["vorm"] = json.loads(json.dumps(vorm), parse_float=lambda t: round(float(t), 5))
    regels[nr] = '"avontuur": ' + json.dumps(a, separators=(",", ":"))
    with open(pad, "w", encoding="utf-8", newline="\n") as f:
        f.write("{" + ",\n".join(regels) + "}\n")


if __name__ == "__main__":
    main()
