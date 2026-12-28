#!/usr/bin/env python3
"""Maakt Bron/eend_vrouw_kleur.jpg: het bruin gevlekte verenkleed van een vrouwtjeseend, voor hetzelfde model als het mannetje.

Draai het na maak_vogels.py. Elk punt van de kleurplaat krijgt eerst zijn plek op de eend; de veren liggen dan in rijen over het lijf,
ook over de naden van de plaat heen. Snavel, oog en het blauw op de vleugel komen van de plaat van het mannetje.
"""
import json
import os
import struct

import numpy as np
from PIL import Image, ImageFilter

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "LelievletUnreal", "Bron")
MAAT = 2048
DONKER, BRUIN, ZAND, LICHT = (np.array(k, float) for k in ((52, 36, 25), (104, 76, 51), (168, 131, 90), (196, 168, 130)))


def lees(pad):
    with open(pad, "rb") as f:
        ruw = f.read()
    lang = struct.unpack("<I", ruw[12:16])[0]
    kop, inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]
    deel = kop["meshes"][0]["primitives"][0]

    def rij(nr, soort, breed):
        a = kop["accessors"][nr]
        return np.frombuffer(inhoud, soort, a["count"] * breed, kop["bufferViews"][a["bufferView"]]["byteOffset"]).reshape(-1, breed)

    a = deel["attributes"]
    return rij(a["POSITION"], "<f4", 3), rij(a["NORMAL"], "<f4", 3), rij(a["TEXCOORD_0"], "<f4", 2), rij(deel["indices"], "<u4", 1).reshape(-1, 3)


def plekken(p, n, uv, drie):
    """Per beeldpunt van de plaat: de plek op de eend, de richting naar buiten, en of er iets ligt."""
    uit, raak = np.zeros((MAAT, MAAT, 6), np.float32), np.zeros((MAAT, MAAT), bool)
    alles = np.c_[p, n]
    for t in drie:
        h = uv[t] * MAAT - 0.5
        x0, y0 = np.maximum(np.floor(h.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(h.max(0)).astype(int) + 2, MAAT)
        (ax, ay), (bx, by), (cx, cy) = h
        opp = (bx - ax) * (cy - ay) - (cx - ax) * (by - ay)
        if abs(opp) < 1e-9 or x1 <= x0 or y1 <= y0:
            continue
        x, y = np.meshgrid(np.arange(x0, x1), np.arange(y0, y1))
        v = ((x - ax) * (cy - ay) - (cx - ax) * (y - ay)) / opp
        w = ((bx - ax) * (y - ay) - (x - ax) * (by - ay)) / opp
        binnen = (v > -0.05) & (w > -0.05) & (v + w < 1.05)
        g = np.stack([1 - v[binnen] - w[binnen], v[binnen], w[binnen]], 1)
        uit[y[binnen], x[binnen]] = g @ alles[t]
        raak[y[binnen], x[binnen]] = True
    return uit, raak


def ruis(p, maat, zaad):
    """Zachte ruis in de ruimte, 0 tot 1."""
    q = p / maat
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    som = np.zeros(p.shape[:-1])
    for k in range(8):
        hoek = np.array([k & 1, k >> 1 & 1, k >> 2 & 1])
        c = i + hoek
        h = (c[..., 0] * 73856093 ^ c[..., 1] * 19349663 ^ c[..., 2] * 83492791 ^ zaad) & 0xFFFFFF
        som += ((h * 1103515245 + 12345 >> 8) & 0xFFFF) / 65535.0 * np.prod(np.where(hoek, f, 1 - f), axis=-1)
    return som


def zacht(x, a, b):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def meng(a, b, f):
    return a + (b - a) * f[..., None]


def veren(langs, om, lang, breed, zaad):
    """Rijen veren als dakpannen, met de punt naar achteren: hoe donker het hart is, en hoe licht de rand (allebei 0 tot 1)."""
    hart, rand = np.zeros_like(langs), np.zeros_like(langs)
    vrij = np.ones_like(langs, bool)
    for laag in range(3):      # de voorste rij ligt bovenop
        nr = np.floor(langs / lang) + 1 - laag
        u = langs - nr * lang      # m achter (negatief: voor) de wortel van deze rij; +x is naar de kop
        kolom = om / breed + 0.5 * (nr % 2)
        midden = np.floor(kolom) + 0.5
        dwars = (kolom - midden) * 2.0
        achter = -u / lang + 0.3      # 0 bij de wortel, ongeveer 1,5 bij de punt
        ver = np.sqrt(dwars ** 2 + (np.maximum(achter - 0.7, 0.0) / 0.8) ** 2)
        in_veer = vrij & (achter > -0.2) & (ver < 1.0)
        toeval = (np.sin(nr * 127.1 + midden * 311.7 + zaad) * 43758.5) % 1.0
        hart = np.where(in_veer, (1 - zacht(ver, 0.42, 0.72)) * (0.72 + 0.28 * toeval), hart)
        rand = np.where(in_veer, zacht(ver, 0.66, 0.86), rand)
        vrij &= ~in_veer
    return hart, rand


def main():
    p, n, uv, drie = lees(os.path.join(BRON, "eend.glb"))
    uit, raak = plekken(p, n, uv, drie)
    plek, naar = uit[..., :3].astype(float), uit[..., 3:]
    man = np.asarray(Image.open(os.path.join(BRON, "eend_kleur.jpg")).convert("RGB").resize((MAAT, MAAT)), float)
    x, y, z = plek[..., 0], plek[..., 1], plek[..., 2]
    hals = zacht(y, 0.115, 0.165) * zacht(x, 0.02, 0.06)      # kop en hals: fijne streepjes in plaats van grote veren
    om = np.arctan2(z, y - 0.02) * 0.11      # m rond het lijf
    schots = (ruis(plek, 0.03, 5) - 0.5) * 0.014 + (ruis(plek, 0.007, 6) - 0.5) * 0.005      # niet te netjes op een rij
    om = om + (ruis(plek, 0.022, 8) - 0.5) * 0.012
    groot_h, groot_r = veren(x + schots, om + schots, 0.021, 0.017, 1.0)
    klein_h, klein_r = veren(x + schots, om + schots, 0.012, 0.010, 2.0)
    voor = zacht(x, 0.02, 0.10)      # op de borst zijn de veren kleiner
    hart, rand = groot_h + (klein_h - groot_h) * voor, groot_r + (klein_r - groot_r) * voor
    buik = zacht(-naar[..., 1], -0.1, 0.7)
    grond = meng(BRUIN, ZAND, 0.35 + 0.35 * buik + 0.35 * (ruis(plek, 0.05, 1) - 0.5))
    lijf = meng(meng(grond, np.broadcast_to(LICHT, grond.shape), rand * (0.25 + 0.4 * ruis(plek, 0.02, 9))), np.broadcast_to(DONKER, grond.shape), hart * (0.75 - 0.35 * buik) * (0.6 + 0.4 * ruis(plek, 0.015, 10)))
    streep = 0.6 * ruis(plek, 0.0022, 7) + 0.4 * ruis(plek, 0.0045, 11)      # fijn gespikkeld
    kop = meng(np.broadcast_to(ZAND * 1.05, grond.shape), np.broadcast_to(DONKER * 1.15, grond.shape), zacht(streep, 0.35, 0.7) * 0.6)
    # het model: oog op (0.150, 0.262), snavel vanaf x = 0.17
    kruin = zacht(y, 0.272, 0.292)
    oogstreep = np.exp(-((y - 0.258 - (x - 0.150) * 0.1) / 0.0075) ** 2) * zacht(x, 0.075, 0.115)
    kop = meng(kop, np.broadcast_to(DONKER, grond.shape), np.clip(kruin * 0.75 + oogstreep * 0.75, 0, 0.9))
    kleur = meng(lijf, kop, hals)
    r, g, b = man[..., 0], man[..., 1], man[..., 2]
    blauw = zacht(b - np.maximum(r, g), 25, 70)
    kleur = meng(kleur, man, blauw)
    snavel = zacht(np.minimum(r, g) - b, 55, 95) * zacht(x, 0.150, 0.165) * zacht(y, 0.12, 0.16)
    vlek = zacht(ruis(plek, 0.012, 3) + zacht(y - (0.262 - (x - 0.17) * 0.62), -0.012, 0.004) * 0.5, 0.55, 0.85)      # oranje met een donkere rug
    kleur = meng(kleur, meng(np.broadcast_to(np.array((190.0, 112, 48)), grond.shape), np.broadcast_to(np.array((62.0, 48, 38)), grond.shape), vlek * 0.85), snavel)
    zwart = (1 - zacht(man.max(-1), 22, 45)) * zacht(x, 0.10, 0.13) * hals      # oog en de punt van de snavel
    kleur = meng(kleur, man, zwart)
    kleur = np.where(raak[..., None], kleur, BRUIN)
    beeld = Image.fromarray(np.clip(kleur, 0, 255).astype(np.uint8))
    breed = beeld      # de kleur loopt over de naden door, ook in de kleinere versies van de plaat
    dekt = Image.fromarray((raak * 255).astype(np.uint8))
    for _ in range(6):
        breed = Image.composite(beeld, breed.filter(ImageFilter.BoxBlur(3)), dekt)
    breed.save(os.path.join(BRON, "eend_vrouw_kleur.jpg"), quality=90)
    print("eend_vrouw_kleur.jpg: %.0f%% van de plaat gebruikt" % (raak.mean() * 100))


main()
