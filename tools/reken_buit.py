"""Controleert data/buit.csv en rekent uit hoe vaak je iets vindt.

    python3 tools/reken_buit.py

Elke kist of vijand geeft een vast aantal trekkingen. Per trekking kiest het spel eerst een soort (niets, materiaal, eten,
munitie of wapen) en bij een wapen daarna welk wapen. De kansen zijn procenten en moeten samen 100 zijn. Verander je hier
iets, neem de uitkomst dan over in SURVIVALPLAN.md, hoofdstuk 7.4.
"""
import csv
import math
import os

SOORTEN = ['niets', 'materiaal', 'eten', 'munitie', 'wapen']
WAPENS = ['houten_zwaard', 'slingshot', 'boog', 'ijzeren_zwaard', 'kanon']
PAD = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data', 'buit.csv')


def nodig(kans, zeker):
    """Hoeveel kisten of vijanden voor deze zekerheid, bij deze kans per stuk."""
    return math.ceil(math.log(1 - zeker) / math.log(1 - kans)) if 0 < kans < 1 else 0


with open(PAD, encoding='utf-8') as f:
    rijen = list(csv.DictReader(f))
print('%-14s %8s   %s   boog: 1 op 2 na / 9 op 10 na' % ('', 'een wapen', ' '.join('%14s' % w for w in WAPENS)))
for r in rijen:
    for groep in (SOORTEN, WAPENS):
        som = sum(float(r[k]) for k in groep)
        assert som == 100, '%s: %s is samen %g, moet 100 zijn' % (r['bron'], groep[0], som)
    n, wapen = int(r['trekkingen']), float(r['wapen']) / 100
    kans = {w: 1 - (1 - wapen * float(r[w]) / 100) ** n for w in WAPENS}
    if r['altijd']:
        kans[r['altijd']] = 1.0
    iets = 1.0 if r['altijd'] else 1 - (1 - wapen) ** n
    print('%-14s %7.0f%%   %s   %d / %d' % (r['bron'], 100 * iets, ' '.join('%13.1f%%' % (100 * kans[w]) for w in WAPENS),
                                           nodig(kans['boog'], 0.5), nodig(kans['boog'], 0.9)))
