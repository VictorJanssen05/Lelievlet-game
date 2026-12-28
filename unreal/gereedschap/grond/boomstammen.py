"""Maakt Bron/boomstammen.json: de stammen die in een rij om vier eilanden van de Kralingse Plas liggen, in plaats van een gewone beschoeiing.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/boomstammen.py      (na waterkant.py; daarna beschoeiing.py en strand.py)
De lijnen zijn overgetekend van de luchtfoto (PDOK), met de gaten die daar ook zitten. Waar een boom over het water hangt zie je de rij niet; daar loopt hij door.
De effen balk uit stad_*.glb zakt bij deze eilanden onder water en beschoeiing.py legt er geen planken. Je vaart ertegenaan: ze staan in "obstakels" van scene.json.
Rij: [model, x, y, z, draai, lengte, dikte]. Python/plas/boomstammen.py zet ze neer, meubels/boomstam.py maakt de modellen. Nog een keer draaien kan geen kwaad.
"""
import functools, glob, json, os, struct, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely

import raster as R

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
LANG = 5.6                # m, lengte van het model
STRAAL = 0.171            # m, waar je tegenaan vaart; aan dit getal herkennen we onze eigen obstakels
VRIJ = 0.28               # m, zo ver ligt het hart van een stam minstens van de wal
# per eiland de stukken rij, (x, z) in m
LIJNEN = {
    'maasgroep': [[(-498.0, -13.4), (-501.1, -15.2), (-502.4, -18.5), (-501.9, -21.5), (-500.9, -24.0), (-499.4, -28.0), (-498.2, -31.0), (-498.6, -36.0), (-498.4, -41.0), (-496.8, -46.0),
                   (-493.0, -49.3), (-488.0, -50.3), (-483.0, -50.0), (-479.4, -47.2), (-477.3, -44.5), (-476.7, -41.0), (-477.4, -38.4), (-478.4, -36.2)],
                  [(-479.4, -33.0), (-480.8, -28.0), (-482.5, -23.0), (-485.0, -19.4), (-487.2, -15.4), (-490.0, -13.0), (-494.0, -12.4), (-497.6, -13.2)]],
    'midden': [[(-123.5, 342.2), (-120.0, 342.3), (-116.0, 343.0), (-112.0, 344.2), (-105.0, 347.5), (-100.0, 350.0), (-97.0, 352.6), (-93.4, 354.4), (-88.0, 357.0), (-85.0, 361.0), (-84.3, 367.0)],
               [(-86.2, 373.0), (-91.0, 376.4), (-95.5, 377.8), (-100.0, 377.5), (-104.5, 375.5), (-108.0, 373.0), (-112.5, 370.8), (-118.5, 370.1), (-122.3, 368.0), (-126.5, 364.7), (-129.2, 363.2),
                (-131.2, 358.0), (-131.4, 352.4), (-130.2, 348.5), (-127.7, 344.5), (-124.0, 342.4)]],
    'west': [[(-366.9, -270.0), (-369.8, -265.0), (-371.5, -262.2), (-374.7, -259.0), (-377.5, -255.0), (-379.9, -250.6), (-383.2, -245.4), (-386.3, -240.5), (-388.2, -237.0), (-391.2, -231.8),
              (-392.1, -229.3), (-394.0, -225.2), (-395.3, -223.3), (-396.5, -220.0), (-398.4, -215.0), (-400.3, -210.2), (-401.7, -207.0), (-403.3, -202.5), (-405.0, -198.0), (-405.8, -194.5),
              (-405.8, -191.0), (-403.7, -187.0), (-401.7, -185.0), (-399.3, -184.1)],
             [(-396.0, -184.1), (-392.4, -184.9), (-388.0, -187.2), (-385.9, -188.1), (-383.0, -190.3), (-381.3, -192.5), (-379.3, -194.9), (-376.8, -198.0), (-375.8, -201.0), (-374.3, -204.2),
              (-372.8, -208.5), (-371.8, -213.0), (-370.6, -218.0), (-369.4, -222.0), (-368.3, -227.0), (-366.7, -231.0), (-365.1, -235.0), (-363.8, -239.7), (-362.0, -243.5), (-360.3, -247.3)],
             [(-357.3, -252.5), (-354.2, -258.8)], [(-357.4, -265.3), (-353.7, -268.4)], [(-356.6, -270.0), (-363.4, -271.6), (-366.4, -270.4)]],
    'zuid': [[(-160.5, 445.4), (-163.4, 450.0), (-163.4, 458.0), (-161.6, 465.0), (-159.4, 471.5), (-156.2, 477.9), (-153.5, 478.7), (-150.0, 480.0), (-145.0, 483.5), (-141.0, 487.0), (-137.7, 490.4),
              (-132.5, 492.9)],
             [(-127.3, 495.8), (-121.8, 499.7), (-116.0, 502.0)], [(-107.5, 507.6), (-101.5, 510.2), (-97.0, 513.6), (-91.0, 519.0), (-83.0, 523.5), (-77.0, 528.5), (-69.0, 533.0), (-60.0, 535.2),
              (-53.0, 533.7), (-47.0, 533.5), (-41.2, 532.7), (-36.0, 529.5), (-34.0, 524.0), (-37.0, 517.5), (-41.5, 513.5), (-44.2, 511.8), (-49.0, 509.3), (-55.0, 505.8), (-60.0, 502.5),
              (-66.0, 499.5), (-69.0, 497.8), (-76.0, 492.5), (-85.0, 485.5), (-97.0, 478.0), (-106.0, 473.2), (-111.5, 470.0), (-115.0, 468.5), (-119.0, 466.3), (-121.5, 464.0), (-124.5, 462.2),
              (-129.0, 460.8), (-133.5, 458.6), (-138.5, 456.0), (-144.0, 452.5), (-149.0, 449.0), (-152.5, 447.7), (-157.0, 444.9)]],
}


@functools.lru_cache
def eilanden():
    return shapely.union_all([shapely.MultiPoint([p for lijn in s for p in lijn]).convex_hull.buffer(1.0) for s in LIJNEN.values()])


def erbij(p):
    """Welke punten (n, 2) horen bij een eiland met boomstammen."""
    return shapely.intersects_xy(eilanden(), p[:, 0], p[:, 1])


@functools.lru_cache
def land():
    """Het droge stuk van de vier eilanden: de grond van het spel volgt hier de gemeentekaart."""
    return eilanden().difference(shapely.union_all([g for g, _ in R.lees_bgt('waterdeel', 0)]))


def hoogste(p):
    """Hoe hoog (m) de grond op de eilanden hooguit is: aan de rand gelijk met het water en dan schuin omhoog. Verder dan 2 m van het water maakt het niet uit."""
    q = shapely.points(p)
    d = np.where(shapely.intersects(land(), q), shapely.distance(shapely.boundary(land()), q), 0.0)
    return np.where(erbij(p) & (d < 2.0), 0.02 + 0.11 * d, np.inf)


def leg(r):
    uit = []
    for stukken in LIJNEN.values():
        midden = np.mean([p for q in stukken for p in q], 0)
        wal = shapely.box(*(midden - 90), *(midden + 90)).intersection(land())
        for q in stukken:
            lijn = shapely.LineString(q)
            s = 0.0
            while lijn.length - s > 1.5:
                for l in np.arange(r.uniform(4.6, 6.8), 2.4, -0.5):      # in een krappe bocht een kortere
                    l = min(l, lijn.length - s)
                    a, b = (shapely.get_coordinates(lijn.interpolate(t))[0] for t in (s, s + l))
                    t = (b - a) / np.hypot(*(b - a))
                    n = np.array([-t[1], t[0]])
                    kant = [wal.intersection(shapely.Polygon([a, b, b + n * q, a + n * q])).area for q in (4, -4)]
                    if kant[0] > kant[1]:
                        n = -n      # van het eiland af
                    uit_de_wal = next(i * 0.05 for i in range(60) if wal.distance(shapely.LineString([a + n * i * 0.05, b + n * i * 0.05])) >= VRIJ)
                    if uit_de_wal < 0.3:
                        break
                s += l + (r.uniform(0.0, 0.25) if r.random() < 0.8 else r.uniform(0.4, 0.9))
                a, b = a + n * uit_de_wal, b + n * uit_de_wal
                if r.random() < 0.5:
                    a, b = b, a      # het dikke eind niet altijd aan dezelfde kant
                uit.append((a, b, r.uniform(-0.09, 0.0), int(r.integers(3)), r.uniform(0.85, 1.15)))
    return uit


def balk_weg():
    n = 0
    for pad in glob.glob(os.path.join(BRON, 'stad_*.glb')):
        b = bytearray(open(pad, 'rb').read())
        k = struct.unpack('<I', b[12:16])[0]
        j, hier = json.loads(b[20:20 + k]), 0
        for i in {p['attributes']['POSITION'] for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'palet'}:
            a = j['accessors'][i]
            v = np.frombuffer(b, '<f4', a['count'] * 3, 28 + k + j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3)      # schrijft in b
            m = (np.abs(v[:, 1]) < 0.95) & erbij(v[:, [0, 2]].astype(float))
            v[m, 1] -= 3.0
            hier += int(m.sum())
        if hier:
            with open(pad, 'wb') as f:
                f.write(b)
        n += hier
    print(n, 'punten van de effen balk onder water')


def botsen(stammen):
    pad = os.path.join(BRON, 'scene.json')
    with open(pad, encoding='utf-8', newline='') as f:
        tekst = f.read()
    kop = '"obstakels":'
    van = tekst.index(kop) + len(kop)
    oud, lang = json.JSONDecoder().raw_decode(tekst[van:])
    rij = [q for q in oud if q[4] != STRAAL] + [[*(round(float(w), 3) for p in (a, b) for w in p), STRAAL, 0.0] for a, b, *_ in stammen]
    with open(pad, 'w', encoding='utf-8', newline='') as f:
        f.write(tekst[:van] + json.dumps(rij, separators=(',', ':')) + tekst[van + lang:])
    print(len(oud), '->', len(rij), 'obstakels')


def zakken():
    """Bomen, struiken en oevergras op de eilanden staan op de schuine oever, niet erboven."""
    def lager(rijen, i):
        if not rijen:
            return 0
        a = np.array([q[i:i + 3] for q in rijen], float)
        y = hoogste(a[:, [0, 2]])
        for k in np.flatnonzero(y < a[:, 1] - 1e-3):
            rijen[k][i + 1] = round(float(y[k]), 3)
        return int((y < a[:, 1] - 1e-3).sum())
    n = 0
    for naam in ('scene', 'struiken', 'bos', 'waterkant'):
        pad = os.path.join(BRON, naam + '.json')
        with open(pad, encoding='utf-8') as f:
            tekst = f.read()
        d = json.loads(tekst)
        if naam == 'waterkant':
            hier = sum(lager(r, 0) for r in d.values())
        else:
            hier = lager(d['bomen'] if naam == 'scene' else d, 1)
        if hier and naam == 'scene':      # de rest van dit grote bestand blijft letter voor letter hetzelfde
            van = tekst.index('"bomen":') + 8
            _, lang = json.JSONDecoder().raw_decode(tekst[van:])
            tekst = tekst[:van] + json.dumps(d['bomen'], separators=(',', ':')) + tekst[van + lang:]
        elif hier:
            tekst = json.dumps(d, separators=(',', ':'))
        if hier:
            with open(pad, 'w', encoding='utf-8', newline='') as f:
                f.write(tekst)
        n += hier
    print(n, 'planten op de schuine oever gezet')


def main():
    stammen = leg(np.random.default_rng(23))
    rijen = []
    for a, b, y, nr, dik in stammen:
        t, m = b - a, (a + b) / 2
        rijen.append([nr, *(round(float(q), 3) for q in (m[0], y, m[1])), round(float(np.degrees(np.arctan2(-t[1], t[0]))), 2), round(float(np.hypot(*t)) / LANG, 3), round(dik, 3)])
    with open(os.path.join(BRON, 'boomstammen.json'), 'w') as f:
        json.dump(rijen, f, separators=(',', ':'))
    print(len(rijen), 'stammen, samen', round(sum(q[5] for q in rijen) * LANG), 'm')
    balk_weg()
    botsen(stammen)
    zakken()


if __name__ == '__main__':
    main()
