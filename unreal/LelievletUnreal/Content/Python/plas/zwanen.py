"""De vogels op en langs het water, met botten in hun hals: de knobbelzwaan (gereedschap/zwaan/maak_zwaan.py) en de eend, gans en reiger
(gereedschap/vogels/maak_vogels.py). Source/VletZwanen.cpp zet ze neer.
"""
import unreal

from .basis import MAP, eal, probeer, zeg
from .inlezen import importeer, plaatje
from .mensverf import reliefplaat, verfstof

LICHTER = 4                 # het model zelf en drie lichtere versies voor verder weg
MATEN = {"zwaan": (98.6, 56.3, 86.8), "eend": (50.1, 22.3, 39.1), "gans": (85.5, 37.9, 67.8), "reiger": (65.4, 27.4, 94.4)}      # cm: lang, breed, hoog; hij hoort langs x te liggen, met zijn kop omhoog


def zwanen():
    for naam, maat in MATEN.items():
        probeer(naam, vogel, naam, maat)
    probeer("eend_vrouw", ander_kleed, "eend", "eend_vrouw")


def ander_kleed(van, naam):
    """Hetzelfde model met een andere kleurplaat (gereedschap/vogels/verenkleed.py)."""
    pad = MAP + "/vlet/" + naam
    stof = verfstof("M_" + naam, plaatje(naam + "_kleur", ".jpg"), 0.6, relief=plaatje(van + "_relief", ".jpg"), skelet=True)
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    k = eal.duplicate_asset(MAP + "/vlet/" + van, pad)
    if not k:
        raise RuntimeError("kon %s niet maken van %s" % (naam, van))
    vakken = list(k.get_editor_property("materials"))
    for vak in vakken:
        vak.set_editor_property("material_interface", stof)
    k.set_editor_property("materials", vakken)
    eal.save_loaded_asset(k)


def vogel(naam, hoort):
    pad, map_ = MAP + "/vlet/" + naam, MAP + "/" + naam
    relief = plaatje(naam + "_relief", ".jpg")
    reliefplaat(relief)
    stof = verfstof("M_" + naam, plaatje(naam + "_kleur", ".jpg"), 0.6, relief=relief, skelet=True)
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    if eal.does_directory_exist(map_):
        eal.delete_directory(map_)
    unreal.SystemLibrary.collect_garbage()
    modellen = [a for a in importeer(naam + ".glb", map_) if isinstance(a, unreal.SkeletalMesh)]
    if len(modellen) != 1:
        raise RuntimeError("%d modellen met een skelet in %s.glb, dat moet er een zijn" % (len(modellen), naam))
    m = modellen[0]
    b = m.get_imported_bounds()
    maat = [2.0 * getattr(b.box_extent, as_) for as_ in "xyz"]
    if any(abs(a - h) > 0.1 * h for a, h in zip(maat, hoort)):
        raise RuntimeError("%s ligt verkeerd of heeft een andere maat: %.0f x %.0f x %.0f cm" % (naam, *maat))
    vakken = list(m.get_editor_property("materials"))
    for vak in vakken:
        vak.set_editor_property("material_interface", stof)
    m.set_editor_property("materials", vakken)
    s = unreal.get_editor_subsystem(unreal.SkeletalMeshEditorSubsystem)
    probeer("lichtere " + naam, s.regenerate_lod, m, LICHTER)
    eal.save_directory(map_)
    k = eal.duplicate_loaded_asset(m, pad)
    if not k:
        raise RuntimeError("kon %s niet bewaren" % pad)
    eal.save_loaded_asset(k)
    zeg("%s: %.0f cm lang, punten per versie %s" % (naam, maat[0], ", ".join(str(s.get_num_verts(m, i)) for i in range(s.get_lod_count(m)))))
