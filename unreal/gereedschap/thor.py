"""De Thor na een export uit Godot: de stootrand wordt een echt touw van drie strengen, en de plaatjes van de antislipverf.

    python3 unreal/gereedschap/thor.py
Draai dit na gereedschap/export.gd. Nog een keer draaien kan geen kwaad. In thor_romp.glb komt het vak thor_touw (uv 0: meters langs de
streng en een keer rond, uv 1: hoe diep in de groef), en de motorkist een eigen vak. Bron/boot/antislip_*.jpg is een tegel van 50 cm; Bron/thor_dek.png is de afstand
tot de rand van het dek (0 tot 255 mm), uit data/thor.bin. De verf zelf staat in Python/plas/thorverf.py.
"""
import json
import os
import struct

import numpy as np
from PIL import Image

from vlaggen import erbij, lees, rij, schrijf
from zeildoek import BRON

VAK = "thor_touw"
ONDER, GRIJS = "mat_57", "thor_kist"      # het onderwaterschip, en wat daarvan in de kuip staat
STRENG, HART = 0.46, 0.54      # dikte van een streng en hoe ver hij uit het hart ligt, als deel van de straal van het touw
SLAG = 3.3                     # lengte van een slag, in keren de dikte van het touw
STAP, HOEKEN = 0.03, 12        # m langs het touw, en punten rond een streng
TEGEL, BREED = 0.5, 1024       # m en beeldpunten van de antislipverf


def stukken(p, f):
    """Voor elke driehoek het nummer van het losse stuk waar hij bij hoort; punten op dezelfde plek horen aan elkaar."""
    k, nr = np.unique(p.round(4), axis=0, return_inverse=True)
    g, lab = nr.ravel()[f], np.arange(len(k))
    while True:
        nieuw = lab.copy()
        laagst = lab[g].min(1)
        for h in range(3):
            np.minimum.at(nieuw, g[:, h], laagst)
        nieuw = nieuw[nieuw]
        if (nieuw == lab).all():
            return lab[g[:, 0]]
        lab = nieuw


def omtrek(q):
    """De bolle omtrek van punten (x, z), als gesloten rij."""
    q = np.unique(q.round(4), axis=0)

    def draai(a, b):
        return a[0] * b[1] - a[1] * b[0]

    def helft(r):
        uit = []
        for v in r:
            while len(uit) > 1 and draai(uit[-1] - uit[-2], v - uit[-1]) <= 0:
                uit.pop()
            uit.append(v)
        return uit[:-1]
    return np.array(helft(q) + helft(q[::-1]))


def baan(p):
    """Het hart van het touw, van het hek aan bakboord om de boeg naar het hek aan stuurboord, en zijn straal."""
    midden = np.arange(-3.2, 3.95, 0.1)
    hoogte = np.array([[p[np.abs(p[:, 0] - x) < 0.08][:, 1].min(), p[np.abs(p[:, 0] - x) < 0.08][:, 1].max()] for x in midden])
    straal = float(np.median(hoogte[:, 1] - hoogte[:, 0])) / 2
    o = omtrek(p[:, [0, 2]])
    begin = max(range(len(o)), key=lambda i: np.hypot(*(o[i] - o[i - 1])))      # de langste zijde ligt dwars over het hek: daar is geen touw
    o = np.roll(o, -begin, 0)
    o = o if o[0, 1] < 0 else o[::-1]
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(o, axis=0).T))])
    t = np.linspace(0, s[-1], int(s[-1] / 0.01))
    lijn = np.stack([np.interp(t, s, o[:, k]) for k in (0, 1)], 1)
    kern = np.exp(-0.5 * (np.arange(-24, 25) / 8.0) ** 2)      # een touw maakt geen scherpe hoek om de steven
    ruim = np.vstack([2 * lijn[0] - lijn[24:0:-1], lijn, 2 * lijn[-1] - lijn[-2:-26:-1]])
    lijn = np.stack([np.convolve(ruim[:, k], kern / kern.sum(), "valid") for k in (0, 1)], 1)
    r = np.gradient(lijn, axis=0)
    r /= np.hypot(*r.T)[:, None]
    binnen = np.stack([-r[:, 1], r[:, 0]], 1)
    if (binnen[len(r) // 4] @ (np.array([0.5, 0.0]) - lijn[len(r) // 4])) < 0:
        binnen = -binnen
    lijn = lijn + binnen * straal * 0.93
    y = np.interp(lijn[:, 0], midden, hoogte.mean(1))
    return np.stack([lijn[:, 0], y, lijn[:, 1]], 1), straal


def buis(hart, straal, rond, uv_v=1.0, hoeken=HOEKEN):
    """Een buis langs de punten van hart; rond(i) geeft de dikte per punt. Geeft punten, normalen, uv en driehoeken; de uiteinden zijn dicht."""
    r = np.gradient(hart, axis=0)
    r /= np.linalg.norm(r, axis=1)[:, None]
    op = np.cross(r, np.cross([0.0, 1.0, 0.0], r))
    op /= np.linalg.norm(op, axis=1)[:, None]
    zij = np.cross(r, op)
    h = np.linspace(0, 2 * np.pi, hoeken + 1)
    n = np.cos(h)[None, :, None] * op[:, None] + np.sin(h)[None, :, None] * zij[:, None]
    p = hart[:, None] + n * (straal * rond)[:, None, None]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(hart, axis=0), axis=1))])
    uv = np.stack(np.broadcast_arrays(s[:, None], (h / (2 * np.pi) * uv_v)[None]), -1)
    a = (np.arange(len(hart) - 1)[:, None] * (hoeken + 1) + np.arange(hoeken)).ravel()
    b = a + hoeken + 1
    f = np.vstack([np.stack([a, b, a + 1], 1), np.stack([a + 1, b, b + 1], 1)])
    p, n, uv = (q.reshape(-1, q.shape[-1]) for q in (p, n, uv))
    v = np.cross(p[f[:, 1]] - p[f[:, 0]], p[f[:, 2]] - p[f[:, 0]])
    if (v * n[f[:, 0]]).sum() < 0:
        f = f[:, [0, 2, 1]]
    return p, n, uv, f


def touw(hart, straal):
    """Drie strengen om elkaar, met aan elk eind een takeling. Geeft punten, normalen, uv, uv 1 en driehoeken."""
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(hart, axis=0), axis=1))])
    t = np.linspace(0, s[-1], int(s[-1] / STAP))
    hart = np.stack([np.interp(t, s, hart[:, k]) for k in range(3)], 1)
    r = np.gradient(hart, axis=0)
    r /= np.linalg.norm(r, axis=1)[:, None]
    op = np.cross(r, np.cross([0.0, 1.0, 0.0], r))
    op /= np.linalg.norm(op, axis=1)[:, None]
    zij = np.cross(r, op)
    eind = np.minimum(t, t[-1] - t)
    dun = 0.80 + 0.20 * np.clip((eind - 0.10) / 0.10, 0, 1)      # onder de takeling zit het touw strakker
    delen = []
    for k in range(3):
        h = 2 * np.pi * (t / (SLAG * 2 * straal) + k / 3)
        lijn = hart + (np.cos(h)[:, None] * op + np.sin(h)[:, None] * zij) * (HART * straal * dun)[:, None]
        p, n, uv, f = buis(lijn, STRENG * straal, dun)
        as_ = np.repeat(hart, HOEKEN + 1, 0)
        ver = np.linalg.norm(p - as_, axis=1) / (straal * np.repeat(dun, HOEKEN + 1))
        uv[:, 1] += k      # elke streng zijn eigen vezels
        binnen = np.repeat(eind, HOEKEN + 1)
        houd = (ver[f].max(1) > 0.42) & (binnen[f].min(1) > 0.04)      # wat binnen in het touw of onder de takeling zit, ziet niemand
        delen.append((p, n, uv, np.stack([np.clip((ver - 0.45) / 0.55, 0, 1), np.zeros(len(p))], 1), f[houd]))
    for begin in (0.035, t[-1] - 0.095):      # de takelingen, en meteen het dichte eind
        x = -np.cos(np.linspace(0, np.pi, 25))
        q = begin + 0.03 + 0.065 * x
        lijn = np.stack([np.interp(q, t, hart[:, k]) for k in range(3)], 1)
        bol = np.sqrt(np.clip(1 - np.abs(x) ** 6, 0, 1))      # een kussentje: recht in het midden, rond aan de einden
        p, n, uv, f = buis(lijn, straal * 0.88, bol, 1.0, 20)
        langs = np.repeat(np.gradient(lijn, axis=0) / np.linalg.norm(np.gradient(lijn, axis=0), axis=1)[:, None], 21, 0)
        n = n * np.repeat(bol, 21)[:, None] / straal + langs * np.repeat(3 * np.sign(x) * np.abs(x) ** 5, 21)[:, None] / 0.065
        n /= np.linalg.norm(n, axis=1)[:, None]
        uv[:, 1] += 9      # 9 en hoger: garen van de takeling
        delen.append((p, n, uv, np.tile([[0.8, 0.0]], (len(p), 1)), f))
    los, uit = 0, [[], [], [], [], []]
    for d in delen:
        for lijst, a in zip(uit, d):
            lijst.append(a + los if a is d[4] else a)
        los += len(d[0])
    return [np.vstack(a) for a in uit]


def stootrand():
    pad = os.path.join(BRON, "thor_romp.glb")
    j, d = lees(pad)
    if any(m["name"] == VAK for m in j["materials"]):
        print("het touw zit er al")
        return
    mesh = j["meshes"][0]
    deel = next(p for p in mesh["primitives"] if j["materials"][p["material"]]["name"].startswith("doft_"))
    p, f = rij(j, d, deel["attributes"]["POSITION"]), rij(j, d, deel["indices"]).reshape(-1, 3)
    lab = stukken(p, f)
    groot = np.bincount(lab).argmax()
    rand = p[np.unique(f[lab == groot])]
    if np.ptp(rand[:, 0]) < 6.5:
        raise RuntimeError("de houten stootrand van de Thor niet gevonden")
    deel["indices"] = erbij(j, d, f[lab != groot].reshape(-1, 1), "SCALAR", 34963)
    hart, straal = baan(rand)
    p, n, uv, diep, f = touw(hart, straal)
    j["materials"].append(dict(name=VAK, pbrMetallicRoughness=dict(baseColorFactor=[0.19, 0.095, 0.040, 1.0], metallicFactor=0.0, roughnessFactor=0.9)))
    mesh["primitives"].append(dict(attributes=dict(POSITION=erbij(j, d, p, "VEC3", 34962), NORMAL=erbij(j, d, n, "VEC3", 34962), TEXCOORD_0=erbij(j, d, uv, "VEC2", 34962),
                                                   TEXCOORD_1=erbij(j, d, diep, "VEC2", 34962)), indices=erbij(j, d, f.reshape(-1, 1), "SCALAR", 34963), material=len(j["materials"]) - 1))
    schrijf(pad, j, d)
    print("touw: %.1f cm dik, %d driehoeken" % (straal * 200, len(f)))


def kuipgrijs():
    """De motorkist en de plint in de kuip delen hun vak met het onderwaterschip, en dat wordt zwart: geef ze een eigen vak."""
    pad = os.path.join(BRON, "thor_romp.glb")
    j, d = lees(pad)
    if any(m["name"] == GRIJS for m in j["materials"]):
        print("de motorkist heeft zijn eigen vak al")
        return
    mesh = j["meshes"][0]
    deel = next(p for p in mesh["primitives"] if j["materials"][p["material"]]["name"] == ONDER)
    p, f = rij(j, d, deel["attributes"]["POSITION"]), rij(j, d, deel["indices"]).reshape(-1, 3)
    lab = stukken(p, f)
    binnen = np.zeros(len(f), bool)
    for s in np.unique(lab):
        y = p[f[lab == s]][..., 1]
        if y.min() > 0.03 and y.max() > 0.06:
            binnen |= lab == s
    if not 0 < binnen.sum() < 200:
        raise RuntimeError("de motorkist van de Thor niet gevonden")
    deel["indices"] = erbij(j, d, f[~binnen].reshape(-1, 1), "SCALAR", 34963)
    j["materials"].append(dict(j["materials"][deel["material"]], name=GRIJS))
    mesh["primitives"].append(dict(attributes=dict(deel["attributes"]), indices=erbij(j, d, f[binnen].reshape(-1, 1), "SCALAR", 34963), material=len(j["materials"]) - 1))
    schrijf(pad, j, d)
    print("motorkist en plint: %d driehoeken" % binnen.sum())


def ruis(r, van, tot):
    """Ruis die op zichzelf aansluit, met golven van zoveel tot zoveel meter; gemiddeld 0, spreiding 1."""
    q = np.fft.fftfreq(BREED, TEGEL / BREED)
    f = np.hypot(q[:, None], q[None])
    a = np.fft.ifft2(np.fft.fft2(r.standard_normal((BREED, BREED))) * ((f > 1 / tot) & (f < 1 / van))).real
    return a / a.std()


def antislip():
    """Zandkorrels in de verf: met een roller aangebracht, dus in plukken."""
    r = np.random.default_rng(95)
    pluk = np.clip(0.62 + 0.30 * ruis(r, 0.018, 0.05), 0.10, 1.0)
    hoog = np.zeros((BREED, BREED))
    q = np.fft.fftfreq(BREED)
    for dik, n in ((1.5, 26000), (2.1, 15000), (3.0, 5000)):      # beeldpunten (halve mm), en hoeveel korrels
        x, y = r.integers(0, BREED, (2, n))
        raak = r.random(n) < pluk[y, x]
        punt = np.zeros((BREED, BREED))
        np.maximum.at(punt, (y[raak], x[raak]), r.uniform(0.6, 1.0, raak.sum()))
        vervaag = np.exp(-2 * (np.pi * dik) ** 2 * (q[:, None] ** 2 + q[None] ** 2)) * 2 * np.pi * dik ** 2
        hoog = np.maximum(hoog, np.fft.ifft2(np.fft.fft2(punt) * vervaag).real * dik / 2.1)
    hoog = np.tanh(hoog) + 0.10 * ruis(r, 0.006, 0.03)
    dx, dy = ((np.roll(hoog, -1, k) - np.roll(hoog, 1, k)) / 2 for k in (1, 0))
    n = np.dstack([-dx * 2.4, -dy * 2.4, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2)[..., None]
    masker = np.dstack([np.clip(hoog * 0.8 + 0.1, 0, 1), pluk, np.clip(0.5 + 0.2 * ruis(r, 0.05, 0.3), 0, 1)])      # korrel, pluk, vlek
    for naam, a in (("normaal", n * 0.5 + 0.5), ("ruw", masker)):
        Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(os.path.join(BRON, "boot", "antislip_%s.jpg" % naam), quality=90, subsampling=0)


def dekrand():
    with open(os.path.join(BRON, "..", "..", "..", "data", "thor.bin"), "rb") as f:
        b = f.read()
    n = struct.unpack("<I", b[:4])[0]
    k = json.loads(b[4:4 + n])["antislip"]
    o = 4 + n + k["off"]
    im = Image.fromarray(np.frombuffer(b[o:o + k["nx"] * k["nz"]], np.uint8).reshape(k["nz"], k["nx"]))
    im.resize((k["nx"] * 4, k["nz"] * 4), Image.BICUBIC).convert("RGB").save(os.path.join(BRON, "thor_dek.png"))
    print("dek: x0 %.3f, z0 %.3f, %.2f bij %.2f m" % (k["x0"] - k["cel"] / 2, k["z0"] - k["cel"] / 2, k["nx"] * k["cel"], k["nz"] * k["cel"]))


if __name__ == "__main__":
    stootrand()
    kuipgrijs()
    antislip()
    dekrand()
