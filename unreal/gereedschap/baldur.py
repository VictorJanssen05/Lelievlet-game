"""De Baldur na een export uit Godot: zonder kimplaten, met een bruine motorkap waar 25 achterop staat, en met een vlaggenstok.

    python3 unreal/gereedschap/baldur.py
Draai dit na gereedschap/export.gd. Nog een keer draaien kan geen kwaad. Victor vroeg dit op 2026-12-29. De vlag zelf hangt in
zeilkern/spel/vlaggen.cpp aan deze stok: verander je TOP of VOET, verander het daar dan ook.
"""
import os

import numpy as np

from thor import buis, stukken
from vlaggen import erbij, lees, rij, schrijf, zonder_vlag
from zeildoek import BRON

PLATEN, KAP = "antifouling_", "buitenboordmotor_20"
BRUIN, CIJFERS, STOK = "baldur_kap", "baldur_25", "baldur_stok"
VOET, TOP = np.array([-0.405, 0.98, 0.245]), np.array([-0.625, 2.00, 0.245])      # m in de boot: uit de paal van de beting aan stuurboord
HOOG, BREED, DIK, TUSSEN = 0.082, 0.052, 0.013, 0.026      # m: een cijfer, zijn streep en de ruimte ertussen
MIDDEN = 0.285      # m boven het draaipunt van de motor: het midden van de twee cijfers


def stof(naam, kleur, ruw):
    return dict(name=naam, pbrMetallicRoughness=dict(baseColorFactor=[*kleur, 1.0], metallicFactor=0.0, roughnessFactor=ruw))


def deel(j, d, p, n, f, uv=None):
    """Een nieuw stuk met de laatste stof."""
    uv = p[:, [2, 1]] if uv is None else uv
    j["meshes"][0]["primitives"].append(dict(
        attributes=dict(POSITION=erbij(j, d, p, "VEC3", 34962), NORMAL=erbij(j, d, n, "VEC3", 34962), TEXCOORD_0=erbij(j, d, uv, "VEC2", 34962)),
        indices=erbij(j, d, f.reshape(-1, 1), "SCALAR", 34963), material=len(j["materials"]) - 1))


def boog(mx, my, rx, ry, van, tot, n=26):
    h = np.radians(np.linspace(van, tot, n))
    return np.stack([mx + rx * np.cos(h), my + ry * np.sin(h)], 1)


def cijfer(wat):
    """Het hart van de streep, x naar rechts en y omhoog, in een vak van BREED bij HOOG om nul."""
    b, h = (BREED - DIK) / 2, (HOOG - DIK) / 2
    if wat == "2":
        r = b
        kop = boog(0, h - r, r, r, 170, -35)
        return [np.vstack([kop, [[-b, -h]], [[b, -h]]])]
    r = 0.56 * h
    buik = boog(0, -h + r, b, r, 128, -150)
    return [np.array([[b, h], [-b * 0.86, h]]), np.array([[-b * 0.86, h], buik[0]]), buik]


def streep(lijn):
    """Een streep van DIK breed langs een lijn: fijne vakjes, zodat hij de bolling van de kap kan volgen."""
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(lijn, axis=0).T))])
    t = np.unique(np.concatenate([np.linspace(0, s[-1], max(4, int(s[-1] / 0.004))), s]))
    q = np.stack([np.interp(t, s, lijn[:, k]) for k in (0, 1)], 1)
    r = np.gradient(q, axis=0)
    r /= np.hypot(*r.T)[:, None]
    q[0] -= r[0] * DIK / 2      # een hoek waar twee strepen samenkomen hoort dicht te zijn
    q[-1] += r[-1] * DIK / 2
    opzij = np.stack([-r[:, 1], r[:, 0]], 1) * DIK / 2
    p = np.stack([q + opzij * k for k in np.linspace(-1, 1, 5)], 1).reshape(-1, 2)
    a = (np.arange(len(q) - 1)[:, None] * 5 + np.arange(4)).ravel()
    return p, np.vstack([np.stack([a, a + 5, a + 1], 1), np.stack([a + 1, a + 5, a + 6], 1)])


def achterop(vlak, zy):
    """Van achteren tegen de kap geprikt: de achterste x en de normaal van de driehoek die daar zit. zy: (n, 2)."""
    n = np.cross(vlak[:, 1] - vlak[:, 0], vlak[:, 2] - vlak[:, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    x, uit = np.zeros(len(zy)), np.zeros((len(zy), 3))
    a, b, c = (vlak[:, k][:, [2, 1]] for k in range(3))
    vol = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
    vol = np.where(np.abs(vol) < 1e-12, np.inf, vol)
    for i, q in enumerate(zy):
        v = ((q[0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (q[1] - a[:, 1]) * (c[:, 0] - a[:, 0])) / vol
        w = ((b[:, 0] - a[:, 0]) * (q[1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (q[0] - a[:, 0])) / vol
        raak = np.flatnonzero((v >= -1e-6) & (w >= -1e-6) & (v + w <= 1 + 1e-6))
        if not len(raak):
            raise SystemExit("cijfer valt naast de motorkap bij %s" % q)
        diep = vlak[raak, 0, 0] + v[raak] * (vlak[raak, 1, 0] - vlak[raak, 0, 0]) + w[raak] * (vlak[raak, 2, 0] - vlak[raak, 0, 0])
        k = raak[diep.argmin()]
        x[i], uit[i] = diep.min(), n[k] if n[k, 0] < 0 else -n[k]
    return x, uit


def motor():
    pad = os.path.join(BRON, "baldur_motor.glb")
    j, d = lees(pad)
    if any(m["name"] == BRUIN for m in j["materials"]):
        print("de motorkap is al bruin")
        return
    oud = next(p for p in j["meshes"][0]["primitives"] if j["materials"][p["material"]]["name"] == KAP)
    p, f = rij(j, d, oud["attributes"]["POSITION"]), rij(j, d, oud["indices"]).reshape(-1, 3)
    lab = stukken(p, f)
    kap = lab == max(np.unique(lab), key=lambda s: p[f[lab == s]][..., 1].max())      # het bovenste stuk; de onderbak blijft zwart
    oud["indices"] = erbij(j, d, f[~kap].reshape(-1, 1), "SCALAR", 34963)
    j["materials"].append(stof(BRUIN, (0.105, 0.040, 0.014), 0.34))
    j["meshes"][0]["primitives"].append(dict(attributes=dict(oud["attributes"]), indices=erbij(j, d, f[kap].reshape(-1, 1), "SCALAR", 34963), material=len(j["materials"]) - 1))
    punten, vakken, los = [], [], 0
    for nr, wat in enumerate("25"):
        for lijn in cijfer(wat):
            q, g = streep(lijn)
            # wie van achteren kijkt heeft bakboord links: rechts is dus +z
            punten.append(np.stack([q[:, 0], q[:, 1] + MIDDEN + (HOOG + TUSSEN) / 2 * (1 - 2 * nr)], 1))
            vakken.append(g + los)
            los += len(q)
    zy, g = np.vstack(punten), np.vstack(vakken)
    x, n = achterop(p[f[kap]], zy)
    q = np.stack([x, zy[:, 1], zy[:, 0]], 1) + n * 0.0012
    recht = np.cross(q[g[:, 1]] - q[g[:, 0]], q[g[:, 2]] - q[g[:, 0]])[:, 0] < 0
    g = np.where(recht[:, None], g, g[:, [0, 2, 1]])
    j["materials"].append(stof(CIJFERS, (0.80, 0.80, 0.78), 0.45))
    deel(j, d, q, n, g)
    schrijf(pad, j, d)
    print("motorkap bruin (%d driehoeken), 25 achterop (%d)" % (kap.sum(), len(g)))


def romp():
    pad = os.path.join(BRON, "baldur_romp.glb")
    j, d = lees(pad)
    if any(m["name"] == STOK for m in j["materials"]):
        print("de vlaggenstok staat er al")
        return
    if zonder_vlag(j, d, lambda m: m["name"].startswith(PLATEN)) != 1:
        raise SystemExit("de kimplaten van de Baldur niet gevonden")
    j["materials"].append(stof(STOK, (0.509, 0.287, 0.105), 0.45))
    t = np.array([0.0, 0.02, 0.5, 0.965, 0.97, 0.985, 0.995, 1.0])      # met een knopje bovenop
    dik = np.array([14.0, 14.0, 12.5, 11.0, 17.0, 20.0, 14.0, 1.0]) / 1000
    p, n, uv, f = buis(VOET + (TOP + (TOP - VOET) * 0.05 - VOET) * t[:, None], 1.0, dik, 1.0, 14)
    deel(j, d, p, n, f, uv)
    schrijf(pad, j, d)
    print("kimplaten weg, vlaggenstok van %.2f m" % np.linalg.norm(TOP - VOET))


if __name__ == "__main__":
    motor()
    romp()
