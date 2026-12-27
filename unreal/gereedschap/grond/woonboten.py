"""Maakt Bron/route_woonboten.glb en Bron/sier_woonboten.bin: de woonboten langs de vaarroute, elk op zijn echte ligplaats en maat (ligplaatsen.py).

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/woonboten.py      (eerst achterland_ophalen.py; opnieuw na export.gd, want die schrijft "obstakels" opnieuw)
Een betonnen bak met een houten opbouw, plat dak, terras, hek en loopplank. De ramen zijn die van de huizen (plas/sier.py). Je botst ertegen via "obstakels" in scene.json.
"""
import json, os, struct, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', q) for q in ('omgeving', 'route')]
import numpy as np

import glb
import soortkaart as K
from ligplaatsen import boten

BOORD, DIEP = 0.45, 0.5             # m: bak boven en onder water
GANG = 0.55                         # m gangboord aan de waterkant
PLANK = 0.19                        # m: hoogte van een plank van de gevel
MERK = 2.0                          # zesde getal in "obstakels": een boot (> 0,5), en van ons
GEVELS = {'groen': (0.030, 0.075, 0.045), 'zwart': (0.022, 0.022, 0.024), 'blauw': (0.045, 0.085, 0.14), 'wit': (0.62, 0.61, 0.56),
          'bruin': (0.17, 0.085, 0.04), 'grijs': (0.20, 0.21, 0.21), 'rood': (0.20, 0.035, 0.025), 'cederhout': (0.30, 0.17, 0.085)}
VAST = {'beton': (0.15, 0.15, 0.14), 'dek': (0.24, 0.17, 0.11), 'lijst': (0.70, 0.69, 0.65), 'bitumen': (0.06, 0.06, 0.065), 'staal': (0.12, 0.12, 0.13), 'deur': (0.10, 0.045, 0.03), 'glas': (0.05, 0.07, 0.08)}
RAAM = {(1.0, 1.1): 11, (1.0, 1.6): 12}      # breedte en hoogte van de modellen sier_<nr>


class Boot:
    """Lokaal: a langs de wal, y boven het water, b naar de wal."""
    def __init__(self, m, r, n, peil, stof):
        self.m, self.r, self.n, self.peil, self.stof = m, r, n, peil, stof
        self.hand = r[0] * n[1] - r[1] * n[0]      # aan welke kant b ligt

    def plek(self, p):
        p = np.asarray(p, float)
        q = self.m + p[..., :1] * self.r + p[..., 2:] * self.n
        return np.stack([q[..., 0], p[..., 1] + self.peil, q[..., 1]], -1)

    def vierhoek(self, naam, punten, uit):
        """Vier punten; uit: waar de buitenkant is (lokaal), dan klopt de volgorde vanzelf."""
        p = self.plek(punten)
        naar = self.plek(np.add(punten[0], uit)) - p[0]
        c = np.cross(p[1] - p[0], p[2] - p[0])
        if c @ naar < 0:
            p, c = p[::-1], -c
        self.stof.setdefault(naam, []).extend((*p[i], *(c / np.linalg.norm(c))) for i in (0, 1, 2, 0, 2, 3))

    def doos(self, naam, a0, a1, y0, y1, b0, b1, onder=True):
        for as_, w, d in ((0, a0, -1), (0, a1, 1), (1, y0, -1), (1, y1, 1), (2, b0, -1), (2, b1, 1)):
            if as_ == 1 and d < 0 and not onder:
                continue
            u, v = [((a0, a1), (y0, y1), (b0, b1))[i] for i in range(3) if i != as_]
            hoeken = [np.insert([p, q], as_, w) for p, q in ((u[0], v[0]), (u[1], v[0]), (u[1], v[1]), (u[0], v[1]))]
            self.vierhoek(naam, hoeken, np.eye(3)[as_] * d)

    def gevel(self, naam, a0, a1, y0, y1, b0, b1):
        """Overlappende planken rondom."""
        n = max(1, round((y1 - y0) / PLANK))
        hoog = (y1 - y0) / n
        for i in range(n):
            o, t, dik = y0 + i * hoog, y0 + (i + 1) * hoog, 0.025
            for kant in (-1, 1):
                b, a = (b0 if kant < 0 else b1), (a0 if kant < 0 else a1)
                self.vierhoek(naam, [(a0 - dik, o, b + kant * dik), (a1 + dik, o, b + kant * dik), (a1, t, b), (a0, t, b)], (0, 0, kant))
                self.vierhoek(naam, [(a + kant * dik, o, b0 - dik), (a + kant * dik, o, b1 + dik), (a, t, b1), (a, t, b0)], (kant, 0, 0))

    def raam(self, lijst, a, y, b, uit, breed, hoog, toeval):
        w = self.r * uit[0] + self.n * uit[1]
        maat = min(RAAM, key=lambda q: abs(q[1] - hoog))
        p = self.plek((a, y, b))
        lijst.append([*p, np.arctan2(w[0], w[1]), breed / maat[0], hoog / maat[1], RAAM[maat], toeval])


def hek(boot, a0, a1, b0, b1, y):
    """Hekje langs drie kanten van het terras; de kant van de opbouw (a1) blijft open."""
    h, d = 0.95, 0.02
    for stuk in (((a0, b0), (a1, b0)), ((a0, b0), (a0, b1))):
        (p, q), (s, t) = stuk
        for k in (0.45, h):
            boot.doos('staal', min(p, s) - d, max(p, s) + d, y + k - d, y + k + d, min(q, t) - d, max(q, t) + d)
        n = max(2, int(np.hypot(s - p, t - q) / 1.1) + 1)
        for f in np.linspace(0, 1, n):
            a, b = p + (s - p) * f, q + (t - q) * f
            boot.doos('staal', a - d, a + d, y, y + h, b - d, b + d)


def woonboot(u, land, stof, ramen, toeval):
    m, r, n, lang, breed, hoog, gat = u
    if toeval.random() < 0.5:
        r = -r                     # het terras aan de andere kant
    peil = float(K.peil(m[0]))
    b = Boot(m, r, n, peil, stof)
    L, B = lang / 2, breed / 2
    kleur = list(GEVELS)[toeval.choice(len(GEVELS), p=[0.2, 0.14, 0.09, 0.15, 0.13, 0.13, 0.05, 0.11])]
    b.doos('beton', -L, L, -DIEP, BOORD, -B, B, False)
    b.doos('dek', -L - 0.04, L + 0.04, BOORD, BOORD + 0.05, -B - 0.04, B + 0.04)
    terras = toeval.uniform(1.8, 3.4) if lang > 12 else 1.2
    vloer, a0, a1, b0, b1 = BOORD + 0.05, -L + terras, L - 0.35, -B + GANG, B - 0.30
    b.gevel(kleur, a0, a1, vloer, hoog, b0, b1)
    over = 0.22
    b.doos('lijst', a0 - over, a1 + over, hoog, hoog + 0.17, b0 - over, b1 + over)
    b.doos('bitumen', a0 - over + 0.06, a1 + over - 0.06, hoog + 0.17, hoog + 0.19, b0 - over + 0.06, b1 + over - 0.06, False)
    for _ in range(toeval.integers(1, 3)):      # lichtkoepels
        a, w = toeval.uniform(a0 + 1, a1 - 1), toeval.uniform(b0 + 0.8, b1 - 0.8)
        b.doos('glas', a - 0.5, a + 0.5, hoog + 0.19, hoog + 0.42, w - 0.4, w + 0.4, False)
    a, w = toeval.uniform(a0 + 0.6, a1 - 0.6), b1 - 0.6
    b.doos('staal', a - 0.08, a + 0.08, hoog + 0.19, hoog + 1.0, w - 0.08, w + 0.08, False)
    hek(b, -L + 0.08, a0, -B + 0.08, B - 0.08, vloer)
    midden, groot = (vloer + hoog) / 2 + 0.08, hoog - vloer > 2.35
    hg = 1.6 if groot and toeval.random() < 0.5 else 1.1
    toon = float(toeval.random())
    aantal = max(2, int((a1 - a0) / toeval.uniform(2.2, 3.2)))
    stap = (a1 - a0) / aantal
    bw = min(stap - 0.5, toeval.uniform(1.0, 1.9))
    deur = int(toeval.integers(aantal))
    for i in range(aantal):
        a = a0 + (i + 0.5) * stap
        b.raam(ramen, a, midden, b0 - 0.025, (0, -1), bw, hg, toon)
        if i == deur:
            b.doos('deur', a - 0.47, a + 0.47, vloer, vloer + 2.02, b1, b1 + 0.05)
        else:
            b.raam(ramen, a, midden + 0.1, b1 + 0.025, (0, 1), min(bw, 1.2), 1.1, toon)
    b.raam(ramen, a0 - 0.025, midden, (b0 + b1) / 2, (-1, 0), min(b1 - b0 - 0.8, 2.6), 1.6 if groot else 1.1, toon)      # uitzicht op het terras
    # loopplank van de deur naar de wal
    a = a0 + (deur + 0.5) * stap
    wal = B + max(gat, 0.4) + 0.9
    q = b.plek((a, 0, wal))
    y = float(np.clip(land(q[:1], q[2:])[0] - peil, 0.15, 1.8)) + 0.06
    for dy in (0.0, -0.08):
        b.vierhoek('dek', [(a - 0.5, vloer + dy, B - 0.25), (a + 0.5, vloer + dy, B - 0.25), (a + 0.5, y + dy, wal), (a - 0.5, y + dy, wal)], (0, 1 if dy == 0 else -1, 0))
    for kant in (-1, 1):
        b.vierhoek('dek', [(a + kant * 0.5, vloer, B - 0.25), (a + kant * 0.5, y, wal), (a + kant * 0.5, y - 0.08, wal), (a + kant * 0.5, vloer - 0.08, B - 0.25)], (kant, 0, 0))
    for a in (-L * 0.8, L * 0.8):      # meerpalen aan de wal
        b.doos('staal', a - 0.1, a + 0.1, -DIEP, 1.7, B + 0.06, B + 0.26, False)
    e = r * (L - B)
    return [*(m - e), *(m + e), B, MERK]


def botsen(rijen):
    pad = os.path.join(K.BRON, 'scene.json')
    with open(pad, encoding='utf-8', newline='') as f:
        tekst = f.read()
    kop = '"obstakels":'
    van = tekst.index(kop) + len(kop)
    oud, lang = json.JSONDecoder().raw_decode(tekst[van:])
    uit = [c for c in oud if len(c) < 6 or c[5] != MERK] + [[round(float(q), 3) for q in r] for r in rijen]
    with open(pad, 'w', encoding='utf-8', newline='') as f:
        f.write(tekst[:van] + json.dumps(uit, separators=(',', ':')) + tekst[van + lang:])


def main():
    g = K.route()
    toeval, stof, ramen, rijen = np.random.default_rng(12), {}, [], []
    for u in boten(g):
        rijen.append(woonboot(u, g.land, stof, ramen, toeval))
    delen = []
    for naam, punten in stof.items():
        p, f = np.unique(np.array(punten, '<f4'), axis=0, return_inverse=True)
        delen.append(('woonboot_' + naam, p[:, :3], p[:, 3:6], p[:, [0, 2]] * 0.5, f.reshape(-1, 3)))
    kleuren = {'woonboot_' + k: (v, 0.0, 0.25 if k == 'glas' else 0.75) for k, v in {**GEVELS, **VAST}.items()}
    n = glb.schrijf(os.path.join(K.BRON, 'route_woonboten.glb'), 'route_woonboten', delen, kleuren)
    with open(os.path.join(K.BRON, 'sier_woonboten.bin'), 'wb') as f:
        f.write(struct.pack('<2i', len(ramen), 0) + np.array(ramen, '<f4').tobytes())
    botsen(rijen)
    print(len(rijen), 'woonboten,', len(ramen), 'ramen,', sum(len(d[4]) for d in delen), 'driehoeken,', n // 1024, 'kB')


if __name__ == '__main__':
    main()
