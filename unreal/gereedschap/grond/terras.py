"""Haalt de parasols en picknicktafels van planken uit Bron/sier.bin (tools/omgeving/sier.py) en schrijft hun plek in Bron/terras.json: [x, y, z, draai].

    python3 unreal/gereedschap/grond/terras.py      (na export.gd)
Daar komen de parasols van straat_vormen.py en de tafels van meubels/polyhaven.py te staan (Python/plas/straat.py).
"""
import json, os, struct
import numpy as np

BRON = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'LelievletUnreal', 'Bron')
LAGEN = (2.7, 1.9, 1.1, 0.45)      # breedte van de vier planken van een parasol
TAFEL = 0.74                       # m: hoogte van het blad
LAAG = 2.25                        # m boven de grond: de onderste


def main():
    pad = os.path.join(BRON, 'sier.bin')
    b = open(pad, 'rb').read()
    ramen, balken = struct.unpack('<2i', b[:8])
    a = np.frombuffer(b, '<f4', balken * 9, 8 + ramen * 32).reshape(-1, 9)
    weg, uit = np.zeros(len(a), bool), {'parasol': [], 'parasol_rood': []}
    toeval = np.random.default_rng(4)
    for i in range(1, len(a) - 3):
        if not np.allclose(a[i:i + 4, 6], LAGEN, atol=0.01):
            continue
        x, y, z = (a[i, :3] + a[i, 3:6]) / 2
        weg[i:i + 4] = True
        weg[i - 1] = np.hypot(a[i - 1, 0] - x, a[i - 1, 2] - z) < 0.05      # de paal
        rood, groen = int(a[i, 8]) >> 16 & 255, int(a[i, 8]) >> 8 & 255
        uit['parasol_rood' if rood > 2 * groen else 'parasol'].append([round(float(q), 2) for q in (x, y - LAAG, z, toeval.uniform(0, 45))])
    for i in range(len(a) - 3):      # blad, poot en twee banken
        if np.allclose(a[i, 6:8], (0.75, 0.05), atol=0.005) and np.allclose(a[i + 2:i + 4, 6:8], (0.3, 0.05), atol=0.005):
            x, y, z = (a[i, :3] + a[i, 3:6]) / 2
            weg[i:i + 4] = True
            uit.setdefault('picknick', []).append([round(float(q), 2) for q in (x, y - TAFEL, z, np.degrees(np.arctan2(a[i, 2] - a[i, 5], a[i, 3] - a[i, 0])))])
    if not weg.any():
        print('geen meubels van planken gevonden: al gedaan')
        return
    pad_uit = os.path.join(BRON, 'terras.json')
    if os.path.exists(pad_uit):      # wat er al uit was, blijft staan
        with open(pad_uit) as f:
            uit = {**json.load(f), **{s: r for s, r in uit.items() if r}}
    with open(pad, 'wb') as f:
        f.write(struct.pack('<2i', ramen, int((~weg).sum())) + b[8:8 + ramen * 32] + a[~weg].tobytes())
    with open(pad_uit, 'w') as f:
        json.dump(uit, f)
    print({s: len(r) for s, r in uit.items()}, weg.sum(), 'planken weg')


if __name__ == '__main__':
    main()
