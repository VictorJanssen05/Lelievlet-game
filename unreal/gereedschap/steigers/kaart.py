"""Botsen en lopen laten kloppen met de nieuwe steigers: "obstakels" in scene.json en de vakjes van 25 cm in loopkaart.bin."""
import json, math, os, struct
import numpy as np

N, VAK, TEGEL, NIETS = 1201, 0.25, 64, -32768      # zie export/lopen.gd


def _afstand(x, z, c):
    a, b = np.array(c[:2]), np.array(c[2:4])
    e = b - a
    t = np.clip(((x - a[0]) * e[0] + (z - a[1]) * e[1]) / max(e @ e, 1e-9), 0, 1)
    return np.hypot(x - a[0] - e[0] * t, z - a[1] - e[1] * t)


def obstakels(map_, ruil, oud, nieuw):
    """ruil: [(oude, nieuwe)] op dezelfde plek in de lijst; oud: gaan weg; nieuw: komen achteraan. Elk is [x, z, x, z, straal]."""
    pad = os.path.join(map_, 'scene.json')
    with open(pad, encoding='utf-8') as f:
        s = json.load(f)
    sleutel = lambda c: tuple(round(round(float(w), 3), 2) for w in c[:5])      # eerst zoals het in het bestand staat, anders vindt een volgende keer hem niet terug
    wissel, weg = {sleutel(o): n for o, n in ruil}, {sleutel(c) for c in oud + nieuw}
    uit, tel = [], [0, 0, 0]
    for c in s['obstakels']:
        k = sleutel(c)
        if k in weg:
            tel[1] += 1
            continue
        if k in wissel:
            c[:5] = [round(float(w), 3) for w in wissel[k]]
            tel[0] += 1
        uit.append(c)
    rest = len(uit[0]) - 5 if uit else 0
    uit += [[round(float(w), 3) for w in c] + [0.0] * rest for c in nieuw]
    s['obstakels'] = uit
    with open(pad, 'w', encoding='utf-8') as f:
        json.dump(s, f, ensure_ascii=False, separators=(',', ':'))
    print('  obstakels: %d verschoven, %d oude weg, %d nieuw' % (tel[0], tel[1], len(nieuw)))
    return s


def loopkaart(map_, oud, nieuw):
    """oud: [(capsule, hoogte in mm)] waar geen dek meer ligt; nieuw: [(Polygon, hoogte in mm)]."""
    from shapely import contains_xy
    pad = os.path.join(map_, 'loopkaart.bin')
    b = open(pad, 'rb').read()
    kop = N * N * 2
    n = struct.unpack('<i', b[kop:kop + 4])[0]
    maat = 4 + TEGEL * TEGEL * 2
    tegels = {}
    for i in range(n):
        p = kop + 4 + i * maat
        tegels[struct.unpack('<hh', b[p:p + 4])] = np.frombuffer(b, '<i2', TEGEL * TEGEL, p + 4).reshape(TEGEL, TEGEL).copy()
    midden = (np.arange(TEGEL) + 0.5) * VAK
    leeg = NIETS

    def vakken(x0, z0, x1, z1, maak):
        for ty in range(math.floor(z0 / 16), math.floor(z1 / 16) + 1):
            for tx in range(math.floor(x0 / 16), math.floor(x1 / 16) + 1):
                if (tx, ty) not in tegels:
                    if not maak:
                        continue
                    tegels[tx, ty] = np.full((TEGEL, TEGEL), leeg, '<i2')
                yield tegels[tx, ty], *np.meshgrid(tx * 16 + midden, ty * 16 + midden)
    weg = 0
    for c, mm in oud:
        r = c[4] + 0.01
        for t, x, z in vakken(min(c[0], c[2]) - r, min(c[1], c[3]) - r, max(c[0], c[2]) + r, max(c[1], c[3]) + r, False):
            m = (_afstand(x, z, c) <= r) & ((t & ~1) == (mm & ~1))
            t[m] = NIETS | (t[m] & 1)
            weg += int(m.sum())
    erbij = 0
    for g, mm in nieuw:
        for t, x, z in vakken(*g.bounds, True):
            m = contains_xy(g, x, z) & ((t & ~1) == NIETS)      # een kade of helling die er al ligt, gaat voor
            t[m] = (mm & ~1) | (t[m] & 1)
            erbij += int(m.sum())
    tegels = {k: t for k, t in tegels.items() if (t != NIETS).any()}
    with open(pad, 'wb') as f:
        f.write(b[:kop] + struct.pack('<i', len(tegels)) + b''.join(struct.pack('<hh', *k) + t.astype('<i2').tobytes() for k, t in tegels.items()))
    print('  loopkaart: %d vakjes weg, %d erbij, %d tegels (was %d)' % (weg, erbij, len(tegels), n))
