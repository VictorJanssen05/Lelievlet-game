"""Legt in Bron/ondergrond.glb de grond bij het haventerrein van Maasgroep 18 onder water: de strook voor de kade en het haventje met de helling.

    python3 unreal/gereedschap/grond/haven_nat.py
De gemeentekaart laat het groen daar tot voorbij de kademuur lopen; het terrein zelf en de kade komen uit een eigen model. Draai dit na maak_ondergrond.py.
Nog een keer draaien kan geen kwaad. gras.py gebruikt dezelfde vakken, want daar mag ook geen gras staan.
"""
import numpy as np
import shapely

from sluis import lees, schrijf

BODEM = -1.6      # m
# hoekpunten (x, z)
VAKKEN = (((-553.63, -99.41), (-549.98, -97.76), (-581.93, -27.37), (-585.57, -29.02)),      # langs de kade
          ((-586.06, -58.89), (-573.50, -53.19), (-576.64, -46.27), (-589.21, -51.97)))      # het haventje
NAT = shapely.union_all([shapely.Polygon(v) for v in VAKKEN])


def main():
    j, d = lees("ondergrond.glb")
    n = 0
    for i in {p["attributes"]["POSITION"] for m in j["meshes"] for p in m["primitives"]}:
        q = j["accessors"][i]
        van = j["bufferViews"][q["bufferView"]].get("byteOffset", 0) + q.get("byteOffset", 0)
        v = np.frombuffer(d, "<f4", q["count"] * 3, van).reshape(-1, 3)
        k = (v[:, 1] > BODEM) & shapely.intersects_xy(NAT, v[:, 0].astype(float), v[:, 2].astype(float))
        v[k, 1] = BODEM
        n += int(k.sum())
        q.update(min=v.min(0).tolist(), max=v.max(0).tolist())
    if n:
        schrijf("ondergrond.glb", j, d)
    print(n, "punten onder water gelegd")


if __name__ == "__main__":
    main()
