"""Wat er op de grond ligt buiten de Kralingse Plas: langs de vaarroute (data/route) en in Harderhaven (data/harderhaven), uit de gemeentekaart.

Beide gebieden komen in dezelfde vorm: Gebied. Gebruikt door kaartgrond.py (kleuren en materiaal) en groen_buiten.py (gras en struiken).
"""
import glob, io, json, os, struct, sys, zlib
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

import oeverlijn

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path.append(os.path.join(HIER, '..', 'zeilschool'))
import schoolgrond      # noqa: E402
import wal_harderhaven      # noqa: E402
DATA = os.path.join(HIER, '..', '..', '..', 'data')
BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
SOORT = ['gras', 'bosgrond', 'planten', 'asfalt', 'klinkers', 'stoep', 'fietspad', 'pad', 'zand', 'erf', 'parkeren', 'ballast', 'sportveld', 'sloot', 'plein', 'vloer']
NR = {n: i for i, n in enumerate(SOORT)}      # zoals tools/omgeving/maak_grond.py
NIETS = 255
VAK, VAK_X = 250, 50      # m, tools/route/lijn.py


def lees_bak(pad):
    """Leest wat tools/omgeving/pak.py schrijft."""
    with open(pad, 'rb') as f:
        b = f.read()
    n = struct.unpack('<I', b[4:8])[0]
    kop, ruw = json.loads(b[8:8 + n]), zlib.decompress(b[8 + n:])
    vorm = {'f32': '<f4', 'i32': '<i4', 'i16': '<i2', 'u8': 'u1'}
    return [{k: np.frombuffer(ruw, vorm[w[0]], w[2] // np.dtype(vorm[w[0]]).itemsize, w[1]) if isinstance(w, list) else w for k, w in d.items()} for d in kop['delen']]


def beeld(bytes_):
    return np.asarray(Image.open(io.BytesIO(bytes_.tobytes())))


class Gebied:
    """x0, z0: noordwesthoek in m. soort: 2 vakjes per m (NIETS = geen gegevens), kleur: 1 per m, hoogte: om de 2 m, water: m tot het vaarwater, 1 per m."""

    def op(self, laag, x, z, per_m):
        i = np.clip(((np.asarray(x) - self.x0) * per_m).astype(int), 0, laag.shape[1] - 1)
        j = np.clip(((np.asarray(z) - self.z0) * per_m).astype(int), 0, laag.shape[0] - 1)
        return laag[j, i]

    def waterlijn(self):
        """m tot het water op de punten van hoogte (om de 2 m)."""
        n, m = self.hoogte.shape
        z, x = np.mgrid[0:n, 0:m] * 2.0
        x, z = x + self.x0, z + self.z0
        w = (self.op(self.water, x - 0.5, z - 0.5, 1) + self.op(self.water, x + 0.5, z + 0.5, 1)) / 2
        if not hasattr(self, 'fijn'):
            return w
        return np.where(np.abs(w) < 5, sum(self.op(self.fijn, x + a, z + b, 2) for a in (-0.2, 0.2) for b in (-0.2, 0.2)) / 4, w)

    def land(self, x, z):
        """Hoogte van het land, tot aan de waterlijn: de punten in het water ernaast doen mee alsof ze nog land zijn (zie route_rand.py)."""
        if not hasattr(self, '_land'):
            nat = self.waterlijn() <= 0
            laagst = nd.minimum_filter(np.where(nat, 999.0, self.hoogte), 3)
            self._land = np.where(nat & (laagst < 99), laagst - 0.05, self.hoogte)
        return nd.map_coordinates(self._land, [(np.asarray(z) - self.z0) / 2, (np.asarray(x) - self.x0) / 2], order=1, mode='nearest')


def peil(x):
    """m boven de plas: de plas zelf, de Boezem en de Schie."""
    return np.where(x > -850.0, 0.0, np.where(x > -3440.0, 1.35, 1.95))


def droge_kant(g):
    """Vlak achter een kade zakt de grond in de gegevens onder water, en soms ligt de kant een paar cm te laag: daar de hoogte van het land ernaast."""
    s = g.waterlijn()
    p = np.broadcast_to(peil(np.arange(g.hoogte.shape[1]) * 2.0 + g.x0), g.hoogte.shape)
    laag = (s > 0) & (s < 6) & (g.hoogte < p + 0.06)
    goed = (s > 0) & (g.hoogte > p + 0.1)
    af, bij = nd.distance_transform_edt(~goed, return_indices=True)
    g.hoogte = np.where(laag, np.where(af <= 4, g.hoogte[tuple(bij)] - 0.05, p + 0.2), g.hoogte).astype(np.float32)


def flauwe_oever(g):
    """Achter een houten beschoeiing loopt het land vanaf de dekplank omhoog; het lag er soms hoger, met een zwarte kier eronder."""
    s = g.muren[0]
    s = s[s[:, 4] == 0]
    m = (s[:, :2] + s[:, 2:4]) / 2
    af, _ = cKDTree(m).query(np.column_stack([q.ravel() for q in np.meshgrid(np.arange(g.hoogte.shape[1]) * 2.0 + g.x0, np.arange(g.hoogte.shape[0]) * 2.0 + g.z0)]), distance_upper_bound=6.0)
    w, bij = g.waterlijn(), np.isfinite(af).reshape(g.hoogte.shape)
    p = np.broadcast_to(peil(np.arange(g.hoogte.shape[1]) * 2.0 + g.x0), g.hoogte.shape)
    g.hoogte = np.where(bij & (w > 0) & (w < 6), np.minimum(g.hoogte, p + 0.24 + 0.4 * np.maximum(w - 0.4, 0)), g.hoogte).astype(np.float32)


def route():
    g = Gebied()
    delen = {}
    for f in glob.glob(os.path.join(DATA, 'route', 'vak_*.bin')):
        i, j = map(int, os.path.basename(f)[4:-4].split('_'))
        delen[i, j] = next(d for d in lees_bak(f) if d['deel'] == 'grond')
    I, J = [k[0] for k in delen], [k[1] for k in delen]
    i0, j0, b, h = min(I), min(J), max(I) - min(I) + 1, max(J) - min(J) + 1
    g.x0, g.z0 = i0 * VAK + VAK_X, j0 * VAK
    g.soort = np.full((h * 2 * VAK, b * 2 * VAK), NIETS, np.uint8)
    g.kleur = np.zeros((h * VAK, b * VAK, 3), np.uint8)
    g.hoogte = np.zeros((h * VAK // 2 + 1, b * VAK // 2 + 1), np.float32)
    g.vakken = {}
    for (i, j), d in delen.items():
        a, c = (j - j0) * VAK, (i - i0) * VAK
        g.soort[a * 2:(a + VAK) * 2, c * 2:(c + VAK) * 2] = beeld(d['soort'])
        g.kleur[a:a + VAK, c:c + VAK] = beeld(d['kleur'])[..., :3]
        g.hoogte[a // 2:a // 2 + 126, c // 2:c // 2 + 126] = d['hoogte'].reshape(126, 126)
        g.vakken[i + 100, j + 100] = (a, c)      # zo heet het vak in route.glb: luchtfoto_<i>_<j>
    with open(os.path.join(BRON, 'route.json')) as f:
        k = json.load(f)
    nx, nz = int(k['nx']), int(k['nz'])
    s = np.fromfile(os.path.join(BRON, 'route.bin'), '<f4', nx * nz).reshape(nz, nx)
    x, z = np.arange(g.kleur.shape[1]) + g.x0 + 0.5, np.arange(g.kleur.shape[0]) + g.z0 + 0.5
    zz, xx = np.meshgrid((z - k['z0']) / k['cel'] - 0.5, (x - k['x0']) / k['cel'] - 0.5, indexing='ij')
    g.water = nd.map_coordinates(s, [zz, xx], order=1, mode='constant', cval=600.0).astype(np.float32)
    # vlak bij het water is de kaart van de route (vakjes van 2,5 m) te grof: daar telt de gemeentekaart
    nat = g.soort == NR['sloot']
    fijn = np.where(nat, 0.25 - nd.distance_transform_edt(nat) / 2, nd.distance_transform_edt(~nat) / 2 - 0.25)
    dicht = np.abs(g.water) < 6
    g.water[dicht] = fijn.reshape(g.water.shape[0], 2, -1, 2).mean((1, 3))[dicht]
    g.fijn = fijn.astype(np.float32)
    g.muren = oeverlijn.verfijn(g)      # stukken muur en beschoeiing, en aan welke kant het land ligt
    droge_kant(g)
    flauwe_oever(g)
    return g


def harderhaven():
    g = Gebied()
    d = lees_bak(os.path.join(DATA, 'harderhaven', 'beeld.bin'))[0]
    g.x0 = g.z0 = -1200
    g.soort, g.kleur = schoolgrond.verbeter(beeld(d['soort']), NR, g.x0, g.z0), beeld(d['kleur'])[..., :3]
    g.hoogte = lees_bak(os.path.join(DATA, 'harderhaven', 'hoogte.bin'))[0]['fijn'].reshape(1201, 1201)
    nat = g.soort[::2, ::2] == NR['sloot']
    nr, n = nd.label(nat)
    groot = np.flatnonzero(np.bincount(nr.ravel()) > 20000)      # het meer en de havens, geen sloten
    nat = np.isin(nr, groot[groot > 0])
    nat2 = nat.repeat(2, 0).repeat(2, 1)
    strook = wal_harderhaven.voor_de_wal(nat2, g.x0, g.z0) | wal_harderhaven.ondiep(nat2, g)      # in het spel staat hier water
    g.soort = np.where(strook, NR['sloot'], g.soort).astype(np.uint8)
    nat |= strook.reshape(nat.shape[0], 2, -1, 2).mean((1, 3)) >= 0.5
    g.water = np.where(nat, -nd.distance_transform_edt(nat), nd.distance_transform_edt(~nat) - 0.5).astype(np.float32)
    wal_harderhaven.tuinen(g, NR)
    wal_harderhaven.begroeid(g, NR)
    return g
