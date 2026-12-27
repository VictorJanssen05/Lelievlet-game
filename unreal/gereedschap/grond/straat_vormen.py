"""Maakt Bron/straat_<soort>.glb: eenvoudige lantaarn, bank, prullenbak, wegwijzer, stoplicht, fietsnietjes en parasols.

    python3 unreal/gereedschap/grond/straat_vormen.py
Voorkant naar +x, voet op y = 0. Ze staan er als er geen mooier model van Fab op de pc staat (Python/plas/straat.py).
"""
import os
import numpy as np

import glb

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')
STOF = {
    'zink': ((0.30, 0.32, 0.33), 0.8, 0.45), 'zwart': ((0.012, 0.012, 0.013), 0.0, 0.5), 'wit': ((0.72, 0.72, 0.70), 0.0, 0.45),
    'hout': ((0.23, 0.115, 0.05), 0.0, 0.7), 'groen': ((0.022, 0.052, 0.036), 0.2, 0.45), 'rood': ((0.50, 0.012, 0.012), 0.0, 0.4),
    'glas': ((0.80, 0.78, 0.70), 0.0, 0.2), 'lens_rood': ((0.65, 0.01, 0.01), 0.0, 0.2), 'lens_geel': ((0.10, 0.05, 0.005), 0.0, 0.2),
    'lens_groen': ((0.005, 0.07, 0.03), 0.0, 0.2), 'doek': ((0.62, 0.55, 0.42), 0.0, 0.9), 'doek_rood': ((0.40, 0.045, 0.025), 0.0, 0.9),
}


class Vorm:
    def __init__(self):
        self.delen = {}

    def vlak(self, stof, p):
        """Een vlakke veelhoek, tegen de klok in gezien van buiten."""
        p = np.asarray(p, float)
        n = np.cross(p[1] - p[0], p[2] - p[0])
        self.delen.setdefault(stof, []).append((p, np.tile(n / np.linalg.norm(n), (len(p), 1))))

    def doos(self, stof, midden, maat, kantel=0.0):
        """kantel: graden om de z-as, voor een rugleuning."""
        c, s = np.cos(np.radians(kantel)), np.sin(np.radians(kantel))
        for as_ in range(3):
            for kant in (-1, 1):
                u, v = np.eye(3)[(as_ + 1) % 3], np.eye(3)[(as_ + 2) % 3]
                if kant < 0:
                    u, v = v, u
                q = np.array([np.eye(3)[as_] * kant + a * u + b * v for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) * np.array(maat) / 2
                self.vlak(stof, np.column_stack([q[:, 0] * c - q[:, 1] * s, q[:, 0] * s + q[:, 1] * c, q[:, 2]]) + midden)

    def buis(self, stof, a, b, ra, rb, n=12, dicht=True):
        """Ronde paal van a naar b, van straal ra naar rb."""
        a, b = np.array(a, float), np.array(b, float)
        w = (b - a) / np.linalg.norm(b - a)
        u = np.cross(w, [0, 0, 1] if abs(w[2]) < 0.9 else [1, 0, 0])
        u /= np.linalg.norm(u)
        v = np.cross(w, u)
        h = np.arange(n + 1) * 2 * np.pi / n
        r = np.cos(h)[:, None] * u + np.sin(h)[:, None] * v
        for i in range(n):
            p = np.array([a + r[i] * ra, a + r[i + 1] * ra, b + r[i + 1] * rb, b + r[i] * rb])
            self.delen.setdefault(stof, []).append((p, np.array([r[i], r[i + 1], r[i + 1], r[i]])))
        if dicht:
            self.vlak(stof, b + r[:-1] * rb)
            self.vlak(stof, a + r[:-1][::-1] * ra)

    def bewaar(self, naam):
        uit = []
        for stof, vl in self.delen.items():
            m, F = 0, []
            for p, _ in vl:
                F += [(m, m + i, m + i + 1) for i in range(1, len(p) - 1)]
                m += len(p)
            V, N = (np.concatenate([q[i] for q in vl]) for i in (0, 1))
            uit.append((stof, V, N, V[:, [0, 1]], np.array(F)))
        b = glb.schrijf(os.path.join(BRON, 'straat_%s.glb' % naam), 'straat_' + naam, uit, STOF)
        print(naam, sum(len(q[4]) for q in uit), 'driehoeken', b, 'bytes')


def lantaarn():
    v = Vorm()
    v.buis('zink', (0, 0, 0), (0, 1.1, 0), 0.075, 0.07)
    v.buis('zink', (0, 1.1, 0), (0, 5.6, 0), 0.055, 0.035)
    v.buis('zink', (0, 5.52, 0), (0.45, 5.66, 0), 0.025, 0.022)
    v.doos('zink', (0.68, 5.70, 0), (0.62, 0.07, 0.24))
    v.doos('glas', (0.70, 5.655, 0), (0.46, 0.03, 0.18))
    v.bewaar('lantaarn')


def bank():
    v = Vorm()
    for z in (-0.68, 0.68):
        v.doos('zwart', (0.02, 0.21, z), (0.42, 0.05, 0.06))
        v.doos('zwart', (0.18, 0.21, z), (0.05, 0.42, 0.06))
        v.doos('zwart', (-0.17, 0.21, z), (0.05, 0.42, 0.06))
        v.doos('zwart', (-0.24, 0.62, z), (0.05, 0.46, 0.06), 12)
    for x in (-0.13, -0.02, 0.09, 0.20):
        v.doos('hout', (x, 0.44, 0), (0.095, 0.04, 1.8))
    for i, y in enumerate((0.58, 0.70, 0.82)):
        v.doos('hout', (-0.185 - 0.026 * i, y, 0), (0.035, 0.095, 1.8), 12)
    v.bewaar('bank')


def bak():
    v = Vorm()
    v.buis('zwart', (0, 0, 0), (0, 0.10, 0), 0.17, 0.17, 20)
    v.buis('groen', (0, 0.10, 0), (0, 0.80, 0), 0.24, 0.25, 24)
    v.buis('zwart', (0, 0.80, 0), (0, 0.93, 0), 0.20, 0.20, 20)
    v.buis('groen', (0, 0.93, 0), (0, 1.02, 0), 0.26, 0.17, 24)
    v.bewaar('bak')


def wijzer():
    v = Vorm()
    v.buis('zink', (0, 0, 0), (0, 2.55, 0), 0.04, 0.04)
    v.doos('wit', (0.40, 2.38, 0), (0.80, 0.16, 0.03))
    v.doos('rood', (0.40, 2.475, 0), (0.80, 0.025, 0.034))
    v.doos('wit', (0, 2.16, -0.40), (0.03, 0.16, 0.80))
    v.doos('rood', (0, 2.255, -0.40), (0.034, 0.025, 0.80))
    v.bewaar('wijzer')


def stoplicht():
    v = Vorm()
    for i in range(6):      # zwart met witte banden, zoals in Nederland
        v.buis('zwart' if i % 2 else 'wit', (0, i * 0.42, 0), (0, i * 0.42 + 0.42, 0), 0.055, 0.055)
    v.buis('zwart', (0, 2.52, 0), (0, 3.5, 0), 0.05, 0.05)
    v.doos('wit', (0.09, 3.05, 0), (0.02, 1.06, 0.50))
    v.doos('zwart', (0.115, 3.05, 0), (0.03, 1.00, 0.44))
    v.doos('zwart', (0.17, 3.05, 0), (0.12, 0.92, 0.30))
    for y, q in ((3.34, 'lens_rood'), (3.05, 'lens_geel'), (2.76, 'lens_groen')):
        v.buis(q, (0.22, y, 0), (0.245, y, 0), 0.10, 0.095, 20)
        v.doos('zwart', (0.29, y + 0.115, 0), (0.14, 0.012, 0.23))
    v.bewaar('stoplicht')


def fietsen():
    v = Vorm()
    for z in (-1.6, -0.8, 0.0, 0.8, 1.6):
        v.buis('zink', (-0.38, 0, z), (-0.38, 0.75, z), 0.024, 0.024, 10)
        v.buis('zink', (0.38, 0, z), (0.38, 0.75, z), 0.024, 0.024, 10)
        v.buis('zink', (-0.40, 0.75, z), (0.40, 0.75, z), 0.024, 0.024, 10)
    v.bewaar('fietsen')


def parasol(naam, doek):
    """Terrasparasol van 2,8 m met acht banen: het doek hangt tussen de baleinen iets door en heeft een rand die naar beneden hangt."""
    v = Vorm()
    v.buis('zwart', (0, 0, 0), (0, 0.09, 0), 0.30, 0.28, 20)
    v.buis('hout', (0, 0.09, 0), (0, 2.72, 0), 0.024, 0.022)
    v.buis('hout', (0, 2.72, 0), (0, 2.80, 0), 0.035, 0.012)
    per, ringen = 6, 5

    def punt(a, r):
        s = np.cos(np.pi / 8) / np.cos((a + np.pi / 8) % (np.pi / 4) - np.pi / 8)      # achthoek
        tussen = 1 - abs(((a / (np.pi / 4)) % 1) * 2 - 1)
        return np.array([np.cos(a) * r * s, 2.70 - 0.42 * (r / 1.4) ** 0.9 - 0.07 * tussen * r / 1.4, np.sin(a) * r * s])

    def dubbel(p):
        for q in (p, p[::-1]):
            v.vlak(doek, q)
    hoek = np.arange(8 * per + 1) * np.pi / 4 / per + np.pi / 8
    for a, b in zip(hoek[:-1], hoek[1:]):
        for i in range(ringen):
            r0, r1 = 1.4 * i / ringen, 1.4 * (i + 1) / ringen
            p = [punt(b, r0), punt(a, r0), punt(a, r1), punt(b, r1)]
            dubbel(p[1:] if i == 0 else p[:3])
            if i:
                dubbel([p[0], p[2], p[3]])
        af = np.array([0, 0.16, 0])
        dubbel([punt(b, 1.4), punt(a, 1.4), punt(a, 1.4) * [1.01, 1, 1.01] - af, punt(b, 1.4) * [1.01, 1, 1.01] - af])
    for k in range(8):
        a = np.pi / 8 + k * np.pi / 4
        v.buis('hout', (0, 2.05, 0), punt(a, 0.75) - [0, 0.03, 0], 0.008, 0.008, 5, False)
        v.buis('hout', punt(a, 0.05) - [0, 0.02, 0], punt(a, 1.38) - [0, 0.02, 0], 0.009, 0.007, 5, False)
    v.bewaar(naam)


if __name__ == '__main__':
    for maak in (lantaarn, bank, bak, wijzer, stoplicht, fietsen):
        maak()
    parasol('parasol', 'doek')
    parasol('parasol_rood', 'doek_rood')
