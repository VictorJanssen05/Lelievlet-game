"""Bomen langs de vaarroute die met hun stam in het water of door de beschoeiing staan: op de kant ernaast zetten, of weg als daar al een boom staat.

    ACHTERLAND_CACHE=<map van achterland_ophalen.py> python3 unreal/gereedschap/grond/bomen_droog.py
De bomenkaart geeft het midden van de kroon, en die hangt vaak over het water. Gaat uit van de muren en balken zelf (oeverlijn.py): de kaart met water
noemt langs de rand van een vak soms een hele straat water. Past "bomen" en "route_bomen" in Bron/scene.json aan. Draai dit na export.gd en sluis.py;
draai het nog een keer als hij in een hoek een boom naar de volgende muur schoof, tot hij niets meer verzet.
"""
import json, os
import numpy as np
from scipy.spatial import cKDTree

import oeverlijn
import soortkaart as K

PAD = os.path.join(K.BRON, 'scene.json')
BIJ = 4.0                   # m van de lijn: verder in het water is de kaart eerder fout dan de boom
KRAP, KANT = 0.7, 1.4       # m achter de lijn: dichterbij gaat de stam door de planken; daar komt hij te staan
VRIJ = 2.0                  # m tot een andere stam
DIEP = 0.03                 # m: zo ver staat de voet in de grond


def lijnen(g):
    """Punten op de waterlijn, en voor elk punt de richting naar het land. Alleen waar de kaart aan de ene kant land en aan de andere kant water heeft."""
    s = oeverlijn.stukken()
    p, wie = oeverlijn._punten(s)
    r = s[:, 2:4] - s[:, :2]
    n = np.column_stack([-r[:, 1], r[:, 0]]) / np.hypot(*r.T)[:, None]
    m = (s[:, :2] + s[:, 2:4]) / 2
    links, rechts = (g.op(g.soort == K.NR['sloot'], *(m + n * a).T, 2) for a in (2.0, -2.0))
    n *= np.where(links, -1.0, 1.0)[:, None]
    goed = (links != rechts)[wie]
    return p[goed], n[wie[goed]]


def droog(rijen, g, boom, p, n):
    P = np.array([[t[1], t[3]] for t in rijen])
    af, k = boom.query(P, distance_upper_bound=BIJ)
    bij = np.nonzero(np.isfinite(af))[0]
    langs = ((P[bij] - p[k[bij]]) * n[k[bij]]).sum(1)
    weg, verzet = set(), 0
    for i in bij[langs < KRAP]:
        q = p[k[i]] + n[k[i]] * KANT
        rest = np.delete(P, [i, *weg], 0)
        if np.hypot(*(rest - q).T).min() < VRIJ and af[i] > 0.3:
            weg.add(i)
            continue
        t = rijen[i]
        P[i] = t[1], t[3] = [round(float(a), 2) for a in q]
        t[2] = round(float(g.land(P[i:i + 1, 0], P[i:i + 1, 1])[0]) - DIEP, 2)
        verzet += 1
    return [t for i, t in enumerate(rijen) if i not in weg], verzet, len(weg)


def main():
    with open(PAD, encoding='utf-8') as f:
        tekst = f.read()
    d, g = json.loads(tekst), K.route()
    p, n = lijnen(g)
    boom = cKDTree(p)
    for k in ('bomen', 'route_bomen'):
        rijen, verzet, weg = droog(d[k], g, boom, p, n)
        print('%s: %d op de kant gezet, %d weg' % (k, verzet, weg))
        if verzet + weg:      # de rest van dit grote bestand blijft letter voor letter hetzelfde
            van = tekst.index('"%s":' % k) + len(k) + 3
            _, lang = json.JSONDecoder().raw_decode(tekst[van:])
            tekst = tekst[:van] + json.dumps(rijen, separators=(',', ':')) + tekst[van + lang:]
    json.loads(tekst)
    with open(PAD, 'w', encoding='utf-8', newline='') as f:
        f.write(tekst)


if __name__ == '__main__':
    main()
