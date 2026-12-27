"""Lopen bij de sluizen, in Bron/loopkaart.bin: de huisjes, hekken en palen op de kades als muur, en vakjes voor heel de omgeving van de Bergsluis.

    python3 unreal/gereedschap/sluis/lopen.py [andere uitvoer]
Draai dit na maak_sluis.py en na elke nieuwe loopkaart uit Godot (delen=lopen). Nog een keer draaien kan geen kwaad.
De Bergsluis ligt ver buiten het raster van 2 m. Daar kun je alleen lopen en zwemmen waar vakjes zijn, dus tot aan het hek (LANGS en DWARS). Over de dichte deuren lopen regelt zeilkern/spel/vlet_sluis.cpp.
"""
import os
import struct
import sys

import numpy as np

from maat import BOEZEM, BRON, SCHIE, sluizen
from sluisraster import GROND, NIKS, driehoeken, hoogte
from voorhaven import BIJ as LANGS, BREED, HEK as DWARS, STEIGERS

N, TEGEL, VAK, NIETS = 1201, 64, 0.25, -32768      # zoals zeilkern/wal/loopkaart.h
ONDER, BOVEN = 0.35, 1.7                           # m boven de kade: wat daartussen zit houdt je tegen
VLOER = GROND + ("sluis_tegel", "sluis_deksteen")
HOOGST = 3.3                                       # m boven de plas: wat hoger ligt is geen grond


def vakjes(naam, kade, neem=None):
    """De vakjes van 0,25 m waar iets staat dat je tegenhoudt."""
    uit = set()
    for t in driehoeken(naam):
        t = t[neem(t[:, :, [0, 2]].mean(1))] if neem else t
        t = t[(t[:, :, 1].max(1) > kade + ONDER) & (t[:, :, 1].min(1) < kade + BOVEN)]
        for a, b, c in t.astype(float):
            n = max(2, int(max(np.linalg.norm(b - a), np.linalg.norm(c - a), np.linalg.norm(c - b)) / 0.1) + 1)
            u, v = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
            m = u + v <= 1.0001
            p = a + u[m][:, None] * (b - a) + v[m][:, None] * (c - a)
            p = p[(p[:, 1] > kade + ONDER) & (p[:, 1] < kade + BOVEN)]
            uit.update(map(tuple, np.unique(np.floor(p[:, [0, 2]] / VAK).astype(int), axis=0)))
    return uit


def berg(s):
    """Hoogte (mm) van elk vakje rond de Bergsluis als {(x, z): waarde}: grond, kades en steigers, water waar niets ligt, en een muur erbuiten."""
    hoek = np.array([s.plek(l, d, 0)[[0, 2]] for l in (-LANGS, s.lang + LANGS) for d in (-DWARS, DWARS)]) / VAK
    x0, z0 = (np.floor(hoek.min(0)).astype(int) >> 6 << 6)
    x1, z1 = ((np.ceil(hoek.max(0)).astype(int) >> 6) + 1 << 6)
    X, Z = np.meshgrid(np.arange(x0, x1) + 0.5, np.arange(z0, z1) + 0.5)
    w = np.stack([X, Z], 2) * VAK - s.a
    langs, dwars = w @ s.r, w @ s.q
    top = hoogte(("route_8.glb", "route_rand.glb", "route_kade_1.glb", "sluis_kolk_1.glb"), VLOER, x0, z0, x1 - x0, z1 - z0, VAK, HOOGST)
    peil = np.where(langs < s.lang / 2, BOEZEM, SCHIE)
    top[top < peil - 0.05] = NIKS
    top[(np.abs(dwars) < s.half) & (langs > -s.voor - 1) & (langs < s.lang + s.voorbij + 1)] = NIKS      # de kolk
    for a, b, h, _ in STEIGERS:
        a, b = np.array(a), np.array(b)
        r = (b - a) / np.linalg.norm(b - a)
        v = np.stack([langs, dwars], 2) - a
        op = (v @ r > 0) & (v @ r < np.linalg.norm(b - a)) & (np.abs(v @ np.array([r[1], -r[0]])) < BREED / 2)
        top[op] = h + 0.45
    waarde = np.where(top > -5, np.round(top * 1000).astype(int) & ~1, NIETS)
    buiten = (langs < -LANGS) | (langs > s.lang + LANGS) | (np.abs(dwars) > DWARS)
    waarde[buiten] |= 1
    return {(x0 + i, z0 + j): int(waarde[j, i]) for j in range(z1 - z0) for i in range(x1 - x0)}


def lees(pad=None):
    """De loopkaart als (raster van 2 m, {(x, z): tegel van 64 bij 64 vakjes})."""
    with open(pad or os.path.join(BRON, "loopkaart.bin"), "rb") as f:
        b = f.read()
    land, per = N * N * 2, 4 + TEGEL * TEGEL * 2
    aantal = struct.unpack_from("<i", b, land)[0]
    return b[:land], {struct.unpack_from("<hh", b, land + 4 + i * per): np.frombuffer(b, "<i2", TEGEL * TEGEL, land + 8 + i * per).copy() for i in range(aantal)}


def schrijf(land, tegels, uit=None):
    with open(uit or os.path.join(BRON, "loopkaart.bin"), "wb") as f:
        f.write(land + struct.pack("<i", len(tegels)) + b"".join(struct.pack("<hh", *k) + v.tobytes() for k, v in tegels.items()))


def zet_muur(tegels, waar, kade):
    tel = 0
    for x, z in waar:
        t = tegels.get((x >> 6, z >> 6))
        if t is not None:
            i = (z & 63) * TEGEL + (x & 63)
            oud = t[i]
            t[i] = (int(kade * 1000) if oud & ~1 == NIETS else oud) | 1
            tel += int(t[i] != oud)
    return tel


def muren(waar, kade, pad=None):
    """Zet vakjes als muur in de loopkaart; voor ../haventerrein en ../zeilschool."""
    land, tegels = lees(pad)
    print("%d vakjes muur erbij" % zet_muur(tegels, waar, kade))
    schrijf(land, tegels, pad)


def main():
    land, tegels = lees()
    kralingen, bergsluis = sluizen()
    was = {k: v.copy() for k, v in tegels.items()}
    for (x, z), h in berg(bergsluis).items():
        tegels.setdefault((x >> 6, z >> 6), np.full(TEGEL * TEGEL, NIETS, "<i2"))[(z & 63) * TEGEL + (x & 63)] = h

    def op_kade(p):
        w = p - bergsluis.a
        return (np.abs(w @ bergsluis.q) < bergsluis.half + bergsluis.breed[0] + 0.1) & (w @ bergsluis.r > -4.2) & (w @ bergsluis.r < bergsluis.lang + bergsluis.voorbij + 0.1)
    zet_muur(tegels, vakjes("route_kade_0.glb", kralingen.kade), kralingen.kade)
    zet_muur(tegels, vakjes("route_kade_1.glb", bergsluis.kade, op_kade), bergsluis.kade)
    schrijf(land, tegels, sys.argv[1] if len(sys.argv) > 1 else None)
    print("loopkaart: %d vakjes anders, %d tegels erbij" % (sum(int((v != was[k]).sum()) for k, v in tegels.items() if k in was), len(tegels) - len(was)))


if __name__ == "__main__":
    main()
