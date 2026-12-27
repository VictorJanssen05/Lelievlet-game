"""Zet de ruige rand langs de vaarroute (Boezem, Schiekanaal, Schie en Coolhaven) in Bron/waterkant.json: hoge halmen en bloemen waar de luchtfoto groen is.

    ACHTERLAND_CACHE=<map> python3 unreal/gereedschap/grond/waterkant_route.py      (na waterkant.py; opnieuw draaien mag)
Ook tussen de stenen van een kade: langs de Coolhaven groeit in het echt een groene strook buiten het pad. Niet bij de sluizen, steigers en bruggen.
"""
import json, os
import numpy as np

import luchtfoto
import oeverlijn
import soortkaart as K
from groen_buiten import BRON, bouwsels, golven, nabij
from soortkaart import NR
from waterkant import bij_sluis
from waterkant_harderhaven import BLOEMEN, rijen, strooi

STROOK, STEEN = 3.0, 1.6                # m van het water: ruige rand op gras, en op een kade
GROEN, FEL = 0.02, 0.055                # zo groen begint het, en zo groen is het vol
DICHT, BLOEM, OP_STEEN = 0.55, 0.13, 0.7      # planten per m2, en op steen zo veel minder
STEIGER = 1.5                           # m vrij
ZACHT = ('gras', 'bosgrond', 'planten', 'sloot', 'pad', 'erf')
HARD = ('plein', 'stoep', 'klinkers')


def main():
    g, r = K.route(), np.random.default_rng(43)
    groen, _ = luchtfoto.kaarten(g)
    vol = np.clip((np.nan_to_num(groen, nan=-1.0) - GROEN) / (FEL - GROEN), 0, 1)
    soort = g.soort[::2, ::2]
    zacht = (g.water > 0.1) & (g.water < STROOK) & np.isin(soort, [NR[q] for q in ZACHT])
    hard = (g.water > 0.1) & (g.water < STEEN) & np.isin(soort, [NR[q] for q in HARD])
    vol = vol * np.where(zacht, 1.0, np.where(hard, OP_STEEN, 0.0))
    x, z = np.meshgrid(np.arange(g.water.shape[1]) + g.x0 + 0.5, np.arange(g.water.shape[0]) + g.z0 + 0.5)
    groep = golven(x, z, 11.0)
    vast = bouwsels(('route_sluis', 'route_bruggen'), 6.0)
    with open(os.path.join(BRON, 'waterkant.json'), encoding='utf-8') as f:
        uit = json.load(f)
    uit = {k: [t for t in v if k == 'gras' or t[0] > -1200] for k, v in uit.items()}
    tel = {}

    def zet(naam, per_m2):
        px, pz = strooi(r, per_m2 > 0, per_m2, g)
        goed = (px < -1200) & ~nabij(vast, px, pz, STEIGER) & ~bij_sluis(np.column_stack([px, pz])) & (g.op(g.fijn, px, pz, 2) > 0.1)
        px, pz = px[goed], pz[goed]
        steen = oeverlijn.onder_bestrating(*g.muren, px, pz) - 0.31      # net onder de bovenkant van de kade
        y = np.where(np.isfinite(steen), steen, g.land(px, pz))
        nieuw = rijen(r, naam, px, pz, y - 0.02)
        uit.setdefault(naam, []).extend(nieuw)
        tel[naam] = len(nieuw)

    zet('hoog_gras', vol * DICHT * np.clip(1.0 + 0.8 * groep, 0.2, 1.8))
    for k, (naam, deel) in enumerate(BLOEMEN):
        zet(naam, vol * (golven(x + 300.0 * k, z, 7.0) > 0.25) * BLOEM * deel * 5)
    with open(os.path.join(BRON, 'waterkant.json'), 'w', encoding='utf-8') as f:
        json.dump(uit, f, separators=(',', ':'))
    print('ruige rand langs de route:', tel, 'coolhaven', sum(t[2] > 2600 for v in uit.values() for t in v))


if __name__ == '__main__':
    main()
