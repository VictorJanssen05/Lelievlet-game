"""3D BAG (3dbag.nl, CC BY 4.0): één tegel ophalen, de nodige panden eruit halen en het grote bestand weer weggooien.

Dichtbij (vierkant plek.RAND): LoD2.2 met echte daken. Verder: alleen hoge gebouwen, als LoD1.3 (blokken met delen).
"""
import gzip, math, os, pickle, sqlite3, struct
import numpy as np
import plek
from ophalen import haal

ATTR = ['b3_dak_type', 'b3_gebouwpositie', 'b3_bouwlagen', 'b3_aantal_vbo', 'b3_opp_grond', 'b3_h_gebouw', 'b3_z_maaiveld', 'b3_z_max', 'b3_z_dak_70p',
        'oorspronkelijkbouwjaar', 'identificatie']


def ringen(b):
    """GeoPackage-vlak -> lijst ringen van (n, 3); zelf gelezen omdat de ringen niet altijd gesloten zijn."""
    p = 8 + {0: 0, 1: 32, 2: 48, 3: 48, 4: 64}[(b[3] >> 1) & 7]
    e = '<' if b[p] else '>'
    n = struct.unpack_from(e + 'I', b, p + 5)[0]
    p += 9
    uit = []
    for _ in range(n):
        m = struct.unpack_from(e + 'I', b, p)[0]
        a = np.frombuffer(b, e + 'f8', m * 3, p + 4).reshape(m, 3)
        p += 4 + 24 * m
        if m > 1 and np.allclose(a[0], a[-1]):
            a = a[:-1]
        if len(a) >= 3:
            uit.append(a.astype(np.float64))
    return uit


def tegel(w):
    naam, url = w
    doel = os.path.join(plek.CACHE, 'panden', naam.replace('/', '-') + '.pkl')
    if os.path.exists(doel):
        return len(pickle.load(open(doel, 'rb')))
    os.makedirs(os.path.dirname(doel), exist_ok=True)
    pad = haal(url, os.path.join(plek.CACHE, 'bag', naam.replace('/', '-') + '.gpkg.gz'))
    if open(pad, 'rb').read(2) == b'\x1f\x8b':       # soms nog ingepakt, soms al door de verbinding uitgepakt
        with gzip.open(pad) as f, open(pad + '.u', 'wb') as g:
            g.write(f.read())
        os.replace(pad + '.u', pad)
    c = sqlite3.connect(pad)
    c.execute('create index i_sem on semantics (cityobject_id)')
    x0, y0, x1, y1 = plek.rd_vak(plek.RAND)
    kinderen = {}
    for a, b in c.execute('select parent_id, child_id from cityobject_hierarchy'):
        kinderen.setdefault(a, []).append(b)
    uit = []
    kol = ', '.join('attribute__' + a for a in ATTR)
    for r in c.execute('select cityobject_id, geom, %s from building_multisurface_lod0' % kol).fetchall():
        a = dict(zip(ATTR, r[2:]))
        try:
            i = 8 + 32
            xm, ym = struct.unpack_from('<4d', r[1], 8)[0::2]
        except Exception:
            continue
        if a['b3_z_maaiveld'] is None or a['b3_z_max'] is None:
            continue
        dicht = x0 < xm < x1 and y0 < ym < y1
        d = math.hypot(xm - plek.OORSPRONG[0], ym - plek.OORSPRONG[1])
        h = a['b3_z_max'] - a['b3_z_maaiveld']
        if not dicht and (d > plek.SKYLINE or h < 14.0 + (plek.SKYLINE_MIN_H - 14.0) * min(1.0, (d - 2000.0) / 5000.0)):
            continue
        vl = []
        for k in kinderen.get(r[0], []):
            for t, g in c.execute("select semantic_type, geom from semantics where cityobject_id = ? and geometry_lod = ? and semantic_type != 'GroundSurface'",
                                  (k, '2.2' if dicht else '1.3')):
                vl.append((t[0], ringen(g)))
        if vl:
            a.update(x=xm, y=ym, dicht=dicht, vlakken=vl)
            uit.append(a)
    c.close()
    os.remove(pad)
    pickle.dump(uit, open(doel, 'wb'))
    return len(uit)
