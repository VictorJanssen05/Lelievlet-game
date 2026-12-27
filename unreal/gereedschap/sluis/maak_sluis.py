"""Maakt alles van de twee sluizen in Bron/: sluis_deur_*, sluis_schuif_*, sluis_kolk_* en route_kade_* en de brug en de oever in route_sluis.

    python3 unreal/gereedschap/sluis/maak_sluis.py
Draai daarna gereedschap/grond/sluis.py (grond uit de kolk). Maten staan in maat.py, de stoffen in bouw.py en Python/plas/sluis.py.
"""
from brug import route_sluis
from deuren import blad, schuif
from kade import kade
from kolk import kolk
from maat import sluizen

if __name__ == "__main__":
    for s in sluizen():
        for maak in (blad, schuif, kolk, kade):
            maak(s)
    route_sluis(sluizen()[0])
