"""Controleert data/prijzen.csv en rekent uit hoeveel munten je per uur verdient en hoe lang je voor iets spaart.

    python3 tools/reken_munten.py

De drie speelstijlen hieronder zijn aannames over hoeveel kisten je in een uur opent en hoeveel vijanden je verslaat. Meet
dat op de eerste speelavond en pas ze dan aan. Neem de uitkomst over in SURVIVALPLAN.md, hoofdstuk 7.5.
"""
import csv
import os

MAP = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'data')
WAPENS = ['houten_zwaard', 'slingshot', 'boog', 'ijzeren_zwaard', 'kanon']
STOF = ['hout', 'touw', 'ijzer']
STIJLEN = {
    'Rustig gebied': {'Houten kist': 8, 'Vijand laag': 12},
    'Gevaarlijk gebied': {'IJzeren kist': 6, 'Vijand midden': 10},
    'Heel gevaarlijk gebied': {'Zwarte kist': 3, 'Vijand hoog': 8},
}


def lees(naam, sleutel):
    with open(os.path.join(MAP, naam), encoding='utf-8') as f:
        return {r[sleutel]: r for r in csv.DictReader(f)}


buit, prijs = lees('buit.csv', 'bron'), lees('prijzen.csv', 'ding')
for ding, r in prijs.items():
    koop, verkoop = int(r['kopen']), int(r['verkopen'])
    assert verkoop < koop or koop == 0 and verkoop == 0, ding + ': kopen en weer verkopen mag geen winst geven'
    sloop = sum(int(r[s]) // 2 * int(prijs[s]['verkopen']) for s in STOF)
    assert sloop < max(koop, 1), ding + ': kopen, slopen en het materiaal verkopen mag geen winst geven'
    if r['soort'] in ('wapen', 'bootwapen'):
        print('%-15s kopen %3d   verkopen %3d   slopen: %s (samen %d munten waard)' % (
            ding, koop, verkoop, ', '.join('%d %s' % (int(r[s]) // 2, s) for s in STOF if int(r[s]) > 1), sloop))

for stijl, wat in STIJLEN.items():
    munten = verkocht = 0.0
    for bron, keer in wat.items():
        r = buit[bron]
        munten += keer * (int(r['munten_van']) + int(r['munten_tot'])) / 2
        per_stuk = sum(float(r[w]) / 100 * int(prijs[w]['verkopen']) for w in WAPENS)
        verkocht += keer * int(r['trekkingen']) * float(r['wapen']) / 100 * per_stuk
    uur = munten + verkocht
    print('\n%s: %.0f munten per uur, waarvan %.0f uit verkochte wapens' % (stijl, uur, verkocht))
    print('   ' + ', '.join('%s %.1f uur' % (d, int(prijs[d]['kopen']) / uur) for d in (
        'slingshot', 'ijzeren_zwaard', 'stevige_vlet', 'kanon', 'piratenvlet', 'lelieschouw')))
