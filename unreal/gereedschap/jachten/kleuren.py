"""Het palet van de jachthavenboten: elke rij is een soort stof, elke kolom een kleur (lineair).

De rij vertelt het materiaal in Unreal hoe het glanst (Python/plas/haven.py, SOORTEN moet dezelfde volgorde hebben).
"""
import os

import numpy as np

SOORTEN = ("lak", "dek", "doek", "glas", "hout", "metaal", "rubber", "onder")
KOLOMMEN, VAK = 32, 8      # vakjes per rij, en beeldpunten per vakje
KLEUREN = {
    # gelakt polyester en staal; wit is met opzet niet spierwit, want in de zon wordt dat te fel
    "wit": ("lak", (0.61, 0.61, 0.58)), "creme": ("lak", (0.58, 0.50, 0.35)), "lichtgrijs": ("lak", (0.40, 0.42, 0.43)), "grijs": ("lak", (0.17, 0.19, 0.20)),
    "marine": ("lak", (0.012, 0.024, 0.075)), "blauw": ("lak", (0.030, 0.095, 0.27)), "lichtblauw": ("lak", (0.20, 0.34, 0.44)), "groen": ("lak", (0.010, 0.055, 0.032)),
    "olijf": ("lak", (0.085, 0.105, 0.050)), "wijnrood": ("lak", (0.125, 0.008, 0.012)), "rood": ("lak", (0.38, 0.022, 0.016)), "geel": ("lak", (0.60, 0.36, 0.03)),
    "zwart": ("lak", (0.012, 0.013, 0.015)), "goud": ("lak", (0.46, 0.27, 0.05)), "zand": ("lak", (0.40, 0.33, 0.22)),
    # Stella Maris, dezelfde als in Python/plas/stella.py; achteraan, want een nieuw vakje ertussen verschuift alle andere
    "sgrijs": ("lak", (0.215, 0.230, 0.245)), "sbinnen": ("lak", (0.290, 0.306, 0.322)), "srood": ("lak", (0.560, 0.030, 0.026)),
    "dekwit": ("dek", (0.50, 0.50, 0.47)), "dekcreme": ("dek", (0.47, 0.42, 0.31)), "dekgrijs": ("dek", (0.27, 0.29, 0.30)), "dekblauw": ("dek", (0.20, 0.30, 0.36)),
    "dekgroen": ("dek", (0.12, 0.20, 0.14)),
    "dmarine": ("doek", (0.014, 0.028, 0.080)), "dblauw": ("doek", (0.030, 0.090, 0.22)), "dgrijs": ("doek", (0.14, 0.15, 0.16)), "dzwart": ("doek", (0.018, 0.019, 0.021)),
    "dzand": ("doek", (0.36, 0.29, 0.19)), "dcreme": ("doek", (0.50, 0.45, 0.35)), "drood": ("doek", (0.17, 0.016, 0.018)), "dgroen": ("doek", (0.018, 0.075, 0.045)),
    "dzeil": ("doek", (0.52, 0.50, 0.45)), "dtouw": ("doek", (0.33, 0.25, 0.14)),
    "glas": ("glas", (0.014, 0.019, 0.022)), "helder": ("glas", (0.055, 0.070, 0.072)),
    "teak": ("hout", (0.26, 0.17, 0.095)), "grijsteak": ("hout", (0.25, 0.215, 0.17)), "mahonie": ("hout", (0.17, 0.052, 0.018)), "vuren": ("hout", (0.36, 0.19, 0.070)),
    "rvs": ("metaal", (0.60, 0.61, 0.62)), "alu": ("metaal", (0.42, 0.43, 0.44)),
    "rzwart": ("rubber", (0.022, 0.022, 0.023)), "rwit": ("rubber", (0.50, 0.50, 0.47)), "rblauw": ("rubber", (0.025, 0.060, 0.21)), "rgrijs": ("rubber", (0.20, 0.21, 0.22)),
    "onderzwart": ("onder", (0.016, 0.018, 0.022)), "onderblauw": ("onder", (0.018, 0.045, 0.12)), "onderrood": ("onder", (0.13, 0.022, 0.015)),
}
_tel = {}
VAKJE = {}
for _n, (_s, _) in KLEUREN.items():
    VAKJE[_n] = (_tel.get(_s, 0), SOORTEN.index(_s))
    _tel[_s] = _tel.get(_s, 0) + 1
assert max(_tel.values()) <= KOLOMMEN


def uv(naam):
    k, r = VAKJE[naam]
    return (k + 0.5) / KOLOMMEN, (r + 0.5) / len(SOORTEN)


def plaatje(pad):
    from PIL import Image
    im = np.zeros((len(SOORTEN), KOLOMMEN, 3))
    for n, (_, k) in KLEUREN.items():
        im[VAKJE[n][1], VAKJE[n][0]] = k
    s = np.where(im <= 0.0031308, im * 12.92, 1.055 * np.maximum(im, 1e-9) ** (1 / 2.4) - 0.055)
    Image.fromarray(np.clip(s * 255 + 0.5, 0, 255).astype(np.uint8).repeat(VAK, 0).repeat(VAK, 1)).save(os.path.join(pad, "jachten_palet.png"))
