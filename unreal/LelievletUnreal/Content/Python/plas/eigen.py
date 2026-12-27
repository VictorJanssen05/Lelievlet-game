"""Verf voor je eigen vlet, die het spel zelf een plaatje geeft (VletEigenVerf.cpp), en de mensen (mensen.py, mensverf.py).

De parameters heten zoals Unreal ze noemt in materialen die uit een glb komen: het spel neemt die van het model zelf als dat kan, en anders deze.
"""
import unreal

from .basis import MAP, eal
from .mensen import mensen
from .mensverf import verfstof
from .schade import schade


def eigen():
    verfstof("M_rompnaam", unreal.load_asset("/Engine/EngineResources/WhiteSquareTexture"), 0.35, True)
    schade()
    mensen()
    return eal.does_asset_exist(MAP + "/materialen/M_rompnaam")
