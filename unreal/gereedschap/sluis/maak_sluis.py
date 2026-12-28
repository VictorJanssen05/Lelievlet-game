"""Maakt alles van de twee sluizen in Bron/: sluis_deur_*, sluis_schuif_*, sluis_kolk_* en route_kade_* en de brug en de oever in route_sluis.
Maakt ook de doorgang onder die brug bevaarbaar (vaargeul.py).

    python3 unreal/gereedschap/sluis/maak_sluis.py
Draai daarna gereedschap/grond/sluis.py (grond uit de kolk). Maten staan in maat.py, de stoffen in bouw.py en Python/plas/sluis.py.
"""
import os

import opmaat
from bergkade import stang
from brug import route_sluis
from deuren import blad, schuif
from kade import cilinder, kade
from kolk import kolk
from maat import BRON, sluizen
from vaargeul import vaargeul
from voorhaven import botsen


def meld(namen):
    """Alleen modellen die in scene.json staan komen in het level (Python/plas_bouw.py). De rest van dat bestand blijft zoals het is."""
    pad = os.path.join(BRON, "scene.json")
    with open(pad, encoding="utf-8", newline="") as f:
        tekst = f.read()
    kop = '{"bestanden":{'
    assert tekst.startswith(kop)
    nieuw = "".join('"%s":["%s"],' % (n, n) for n in namen if '"%s":["%s"]' % (n, n) not in tekst)
    if nieuw:
        with open(pad, "w", encoding="utf-8", newline="") as f:
            f.write(kop + nieuw + tekst[len(kop):])


if __name__ == "__main__":
    opmaat.maten()
    for s in sluizen():
        for maak in (blad, schuif, kolk, kade):
            maak(s)
    stang()
    cilinder()
    route_sluis(sluizen()[0])
    botsen(sluizen()[1])
    opmaat.botsen()
    vaargeul()
    meld([soort % s.nr for soort in ("sluis_deur_%d", "sluis_schuif_%d", "sluis_kolk_%d", "route_kade_%d") for s in sluizen()] + ["sluis_stang", "sluis_cilinder", "route_sluis"])
