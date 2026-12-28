"""Het model van iedereen in het spel (Joe, Bron/mens.glb, uit gereedschap/mensen/maak_mens.py) met een skelet: de videokaart beweegt hem, het spel
zegt alleen hoe elk bot staat. Zijn stoffen staan in mensverf.py.

Lukt het niet, dan tekent het spel de mensen op de oude manier (Source/VletMens.cpp). Los proberen, zonder het level te bouwen: gereedschap/proef_mens.py.
"""
import unreal

from .basis import MAP, eal, probeer, zeg
from .inlezen import importeer
from .mensverf import DELEN, verf

# het model zelf en drie lichtere versies: welk deel van de driehoeken, en hoe groot hij dan hooguit in beeld is (1 = het hele scherm).
# Bij 90 graden beeldhoek is dat vanaf ongeveer 6, 16 en 40 m. Unreal halveert na de eerste stap hooguit (gemeten: 0,35, 0,12 en 0,04 werden 0,35, 0,175 en 0,087).
LICHTER = ((1.0, 1.0), (0.24, 0.28), (0.12, 0.105), (0.06, 0.042))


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


def lod_instelling():
    """Hoe licht elke versie is en vanaf waar je hem ziet. Een los bestand, want bij het model zelf kan Python er niet bij (lod_info is afgeschermd)."""
    pad = MAP + "/materialen/LOD_mens"
    if eal.does_asset_exist(pad):
        d = eal.load_asset(pad)
    else:
        maker = unreal.DataAssetFactory()
        maker.set_editor_property("data_asset_class", unreal.SkeletalMeshLODSettings)
        d = unreal.AssetToolsHelpers.get_asset_tools().create_asset("LOD_mens", MAP + "/materialen", unreal.SkeletalMeshLODSettings, maker)
    if not d:
        raise RuntimeError("geen LOD_mens")
    groepen = []
    for deel, groot in LICHTER:
        q = unreal.SkeletalMeshLODGroupSettings()
        q.set_editor_property("screen_size", unreal.PerPlatformFloat(groot))
        q.set_editor_property("lod_hysteresis", 0.02)
        r = q.get_editor_property("reduction_settings")
        r.set_editor_property("num_of_triangles_percentage", deel)
        r.set_editor_property("base_lod", 0)
        q.set_editor_property("reduction_settings", r)
        groepen.append(q)
    d.set_editor_property("lod_groups", groepen)
    eal.save_loaded_asset(d)
    return d


def maak_lichter(s, m):
    """Het beste model alleen dichtbij: de bemanning van een andere boot heeft een fractie van de driehoeken nodig. De instelling moet er al zijn als
    Unreal de versies erbij maakt: anders halveert het elke keer (0,5, 0,25, 0,125) en blijft dat zo, ook als de instelling daarna komt (gezien in VERSIE 51 en 52)."""
    probeer("instelling van de lichtere mensen", lambda: m.set_editor_property("lod_settings", lod_instelling()))
    if not s.regenerate_lod(m, len(LICHTER)):
        raise RuntimeError("geen lichtere versies")
    n = [s.get_num_verts(m, i) for i in range(s.get_lod_count(m))]
    if len(n) != len(LICHTER) or n[1] > 0.27 * n[0] or n[-1] > 0.09 * n[0]:      # gehalveerd is het 0,31 en 0,105
        zeg("LET OP mens: de lichtere versies volgen LICHTER niet, punten %s" % n)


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
    probeer("lichtere mensen", maak_lichter, s, m)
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
