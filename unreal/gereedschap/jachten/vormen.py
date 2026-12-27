"""Bouwstenen voor de jachthavenboten: romp, ronde opbouw, ramen, buizen en dozen.

Assen: x naar de boeg, y omhoog (0 = waterlijn), z naar stuurboord, alles in meters. Elk punt krijgt een normaal, een vakje van het palet
(kleuren.py) en waar het op de boot zit (langs, dwars of hoog), waar het materiaal planken en vuil van maakt.
"""
import numpy as np

from kleuren import uv

A = np.array


class Boot:
    def __init__(self):
        self.stuk, self.n = [], 0

    def erbij(self, p, n, kleur, f, plek=None):
        p, n = np.asarray(p, float).reshape(-1, 3), np.asarray(n, float).reshape(-1, 3)
        plek = np.stack([p[:, 0], p[:, 2]], 1) if plek is None else plek
        self.stuk.append((p, n, np.tile(uv(kleur), (len(p), 1)), plek, np.asarray(f).reshape(-1, 3) + self.n))
        self.n += len(p)

    def klaar(self):
        return [np.concatenate([s[i] for s in self.stuk]) for i in range(5)]

    def net(self, p, kleur, uit, n=None, plek=None):
        """Gebogen vlak door een rooster van punten [a, b, 3]. uit: punt (of rooster) waar de voorkant van af kijkt."""
        p = np.asarray(p, float)
        n = normalen(p) if n is None else n
        if (n * (p - uit)).sum() < 0:
            n = -n
        a, b = p.shape[:2]
        i = (np.arange(a - 1)[:, None] * b + np.arange(b - 1)).ravel()
        f = np.stack([i, i + b, i + b + 1, i, i + b + 1, i + 1], 1).reshape(-1, 3)
        q, m = p.reshape(-1, 3), n.reshape(-1, 3)
        k = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])
        f = f[(k * k).sum(1) > 1e-14]
        k = np.cross(q[f[:, 1]] - q[f[:, 0]], q[f[:, 2]] - q[f[:, 0]])
        om = (k * m[f].sum(1)).sum(1) < 0
        f[om] = f[om][:, ::-1]
        self.erbij(q, m, kleur, f, plek)

    def vlak(self, punten, kleur, uit):
        """Plat vlak door drie of meer punten op een rij, van punt `uit` af gekeerd."""
        p = np.asarray(punten, float)
        n = np.cross(p[1] - p[0], p[2] - p[0]) + (np.cross(p[2] - p[0], p[3] - p[0]) if len(p) > 3 else 0)
        n /= max(np.linalg.norm(n), 1e-9)
        f = A([(0, i, i + 1) for i in range(1, len(p) - 1)])
        if n @ (p.mean(0) - uit) < 0:
            n, f = -n, f[:, ::-1]
        self.erbij(p, np.tile(n, (len(p), 1)), kleur, f, np.stack([p[:, 0], p[:, 2] if abs(n[1]) > 0.5 else p[:, 1]], 1))

    def doos(self, c, h, kleur, boven=None, onder=False):
        c, h = A(c, float), A(h, float)
        for as_ in range(3):
            for s in (-1, 1):
                if as_ == 1 and s < 0 and not onder:
                    continue
                a, b = [(0, 1, 0), (0, 0, 1), (1, 0, 0)][as_], [(0, 0, 1), (1, 0, 0), (0, 1, 0)][as_]
                m = c + h * s * (A([0, 1, 2]) == as_)
                self.vlak([m + h * (u * A(a) + v * A(b)) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))], boven if boven and as_ == 1 else kleur, c)

    def buis(self, punten, dik, kleur, n=6, dicht=False):
        """Ronde buis langs een lijn; dik is een getal of een dikte per punt."""
        p = np.asarray(punten, float)
        l = np.gradient(p, axis=0)
        l /= np.linalg.norm(l, axis=1)[:, None]
        a = np.cross(l, np.where(np.abs(l[:, 1:2]) < 0.9, A([[0, 1, 0]]), A([[1, 0, 0]])))
        a /= np.linalg.norm(a, axis=1)[:, None]
        b = np.cross(l, a)
        h = np.linspace(0, 2 * np.pi, n + 1)
        m = a[:, None] * np.cos(h)[None, :, None] + b[:, None] * np.sin(h)[None, :, None]
        r = np.broadcast_to(np.asarray(dik, float).reshape(-1, 1, 1), (len(p), 1, 1))
        self.net(p[:, None] + m * r, kleur, p[:, None], m)
        if dicht:
            for i, k in ((0, 1), (-1, -2)):
                self.vlak((p[i] + m[i] * r[i])[:-1], kleur, p[k])

    def touwtje(self, a, b, dik=0.008, kleur="rvs"):
        self.buis([a, b], dik, kleur, 3)

    def bol(self, c, r, kleur, hoog=1.0):
        """Stootwil of boei: een rond ding dat rechtop hangt."""
        t = np.linspace(0, np.pi, 7)
        y = -np.cos(t) * r[1] * hoog
        self.buis(np.stack([np.full(7, c[0]), c[1] + y, np.full(7, c[2])], 1), np.maximum(np.sin(t) ** 0.6 * r[0], 0.004), kleur, 7)


def normalen(p):
    d = np.cross(np.gradient(p, axis=0), np.gradient(p, axis=1))
    l = np.linalg.norm(d, axis=2, keepdims=True)
    goed = l[..., 0] > 1e-9
    d = np.where(l > 1e-9, d / np.maximum(l, 1e-9), 0)
    if not goed.all():      # in een punt waar alles samenkomt: neem die van de buren
        for _ in range(3):
            b = np.pad(d, ((1, 1), (1, 1), (0, 0)), mode="edge")
            som = b[:-2, 1:-1] + b[2:, 1:-1] + b[1:-1, :-2] + b[1:-1, 2:]
            som /= np.maximum(np.linalg.norm(som, axis=2, keepdims=True), 1e-9)
            d = np.where(goed[..., None], d, som)
    return d


class Romp:
    """De romp van een boot: lengte, breedte, vrijboord, breedte van de spiegel, zeeg, en hoe vol de boeg is."""
    N = 18

    def __init__(self, l, b, vrij, spiegel=0.8, zeeg=0.3, vol=2.3, val=0.13, kiel=0.42):
        self.l, self.b, self.vrij, self.spiegel, self.zeeg, self.vol, self.val, self.kiel = l, b, vrij, spiegel, zeeg, vol, val, kiel

    def half(self, t):
        t = np.asarray(t, float)
        achter = self.spiegel + (1 - self.spiegel) * np.sin(np.clip(t / 0.42, 0, 1) * np.pi / 2)
        voor = np.maximum(1 - np.clip((t - 0.42) / 0.58, 0, 1) ** self.vol, 0) ** 0.85
        return self.b * 0.5 * np.where(t < 0.42, achter, voor)

    def dek(self, t):
        t = np.asarray(t, float)
        return self.vrij + self.zeeg * (np.abs(t - 0.35) / 0.65) ** 2 * np.where(t > 0.35, 1.0, 0.35)

    def x(self, t, y=1.0):
        t = np.asarray(t, float)
        return self.l * (t - 0.5 - self.val * (1 - y) * t ** 3)

    def t(self, x):
        return (x / self.l) + 0.5

    def rand(self, t, s, in_=0.0, op=0.0):
        return np.stack(np.broadcast_arrays(self.x(t), self.dek(t) + op, s * np.maximum(self.half(t) - in_, 0)), -1)

    def punten(self, t, h):
        """Punt op de huid bij t (0 achter, 1 voor) en hoogte h in m, aan stuurboord."""
        d, w = self.dek(t), self.half(t)
        vol = np.clip((1 - t) * 4, 0, 1)
        op = np.clip(h / d, 0, 1)
        breed = np.where(h >= 0, (0.55 + 0.35 * vol) + (0.45 - 0.35 * vol) * op ** 0.65, (0.55 + 0.35 * vol) * np.sqrt(np.clip(1 + h / (self.kiel * (0.45 + 0.55 * vol)), 0, 1)))
        return np.stack([self.x(t, 0.3 + 0.7 * op), np.maximum(h, -self.kiel * (0.45 + 0.55 * vol)), w * breed], -1)

    def bouw(self, bt, kleur, onder="onderzwart", bies=None, streep=None, rand="rzwart", dik=0.035):
        """Huid met antifouling, bies op de waterlijn en desnoods een streep onder de dekrand; dan de spiegel en de stootrand."""
        t = np.linspace(0, 1, self.N + 1)
        d = self.dek(t)
        banen = [(onder, [np.full_like(t, -self.kiel), np.full_like(t, -self.kiel * 0.45), np.full_like(t, 0.05)])]
        onderkant = np.full_like(t, 0.05)
        if bies:
            banen.append((bies, [onderkant, np.full_like(t, 0.11)]))
            onderkant = np.full_like(t, 0.11)
        if streep:
            banen += [(kleur, [onderkant, onderkant * 0.5 + (d - 0.20) * 0.5, d - 0.20]), (streep, [d - 0.20, d - 0.13]), (kleur, [d - 0.13, d])]
        else:
            banen.append((kleur, [onderkant, onderkant * 0.5 + d * 0.5, d]))
        hoog = np.concatenate([np.stack(h) for _, h in banen])
        p = self.punten(t[None], hoog)
        uniek = np.append([True], (np.abs(np.diff(hoog, axis=0)).max(1) > 1e-6))
        n = normalen(p[uniek])[np.cumsum(uniek) - 1]
        for s in (-1, 1):
            m, i = A([1, 1, s]), 0
            for kl, h in banen:
                q, nn = p[i:i + len(h)] * m, n[i:i + len(h)] * m
                self_uit = q * A([1, 1, 0]) - A([0.2, 0, 0])
                bt.net(q, kl, self_uit, nn, np.stack([q[..., 0], q[..., 1]], -1).reshape(-1, 2))
                i += len(h)
            r0, r1 = self.rand(t, s), self.rand(t, s, -dik)
            nerf = np.stack([np.tile(t * self.l, 2), np.full(2 * len(t), 0.035)], 1)      # een lat: geen naden dwars erdoor
            boven, onderop = r1 + A([0, 0.004, 0]), r1 - A([0, 0.07, 0])
            for a, b, uit in ((r0 + A([0, 0.012, 0]), boven, A([0, -9, 0])), (boven, onderop, A([0, 0.3, 0])), (onderop, r0 - A([0, 0.08, 0]), A([0, 9, 0]))):
                bt.net(np.stack([a, b]), rand, uit, None, nerf)
        for k, uit in ((0, 1), (-1, -1)):      # de stootrand dicht maken op de spiegel en voor de boeg langs
            a = self.rand(t[k], 1, -dik)
            bt.vlak([a * [1, 1, -1], a, a - [0, 0.07, 0], (a - [0, 0.07, 0]) * [1, 1, -1]], rand, a * [1, 1, 0] + [uit, 0, 0])
        self.kleur, i = kleur, 0
        for kl, h in banen:
            for a in range(len(h) - 1):
                q0, q1 = p[i + a, 0], p[i + a + 1, 0]
                bt.vlak([q0 * [1, 1, -1], q0, q1, q1 * [1, 1, -1]], kl, A([1, q0[1], 0]))
            i += len(h)

    def dekvlak(self, bt, kleur, kuip=None, vloer="teak", wand="wit"):
        """Dek van rand tot rand; kuip = (t0, t1, hoogte van de vloer, breedte van het gangboord)."""
        t = np.linspace(0, 1, self.N + 1)
        if kuip:
            t = np.unique(np.concatenate([t[(np.abs(t - kuip[0]) > 0.02) & (np.abs(t - kuip[1]) > 0.02)], kuip[:2]]))
        w = np.linspace(-1, 1, 5)
        bol = lambda tt: np.stack([np.stack([self.x(tt), self.dek(tt) + 0.03 * self.b * (1 - a * a), a * self.half(tt)], -1) for a in w], 1)
        ver = A([0, -9, 0])
        bt.vlak(bol(t[:1])[0], self.kleur, A([1, self.vrij, 0]))      # de spiegel loopt mee met de bolling van het dek
        if not kuip:
            bt.net(bol(t), kleur, ver)
            return
        t0, t1, laag, g = kuip
        for deel in (t[t <= t0 + 1e-6], t[t >= t1 - 1e-6]):
            if len(deel) > 1:
                bt.net(bol(deel), kleur, ver)
        m = t[(t >= t0 - 1e-6) & (t <= t1 + 1e-6)]
        binnen, lager = [], []
        for s in (-1, 1):
            i = self.rand(m, s, g, 0.012)
            o = i * [1, 0, 0.95] + [0, laag, 0]
            bt.net(np.stack([self.rand(m, s), i]), kleur, ver)
            bt.net(np.stack([i, o]), wand, i * [1, 1, 3])
            binnen.append(i), lager.append(o)
        bt.net(np.stack(lager), vloer, ver)
        for k, uit in ((0, -5), (-1, 5)):
            bt.vlak(bol(m[[k]])[0], wand, A([binnen[0][k][0] + uit, 0, 0]))
            bt.vlak([lager[0][k], lager[1][k], binnen[1][k], binnen[0][k]], wand, binnen[0][k] * [1, 1, 0] + A([uit, 0, 0]))


class Kap:
    """Opbouw met ronde hoeken: van x0 tot x1. breed, voet en hoog zijn functies van x (of getallen); de wand helt `in_` naar binnen."""

    def __init__(self, x0, x1, breed, voet, hoog, rond=0.15, in_=0.08, bol=0.04):
        f = lambda g: g if callable(g) else (lambda x: np.full_like(np.asarray(x, float), g))
        self.x0, self.x1, self.breed, self.voet, self.hoog, self.rond, self.in_, self.bol = x0, x1, f(breed), f(voet), f(hoog), rond, in_, bol

    def punt(self, x, q):
        """q: 0 tot 1 over de wand omhoog, 1 tot 2 door de ronde hoek, 2 tot 3 over het dak naar het midden. Negatief is bakboord."""
        x, q = np.broadcast_arrays(np.asarray(x, float), np.asarray(q, float))
        s, q = np.where(q < 0, -1.0, 1.0), np.abs(q)
        w, h = self.breed(x), np.maximum(self.hoog(x), 0.004)
        r = np.minimum(np.minimum(self.rond, h * 0.8), w * 0.6)
        i = self.in_ * h
        a = np.clip(q - 1, 0, 1) * np.pi / 2
        z = np.where(q < 1, w - i * q, np.where(q < 2, w - i - r * (1 - np.cos(a)), (w - i - r) * (3 - q)))
        y = np.where(q < 1, (h - r) * q, np.where(q < 2, h - r + r * np.sin(a), h + self.bol * h * (1 - (3 - q) ** 2)))
        return np.stack([x, self.voet(x) + y, s * z], -1)

    def bouw(self, bt, kleur, xs=None, achter=True, voor=True, dak=None):
        xs = np.linspace(self.x0, self.x1, 7) if xs is None else np.unique(np.concatenate([[self.x0, self.x1], xs]))
        for s in (-1, 1):
            q = A([0.0001, 0.5, 1, 1.5, 2, 2.5, 3]) * s
            p = self.punt(xs[:, None], q[None])
            hart = p * [1, 1, 0] - [0, 0.6, 0]
            n = normalen(p)
            if dak:
                bt.net(p[:, :5], kleur, hart[:, :5], n[:, :5]), bt.net(p[:, 4:], dak, hart[:, 4:], n[:, 4:])
            else:
                bt.net(p, kleur, hart, n)
        q = np.concatenate([A([0.0001, 1, 1.5, 2, 3]), -A([2, 1.5, 1, 0.0001])])
        for aan, x, uit in ((achter, self.x0, 1), (voor, self.x1, -1)):
            if aan:
                bt.vlak(self.punt(x, q), kleur, A([x + uit, 0.5, 0]))

    def lap(self, bt, xa, xb, q0, q1, kleur="glas", op=0.012, n=3, lijst=None):
        """Een ruit of luik op de wand. Met lijst ligt er een rand omheen."""
        if lijst:
            dx, dq = 0.035, 0.035 / max(float(self.hoog(A((xa + xb) / 2))), 0.2) * (1 if abs(q1) <= 1 else 0.6)
            self.lap(bt, xa - dx, xb + dx, q0 - dq, q1 + dq, lijst, op * 0.5, n)
        p = self.punt(np.linspace(xa, xb, n)[:, None], np.linspace(q0, q1, 3)[None])
        m = normalen(p)
        hart = p * [1, 1, 0.2] - [0, 0.6, 0]
        if (m * (p - hart)).sum() < 0:
            m = -m
        bt.net(p + m * op, kleur, hart, m)
