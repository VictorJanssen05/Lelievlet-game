"""Het gezichtsplaatje van Joe zonder baardschaduw, en voor de meisjes met dunnere wenkbrauwen en frissere lippen. Het plaatje staat op zijn kop: de kin is boven."""
import os

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

from lijfmodel import zacht

MAAT = 1024


def _wazig(a, straal):
    return gaussian_filter(a, (straal, straal, 0))


def _ovaal(x, y, mx, my, bx, by, rand=0.25):
    return zacht(1.0 + rand, 1.0 - rand, np.hypot((x - mx) / bx, (y - my) / by))


def zonder_baard(plaat, meisje, haar_licht=0.0):
    """haar_licht: hoeveel lichter het geverfde haar op de schedel wordt, voor kapsels waar je de huid tussendoor ziet."""
    a = np.asarray(plaat.convert("RGB").resize((MAAT, MAAT)), "f4").copy()
    y, x = np.mgrid[0:MAAT, 0:MAAT].astype("f4")
    huid = a[560:640, 440:480].reshape(-1, 3).mean(0) * 0.4 + a[850:900, 400:620].reshape(-1, 3).mean(0) * 0.6      # neus en voorhoofd
    # baard: kin, kaken en bovenlip, zonder mond, neus en oren
    baard = _ovaal(x, y, 512, 330, 315, 175) * zacht(530, 470, y)
    baard *= 1.0 - _ovaal(x, y, 512, 412, 108, 56) * (np.abs(x - 512) < 130)
    baard *= 1.0 - _ovaal(x, y, 512, 525, 95, 42)
    baard *= zacht(205, 260, x) * zacht(815, 765, x)
    breed, smal = _wazig(a, 26), _wazig(a, 1.6)
    diep = np.clip(breed.mean(2, keepdims=True) / huid.mean(), 0.72, 1.05)
    glad = huid * (diep * 0.35 + 0.65) + (a - smal) * 0.25 + (smal - breed) * 0.12
    m = baard[..., None] * 0.92
    a = a * (1 - m) + glad * m
    # wenkbrauwen
    dun, dek = (0.62, 0.62) if meisje else (0.9, 0.88)
    for mx in (400, 622):
        vak = _ovaal(x, y, mx, 768, 95, 42, 0.12)
        fel = np.clip(1.0 - a.mean(2) / (huid.mean() * 0.86), 0, 1) * vak
        rug = 768 + ((x - mx) / 95) ** 2 * -14 + np.where(mx < 512, 1, -1) * (x - mx) * 0.10
        houd = zacht(30 * dun, 30 * dun - 11, np.abs(y - rug))
        nieuw = fel * houd * dek
        kleur = huid * 0.95
        donker = np.array([44, 34, 30], "f4")
        a = np.where((vak > 0.02)[..., None], kleur * (1 - nieuw[..., None] * 1.5).clip(0, 1) + donker * (nieuw[..., None] * 1.5).clip(0, 1), a) * vak[..., None] + a * (1 - vak[..., None])
    if meisje:
        lip = _ovaal(x, y, 512, 412, 96, 48, 0.1)[..., None]
        rood = np.clip((a[..., :1] - a[..., 1:2]) / 60.0 - 0.45, 0, 1) * lip
        a = a * (1 - rood * 0.45) + (a * np.array([1.18, 0.98, 1.0], "f4") + np.array([14, 6, 8], "f4")) * rood * 0.45
        # wangen een tikje warmer
        for mx in (330, 694):
            a += _ovaal(x, y, mx, 520, 70, 60, 0.6)[..., None] * np.array([7, -1, 0], "f4")
    if haar_licht:
        schedel = np.clip(1.0 - a.mean(2) / 78.0, 0, 1) * (1 - _ovaal(x, y, 512, 600, 290, 250, 0.1))
        a += schedel[..., None] * haar_licht * np.array([52, 40, 30], "f4")
    return Image.fromarray(np.clip(a, 0, 255).astype("u1"), "RGB")


def van_joe(nr):
    """Het kleurplaatje van een deel, uit vlet_te_voet.glb."""
    import io
    import json
    import struct

    from lijfmodel import lees
    ruw = lees("vlet_te_voet.glb")
    lang = struct.unpack("<I", ruw[12:16])[0]
    g, inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]
    b = g["images"][g["textures"][g["materials"][nr]["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]]
    s = g["bufferViews"][b["bufferView"]]
    van = s.get("byteOffset", 0)
    return Image.open(io.BytesIO(inhoud[van:van + s["byteLength"]]))


if __name__ == "__main__":
    os.makedirs("/tmp/ms", exist_ok=True)
    uit = Image.new("RGB", (2048, 1024))
    uit.paste(zonder_baard(van_joe(3), False), (0, 0))
    uit.paste(zonder_baard(van_joe(3), True, 1.0), (1024, 0))
    uit.save("/tmp/ms/huid.jpg")
