"""Het model van iedereen in het spel (Joe, Bron/mens.glb, uit gereedschap/mensen/maak_mens.py) met een skelet: de videokaart beweegt hem, het spel
zegt alleen hoe elk bot staat. Zijn stoffen staan in mensverf.py.

Lukt het niet, dan tekent het spel de mensen op de oude manier (Source/VletMens.cpp). Los proberen, zonder het level te bouwen: gereedschap/proef_mens.py.
"""
import unreal

from .basis import MAP, eal, probeer, zeg
from .inlezen import importeer
from .mensverf import DELEN, verf

LICHTER = 4                 # het model zelf en drie lichtere versies voor verder weg


def kleed(m):
    nieuw = []
    for vak in m.get_editor_property("materials"):
        naam = str(vak.get_editor_property("material_slot_name"))
        stof = eal.load_asset("%s/materialen/M_zeiler_%s" % (MAP, naam.removeprefix("mat_")))
        if not stof:
            raise RuntimeError("geen stof voor " + naam)
        vak.set_editor_property("material_interface", stof)
        nieuw.append(vak)
    m.set_editor_property("materials", nieuw)


def lees_in(naam):
    for oud in (MAP + "/vlet/" + naam, MAP + "/" + naam):
        if eal.does_asset_exist(oud):
            eal.delete_asset(oud)
        if eal.does_directory_exist(oud):
            eal.delete_directory(oud)
    unreal.SystemLibrary.collect_garbage()
    alles = importeer(naam + ".glb", MAP + "/" + naam)
    modellen = [a for a in alles if isinstance(a, unreal.SkeletalMesh)]
    if len(modellen) != 1:
        raise RuntimeError("%d modellen met een skelet in %s.glb, dat moet er een zijn" % (len(modellen), naam))
    m = modellen[0]
    vakken = {str(s.get_editor_property("material_slot_name")) for s in m.get_editor_property("materials")}
    if vakken != {"mat_%d" % i for i in range(DELEN)}:
        raise RuntimeError("andere vakken dan verwacht: " + ", ".join(sorted(vakken)))
    b = m.get_imported_bounds()
    hoog, midden = b.box_extent.z * 2.0, b.origin.z
    if not (150.0 < hoog < 200.0 and 70.0 < midden < 105.0):      # hij hoort rechtop te staan, met zijn voeten op 0
        raise RuntimeError("%s staat niet rechtop of is te groot of te klein: midden %.0f, hoog %.0f cm" % (naam, midden, hoog))
    kleed(m)
    s = unreal.get_editor_subsystem(unreal.SkeletalMeshEditorSubsystem)
    probeer("lichtere mensen", s.regenerate_lod, m, LICHTER)
    eal.save_directory(MAP + "/" + naam)
    pad = MAP + "/vlet/" + naam
    k = eal.duplicate_loaded_asset(m, pad)
    if not k:
        raise RuntimeError("kon %s niet bewaren" % pad)
    eal.save_loaded_asset(k)
    zeg("%s: %.0f cm, punten per versie %s" % (naam, hoog, ", ".join(str(s.get_num_verts(m, i)) for i in range(s.get_lod_count(m)))))
    return True


def mensen():
    """Mag mislukken zonder de rest tegen te houden: het spel kan het ook zonder. Geeft of het gelukt is."""
    verf()
    for nr in range(6):      # van toen er zes verschillende mensen waren
        if eal.does_asset_exist("%s/vlet/mens_%d" % (MAP, nr)):
            eal.delete_asset("%s/vlet/mens_%d" % (MAP, nr))
    if probeer("mens", lees_in, "mens"):
        return True
    if eal.does_asset_exist(MAP + "/vlet/mens"):
        eal.delete_asset(MAP + "/vlet/mens")
    zeg("LET OP: zonder het model mens worden mensen op de oude, trage manier getekend")
    return False
