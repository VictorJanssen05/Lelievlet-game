"""De rand van de plas: gras dat over de beschoeiing hangt riet ervoor en hoge halmen en bloemen erachter, en riet en gras in de verte. Waar het staat: gereedschap/grond/waterkant.py en oever_ver.py.

Het onderdeel "waterkant", na de planten (groei.py); in Harderhaven met "harderhaven/" ervoor.
"""
import json
import os

import unreal

from .basis import BRON, MAP, eal, mel, probeer, zeg
from .inlezen import bewaar_als, mesh_eerst, nanite
from .neerzetten import groep, schaduw_vast


def vast_materiaal(soort, gebied="", bij="waterkant", kaart=1.0):
    """Zoals de plant in het spel, maar altijd in zicht en in de kleur van de grond (Kaart: zie gras_kleur in groei.py; 0: zijn eigen kleur)."""
    naam = "M_groei_%s_%s" % (bij, soort) + gebied
    pad = MAP + "/materialen/" + naam
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    m = unreal.AssetToolsHelpers.get_asset_tools().create_asset(naam, MAP + "/materialen", unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
    mel.set_material_instance_parent(m, unreal.load_asset(MAP + "/materialen/M_groei_" + soort))
    mel.set_material_instance_scalar_parameter_value(m, "Ver", 100000.0)
    if soort in ("weide", "kort", "gras"):
        mel.set_material_instance_scalar_parameter_value(m, "Kaart", 2.0 if gebied else kaart)
        if gebied:
            mel.set_material_instance_texture_parameter_value(m, "Tint", eal.load_asset(MAP + "/plaatjes/%s_tint" % gebied))
    mel.update_material_instance(m)
    eal.save_loaded_asset(m)
    return m


def waterkant(assen, gebied="", label="Waterkant "):
    """gebied: "" is de plas en de vaarroute, daarna volgt meteen de verte; Harderhaven: gereedschap/grond/waterkant_harderhaven.py."""
    with open(os.path.join(BRON, gebied, "waterkant.json"), encoding="utf-8") as f:
        d = json.load(f)
    for soort, rijen in d.items():
        stof = "weide" if soort == "gras" else soort.replace("hoog_", "")      # een plant uit het spel (groei.py), behalve het gras dat over de rand hangt
        model = mesh_eerst("waterkant_gras", not gebied)[0] if soort == "gras" else eal.load_asset(MAP + "/vlet/groei_" + stof)
        if gebied or soort != "gras":
            model = bewaar_als(model, "waterkant_" + soort + gebied)      # eigen kopie: de kleur van de grond verschilt per gebied
        model.set_material(0, vast_materiaal(stof, gebied))
        nanite(model, True, True)
        eal.save_loaded_asset(model)
        comp = groep(label + soort, model, unreal.HierarchicalInstancedStaticMeshComponent)
        comp.set_editor_property("world_position_offset_disable_distance", 6000)
        probeer("schaduw waterkant", schaduw_vast, comp)
        comp.add_instances([unreal.Transform(assen.punt(t[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[3]), unreal.Vector(t[4], t[4], t[5])) for t in rijen], False, True)
        zeg("waterkant: %d %s" % (len(rijen), soort))
    if not gebied:
        oever_ver("", assen, "Waterkant ver ")


def oever_ver(gebied, assen, label):
    """Riet en oevergras dat er altijd staat: het spel zet het zelf alleen dicht bij de boot neer (gereedschap/grond/oever_ver.py)."""
    with open(os.path.join(BRON, gebied, "oever_ver.json"), encoding="utf-8") as f:
        d = json.load(f)
    for soort, rijen in d.items():
        model = bewaar_als(eal.load_asset(MAP + "/vlet/groei_" + soort), "ver_%s%s" % (soort, gebied))
        model.set_material(0, vast_materiaal(soort, gebied))
        nanite(model, True, True)
        comp = groep(label + soort, model, unreal.HierarchicalInstancedStaticMeshComponent)
        comp.set_editor_property("world_position_offset_disable_distance", 6000)
        comp.set_editor_property("cast_shadow", False)      # schaduw maakt het riet veel te zwaar, zoals in VletGroei.cpp
        comp.add_instances([unreal.Transform(assen.punt(t[:3]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[3]), unreal.Vector(t[4], t[4], t[5])) for t in rijen], False, True)
        zeg("oever in de verte: %d %s" % (len(rijen), soort))
