"""Maakt Bron/water/rimpel.png: de helling van korte golfjes, voor het lichte water van de stand Snel (plas/water_snel.py). Herhaalt zich naadloos.

    python3 unreal/gereedschap/water/rimpelkaart.py
De u-as is de kant waar de wind heen gaat. Rood en groen: helling met de wind mee en dwars van golfjes van 0,5 tot 1,7 m op een tegel van TEGEL_GOLF m.
Blauw en alfa: hetzelfde voor rimpels van 0,2 tot 2,5 m op een tegel van TEGEL_RIMPEL m. Alles is gemiddeld 1 sterk; 0,5 is vlak en 1/8 is een helling van 1.
"""
import os

import numpy as np
from PIL import Image

UIT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../LelievletUnreal/Bron/water")
N = 512
TEGEL_GOLF, TEGEL_RIMPEL = 16.0, 9.0      # m; ook in plas/water_snel.py
AANTAL = 160


def helling(r, tegel, kort, lang, breed):
    """Som van golven die precies op de tegel passen. breed: hoe ver ze van de windrichting afwijken (rad)."""
    y, x = np.mgrid[0:N, 0:N] * (2.0 * np.pi / N)
    uit = np.zeros((2, N, N))
    for _ in range(AANTAL):
        k = 2.0 * np.pi / (kort * (lang / kort) ** r.random())
        hoek = (r.random(3).sum() - 1.5) * breed
        i, j = round(k * np.cos(hoek) * tegel / (2.0 * np.pi)), round(k * np.sin(hoek) * tegel / (2.0 * np.pi))
        if i or j:
            uit += np.cos(i * x + j * y + r.random() * 2.0 * np.pi) * np.array([i, j]).reshape(2, 1, 1) / np.hypot(i, j)
    return uit / np.sqrt((uit ** 2).sum(0).mean())


def main():
    r = np.random.default_rng(7)
    lagen = np.concatenate([helling(r, TEGEL_GOLF, 0.5, 1.7, 1.1), helling(r, TEGEL_RIMPEL, 0.2, 2.5, 1.1)])
    os.makedirs(UIT, exist_ok=True)
    Image.fromarray(np.uint8(np.clip(np.round((0.5 + lagen / 8.0) * 255.0), 1, 255)).transpose(1, 2, 0), "RGBA").save(UIT + "/rimpel.png")


if __name__ == "__main__":
    main()
