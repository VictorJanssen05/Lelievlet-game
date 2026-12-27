#!/usr/bin/env python3
"""Maakt Bron/aan_boord.json en aan_boord.bin: hoe iedereen in de boten zit, als stand van 27 botten. Draai dit na een export van de vlet, de schouw of
de motorboten (gereedschap/export.gd); de grote modellen van zittende mensen die dat maakt worden daarna weggegooid.

    python3 gereedschap/mensen/aan_boord.py          alles
    python3 gereedschap/mensen/aan_boord.py lijst    alleen de lijst in scene.json bijwerken

De export geeft van elke houding alle punten van de huid. Die huid is altijd dezelfde man, dus er is maar een stand van de botten die daarbij past; die
zoek ik terug en controleer ik. Volgorde in de .bin: per zeilboot, per kant en stand van het roer de stuurman (27 x 12 getallen en de plek van zijn
vrije hand), dan fokkenmaat, derde en vierde aan bakboord en stuurboord, en als laatste de mensen in de motorboten. Gelezen door zeilkern/spel/aan_boord.cpp.
"""
import json
import os
import sys

import numpy as np

from lijfmodel import BOTTEN, BRON, alles, joe, lees

MAG = 0.003      # m dat een punt er hooguit naast zit
MATEN = ("mensen", "mens3", "mens4")


class Zoeker:
    def __init__(self):
        delen = joe()
        p = np.vstack([d.p for d in delen])
        bot, gew = np.vstack([d.bot for d in delen]), np.vstack([d.gewicht for d in delen]).astype("f8")
        gew /= gew.sum(1, keepdims=True)
        self.n = [len(d.p) for d in delen]
        self.a = np.zeros((len(p), BOTTEN * 4))
        vier = np.c_[p, np.ones(len(p))]
        for i in range(4):
            for c in range(4):
                np.add.at(self.a, (np.arange(len(p)), bot[:, i] * 4 + c), gew[:, i] * vier[:, c])
        self.terug = np.linalg.pinv(self.a, rcond=1e-7)
        self.ergst = 0.0

    def stand(self, punten, wie):
        x = (self.terug @ punten).reshape(BOTTEN, 4, 3)
        for b in range(BOTTEN):      # zuivere draaien, allemaal even groot
            u, _, v = np.linalg.svd(x[b, :3])
            eigen = np.flatnonzero(self.a[:, b * 4 + 3] > 0.5)
            midden = (self.a[eigen, b * 4:b * 4 + 3] / self.a[eigen, b * 4 + 3:b * 4 + 4]).mean(0) if len(eigen) else np.zeros(3)
            daar = midden @ x[b, :3] + x[b, 3]
            x[b, :3] = u @ v * 0.97
            x[b, 3] = daar - midden @ x[b, :3]
        naast = np.linalg.norm(self.a @ x.reshape(-1, 3) - punten, axis=1).max()
        assert naast < MAG, "%s: %.1f mm ernaast" % (wie, naast * 1000)
        self.ergst = max(self.ergst, naast)
        return x.astype("<f4").ravel()

    def model(self, naam):
        return self.stand(np.vstack([q[1] for q in alles(naam + ".glb")]), naam)


def streep_weg(namen):
    """De modellen die niet meer bestaan ook uit de lijst in scene.json, anders zoekt de bouw ze nog."""
    for pad in ("scene.json", "harderhaven/scene.json"):
        vol = os.path.join(BRON, pad)
        with open(vol, encoding="utf-8") as f:
            d = json.load(f)
        d["bestanden"] = {k: over for k, lijst in d["bestanden"].items() if (over := [n for n in lijst if n not in namen])}
        with open(vol, "w", encoding="utf-8") as f:
            json.dump(d, f, ensure_ascii=False, separators=(",", ":"))


MODELLEN = ["%s_%s" % (v, m) for v in ("vlet", "schouw") for m in ["stuurman"] + ["%s_%s" % (q, k) for q in MATEN for k in ("bb", "sb")]]
MODELLEN += [b + "_man" for b in ("rib", "baldur", "thor", "avontuur", "whaly", "animal")]


def main():
    if "lijst" in sys.argv[1:]:      # alleen scene.json, bijvoorbeeld na een samenvoeging
        return streep_weg(MODELLEN)
    z, kop, uit, weg = Zoeker(), {"botten": BOTTEN, "boten": [], "motor": []}, [], []
    for soort, bin_, boek in (("vlet", "stuurman.bin", "vlet.json"), ("schouw", "schouw_stuurman.bin", "schouw.json")):
        sm, ruw = json.loads(lees(boek))["stuurman"], lees(bin_)
        n, op = sum(z.n), 0
        kanten = []
        for kant in sm["kanten"]:
            for r in kant["roer"]:
                p = np.frombuffer(ruw, "<i2", (n + 1) * 3, op).reshape(-1, 3) / sm["per_meter"]
                op += (n + 1) * 6 + n * 3
                uit += [z.stand(p[:n], "%s roer %.2f" % (soort, r)), p[n].astype("<f4")]
            kanten.append({"roer": kant["roer"], "hand": kant["hand"]})
        for maat in MATEN:
            for kant in ("bb", "sb"):
                uit.append(z.model("%s_%s_%s" % (soort, maat, kant)))
                weg.append("%s_%s_%s.glb" % (soort, maat, kant))
        kop["boten"].append({"naam": soort, "kanten": kanten, "maten": len(MATEN)})
        weg += [bin_, soort + "_stuurman.glb"]
    for map_ in ("", "harderhaven/"):
        for f in sorted(os.listdir(os.path.join(BRON, map_))):
            if f.endswith("_man.glb"):
                kop["motor"].append(f[:-8])
                uit.append(z.model(map_ + f[:-4]))
                weg.append(map_ + f)
    with open(os.path.join(BRON, "aan_boord.bin"), "wb") as f:
        f.write(np.concatenate(uit).tobytes())
    with open(os.path.join(BRON, "aan_boord.json"), "w") as f:
        json.dump(kop, f)
    for f in weg:
        os.remove(os.path.join(BRON, f))
    streep_weg(MODELLEN)
    print("aan_boord.bin: %d standen, hooguit %.1f mm ernaast, %d kB; %d grote bestanden weg" % (sum(len(u) > 3 for u in uit), z.ergst * 1000, sum(len(u) for u in uit) * 4 // 1000, len(weg)))


if __name__ == "__main__":
    main()
