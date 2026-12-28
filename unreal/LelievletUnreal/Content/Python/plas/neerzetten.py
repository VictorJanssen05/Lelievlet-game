"""Modellen, bomen, zon en lucht in het level zetten."""
import json
import os
import re

import unreal

from .basis import BRON, PROJECT, eal, probeer, zeg
from .inlezen import KLAAR, mesh, mesh_eens, nanite, plaatje, slots
from .materialen import doorschijnend, verf


def zet(soort, plek=None, draai=None, naam=""):
    a = unreal.get_editor_subsystem(unreal.EditorActorSubsystem).spawn_actor_from_class(soort, plek or unreal.Vector(), draai or unreal.Rotator())
    a.set_actor_label(naam)
    return a


def zet_model(m, naam, schaduw=True):
    a = zet(unreal.StaticMeshActor, naam=naam)
    c = a.static_mesh_component
    c.set_static_mesh(m)
    c.set_editor_property("cast_shadow", schaduw)
    return c


def havenvletten(naam, s, assen):
    """Afgemeerde vletten: een model op meer plekken. Met een zesde getal is het dat Bootje van de zeilschool, in zijn eigen kleur; zonder een van Stella Maris."""
    from .stella import stella_maris      # hier pas: stella.py heeft via bootverf.py en ondergrond.py dit bestand zelf nodig
    m = mesh_eens(naam)
    probeer("nanite " + naam, nanite, m)
    for nr, p in enumerate(s["haven_vletten"]):
        if p[0] != naam:
            continue
        c = zet_model(m, "%s %d" % (naam, nr + 1))
        c.set_mobility(unreal.ComponentMobility.MOVABLE)      # hij deint: VletEffect.cpp vindt hem aan zijn tag
        c.get_owner().set_editor_property("tags", ["ligt_%d" % nr])
        c.get_owner().set_actor_location_and_rotation(assen.punt(p[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-p[4]), False, True)
        if len(p) > 5:
            _bootje(c, m, int(p[5]))
        else:
            stella_maris(c, m, assen)


def _bootje(c, m, nr):
    with open(os.path.join(PROJECT, "..", "zeilkern", "boten", "vloot.h"), encoding="utf-8") as f:
        kleur = int(re.findall(r'"bootje_naam_%d", false, 0x(\w+)' % nr, f.read())[0], 16)
    romp = verf("M_bootje_%d" % nr, "M_romplak", kleur)
    roer = verf("M_bootje_%d_roer" % nr, "M_romplak", kleur, 0.374)
    if "binnen" not in KLAAR:
        KLAAR["binnen"] = verf("M_bootje_binnen", "M_bootkleur", 0xC3C7C8)
    lak = [romp, roer]
    effen = [slot for slot in slots(m) if slot.startswith("mat_")]      # de nummers verschuiven als Godot opnieuw exporteert, de volgorde niet
    for i, slot in enumerate(slots(m)):
        if slot.startswith("lak_") and lak:      # eerst de romp, dan het roer
            c.set_material(i, lak.pop(0))
        elif slot in (effen[0], "stootrand", "dolboord"):      # de binnenkant en de randen
            c.set_material(i, KLAAR["binnen"])
        elif slot == effen[1]:                    # het beslag op mast en giek
            c.set_material(i, verf("M_bootje_%d_beslag" % nr, "M_bootkleur", kleur))


def bomen(s, assen):
    # de plas: struiken langs de waterkant en het bos verder weg (gereedschap/grond/struiken.py en bos.py); Harderhaven: groen_buiten.py en harderhaven_ver.py
    erbij = _rijen("harderhaven/struiken") + _rijen("harderhaven/bos") if s["gebied"] else _rijen("struiken") + _rijen("bos")
    _soorten(s["bomen"] + s.get("route_bomen", []) + erbij, "Bomen ", s, assen)


def struiken_route(s, assen):
    """Struiken langs de vaarroute, los van de bomen: samen vragen ze te veel geheugen (gereedschap/grond/groen_buiten.py)."""
    _soorten(_rijen("struiken_route"), "Struiken ", s, assen)


def bos_route(s, assen):
    """De bomen verder van de vaarroute, tot 1 km (gereedschap/grond/achterland.py)."""
    _soorten(_rijen("bos_route"), "Bos ", s, assen)


def _rijen(naam):
    with open(os.path.join(BRON, naam + ".json"), encoding="utf-8") as f:
        return json.load(f)


def _soorten(rijen, groepnaam, s, assen):
    per = {}
    for t in rijen:
        per.setdefault(int(t[0]), []).append(t)
    for i, lijst in sorted(per.items()):
        soort = s["boomsoorten"][i]
        probeer("boom " + soort, _boom, soort, lijst, s, assen, groepnaam)


def _blad(soort, s):
    return doorschijnend("M_Blad_" + soort, plaatje("blad_" + soort), s["bladtint"][soort], (0.92, 1.14, 0.50), 0.6, True, 3.0)      # tegen de zon in licht het blad geelgroen op


def blad(s, assen):
    """Alleen het materiaal van het blad: de bomen die er al staan, gebruiken het meteen."""
    for soort in s["boomsoorten"]:
        probeer("blad " + soort, _blad, soort, s)


def _boom_model(soort, s):
    naam = "boom_" + soort
    if naam in KLAAR:      # staat ook al in het vorige level
        return KLAAR[naam]
    m = mesh_eens(naam)
    stof = _blad(soort, s)
    namen = slots(m)
    for i, n in enumerate(namen):
        if "blad" in n.lower() or (i == 1 and len(namen) == 2):
            m.set_material(i, stof)
    probeer("nanite " + soort, nanite, m, True, True)
    eal.save_loaded_asset(m)
    return m


def _boom(soort, lijst, s, assen, groepnaam):
    m = _boom_model(soort, s)
    zeg("%s: %d bomen" % (soort, len(lijst)))
    plekken = []
    for t in lijst:      # soort, x, y, z, hoogte, breedte, draaiing
        plekken.append(unreal.Transform(assen.punt(t[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[6]), unreal.Vector(t[5], t[5], t[4])))
    comp = groep(groepnaam + soort, m, unreal.HierarchicalInstancedStaticMeshComponent)
    comp.set_editor_property("world_position_offset_disable_distance", 9000)      # verder dan 90 m zie je het blad niet bewegen
    schaduw_vast(comp)
    comp.add_instances(plekken, False, True)


def schaduw_vast(comp):
    """De schaduw niet elk beeld opnieuw tekenen omdat blad of een boot een beetje beweegt: dat kost bij duizenden bomen veel beelden per seconde."""
    comp.set_editor_property("shadow_cache_invalidation_behavior", unreal.ShadowCacheInvalidationBehavior.RIGID)


def groep(naam, m, soort=unreal.InstancedStaticMeshComponent):
    """Een leeg onderdeel in het level waar een model op veel plekken in kan."""
    drager = zet(unreal.StaticMeshActor, naam=naam)
    sub = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
    ouder = sub.k2_gather_subobject_data_for_instance(drager)[0]
    par = unreal.AddNewSubobjectParams()
    par.set_editor_property("parent_handle", ouder)
    par.set_editor_property("new_class", soort)
    greep, reden = sub.add_new_subobject(par)
    bib = unreal.SubobjectDataBlueprintFunctionLibrary
    comp = bib.get_object(bib.get_data(greep))
    if not isinstance(comp, unreal.InstancedStaticMeshComponent):
        raise RuntimeError("groep maken lukte niet: %s" % reden)
    comp.set_static_mesh(m)
    return comp


def wieken(assen):
    """De wieken van De Ster en De Lelie (gereedschap/grond/molens.py); VletEffect.cpp vindt ze aan hun tag en laat ze draaien."""
    with open(os.path.join(BRON, "wieken.json"), encoding="utf-8") as f:
        for naam, as_ in json.load(f).items():
            m = mesh("wieken_" + naam)
            probeer("nanite wieken", nanite, m)
            c = zet_model(m, "Wieken " + naam)
            c.set_mobility(unreal.ComponentMobility.MOVABLE)
            c.get_owner().set_editor_property("tags", ["wieken"])
            c.get_owner().set_actor_location(assen.punt(as_), False, True)


# Wolken kostten 1,9 ms per beeld op hoog. Minder stappen per straal: het verschil verdwijnt in het samenvoegen van opeenvolgende beelden (TSR).
WOLKEN = {"view_sample_count_scale": 0.6, "shadow_view_sample_count_scale": 0.5, "reflection_view_sample_count_scale_value": 0.5,
          "shadow_reflection_view_sample_count_scale_value": 0.5, "stop_tracing_transmittance_threshold": 0.02}


def licht(s, assen):
    from .wolken import SCHADUW, wolken      # hier, want wolken.py gebruikt zelf iets uit dit bestand
    z = assen.richting([-q for q in s["zon"]])
    zon = zet(unreal.DirectionalLight, unreal.Vector(0, 0, 3000), unreal.MathLibrary.make_rot_from_x(z), "Zon")
    c = zon.get_component_by_class(unreal.DirectionalLightComponent)
    c.set_mobility(unreal.ComponentMobility.MOVABLE)
    c.set_editor_property("intensity", 9.0)
    c.set_editor_property("atmosphere_sun_light", True)
    c.set_editor_property("light_source_angle", 0.6)
    for k, deel in SCHADUW.items():
        probeer("schaduw van de wolken " + k, c.set_editor_property, k, deel)
    zet(unreal.SkyAtmosphere, naam="Lucht")
    w = zet(unreal.VolumetricCloud, naam="Wolken").get_component_by_class(unreal.VolumetricCloudComponent)
    for k, deel in WOLKEN.items():
        probeer("wolken " + k, w.set_editor_property, k, deel)
    stof = probeer("wolkenmateriaal", wolken, assen)
    if stof:
        w.set_material(stof)
    h = zet(unreal.SkyLight, unreal.Vector(0, 0, 2000), naam="Hemellicht").get_component_by_class(unreal.SkyLightComponent)
    h.set_mobility(unreal.ComponentMobility.MOVABLE)
    h.set_editor_property("real_time_capture", True)
    h.set_editor_property("cubemap_resolution", 512)      # de wolken in het water waren blokkerig
    h.set_editor_property("intensity", 1.6)      # de kant van de boot in de schaduw was te donker
    pp = zet(unreal.PostProcessVolume, naam="Beeld")
    pp.set_editor_property("unbound", True)
    i = pp.get_editor_property("settings")
    for k, w in {"motion_blur_amount": 0.0, "vignette_intensity": 0.15, "bloom_intensity": 0.3, "auto_exposure_bias": 0.3,
                 "lumen_scene_lighting_quality": 1.0, "lumen_final_gather_quality": 1.0}.items():
        i.set_editor_property("override_" + k, True)
        i.set_editor_property(k, w)
    pp.set_editor_property("settings", i)
