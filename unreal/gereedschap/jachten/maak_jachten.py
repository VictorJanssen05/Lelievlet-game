"""Vervangt de vijf steeds dezelfde boten in de jachthavens door boten die allemaal anders zijn.

Draai dit na gereedschap/stella_schepen.py (die verft een van de boten van Godot). Plek, lengte, richting en deining van elke boot blijven
zoals ze waren, want daar horen de obstakels bij. Nog een keer draaien kan geen kwaad: de tweede keer ligt alles al goed.
Schrijft Bron/jachtboten.glb, Bron/harderhaven/jachtboten.glb en Bron/jachten_palet.png; het materiaal staat in Python/plas/haven.py.
"""
import io
import json
import os
import struct
import sys

import numpy as np

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "grond")]
import kleuren
import motorboten as M
import zeilboten as Z
from glb import delen, schrijf
from vormen import Boot

BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
VAK, STELLA = "jachten", "stella_schip"
# aantal punten van een boot uit Godot: (soort, achterste en voorste punt op de lengte waarop hij gemaakt is, die lengte)
GODOT = {1885: ("m", -4.73, 4.25, 8.5), 1820: ("s", -3.95, 3.75, 7.5), 1356: ("v", -3.46, 3.25, 6.5), 1180: ("o", -3.01, 2.70, 5.4), 737: ("d", -3.0, 3.0, 6.0)}
GODOT_KLEUR = (((204, 204, 204), "rvs"), ((51, 51, 51), "rzwart"), ((238, 238, 221), "wit"), ((34, 51, 51), "glas"), ((136, 102, 68), "teak"), ((68, 102, 170), "rblauw"),
               ((51, 102, 170), "dblauw"))
BREED = {"m": 2.93 / 8.5, "s": 2.48 / 7.5, "v": 0.30, "o": 1.94 / 5.4, "d": 0.33}


def boten(deel):
    """Elke boot van Godot: soort, plek, asrichting, lengte, fase en rompkleur-nummer."""
    _, p, _, _, _, u1, u2, *_ = deel
    fase, bij = np.unique(u2[:, 1], return_inverse=True)
    volgorde = np.argsort(bij.ravel(), kind="stable")
    uit = []
    for f, i in zip(fase, np.split(volgorde, np.cumsum(np.bincount(bij.ravel()))[:-1])):
        soort, achter, voor, maat = GODOT[len(i)]
        v, weg = p[i].astype(float), np.stack([u1[i, 0], u2[i, 0]], 1).astype(float)
        z = -(weg * v[:, 1:2]).sum(0)
        z /= np.hypot(*z)
        x = np.array([z[1], -z[0]])
        s, d = v[:, [0, 2]] @ x, v[:, [0, 2]] @ z
        schaal = np.ptp(s) / (voor - achter)
        langs, dwars = s.min() - achter * schaal, (d.min() + d.max()) / 2
        uit.append((soort, x * langs + z * dwars, x, z, maat * schaal, float(f), i))
    return uit


def keuze(g, soort, l):
    """Welk model en welke kleuren; g is een toevalsreeks die bij de plek van de boot hoort, dus elke keer hetzelfde."""
    kies = lambda namen, kans: str(g.choice(namen, p=np.array(kans) / sum(kans)))
    if soort == "m":
        bouw = M.schip if l > 13.5 else kies_uit(g, (M.sportboot, M.kotter, M.tentkruiser), (5, 3, 3)) if l < 7 else \
            kies_uit(g, (M.tentkruiser, M.staalkruiser, M.sportboot, M.kotter), (3, 4, 1.6, 2))
    elif soort == "s":
        bouw = kies_uit(g, (Z.zeiljacht, Z.klassiek, Z.tentjacht), (5.5, 2, 2))
    else:
        bouw = {"v": Z.valk, "o": Z.sloep, "d": Z.onder_zeil}[soort]
    staal = bouw in (M.staalkruiser, M.kotter, M.schip, Z.sloep)
    romp = kies(["marine", "groen", "creme", "wit", "grijs", "wijnrood", "zwart", "blauw", "olijf"], [5, 3, 3, 2.5, 2, 1.5, 1.5, 1, 1]) if staal else \
        kies(["wit", "creme", "marine", "lichtgrijs", "lichtblauw", "rood", "grijs", "geel", "groen"], [10, 2.5, 3.5, 1.5, 1, 0.8, 1, 0.4, 0.6])
    licht = romp in ("wit", "creme", "lichtgrijs", "lichtblauw", "geel")
    if bouw is M.schip:
        romp, licht = kies(["zwart", "marine", "groen", "grijs", "wijnrood"], [5, 3, 3, 1, 1]), False
    streep = kies(["marine", "blauw", "wijnrood", "goud", "grijs", "groen", ""], [3, 2, 1.5, 1, 1, 0.7, 4]) if licht else kies(["wit", "goud", "creme", ""], [2, 2, 1, 4])
    doek = kies(["dmarine", "dblauw", "dgrijs", "dzwart", "dzand", "dcreme", "drood", "dgroen"], [5, 2.5, 2.5, 1.5, 2, 1, 1.6, 1.3])
    opbouw = kies(["wit", "creme", "lichtgrijs"], [6, 3, 1])
    return bouw, dict(
        romp=romp, streep=streep or None, doek=doek, opbouw=opbouw, huis=kies(["wit", "creme", "mahonie"], [2, 2, 2]) if staal else opbouw,
        onder=kies(["onderzwart", "onderblauw", "onderrood"], [4, 3, 3]), bies=kies(["wit", "rood", "marine", ""], [3, 1.5, 1, 2] if not licht else [0.01, 1.5, 3, 2]) or None,
        dek=kies(["dekwit", "dekcreme", "dekgrijs", "dekblauw", "dekgroen"], [4, 3, 2, 1.5, 0.6]), dakje=kies(["wit", "creme", "dekcreme", "dekgrijs", "dekgroen"], [3, 2, 2, 1, 1]),
        vloer=kies(["teak", "grijsteak", "dekgrijs", "dekwit"], [3, 2, 1, 2]), hout=kies(["teak", "grijsteak", "mahonie"], [3, 2, 3]), luik=kies(["teak", "wit", "rzwart"], [2, 2, 1]),
        rand=kies(["rzwart", "rwit", "teak", "marine"], [4, 3, 2, 1]), randhout=kies(["mahonie", "teak", "rzwart", "rwit"], [4, 2, 2, 1]),
        wil=kies(["rwit", "rblauw", "marine", "rzwart"], [5, 4, 1.5, 1.5]), kussen=kies(["dcreme", "dzand", "dmarine", "dgrijs", "drood"], [3, 2, 2, 2, 1]), zeil=kies(["drood", "dzand", "dzeil"], [3, 2, 1]))


def kies_uit(g, lijst, kans):
    return lijst[g.choice(len(lijst), p=np.array(kans) / sum(kans))]


def zet_neer(g, soort, plek, x, z, l, fase):
    bouw, k = keuze(g, soort, l)
    bt = Boot()
    bouw(bt, l, l * BREED[soort], k, g)
    p, n, uv, waar, f = bt.klaar()
    draai = np.array([[x[0], 0, x[1]], [0, 1, 0], [z[0], 0, z[1]]])
    weg = np.stack([np.zeros(len(p)), p[:, 2], -p[:, 1]], 1) @ draai      # waar het punt heen gaat als de boot rolt, zoals in export/haven.gd
    v = p @ draai + [plek[0], 0, plek[1]]
    return bouw.__name__, v, n @ draai, uv, f, weg[:, :2], np.stack([weg[:, 2], np.full(len(p), fase)], 1), waar


def godot_kleuren(pad, uv):
    """Wat er van de kajuitboot van Stella Maris nog in het palet van Godot staat, in de stoffen van hier."""
    from PIL import Image
    b = open(pad, "rb").read()
    n = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + n])
    v = j["bufferViews"][j["images"][0]["bufferView"]]
    im = np.array(Image.open(io.BytesIO(b[28 + n + v["byteOffset"]:][:v["byteLength"]])).convert("RGB")).astype(int)
    k = im[(uv[:, 1] * im.shape[0]).astype(int), (uv[:, 0] * im.shape[1]).astype(int)]
    ver = np.abs(k[:, None] - np.array([c for c, _ in GODOT_KLEUR])[None]).sum(2)
    return np.array([kleuren.uv(s) for _, s in GODOT_KLEUR])[ver.argmin(1)]


def maak(naam):
    pad = os.path.join(BRON, naam + ".glb")
    oud = delen(pad)
    if any(d[0] == VAK for d in oud):
        print(naam, "heeft de nieuwe boten al")
        return
    stella = [d for d in oud if d[0] == STELLA]
    midden = stella[0][1][:, [0, 2]].mean(0) if stella else np.array([1e9, 1e9])
    godot, stuk, blijft, tel, n = oud[0], [], None, {}, 0
    for soort, plek, x, z, l, fase, i in boten(godot):
        if np.hypot(*(plek - midden)) < 1.5:
            blijft = i      # de kajuitboot van Stella Maris houdt zijn eigen model
            continue
        g = np.random.default_rng([int(abs(plek[0]) * 100), int(abs(plek[1]) * 100)])
        wat, *d = zet_neer(g, soort, plek, x, z, l, fase)
        tel[wat] = tel.get(wat, 0) + 1
        d[3] = d[3] + n
        n += len(d[0])
        stuk.append(d)
    if blijft is not None:
        om = np.full(len(godot[1]), -1)
        om[blijft] = np.arange(len(blijft))
        f = om[godot[4]]
        waar = np.tile([0.0, 0.035], (len(blijft), 1))
        stuk.append([godot[1][blijft], godot[2][blijft], godot_kleuren(pad, godot[3][blijft]), f[(f >= 0).all(1)] + n, godot[5][blijft], godot[6][blijft], waar])
    nieuw = [np.concatenate([d[q] for d in stuk]) for q in range(7)]
    lijst = [(VAK, *nieuw)]
    maat = schrijf(pad, naam.split("/")[-1], lijst + stella)
    print(naam, tel, "punten", n, "driehoeken", len(nieuw[3]), "MB %.1f" % (maat / 1e6))


if __name__ == "__main__":
    kleuren.plaatje(BRON)
    for naam in ("jachtboten", "harderhaven/jachtboten"):
        maak(naam)
