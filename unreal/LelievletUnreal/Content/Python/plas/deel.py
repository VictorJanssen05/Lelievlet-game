"""Alleen de onderdelen opnieuw bouwen die veranderd zijn, in een level dat er al staat. Dat scheelt een hele bouwronde."""
import fnmatch
import os

import unreal

from .basis import MAP, eal, zeg
from .inlezen import KLAAR

# versie: welke onderdelen (zie onderdelen() in plas_bouw.py) in die versie anders zijn, als "gebied|naam"; een * past op alles.
# Staat een versie hier niet, dan wordt alles opnieuw gebouwd.
ANDERS = {
    39: ("|avontuur_*", "|haven_?", "|haven_boten", "|geluid"),
    40: ("|ondergrond", "|grond_ver", "|bomen"),
    41: ("|straat",),
    42: ("harderhaven|harderhaven/haven", "harderhaven|harderhaven/ponton_groot", "harderhaven|harderhaven/ponton_banden", "harderhaven|harderhaven/ponton_klein"),
    43: (),      # alleen gegevens voor de losse versie
    44: ("|bomen", "|ondergrond", "|plant_*", "|waterkant", "|beschoeiing", "|terreingras", "|stad_n?", "|stad_zo", "|stad_zw_0", "|straat", "|licht", "|jachtboten", "|haven_?", "|route_6", "|route_12",
         "|avontuur_*", "|thor_*", "|baldur_*", "|rib_*", "|steigers", "|les_dek", "|les_paal", "harderhaven|licht", "harderhaven|bomen",
         "harderhaven|harderhaven/jachtboten", "harderhaven|harderhaven/grond", "harderhaven|harderhaven/whaly_*", "harderhaven|harderhaven/animal_*",
         "harderhaven|harderhaven/steigers", "harderhaven|harderhaven/haven", "harderhaven|harderhaven/stad_nw", "harderhaven|harderhaven/stad_z?"),
    45: ("|bomen", "|straat", "|sluis_lamp_*", "|zeildoek", "|vlet_*", "|schouw_*", "|avontuur_romp", "|haven_1", "|haven_vlet_blauw", "harderhaven|bootjes",
         "harderhaven|harderhaven/bootje_*", "harderhaven|haven_vlet_blauw", "harderhaven|harderhaven/haven", "harderhaven|harderhaven/ponton_*"),
    46: ("|ondergrond", "|route_sluis", "|haven_?", "|geluid", "|eigen", "|loods_*", "|vlet_leuver", "|vlet_gaffel", "|schouw_gaffel", "|zeildoek", "|haven_boten", "|jachtboten", "harderhaven|bootjes"),
    47: ("|kaartgrond", "|struiken_route", "|route_rand", "|route_[!s]*", "|plant_*", "|waterkant", "|beschoeiing", "|terreingras", "harderhaven|harderhaven/grond", "harderhaven|bomen",
         "|gevels", "|stad_*", "harderhaven|harderhaven/stad_*", "|bos_route", "|loods_werk_*", "|geluid",
         "|ondergrond", "|route_sluis", "|route_kade_?", "|sluis_*", "|bomen", "|zeildoek", "|straat", "|sier", "|route_bruggen", "|wieken", "harderhaven|harderhaven/grond_ver"),
    48: ("|water", "|eigen", "|straat", "|bomen", "|ondergrond", "|struiken_route", "|bos_route", "|plant_*", "|waterkant", "|beschoeiing", "|terreingras", "harderhaven|bomen", "|gevels", "|stad_*", "|licht", "harderhaven|licht",
         "|rib_*", "|baldur_*", "|thor_*", "|avontuur_*", "|schouw_romp", "|haven_boten", "|jachtboten",
         "harderhaven|harderhaven/whaly_*", "harderhaven|harderhaven/animal_*", "harderhaven|harderhaven/jachtboten", "|geluid"),
    49: ("|route_kade_?", "|sluis_kolk_?", "|route_[!sb]*", "|sier", "|straat", "harderhaven|straat", "|plant_*", "|waterkant", "|beschoeiing", "|terreingras", "|struiken_route", "harderhaven|bomen", "|haventerrein", "|haven_0", "|haven_1", "|haven_loods*", "|loods_*"),
    50: ("|water", "|haven_2", "|plant_*", "|waterkant", "|beschoeiing", "|terreingras", "|bomen", "|jachtboten", "harderhaven|harderhaven/jachtboten", "|kaartgrond",
         "harderhaven|harderhaven/grond", "harderhaven|harderhaven/haven", "harderhaven|harderhaven/zeilschool", "harderhaven|bomen", "harderhaven|harderhaven/waterkant", "harderhaven|harderhaven/beschoeiing", "harderhaven|harderhaven/stad_*", "harderhaven|straat", "|struiken_route",
         "|sluis_*", "|route_kade_?", "|route_sluis", "|route_8", "|route_rand", "|avontuur_*"),
    51: ("|route_[0-9]*", "|route_hekken", "|route_rand", "|route_kade_?", "|struiken_route", "|waterkant", "|beschoeiing", "|straat", "harderhaven|straat", "|eigen", "|haven_loods*", "|water", "|haven_2", "|jachtboten*", "harderhaven|harderhaven/jachtboten", "|geluid", "|zwanen", "|loods_hand_vlam"),
    52: ("|plant_*", "|waterkant", "harderhaven|harderhaven/waterkant", "harderhaven|bomen", "|geluid", "|vlet_romp", "|eigen", "|zwanen", "|blad", "|water", "|kaartgrond", "harderhaven|harderhaven/grond", "|licht", "harderhaven|licht",
         "|sluis_*", "|sluisgroen", "|route_kade_?", "|route_sluis", "|route_1", "|route_6", "|route_10", "|route_huizen_*", "|sier", "|jachtboten"),
    53: ("|geluid", "|vlet_rijglijn", "|vlet_giek", "|schouw_rijglijn", "|eigen", "|water", "|plant_paars", "|plant_wit", "|plant_geel", "|waterkant", "harderhaven|harderhaven/waterkant",
         "|kaartgrond", "|route_8", "|route_rand", "|route_kade_?", "|route_sluis", "|sluis_stang", "|sluis_cilinder", "|bomen", "|struiken_route",
         "|vlet_bindsel", "|beschoeiing", "|ondergrond", "|straat", "|stad_nw", "|stad_zw_0"),
    54: ("|stad_nw", "|stad_zw_0", "|stad_zo", "|route_13", "|route_huizen_2", "|route_huizen_3", "|route_huizen_4", "|route_huizen_5",
         "harderhaven|harderhaven/stad_n?", "harderhaven|harderhaven/stad_z?",
         "|eigen", "|vlet_romp", "|vlet_riem", "|schouw_riem", "|vlet_puts", "|vlet_stootwil", "|schouw_romp", "|schouw_mast", "|vlet_stagen", "|haven_vlet_blauw", "harderhaven|haven_vlet_blauw", "harderhaven|bomen", "|bomen", "|struiken_route", "|bos_route", "|licht", "harderhaven|licht", "|plant_riet", "|plant_kort", "|plant_kort_b", "|plant_kort_c", "|plant_gazon", "|terreingras", "|sier", "|haventerrein", "harderhaven|sier", "|kaartgrond", "harderhaven|harderhaven/grond", "|route_kade_0", "|route_sluis", "|water",
         "|route_kade_1", "|avontuur_*", "|vlet_dol"),
    55: ("|avontuur_roer", "|avontuur_romp"),
    56: ("|avontuur_romp", "|vlet_riem", "|schouw_riem", "|vlet_stootwil"),
    57: ("|avontuur_romp", "|avontuur_dak"),
    58: ("|eigen", "|straat", "|vlet_dol", "|vlet_roer", "|thor_roer", "|baldur_hendel", "|rib_romp", "|avontuur_romp", "|avontuur_wiel", "|route_woonboten", "|sier", "|kaartgrond"),
    59: (),      # 59 en 60: zelfde level als 58
    60: (),
    61: ("|waterkant", "|bomen", "|thor_*", "|avontuur_*", "|water"),
    62: ("|water", "|avontuur_romp", "|avontuur_anker", "|avontuur_lier_*", "|avontuur_schakel", "|geluid", "|baldur_romp", "|baldur_motor"),
    63: ("|avontuur_romp", "|water", "|haven_0", "|haven_loods*", "|loods_bami", "|loods_vlek", "|geluid", "|sloepen", "|aphrodite_*", "|jeugd_*", "|zeildoek"),
    64: ("|water",),
    65: ("|water",),
}
# hoe de acteurs van een onderdeel in het level heten, als dat niet gewoon de naam van het onderdeel is
HEET = {"zeildoek": ("zeildoek", "haven_aphrodite"),      # de Aphrodite lag tot 62 als los stuk aan de kade; nu vaart ze
        "sluisgroen": ("Sluisgroen ",), "bomen": ("Bomen ",), "struiken_route": ("Struiken ",), "bos_route": ("Bos ",), "sier": ("Ramen ", "Goten en lijsten"), "start": ("Start",), "haven_vlet_blauw": ("haven_vlet_blauw ",), "licht": ("Zon", "Lucht", "Wolken", "Hemellicht", "Beeld"), "ondergrond": ("ondergrond", "grond"), "straat": ("Straat ", "Auto "), "wieken": ("Wieken ",), "waterkant": ("Waterkant ",), "beschoeiing": ("Beschoeiing ",), "harderhaven/waterkant": ("Oever ",), "harderhaven/beschoeiing": ("Beschoeiing ",), "terreingras": ("Terreingras",), "haventerrein": ("haventerrein", "Haventerrein "), "harderhaven/zeilschool": ("harderhaven/zeilschool", "Zeilschool "),
        "haven_boten": ("haven_boten", "haven_boten_0", "haven_boten_1"),
        "harderhaven/haven": ("harderhaven/haven", "harderhaven/haven_0", "harderhaven/haven_1")}      # was in twee stukken, met de pontons erin


def anders(van, tot):
    """Wat er tussen twee versies veranderd is, of None als alles opnieuw moet."""
    if van is None or van >= tot or any(v not in ANDERS for v in range(van + 1, tot + 1)):
        return None
    return {n for v in range(van + 1, tot + 1) for n in ANDERS[v]}


def raakt(patronen, naam):
    """Hoort dit onderdeel ("gebied|naam") bij wat er anders is? patronen: uit anders(), None is alles."""
    return patronen is None or any(fnmatch.fnmatchcase(naam, p) for p in patronen)


def modellen_houden():
    """Bomen staan in beide levels, en touw, staaldraad, lak en hout zitten op veel modellen: gebruik die er al zijn, anders raken de andere de hunne kwijt."""
    for pad in eal.list_assets(MAP, recursive=True):
        naam = pad[len(MAP) + 1:].split("/")[0]
        if naam.startswith("boom_") and naam not in KLAAR:
            m = eal.load_asset(pad)
            if isinstance(m, unreal.StaticMesh):
                KLAAR[naam] = m
        stof = pad.split("/")[-1].split(".")[0]
        if naam == "materialen" and (stof.startswith(("M_lijn_", "M_staaldraad_", "M_boot_", "M_deel", "M_loods")) or stof == "M_mat_14"):
            KLAAR[stof] = eal.load_asset(pad)


def haal_weg(namen):
    """Haal de oude acteurs van deze onderdelen uit het level dat open is."""
    acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
    weg = []
    for a in acteurs.get_all_level_actors():
        label = a.get_actor_label()
        for n in namen:
            if any(label == h or (h.endswith(" ") and label.startswith(h)) for h in HEET.get(n, (n,))):
                weg.append(a)
                break
    acteurs.destroy_actors(weg)
    zeg("deelbouw: %d oude onderdelen weg voor %s" % (len(weg), ", ".join(os.path.basename(n) for n in namen)))
