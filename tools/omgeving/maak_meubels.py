"""Bankjes, prullenbakken en wegwijzers -> data/omgeving/meubels.json.

Prullenbakken en wegwijzers staan op hun echte plek (BGT: bak/afvalbak en bord/wegwijzer, CC0). Bankjes staan niet in de BGT en zijn
dus bedacht: langs een pad bij het water, op het gras, met uitzicht op de plas en het liefst bij een echte prullenbak.

    python3 tools/omgeving/maak_meubels.py <bak.json> <bord.json>      (lijsten GeoJSON in RD van api.pdok.nl/lv/bgt/ogc/v1)
"""
import base64, io, json, math, os, random, struct, sys, zlib
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import plek

GRAS, PAD = [0], [5, 6, 7]      # stoep, fietspad, pad
UIT_ELKAAR = 45.0               # m tussen twee bankjes


def lees(pad):      # zie pak.py
    b = open(pad, 'rb').read()
    n = struct.unpack('<I', b[4:8])[0]
    kop, ruw = json.loads(b[8:8 + n]), zlib.decompress(b[8 + n:])
    return kop, lambda w: ruw[w[1]:w[1] + w[2]]


def punten(pad, soort):
    uit = []
    for f in json.load(open(pad)):
        if f['properties'].get('plus_type') != soort or f['properties'].get('eind_registratie'):
            continue
        c = f['geometry']['coordinates']
        while isinstance(c[0], list):
            c = c[0]
        x, z = plek.naar_spel(c[0], c[1])
        if max(abs(x), abs(z)) < plek.GROND - 5:
            uit.append((x, z))
    return uit


def main():
    kop, haal = lees(os.path.join(plek.UIT, 'beeld.bin'))
    grond = np.asarray(Image.open(io.BytesIO(haal(kop['delen'][0]['soort']))))
    n = grond.shape[0]
    k = json.load(open(plek.KAART))
    raw = np.frombuffer(base64.b64decode(k['sdf']), '<f4' if k.get('fmt') == 3 or len(base64.b64decode(k['sdf'])) == 4 * k['n'] ** 2 else '<i2')
    sdf = raw.reshape(k['n'], k['n']).astype(np.float32)
    sdf = nd.zoom(sdf, n / k['n'], order=1, grid_mode=True, mode='nearest')
    dz, dx = np.gradient(nd.gaussian_filter(sdf, 6))
    kop, haal = lees(os.path.join(plek.UIT, 'groen.bin'))
    pos = np.frombuffer(haal(kop['delen'][0]['pos']), '<f4').reshape(-1, 5)
    boom = np.ones((n, n), bool)
    i = ((pos[:, [0, 2]] + plek.GROND) * 2).astype(int)
    i = i[((i >= 0) & (i < n)).all(1)]
    boom[i[:, 1], i[:, 0]] = False
    bak, bord = punten(sys.argv[1], 'afvalbak'), punten(sys.argv[2], 'wegwijzer')
    vrij = nd.distance_transform_edt(np.isin(grond, GRAS)) * 0.5      # m tot iets anders dan gras
    pad = nd.distance_transform_edt(~np.isin(grond, PAD)) * 0.5
    bakken = np.ones((n, n), bool)
    for x, z in bak:
        bakken[int((z + plek.GROND) * 2), int((x + plek.GROND) * 2)] = False
    tot_bak = nd.distance_transform_edt(bakken) * 0.5
    goed = (vrij > 1.0) & (pad > 1.2) & (pad < 2.2) & (sdf > 3.0) & (sdf < 60.0) & (nd.distance_transform_edt(boom) * 0.5 > 2.4)
    j, i = np.nonzero(goed)
    rng = random.Random(3)
    lijst = [(tot_bak[b, a] > 9.0, sdf[b, a] > 25, rng.random(), a, b) for a, b in zip(i, j)]
    bank = []
    for _, _, _, a, b in sorted(lijst):
        x, z = a / 2 - plek.GROND + 0.25, b / 2 - plek.GROND + 0.25
        if tot_bak[b, a] < 1.6 or any(math.hypot(x - q[0], z - q[1]) < UIT_ELKAAR for q in bank):
            continue
        bank.append((x, z, math.atan2(dz[b, a], -dx[b, a])))      # draaiing om Y: +X van het bankje kijkt naar het water
    d = dict(bron='BGT (CC0): prullenbakken en wegwijzers; bankjes bedacht door maak_meubels.py',
             bank=[[round(q, 2) for q in b] for b in bank], bak=[[round(q, 2) for q in b] for b in bak], wijzer=[[round(q, 2) for q in b] for b in bord])
    json.dump(d, open(os.path.join(plek.UIT, 'meubels.json'), 'w'), separators=(',', ':'), ensure_ascii=False)
    print(len(bank), 'bankjes', len(bak), 'prullenbakken', len(bord), 'wegwijzers')


if __name__ == '__main__':
    main()
