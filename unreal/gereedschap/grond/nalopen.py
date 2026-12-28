"""Loopt alles na wat los op de grond staat, op allebei de kaarten, en herstelt wat niet klopt.

    python3 unreal/gereedschap/grond/nalopen.py [plas] [harderhaven]
- Een boom die zweeft of half in de grond zit, komt op de grond te staan. Struiken en bos in de verte alleen omlaag: die staan soms met opzet te diep,
  dan zie je alleen de kroon.
- Een boom in een vijver komt op de kant.
- Bomen, struiken en oeverplanten die door een brug of een huis steken gaan weg.
- Een lantaarn of stoplicht onder een brug hoort erop.
Gaat uit van de modellen zelf (Bron/*.glb), dus draai dit als laatste, na alles wat grond, planten of straatspullen maakt.
"""
import glob, json, os, sys
import numpy as np

import glb
import soortkaart as K

ZWEEFT, DIEP = 0.3, 0.5      # m naast de grond
VOET = 0.05                  # m in de grond
VRIJ, LAAG = 1.0, 6.0        # m: vanaf zo hoog is het een dak of een brugdek; onder een hoger dek groeit nog wel wat aan de oever
VAK = 4.0                    # m
GRONDEN = ('grond', 'grond_ver', 'ondergrond', 'route_rand', 'route_sluis', 'route_ver')
DAKEN = ('palet', 'gevel')
NAT = ('bodem', 'water')     # in ondergrond.glb: de bodem en het vlak van sloten en vijvers
ONDIEP = (-1.7, -0.1)        # m: in Harderhaven zitten land en bodem in een model; op die hoogte is het bodem, en dieper polder
OEVER = 10.0                 # m: zo ver mag een boom uit een vijver naar de kant


def modellen(b, naam):
    """Driehoeken die plat genoeg liggen om op te staan: van de grond, van daken en bruggen, en van de bodem van een vijver."""
    grond, dak, nat = [], [], []
    for pad in sorted(glob.glob(os.path.join(b, '*.glb'))):
        f = os.path.basename(pad)[:-4]
        weg = f.startswith('route_') and f[6:].isdigit()
        if not (weg or f in GRONDEN or f.startswith(('stad_', 'route_huizen'))) or (f == 'grond' and naam == 'plas'):
            continue
        for n, v, t in glb.lees(pad):
            q = v[t].astype(np.float32)
            k = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
            q = q[np.abs(k[:, 1]) > 0.35 * np.linalg.norm(k, axis=1)]
            (dak if n in DAKEN else nat if n in NAT else grond).append(q)
    return [np.concatenate(q) if q else np.zeros((0, 3, 3), np.float32) for q in (grond, dak, nat)]


def paren(T, P):
    """Van elke driehoek T en elk punt P (x, z) dat erin ligt: nummer van het punt en de hoogte daar."""
    c = np.floor(P / VAK).astype(np.int64)
    sleutel = c[:, 0] * 1000003 + c[:, 1]
    orde = np.argsort(sleutel, kind='stable')
    op = sleutel[orde]
    a, b = np.floor(T[..., [0, 2]].min(1) / VAK).astype(np.int64), np.floor(T[..., [0, 2]].max(1) / VAK).astype(np.int64)
    n = b - a + 1
    wie, hoog = [], []
    for stuk in np.array_split(np.arange(len(T)), max(1, int(n.prod(1).sum() // 4e6) + 1)):
        aantal = n[stuk].prod(1)
        t = np.repeat(stuk, aantal)
        i = np.arange(len(t)) - np.repeat(np.cumsum(aantal) - aantal, aantal)
        s = (a[t, 0] + i // n[t, 1]) * 1000003 + a[t, 1] + i % n[t, 1]
        van, tot = np.searchsorted(op, s, 'left'), np.searchsorted(op, s, 'right')
        t, van, m = t[tot > van], van[tot > van], (tot - van)[tot > van]
        k = orde[np.repeat(van, m) + np.arange(m.sum()) - np.repeat(np.cumsum(m) - m, m)]
        q, p = T[np.repeat(t, m)], P[k]
        e, f, g = q[:, 1] - q[:, 0], q[:, 2] - q[:, 0], p - q[:, 0][:, [0, 2]]
        d = e[:, 0] * f[:, 2] - f[:, 0] * e[:, 2]
        d = np.where(np.abs(d) < 1e-6, np.inf, d)
        u, v = (g[:, 0] * f[:, 2] - f[:, 0] * g[:, 1]) / d, (e[:, 0] * g[:, 1] - g[:, 0] * e[:, 2]) / d
        erin = (u > -1e-3) & (v > -1e-3) & (u + v < 1.001) & np.isfinite(d)
        wie.append(k[erin])
        hoog.append((q[:, 0, 1] + u * e[:, 1] + v * f[:, 1])[erin])
    return np.concatenate(wie), np.concatenate(hoog)


def naar_de_kant(P, grond):
    """Voor bomen in een vijver: de dichtstbijzijnde plek op het droge (x, y, z), of nan als die er niet is."""
    h = np.arange(16) * np.pi / 8
    af = np.arange(1.0, OEVER + 0.1, 0.5)
    stap = np.stack([np.outer(af, np.cos(h)).ravel(), np.outer(af, np.sin(h)).ravel()], 1)
    Q = (P[:, None, [0, 2]] + stap).reshape(-1, 2)
    y = np.full(len(Q), np.nan)
    wie, hoog = paren(grond, Q)
    y[wie] = hoog
    y = y.reshape(len(P), len(af), 16)
    droog = np.isfinite(y)
    droog[:, :-2] &= droog[:, 2:]      # de stam niet precies op de rand
    k = droog.reshape(len(P), -1).argmax(1)
    uit = np.column_stack([Q.reshape(len(P), -1, 2)[np.arange(len(P)), k], y.reshape(len(P), -1)[np.arange(len(P)), k]])[:, [0, 2, 1]]
    uit[~droog.any((1, 2))] = np.nan
    return uit


def lijsten(b):
    """naam, bestand, rijen, plaats van x in een rij."""
    for f in ('scene', 'struiken', 'struiken_route', 'bos', 'bos_route', 'waterkant', 'oever_ver', 'straat_route'):
        pad = os.path.join(b, f + '.json')
        if os.path.exists(pad):
            with open(pad, encoding='utf-8') as g:
                d = json.load(g)
            for k, v in ([('', d)] if isinstance(d, list) else d.items()):
                if v and (not k or f in ('waterkant', 'oever_ver') and isinstance(v, list) or k in ('bomen', 'route_bomen', 'lantaarn', 'stoplicht')):
                    yield f, k, pad, v, 0 if f in ('waterkant', 'oever_ver', 'straat_route') else 1


def bewaar(pad, k, rijen):
    with open(pad, encoding='utf-8') as f:
        tekst = f.read()
    nieuw = json.dumps(rijen, separators=(',', ':'))
    if k:      # de rest van het bestand blijft letter voor letter hetzelfde
        van = tekst.index('"%s":' % k) + len(k) + 3
        van += len(tekst[van:]) - len(tekst[van:].lstrip())
        _, lang = json.JSONDecoder().raw_decode(tekst[van:])
        nieuw = tekst[:van] + nieuw + tekst[van + lang:]
    json.loads(nieuw)
    with open(pad, 'w', encoding='utf-8', newline='') as f:
        f.write(nieuw)


def loop(naam):
    b = K.BRON if naam == 'plas' else os.path.join(K.BRON, naam)
    alles = list(lijsten(b))
    P = np.array([[float(r[x]), float(r[x + 1]), float(r[x + 2])] for *_, v, x in alles for r in v])
    grond, dak, nat = modellen(b, naam)
    af = np.full(len(P), np.inf)      # y min de grond die er het dichtst bij ligt
    wie, y = paren(grond, P[:, [0, 2]])
    goed = (y < ONDIEP[0]) | (y > ONDIEP[1]) if naam == 'harderhaven' else np.ones(len(y), bool)
    wie, y = wie[goed], y[goed]
    d = P[wie, 1] - y
    o = np.argsort(-np.abs(d), kind='stable')
    af[wie[o]] = d[o]
    vijver = np.zeros(len(P), bool)
    vijver[paren(nat, P[:, [0, 2]])[0]] = True
    vijver &= ~np.isfinite(af)
    voet = np.where(np.isfinite(af), P[:, 1] - np.where(np.isfinite(af), af, 0.0), P[:, 1])
    wie, y = paren(dak, P[:, [0, 2]])
    boven = y > voet[wie] + VRIJ
    top, laagst = np.full(len(P), -np.inf), np.full(len(P), np.inf)
    np.maximum.at(top, wie[boven], y[boven])
    np.minimum.at(laagst, wie[boven], y[boven])
    dek = np.full(len(P), np.nan)
    if naam == 'plas':
        with open(os.path.join(b, 'route.json')) as f:
            bruggen = json.load(f)['bruggen']
        import shapely
        for q in bruggen:
            v = np.array(q['vlak'])
            dek[shapely.contains_xy(shapely.make_valid(shapely.Polygon(v)), P[:, 0], P[:, 2])] = q['boven'] + K.peil(v[:, 0].mean())
    i = 0
    for f, k, pad, v, x in alles:
        s = slice(i, i + len(v))
        i += len(v)
        a, g, uit, verzet = af[s], voet[s], [], 0
        if f == 'straat_route':
            nieuw = np.where(np.isfinite(dek[s]) & (P[s, 1] < dek[s] - VRIJ), dek[s], P[s, 1])
            houd = np.ones(len(v), bool)
        else:
            houd = ~np.isfinite(top[s]) if f not in ('waterkant', 'oever_ver') else ~(laagst[s] - g < LAAG)
            mis = np.isfinite(a) & ((a > ZWEEFT) | (a < -DIEP) & (f == 'scene'))
            if k == 'bomen' and vijver[s].any():
                q = np.nonzero(vijver[s])[0]
                kant = naar_de_kant(P[s][q], grond)
                houd[q] &= np.isfinite(kant[:, 0])
                for j, w in zip(q, kant):
                    if houd[j]:
                        v[j][x], v[j][x + 2], g[j], mis[j] = round(float(w[0]), 2), round(float(w[2]), 2), w[1], True
            nieuw = np.where(mis & (f not in ('waterkant', 'oever_ver')), g - VOET, P[s, 1])
        for r, h, y, oud in zip(v, houd, nieuw, P[s, 1]):
            if h:
                if abs(y - oud) > 1e-3:
                    r[x + 1] = round(float(y), 2)
                    verzet += 1
                uit.append(r)
        if verzet or len(uit) < len(v):
            print('%s %s %s: %d op de grond of op de brug gezet, %d weg van %d' % (naam, f, k, verzet, len(v) - len(uit), len(v)))
            bewaar(pad, k, uit)


if __name__ == '__main__':
    for n in sys.argv[1:] or ('plas', 'harderhaven'):
        loop(n)
