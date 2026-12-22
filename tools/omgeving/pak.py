"""Bestandsvorm voor het spel (scripts/world/omgeving/omgeving_data.gd leest hem):
'LVO1', uint32 lengte van de JSON-kop, kop, daarna alle blokken als één zlib-stroom. De kop zegt per blok naam, soort en aantal."""
import json, struct, zlib
import numpy as np

SOORT = {np.dtype('<f4'): 'f32', np.dtype('<i4'): 'i32', np.dtype('<i2'): 'i16', np.dtype('u1'): 'u8'}


def schrijf(pad, kop, delen):
    """delen: lijst van dicts {naam: array of getal/tekst}; arrays gaan in de stroom, de rest in de kop."""
    ruw, lijst = [], []
    n = 0
    for d in delen:
        k = {}
        for naam, w in d.items():
            if isinstance(w, np.ndarray):
                b = np.ascontiguousarray(w).tobytes()
                k[naam] = [SOORT[w.dtype], n, len(b)]
                ruw.append(b + b'\0' * (-len(b) % 4))
                n += len(ruw[-1])
            else:
                k[naam] = w
        lijst.append(k)
    alles = b''.join(ruw)
    kop = dict(kop, grootte=len(alles), delen=lijst)
    j = json.dumps(kop, ensure_ascii=False, separators=(',', ':')).encode()
    z = zlib.compress(alles, 9)
    with open(pad, 'wb') as f:
        f.write(b'LVO1' + struct.pack('<I', len(j)) + j + z)
    return 8 + len(j) + len(z)
