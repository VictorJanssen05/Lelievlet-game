"""Maakt Bron/beschoeiing.json en Bron/beschoeiing_<nr>.glb: een echte houten beschoeiing van losse planken, met ronde palen ervoor en een dekplank erop.

    OMGEVING_CACHE=<map> python3 unreal/gereedschap/grond/beschoeiing.py      (opnieuw na een export van stad_*.glb; de effen balk daaruit blijft erachter zitten)
Plas: de lijnen "walbescherming" en "damwand" van de gemeentekaart. Vaarroute: de houten stukken uit oeverlijn.py. Niet bij de haven van Maasgroep 18, de sluizen en de vier eilanden met boomstammen (boomstammen.py).
Harderhaven: dezelfde lijnen uit wal_harderhaven.py, in Bron/harderhaven/beschoeiing.json. Niet bij de zeilschool.
Rij: [model, x, y, z, draai, lengte]; y is het verschil met de rand van de plas (0,30 m), lengte rekt het model een beetje. Python/plas/beschoeiing.py zet ze neer.
"""
import glob, json, os, struct, sys
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', 'steigers'), os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import numpy as np
import shapely
from scipy.spatial import cKDTree

import boomstammen
import glb
import soortkaart as K
from hoogte import Hoogte
from oeverrand import randlijnen
from planken import Hout
import wal_harderhaven
from waterkant import BRON, HAVEN, bij_sluis

TOP = 0.30                  # m, bovenkant van de effen balk
BALK = 0.07                 # m, halve dikte daarvan; hij blijft staan als grond achter de planken
PLANK, DIK, KIER = 0.165, 0.035, 0.007
PAAL = 0.055                # m, straal
# lengte van elk model (m), waar de palen staan en waar elke rij planken een naad heeft
MODELLEN = [(2.4, (0.0, 0.8, 1.6), (None, 0.8, 1.6, None)), (2.4, (0.0, 0.8, 1.6), (1.6, None, 0.8, None)), (2.4, (0.0, 0.8, 1.6), (0.8, 1.6, None, 0.8)),
            (1.6, (0.0, 0.8), (None, 0.8, None, 0.8)), (0.8, (0.0,), (None,) * 4), (0.4, (), (None,) * 4)]
SCHOOL = (-475.0, -325.0, -475.0, -365.0)      # x van, x tot, z van, z tot: het terrein van de zeilschool in Harderhaven heeft zijn eigen kade
BOCHT = 0.05                # m, zo ver mag een recht stuk van de echte lijn afwijken


def model(nr):
    """+x is naar het water, de planken lopen langs z."""
    lang, palen, naden = MODELLEN[nr]
    h, r = Hout(nr + 40), np.random.default_rng(nr + 70)

    def plank(x0, x1, z0, z1, onder, boven, scheef=0.0):
        om = np.array([(x0, z0 + KIER / 2), (x1, z0 + KIER / 2), (x1 + scheef, z1 - KIER / 2), (x0 + scheef, z1 - KIER / 2)])
        h.prisma(om, onder, boven, (0.0, 1.0), 0.0, True)
    for rij, naad in enumerate(naden):
        boven = TOP - 0.012 - rij * (PLANK + KIER)
        eind = [-lang / 2] + ([naad - lang / 2] if naad else []) + [lang / 2]
        for a, b in zip(eind, eind[1:]):
            uit = BALK + 0.004 + r.uniform(0, 0.008)      # nooit helemaal vlak
            plank(uit, uit + DIK, a, b, boven - PLANK, boven - r.uniform(0, 0.005), r.uniform(-0.003, 0.003))
    for z in palen:
        h.paal((BALK + DIK + 0.012 + PAAL, z - lang / 2), PAAL + r.uniform(-0.004, 0.006), -1.3, TOP - 0.004 - r.uniform(0, 0.012), 14)
    plank(-BALK - 0.02, BALK + DIK + 0.012 + 2 * PAAL + 0.02, -lang / 2, lang / 2, TOP, TOP + 0.034)      # dekplank, over de palen heen
    return h.deel('steigerhout')


def stukken(punten, r):
    """Verdeelt een lijn (n, 2), een punt per 0,1 m, in zo lang mogelijke rechte stukken: [(model, midden, richting, rek)]."""
    uit, i, n = [], 0, len(punten)
    while i < n - 3:
        for lang in (2.4, 1.6, 0.8, 0.4):
            j = min(i + round(lang * 10), n - 1)
            a, b = punten[i], punten[j]
            l = float(np.hypot(*(b - a)))
            if l < 0.05:
                continue
            t = (b - a) / l
            if np.abs((punten[i:j + 1] - a) @ [-t[1], t[0]]).max() < BOCHT or lang == 0.4:
                break
        if l < 0.05:
            i = j
            continue
        maten = [m[0] for m in MODELLEN]
        dicht = min(maten, key=lambda m: abs(np.log(l / m)))
        nr = int(r.choice([k for k, m in enumerate(maten) if m == dicht]))
        uit.append((nr, (a + b) / 2, t, l / dicht))
        i = j
    return uit


def met_kant(v, goed, water):
    """De goede stukken van een lijn, met de kant van het water. water: functie van punten naar m tot het water (min is nat)."""
    for deel in np.split(np.arange(len(v)), np.nonzero(np.diff(goed))[0] + 1):
        if goed[deel[0]] and len(deel) > 4:
            w = v[deel]
            t = np.gradient(w, axis=0)
            n = np.column_stack([-t[:, 1], t[:, 0]]) / np.maximum(np.hypot(*t.T), 1e-6)[:, None]
            yield w, 1.0 if (water(w - n) - water(w + n)).mean() > 0 else -1.0, 0.0


def in_vak(v, vak):
    return (v[:, 0] > vak[0]) & (v[:, 0] < vak[1]) & (v[:, 1] > vak[2]) & (v[:, 1] < vak[3])


def lijnen_plas():
    H = Hoogte(shapely.box(-9999, -9999, -9998, -9998))
    for q in randlijnen(H):
        if q.length < 0.4:
            continue
        v = shapely.get_coordinates(shapely.line_interpolate_point(q, np.append(np.arange(0, q.length, 0.1), q.length)))[:, :2]
        yield from met_kant(v, (np.abs(v).max(1) < 1195) & (np.abs(H.sdf(v)) < 2.2) & ~in_vak(v, HAVEN) & ~bij_sluis(v) & ~boomstammen.erbij(v), H.sdf)


def lijnen_harderhaven():
    g = K.harderhaven()
    water = lambda p: g.op(g.water, p[:, 0], p[:, 1], 1)
    for q in wal_harderhaven.lijnen(('damwand', 'walbescherming')):
        v = wal_harderhaven.op_afstand(q, 0.1)
        yield from met_kant(v, (np.abs(v).max(1) < 1195) & (np.abs(water(v)) < 2.2) & ~in_vak(v, SCHOOL), water)


def lijnen_route():
    s, land = K.route().muren
    for (x0, z0, x1, z1, kade, top, *_), n in zip(s, land):
        a, b = np.array([x0, z0]), np.array([x1, z1])
        l = np.hypot(*(b - a))
        if kade or l < 0.2 or top > K.peil(np.array([x0]))[0] + 0.6 or bij_sluis(np.array([a]))[0]:
            continue
        t = (b - a) / l
        yield a + (b - a) * np.linspace(0, 1, max(round(l * 10), 4) + 1)[:, None], 1.0 if np.array([-t[1], t[0]]) @ n < 0 else -1.0, top - TOP


def oude_palen(plekken, patronen, peil):
    """De palen van de effen balk staken 8 cm boven de rand uit: die komen gelijk met de rand, onder de dekplank."""
    boom, n = cKDTree(plekken), 0
    for pad in sorted(q for p in patronen for q in glob.glob(os.path.join(BRON, p))):
        b = bytearray(open(pad, 'rb').read())
        k = struct.unpack('<I', b[12:16])[0]
        j = json.loads(b[20:20 + k])
        for i in {p['attributes']['POSITION'] for m in j['meshes'] for p in m['primitives'] if j['materials'][p['material']]['name'] == 'palet'}:
            a = j['accessors'][i]
            v = np.frombuffer(b, '<f4', a['count'] * 3, 28 + k + j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, 3)      # schrijft in b
            water = peil(v[:, 0])
            q = np.nonzero(np.abs(v[:, 1] - water - 0.38) < 0.006)[0]
            q = q[boom.query(v[q][:, [0, 2]])[0] < 0.4]
            v[q, 1] = water[q] + TOP
            n += len(q)
        with open(pad, 'wb') as f:
            f.write(b)
    print(n, 'punten van oude palen verlaagd')


def leg(lijsten, r, naam, patronen, peil):
    """Legt de stukken langs de lijnen, schrijft Bron/<naam> en zet de oude palen in de stadsdelen eronder."""
    uit, langs, lang = [], [], 0.0
    for lijst in lijsten:
        for v, kant, y in lijst:
            for nr, m, t, rek in stukken(v, r):
                w = np.array([-t[1], t[0]]) * kant      # naar het water
                uit.append([nr, *(round(float(q), 3) for q in (m[0], y, m[1])), round(float(np.degrees(np.arctan2(-w[1], w[0]))), 2), round(rek, 3)])
                lang += rek * MODELLEN[nr][0]
                langs.append(m + t * rek * MODELLEN[nr][0] * np.linspace(-0.5, 0.5, 8)[:, None])
        print(naam, len(uit), 'stukken,', round(lang), 'm')
    with open(os.path.join(BRON, naam), 'w') as f:
        json.dump(uit, f, separators=(',', ':'))
    oude_palen(np.concatenate(langs), patronen, peil)


def main():
    leg((lijnen_plas(), lijnen_route()), np.random.default_rng(12), 'beschoeiing.json', ('stad_*.glb', 'route_[0-9]*.glb'), K.peil)
    leg((lijnen_harderhaven(),), np.random.default_rng(13), 'harderhaven/beschoeiing.json', ('harderhaven/stad_*.glb',), np.zeros_like)
    for nr in range(len(MODELLEN)):
        d = model(nr)
        glb.schrijf(os.path.join(BRON, 'beschoeiing_%d.glb' % nr), 'beschoeiing_%d' % nr, [d])
        print('model', nr, len(d[4]), 'driehoeken')


if __name__ == '__main__':
    main()
