"""De mens te voet met een skelet (Bron/mens.glb, uit gereedschap/mens_skelet.py): de videokaart beweegt hem, het spel zegt alleen hoe elk bot staat.

Lukt het niet, dan tekent het spel de mensen op de oude manier (Source/VletMens.cpp). Los proberen, zonder het level te bouwen: gereedschap/proef_mens.py.
"""
import json
import os

import unreal

from .basis import BRON, MAP, eal, mel, probeer, zeg
from .inlezen import importeer

NAAM = "mens"
BOTTEN = 27                 # zoals in te_voet.json, plus de wortel
LICHTER = 4                 # het model zelf en drie lichtere versies voor verder weg
SKELET = unreal.MaterialUsage.MATUSAGE_SKELETAL_MESH


def mag_op_skelet(stof):
    """Een stof zonder dit vinkje wordt op een skelet grijs in de losse versie."""
    basis = stof.get_base_material() if stof else None
    if not basis:
        return False
    if mel.has_material_usage(basis, SKELET):
        return True
    if not basis.get_path_name().startswith("/Game/"):      # van Unreal zelf, daar blijven we af
        return False
    mel.set_material_usage(basis, SKELET)
    mel.recompile_material(basis)
    eal.save_loaded_asset(basis)
    return mel.has_material_usage(basis, SKELET)


def kleed(m):
    """De stoffen van het gewone model, en waar dat niet mag die van plas/eigen.py. Het spel geeft ze daarna de gekozen kleur."""
    gewoon = eal.load_asset(MAP + "/vlet/te_voet")
    van = {str(s.get_editor_property("material_slot_name")): s.get_editor_property("material_interface") for s in gewoon.get_editor_property("static_materials")}
    nieuw, eigen = [], []
    for vak in m.get_editor_property("materials"):
        naam = str(vak.get_editor_property("material_slot_name"))
        stof = van.get(naam)
        if not mag_op_skelet(stof):
            stof = eal.load_asset("%s/materialen/M_zeiler_%s" % (MAP, naam.removeprefix("mat_")))
            eigen.append(naam)
            if not mag_op_skelet(stof):
                raise RuntimeError("geen stof voor " + naam)
        vak.set_editor_property("material_interface", stof)
        nieuw.append(vak)
    m.set_editor_property("materials", nieuw)
    zeg("mens: %d stoffen, met eigen verf: %s" % (len(nieuw), ", ".join(eigen) or "geen"))


def lees_in():
    with open(os.path.join(BRON, "te_voet.json")) as f:
        kop = json.load(f)
    for oud in (MAP + "/vlet/" + NAAM, MAP + "/" + NAAM):
        if eal.does_asset_exist(oud):
            eal.delete_asset(oud)
        if eal.does_directory_exist(oud):
            eal.delete_directory(oud)
    unreal.SystemLibrary.collect_garbage()
    alles = importeer(NAAM + ".glb", MAP + "/" + NAAM)
    zeg("mens: ingelezen als " + ", ".join("%s (%s)" % (a.get_name(), type(a).__name__) for a in alles))
    modellen = [a for a in alles if isinstance(a, unreal.SkeletalMesh)]
    if len(modellen) != 1:
        raise RuntimeError("%d modellen met een skelet in mens.glb, dat moet er een zijn" % len(modellen))
    m = modellen[0]
    vakken = {str(s.get_editor_property("material_slot_name")) for s in m.get_editor_property("materials")}
    if vakken != {d["materiaal"] for d in kop["delen"]}:
        raise RuntimeError("andere vakken dan in te_voet.json: " + ", ".join(sorted(vakken)))
    b = m.get_imported_bounds()
    hoog, midden = b.box_extent.z * 2.0, b.origin.z
    zeg("mens: midden %.0f %.0f %.0f, maat %.0f x %.0f x %.0f cm" % (b.origin.x, b.origin.y, midden, b.box_extent.x * 2.0, b.box_extent.y * 2.0, hoog))
    if not (150.0 < hoog < 200.0 and 70.0 < midden < 105.0):      # hij hoort rechtop te staan, met zijn voeten op 0
        raise RuntimeError("de mens staat niet rechtop of is te groot of te klein")
    kleed(m)
    s = unreal.get_editor_subsystem(unreal.SkeletalMeshEditorSubsystem)
    probeer("lichtere mensen", s.regenerate_lod, m, LICHTER)
    zeg("mens: punten per versie " + ", ".join(str(s.get_num_verts(m, i)) for i in range(s.get_lod_count(m))))
    eal.save_directory(MAP + "/" + NAAM)
    pad = MAP + "/vlet/" + NAAM
    k = eal.duplicate_loaded_asset(m, pad)
    if not k:
        raise RuntimeError("kon %s niet bewaren" % pad)
    eal.save_loaded_asset(k)
    zeg("mens met skelet staat klaar")
    return True


def mensen():
    """Mag mislukken zonder de rest tegen te houden: het spel kan het ook zonder."""
    if probeer("mens met skelet", lees_in):
        return True
    if eal.does_asset_exist(MAP + "/vlet/" + NAAM):
        eal.delete_asset(MAP + "/vlet/" + NAAM)
    zeg("LET OP: mensen te voet worden op de oude, trage manier getekend")
    return False
