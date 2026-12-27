"""De rand van de plas: gras dat over de beschoeiing hangt en riet ervoor. Waar het staat: gereedschap/grond/waterkant.py. Hoort bij het onderdeel "planten"."""
import json
import os

import unreal

from .basis import BRON, MAP, eal, mel, probeer, zeg
from .inlezen import bewaar_als, mesh, nanite
from .neerzetten import groep, schaduw_vast


def _vast_materiaal(soort):
    """Zoals de plant in het spel, maar altijd in zicht en op de plas in de kleur van de grond."""
    naam = "M_groei_waterkant_" + soort
    pad = MAP + "/materialen/" + naam
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    m = unreal.AssetToolsHelpers.get_asset_tools().create_asset(naam, MAP + "/materialen", unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    mel.set_material_instance_parent(m, unreal.load_asset(MAP + "/materialen/M_groei_" + soort))
    mel.set_material_instance_scalar_parameter_value(m, "Ver", 100000.0)
    if soort == "weide":
        mel.set_material_instance_scalar_parameter_value(m, "Kaart", 1.0)
    mel.update_material_instance(m)
    eal.save_loaded_asset(m)
    return m


def waterkant(assen):
    with open(os.path.join(BRON, "waterkant.json"), encoding="utf-8") as f:
        d = json.load(f)
    for soort, model, stof in (("gras", mesh("waterkant_gras"), "weide"), ("riet", bewaar_als(eal.load_asset(MAP + "/vlet/groei_riet"), "waterkant_riet"), "riet")):
        model.set_material(0, _vast_materiaal(stof))
        nanite(model, True, True)
        comp = groep("Waterkant " + soort, model, unreal.HierarchicalInstancedStaticMeshComponent)
        comp.set_editor_property("world_position_offset_disable_distance", 6000)
        probeer("schaduw waterkant", schaduw_vast, comp)
        comp.add_instances([unreal.Transform(assen.punt(t[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[3]), unreal.Vector(t[4], t[4], t[5])) for t in d[soort]], False, True)
        zeg("waterkant: %d %s" % (len(d[soort]), soort))
