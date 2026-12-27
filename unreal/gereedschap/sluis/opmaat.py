"""Zet de sluizen op hun echte maat: het Kralingseverlaat 25 x 4,00 m en de Bergsluis 5,90 m breed (waterkaart.net, Wikipedia).

Uit Godot komen ze 26,3 bij 4,45 m en 6,04 m breed. De Avontuur (23,47 x 3,89 m, gereedschap/avontuur_maat.py) past er dan net als in het echt
precies in. De deuren aan de plas blijven op hun plek bij de Langepadbrug, die aan de Boezem schuiven op. Past "sluizen" in Bron/route.json aan,
en in Bron/scene.json de vormen om tegenaan te varen: muren, kades en de wachtsteiger, die tegen de oever ligt.
"""
import json
import os

import numpy as np

from maat import BRON, HALF, LANG, STEIGER, STEIGER_BREED, TOT, sluizen


def _vervang(naam, sleutel, maak):
    """Zet maak(oude waarde) op de plek van "sleutel" in een json-bestand; de rest blijft zoals het is."""
    pad = os.path.join(BRON, naam)
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    kop = '"%s":' % sleutel
    assert tekst.count(kop) == 1, sleutel
    van = tekst.index(kop) + len(kop)
    oud, lang = json.JSONDecoder().raw_decode(tekst[van:])
    nieuw = maak(json.loads(json.dumps(oud)))
    if nieuw != oud:
        with open(pad, "w", encoding="utf-8", newline="") as f:
            f.write(tekst[:van] + json.dumps(nieuw, separators=(",", ":"), ensure_ascii=False) + tekst[van + lang:])
        print("%s: %s aangepast" % (naam, sleutel))


def maten():
    def maak(sl):
        a, b = np.array(sl[0]["a"]), np.array(sl[0]["b"])
        a = b - (b - a) / np.linalg.norm(b - a) * LANG
        sl[0].update(a=[round(float(w), 4) for w in a], half=HALF[0])
        sl[1].update(half=HALF[1])
        return sl
    _vervang("route.json", "sluizen", maak)


def botsen():
    s = sluizen()[0]
    nieuw = [((-s.voor + 1.0, k * (s.half + 0.3)), (s.lang + TOT, k * (s.half + 0.3)), 0.3) for k in (-1, 1)]
    for k, breed in zip((-1, 1), s.breed):
        r = breed / 2
        nieuw.append(((-s.voor + r, k * (s.half + r)), (s.lang + s.voorbij, k * (s.half + r)), r))
    rij = [[round(float(w), 3) for q in (a, b) for w in s.plek(*q, 0)[[0, 2]]] + [round(r, 3), 0.0] for a, b, r in nieuw]
    p = [s.godot().plek(*q, 0)[[0, 2]] for q in STEIGER]
    rij += [[round(float(w), 3) for w in (*a, *b)] + [STEIGER_BREED / 2, 0.0] for a, b in zip(p, p[1:])]

    def van_ons(c):
        l, d = zip(*(((np.array(c[i:i + 2]) - s.b) @ s.r, (np.array(c[i:i + 2]) - s.b) @ s.q) for i in (0, 2)))
        return -70 < min(l) and max(l) < TOT + 0.1 and max(map(abs, d)) < 7.5

    berg = sluizen()[1]

    def smal(c):
        """De muren van de Bergsluis: een paar cm naar elkaar toe."""
        p = [np.array(c[i:i + 2]) - berg.a for i in (0, 2)]
        l, d = [q @ berg.r for q in p], [q @ berg.q for q in p]
        if -6 < min(l) and max(l) < berg.lang + 8 and all(abs(abs(q) - 3.32) < 0.03 for q in d):
            return [round(float(w), 3) for m, q in zip(l, d) for w in berg.plek(m, np.sign(q) * (berg.half + 0.3), 0)[[0, 2]]] + c[4:]
        return c
    _vervang("scene.json", "obstakels", lambda oud: [smal(c) for c in oud if not van_ons(c)] + rij)
