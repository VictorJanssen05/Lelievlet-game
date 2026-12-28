"""De stoffen van de Avontuur: kleuren gemeten op de scan, en twee zelfgemaakte plaatjes (tranenplaat en zonnepaneel).

De kleuren zijn lineair, zoals in glTF. Ruwheid kiest in plas/motorverf.py wat het in Unreal wordt: onder 0,38 lak, tot 0,46 halfglans, vanaf 0,7 dof.
"""
import io

import numpy as np
from PIL import Image

KLEUREN = {      # naam: (kleur, ruwheid, metaal)
    "rood": ((0.235, 0.017, 0.022), 0.42, 0.0), "geel": ((0.80, 0.54, 0.010), 0.42, 0.0), "zwart": ((0.018, 0.019, 0.020), 0.55, 0.0),
    "onderwater": ((0.010, 0.011, 0.011), 0.72, 0.0), "creme": ((0.66, 0.52, 0.33), 0.42, 0.0), "bruin": ((0.085, 0.036, 0.034), 0.44, 0.0),
    "hutrood": ((0.235, 0.024, 0.026), 0.42, 0.0), "hutbruin": ((0.062, 0.026, 0.023), 0.42, 0.0), "rubber": ((0.008, 0.009, 0.010), 0.75, 0.0),
    "wit": ((0.70, 0.69, 0.66), 0.45, 0.0), "zeil": ((0.33, 0.33, 0.33), 0.78, 0.0), "oranje": ((0.72, 0.065, 0.013), 0.50, 0.0), "touw": ((0.40, 0.31, 0.17), 0.92, 0.0),
    "groentouw": ((0.010, 0.085, 0.050), 0.92, 0.0), "olijftouw": ((0.13, 0.14, 0.085), 0.92, 0.0), "roodtouw": ((0.50, 0.06, 0.015), 0.92, 0.0), "blauw": ((0.012, 0.13, 0.30), 0.55, 0.0),
    "wielhout": ((0.2541521, 0.0886556, 0.0262412), 0.46, 0.0), "wielmessing": ((0.4793201, 0.2874408, 0.0578054), 0.28, 0.86), "wielas": ((0.0395462, 0.0451862, 0.0512695), 0.46, 0.78),
    "staal": ((0.20, 0.21, 0.22), 0.45, 0.8), "roest": ((0.085, 0.035, 0.022), 0.80, 0.0), "eik": ((0.509, 0.287, 0.105), 0.55, 0.0), "masthout": ((0.16, 0.095, 0.050), 0.72, 0.0),
    "binnenhout": ((0.254, 0.089, 0.026), 0.46, 0.0), "tl_rood": ((0.42, 0.008, 0.008), 0.35, 0.0), "tl_groen": ((0.008, 0.16, 0.04), 0.35, 0.0), "matglas": ((0.42, 0.42, 0.38), 0.35, 0.0),
}
GLAS = {"glas": ((0.030, 0.040, 0.042), 0.05, 0.0), "ruit": ((0.010, 0.017, 0.020), 0.04, 0.05)}      # glas: dicht en donker; ruit: doorzichtig, van de stuurhut


def _png(a):
    uit = io.BytesIO()
    Image.fromarray(np.clip(a * 255.0 + 0.5, 0, 255).astype(np.uint8)).save(uit, "PNG")
    return uit.getvalue()


def _ruis(n, cellen, rng):
    """Zachte ruis die naadloos doorloopt."""
    k = rng.random((cellen, cellen))
    t = np.arange(n) / n * cellen
    i, f = t.astype(int), t % 1.0
    f = f * f * (3 - 2 * f)
    a = k[np.ix_(i, i)] * (1 - f) + k[np.ix_(i, (i + 1) % cellen)] * f
    b = k[np.ix_((i + 1) % cellen, i)] * (1 - f) + k[np.ix_((i + 1) % cellen, (i + 1) % cellen)] * f
    return a * (1 - f[:, None]) + b * f[:, None]


def tranenplaat(sleet):
    """Ruitjesplaat van 1 x 1 m: schuine ribbels in twee richtingen. sleet: hoeveel verf eraf is op de ribbels."""
    n, rng = 1024, np.random.default_rng(7)
    y, x = np.mgrid[0:n, 0:n] / n
    hoog = np.zeros((n, n))
    for kant in (1, -1):      # 16 ruiten per m
        a, b = (x + kant * y) * 16, (x - kant * y) * 16
        rib = np.abs((b % 1.0) - 0.5)
        hoog = np.maximum(hoog, np.clip(1.0 - rib / 0.085, 0, 1) * (np.abs((a % 1.0) - 0.5) < 0.43))
    dy, dx = (np.roll(hoog, -1, 0) - np.roll(hoog, 1, 0)), (np.roll(hoog, -1, 1) - np.roll(hoog, 1, 1))
    n3 = np.stack([-dx * 0.9, dy * 0.9, np.ones_like(hoog)], 2)
    n3 /= np.linalg.norm(n3, axis=2, keepdims=True)
    grof, fijn = _ruis(n, 6, rng) * 0.6 + _ruis(n, 23, rng) * 0.4, rng.random((n, n))
    basis = np.array([0.225, 0.232, 0.250]) * (0.80 + 0.34 * grof + 0.06 * fijn)[:, :, None]      # sRGB
    kaal = np.clip((hoog - 0.45) * 2.2, 0, 1) * np.clip((grof - 0.62 + sleet) * 3.5, 0, 1)
    kleur = basis * (1 - kaal[:, :, None]) + np.array([0.60, 0.61, 0.61]) * kaal[:, :, None]
    return {"kleur": _png(kleur), "normaal": _png(n3 * 0.5 + 0.5)}


def zonnepaneel():
    """Een paneel met 4 x 9 cellen en een witte rand; het vult het plaatje."""
    b, h, rng = 512, 1024, np.random.default_rng(3)
    a = np.ones((h, b, 3)) * 0.78
    for i in range(9):
        for j in range(4):
            x0, y0 = 22 + j * 118, 24 + i * 109
            stuk = np.array([0.10, 0.17, 0.42]) * (0.85 + 0.3 * rng.random())
            blok = np.repeat(np.repeat(rng.random((14, 15)), 8, 0), 8, 1)[:103, :112]
            a[y0:y0 + 103, x0:x0 + 112] = stuk * (0.82 + 0.36 * blok[:, :, None])
            for s in (36, 74):
                a[y0:y0 + 103, x0 + s:x0 + s + 3] = 0.62
    return {"kleur": _png(a)}


def maak():
    uit = {}
    for naam, (kleur, ruw, metaal) in {**KLEUREN, **GLAS}.items():
        uit[naam] = dict(pbrMetallicRoughness=dict(baseColorFactor=[*kleur, 1.0], roughnessFactor=ruw, metallicFactor=metaal))
    uit["ruit"]["pbrMetallicRoughness"]["baseColorFactor"][3] = 0.30
    uit["ruit"].update(alphaMode="BLEND", doubleSided=True)
    for naam, plaatjes, ruw in (("dekplaat", tranenplaat(0.05), 0.62), ("dekplaat_sleet", tranenplaat(0.62), 0.66), ("zonnepaneel", zonnepaneel(), 0.22)):
        uit[naam] = dict(pbrMetallicRoughness=dict(roughnessFactor=ruw, metallicFactor=0.0), plaatjes=plaatjes)
    return uit
