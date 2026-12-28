"""De twee grote wilgen naast het Kralingseverlaat, zoals op de dronefoto van Victor: Bron/boom_treurwilg.glb, blad_treurwilg.png en hun plek in scene.json.

    python3 unreal/gereedschap/sluis/treurwilg.py [map die treurwilg.mjs maakte]
Zonder map blijft het model zoals het is en komen alleen de bomen op hun plek. Draai dat na elke nieuwe scene.json of bos_route.json; nog een keer draaien kan geen kwaad.
Achter het steigertje aan de Boezem staat een treurwilg, bij de weg een gewone wilg. Hoe hoog en breed ze zijn komt uit de hoogtemeting (AHN) en de luchtfoto.
"""
import io
import json
import os
import sys

import numpy as np
from PIL import Image

from bouw import glb
from maat import BRON, sluizen

SOORT = "treurwilg"
TINT = (0.98, 0.98, 0.60)      # lichter en geler dan de gewone wilg
# soort, langs en dwars (m, midden van de kroon), hoogte en breedte van de kroon (m)
BOMEN = (("treurwilg", -1.0, -17.5, 15.2, 14.8), ("wilg", 28.5, -19.5, 11.2, 16.0))
# een kroon zo vol als op de dronefoto: dezelfde boom een paar keer op een plek. Draai (graden), deel van de maat, en m dieper in de grond
KEER = {"treurwilg": ((40.0, 1.0, 0.0), (168.0, 0.97, 1.5), (285.0, 1.0, 2.4)), "wilg": ((192.0, 1.0, 0.0), (75.0, 0.98, 0.7), (310.0, 1.0, 1.3))}
OM = 5.0                       # m: zo ver eromheen staat de boom die er eerst stond
MAAT = {"treurwilg": (12.0, 11.4), "wilg": (17.5, 19.9)}      # hoogte en breedte van de modellen (m)


def model(uit):
    with open(os.path.join(uit, "kop.json"), encoding="utf-8") as f:
        kop = json.load(f)
    lees = lambda k: np.fromfile(os.path.join(uit, k + ".bin"), {"Float32Array": "<f4", "Uint32Array": "<u4"}.get(kop[k][0], "u1"))

    def png(begin):
        k = next(q for q in kop if q.startswith(begin + "_"))
        b, h = map(int, k.split("_")[-1].split("x"))
        f = io.BytesIO()
        Image.fromarray(lees(k).reshape(h, b, 4)).convert("RGBA" if begin == "blad_map" else "RGB").save(f, "PNG")
        return f.getvalue()
    delen = [("%s_%s" % (d, SOORT), lees(d + "_position").reshape(-1, 3), lees(d + "_normal").reshape(-1, 3), lees(d + "_uv").reshape(-1, 2), lees(d + "_index").reshape(-1, 3)) for d in ("schors", "blad")]
    blad = png("blad_map")
    n = glb.schrijf(os.path.join(BRON, "boom_%s.glb" % SOORT), "boom_" + SOORT, delen, {"schors_" + SOORT: ((1, 1, 1), 0.0, 0.95), "blad_" + SOORT: (TINT, 0.0, 0.62)},
                    {"schors_" + SOORT: (png("schors_map"), png("schors_normalMap")), "blad_" + SOORT: (blad, None)})
    with open(os.path.join(BRON, "blad_%s.png" % SOORT), "wb") as f:
        f.write(blad)
    print("boom_%s: %d driehoeken, %d kB" % (SOORT, sum(len(d[4]) for d in delen), n // 1024))


def ruimte():
    """Haalt uit Bron/bos_route.json (gereedschap/grond/achterland.py) de bomen weg die in de kroon van een van de wilgen staan."""
    pad, s = os.path.join(BRON, "bos_route.json"), sluizen()[0]
    with open(pad, encoding="utf-8") as f:
        rijen = json.load(f)
    vrij = [t for t in rijen if all(np.hypot(*(np.array([t[1], t[3]]) - s.a - s.r * b[1] - s.q * b[2])) > b[4] / 2 for b in BOMEN)]
    if len(vrij) < len(rijen):
        with open(pad, "w", encoding="utf-8") as f:
            json.dump(vrij, f, separators=(",", ":"))
        print("bos_route.json: %d bomen weg" % (len(rijen) - len(vrij)))


def plaatsen():
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    d, oud_tekst, s = json.loads(tekst), tekst, sluizen()[0]
    kort = lambda q: json.dumps(q, separators=(",", ":"))

    def ruil(oud, nieuw):
        nonlocal tekst
        assert tekst.count(oud) == 1, oud
        tekst = tekst.replace(oud, nieuw)
    if SOORT not in d["boomsoorten"]:
        soorten = d["boomsoorten"] + [SOORT]
        ruil('"boomsoorten":' + kort(d["boomsoorten"]), '"boomsoorten":' + kort(soorten))
        ruil('"bladtint":{', '"bladtint":{"%s":%s,' % (SOORT, kort(TINT)))
        d["boomsoorten"] = soorten
    for soort, l, dw, hoog, breed in BOMEN:
        p = s.a + s.r * l + s.q * dw
        bij = [t for t in d["bomen"] if np.hypot(t[1] - p[0], t[3] - p[1]) < OM]
        assert len(bij) in (1, len(KEER[soort])), (soort, bij)
        y = max(t[2] for t in bij)
        nieuw = [[float(d["boomsoorten"].index(soort)), round(float(p[0]), 2), round(y - diep, 2), round(float(p[1]), 2), round(hoog * deel / MAAT[soort][0], 3), round(breed * deel / MAAT[soort][1], 3), draai]
                 for draai, deel, diep in KEER[soort]]
        if nieuw != bij:
            for t in bij[1:]:
                ruil("," + kort(t), "")
            ruil(kort(bij[0]), ",".join(map(kort, nieuw)))
    if tekst != oud_tekst:
        with open(pad + ".nieuw", "w", encoding="utf-8", newline="") as f:
            f.write(tekst)
        os.replace(pad + ".nieuw", pad)
        print("scene.json: wilgen bij het Kralingseverlaat gezet")


if __name__ == "__main__":
    if len(sys.argv) > 1:
        model(sys.argv[1])
    plaatsen()
    ruimte()
