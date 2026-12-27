"""Een zwemvest op maat van het shirt: twee borstpanden, een rugpand, schouderbanden, een rits, een riem met gesp en een reflecterende band.

Het vest wordt om het lijf heen opgemeten: op elke hoogte en in elke richting hoe ver het shirt uitsteekt. Zo past het om elke vorm uit gezichten.py.
Elk stuk is een plaat met een voorkant en randen, en neemt de gewichten van het shirt over. Plaatje: links stof, dan band, reflectie en rits (vakjes in VAK).
"""
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree

from lijfmodel import Deel, normalen

ONDER, OKSEL, BORST = 1.00, 1.20, 1.345      # m: de hoogtes van het vest in rust
DIK, LUCHT = 0.025, 0.006                      # m: hoe dik het schuim is en hoeveel ruimte er onder zit
VAK = {"stof": (0.02, 0.02, 0.60, 0.98), "band": (0.64, 0.02, 0.72, 0.98), "licht": (0.76, 0.02, 0.84, 0.98), "rits": (0.88, 0.02, 0.98, 0.98)}


class Romp:
    """Hoe ver het shirt van de as van het lijf af zit, per hoogte en richting (0 = voor, + = naar links)."""

    def __init__(self, delen):
        p = np.vstack([d.p for d in delen])
        hoek = np.vstack([d.hoek + sum(len(e.p) for e in delen[:i]) for i, d in enumerate(delen)])
        # genoeg punten op de driehoeken zelf
        w = np.random.default_rng(1).dirichlet((1, 1, 1), (len(hoek), 24))
        self.punt = (p[hoek][:, None] * w[..., None]).sum(2).reshape(-1, 3)
        self.hoogte = np.arange(0.96, 1.46, 0.0125)
        self.richting = np.linspace(-np.pi, np.pi, 73)
        r = np.full((len(self.hoogte), 72), np.nan)
        ver, kant = np.hypot(self.punt[:, 0], self.punt[:, 2]), np.arctan2(self.punt[:, 0], self.punt[:, 2])
        for i, h in enumerate(self.hoogte):
            hier = (np.abs(self.punt[:, 1] - h) < 0.011) & (ver < 0.235)
            vak = np.round((kant[hier] + np.pi) / (2 * np.pi) * 72).astype(int) % 72
            for k in range(72):
                s = ver[hier][vak == k]
                if len(s):
                    r[i, k] = np.percentile(s, 92)
            goed = np.isfinite(r[i])
            if goed.any():
                r[i] = np.interp(np.arange(72), np.arange(72)[goed], r[i][goed], period=72)
        for i in np.flatnonzero(np.isnan(r[:, 0])):
            r[i] = r[i - 1]
        r = gaussian_filter1d(gaussian_filter1d(r, 1.6, axis=1, mode="wrap"), 1.4, axis=0, mode="nearest")
        self.r = np.concatenate([r, r[:, :1]], 1)

    def ver(self, h, a):
        a = (a + np.pi) % (2 * np.pi) - np.pi
        i = np.clip((h - self.hoogte[0]) / 0.0125, 0, len(self.hoogte) - 1.001)
        k = (a + np.pi) / (2 * np.pi) * 72
        i0, k0 = i.astype(int), np.clip(k.astype(int), 0, 71)
        fi, fk = i - i0, k - k0
        r = self.r
        return (r[i0, k0] * (1 - fi) + r[i0 + 1, k0] * fi) * (1 - fk) + (r[i0, k0 + 1] * (1 - fi) + r[i0 + 1, k0 + 1] * fi) * fk

    def schouder(self, x, z):
        """Hoe hoog het shirt is boven punt x, z."""
        d, i = cKDTree(self.punt[:, [0, 2]]).query(np.stack([x, z], -1), k=24)
        return np.where(d < 0.02, self.punt[i][..., 1], -9.0).max(-1)


class Stapel:
    def __init__(self):
        self.p, self.uv, self.hoek, self.n = [], [], [], 0

    def plaat(self, voor, achter, vak, herhaal=(1.0, 1.0)):
        """voor en achter: roosters (rij, kolom, 3). Voorkant en vier randen; de achterkant zie je niet."""
        r, k = voor.shape[:2]
        u0, v0, u1, v1 = VAK[vak]
        s, t = np.meshgrid(np.linspace(0, 1, k) * herhaal[0], np.linspace(0, 1, r) * herhaal[1])
        uv = np.stack([u0 + (u1 - u0) * s, v0 + (v1 - v0) * t], -1)

        def rooster(p, w):
            a, b = p.shape[:2]
            nr = np.arange(a * b).reshape(a, b) + self.n
            q = np.stack([nr[:-1, :-1], nr[:-1, 1:], nr[1:, 1:], nr[1:, :-1]], -1).reshape(-1, 4)
            self.p.append(p.reshape(-1, 3))
            self.uv.append(w.reshape(-1, 2))
            self.hoek.append(np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]))
            self.n += a * b
        rooster(voor, uv)
        for rand in ((0, slice(None)), (slice(None, None, -1), 0), (-1, slice(None, None, -1)), (slice(None), -1)):
            a, b, w = achter[rand], voor[rand], uv[rand]
            rooster(np.stack([a, b]), np.stack([w, w]))


def _om(romp, h, a, dik):
    r = romp.ver(h, a) + dik
    return np.stack([np.sin(a) * r, h, np.cos(a) * r], -1)


def _bol(n, rand=0.16):
    """0 aan de rand, 1 in het midden: kussens hebben ronde randen."""
    s = np.linspace(0, 1, n)
    return np.sqrt(np.clip(1.0 - (1.0 - np.clip(np.minimum(s, 1 - s) / rand, 0, 1)) ** 2, 0, 1))


def maak(delen):
    """delen: het shirt en zijn mouwen (Deel), in de vorm van deze mens."""
    romp, stapel = Romp(delen), Stapel()

    def pand(links, rechts, onder, boven, banen, dik=DIK, boven_smal=0.0):
        """Een stuk schuim van hoek links (de rits of de ruggengraat) tot rechts; banen: in zoveel kussens onder elkaar."""
        r, k = banen * 7, max(9, int(abs(rechts - links) / 0.10))
        t, s = np.linspace(0, 1, r), np.linspace(0, 1, k)
        h = (onder + (boven - onder) * t)[:, None] * np.ones(k)
        smal = 1.0 - boven_smal * np.clip((h - OKSEL) / (BORST - OKSEL), 0, 1) ** 1.5      # boven de oksel smaller, voor de armen
        midden = links      # naar deze kant toe wordt het smaller
        a = midden + (links + (rechts - links) * s[None, :] - midden) * smal
        naad = 0.62 + 0.38 * np.abs(np.sin(np.pi * t * banen)) ** 0.45
        bol = (_bol(r, 0.07)[:, None] * _bol(k)[None, :]) * naad[:, None]
        stapel.plaat(_om(romp, h, a, LUCHT + 0.006 + dik * bol), _om(romp, h, a, 0.001), "stof")

    for s in (1, -1):
        pand(s * 0.05, s * 1.36, ONDER, BORST, 3, boven_smal=0.52)
        pand(s * 1.40, s * 1.98, ONDER + 0.01, OKSEL - 0.035, 2, DIK * 0.6)      # onder de arm dunner
    pand(np.pi, np.pi + 1.10, ONDER, BORST + 0.045, 3, boven_smal=0.40)
    pand(np.pi, np.pi - 1.10, ONDER, BORST + 0.045, 3, boven_smal=0.40)

    def ring(h0, h1, dik, vak, links=-np.pi, rechts=np.pi, n=61):
        h, a = np.meshgrid(np.array([h0, h1]), np.linspace(links, rechts, n), indexing="ij")
        stapel.plaat(_om(romp, h, a, dik + 0.004), _om(romp, h, a, dik - 0.006), vak, (1.0, 1.0))
    ring(1.078, 1.110, LUCHT + 0.006 + DIK, "band")
    ring(1.030, 1.045, LUCHT + 0.006 + DIK * 0.95, "band")
    for s in (1, -1):
        ring(1.262, 1.284, LUCHT + 0.007 + DIK, "licht", *sorted((s * 0.13, s * 0.80)), 9)
    ring(ONDER + 0.005, BORST - 0.01, LUCHT + 0.010, "rits", -0.055, 0.055, 5)
    ring(1.074, 1.114, LUCHT + 0.014 + DIK, "band", -0.12, 0.12, 5)      # de gesp

    # schouderbanden: van de borst over de schouder naar de rug
    for s in (1, -1):
        n = 21
        x = s * np.linspace(0.082, 0.135, 7)
        rij = []
        for xi in x:
            voor = _om(romp, np.array(BORST - 0.03), np.arctan2(xi, 0.10), LUCHT + 0.012)
            rug = _om(romp, np.array(BORST + 0.02), np.pi - np.arctan2(xi, 0.10), LUCHT + 0.012)
            z = np.linspace(0, 1, n)
            zz = voor[2] + (rug[2] - voor[2]) * z
            top = romp.schouder(np.full(n, xi), zz) + LUCHT + 0.008
            recht = voor[1] + (rug[1] - voor[1]) * z
            y = np.maximum(gaussian_filter1d(np.maximum(top, recht), 1.5, mode="nearest"), top)
            y[0], y[-1] = voor[1], rug[1]
            rij.append(np.stack([np.full(n, xi), y, zz], -1))
        baan = np.stack(rij, 1)
        baan = gaussian_filter1d(baan, 1.0, axis=0, mode="nearest")
        dik = 0.016 * _bol(7, 0.3)[None, :, None] * 0.7
        om = np.gradient(baan, axis=0)
        om = np.cross(om, np.gradient(baan, axis=1))
        om /= np.linalg.norm(om, axis=-1, keepdims=True)
        om *= np.where((om * (baan - np.array([0, 1.25, -0.01]))).sum(-1, keepdims=True) < 0, -1, 1)
        stapel.plaat(baan + om * (dik + 0.003), baan - om * 0.004, "stof", (0.25, 1.0))

    p, uv, hoek = np.vstack(stapel.p), np.vstack(stapel.uv).astype("f4"), np.vstack(stapel.hoek)
    # alle driehoeken naar buiten
    om = np.cross(p[hoek[:, 1]] - p[hoek[:, 0]], p[hoek[:, 2]] - p[hoek[:, 0]])
    binnen = p[hoek].mean(1) * np.array([1, 0, 1]) + np.array([0, 0, 0.01])
    boven = p[hoek].mean(1)[:, 1] > 1.36
    fout = np.where(boven, om[:, 1], (om * binnen).sum(1)) < 0
    hoek[fout] = hoek[fout][:, ::-1]
    bron = np.vstack([d.p for d in delen])
    bot, gew = np.vstack([d.bot for d in delen]), np.vstack([d.gewicht for d in delen]) / 255.0
    ver, i = cKDTree(bron).query(p, k=12)
    w = 1.0 / (ver + 0.02) ** 2
    vol = np.zeros((len(p), 27))
    for k in range(12):
        for q in range(4):
            np.add.at(vol, (np.arange(len(p)), bot[i[:, k], q]), w[:, k] * gew[i[:, k], q])
    vol[:, [9, 19, 10, 11, 20, 21, 1, 2, 4, 5]] *= np.array([0.6, 0.6, 0.12, 0, 0.12, 0, 0.25, 0, 0.25, 0])      # een vest gaat met de borst mee, niet met de armen en benen
    beste = np.argsort(-vol, 1)[:, :4]
    g = np.take_along_axis(vol, beste, 1)
    g = np.round(g / g.sum(1, keepdims=True) * 255)
    d = Deel(p, None, uv, hoek, beste.astype("u1"), g.astype("u1"))
    d.n = normalen(p, hoek)
    return d


def plaatje(maat=512):
    """Wit waar de kleur van het vest komt; banden, rits en reflectie houden hun eigen kleur."""
    r = np.random.default_rng(3)
    a = np.zeros((maat, maat, 3), "f4") + 40
    y, x = np.mgrid[0:maat, 0:maat]
    weef = ((x + y) % 4 < 2) * 5.0 + r.normal(0, 3, (maat, maat)) - 4
    stof = 226 + weef
    a[:, :int(maat * 0.62)] = stof[:, :int(maat * 0.62), None]
    band = 34 + ((y // 3) % 2) * 9 + r.normal(0, 3, (maat, maat))
    a[:, int(maat * 0.62):int(maat * 0.74)] = band[:, int(maat * 0.62):int(maat * 0.74), None]
    licht = 205 + ((x // 5 + y // 5) % 2) * 16
    a[:, int(maat * 0.74):int(maat * 0.86)] = licht[:, int(maat * 0.74):int(maat * 0.86), None]
    im = Image.fromarray(np.clip(a, 0, 255).astype("u1"))
    t = ImageDraw.Draw(im)
    van, tot = int(maat * 0.88), int(maat * 0.98)
    t.rectangle((van - 6, 0, maat, maat), fill=(38, 38, 42))
    for j in range(0, maat, 5):
        m = (van + tot) // 2
        t.rectangle((m - 5, j, m + (0 if j % 10 else 5), j + 2), fill=(150, 150, 152))
    return im
