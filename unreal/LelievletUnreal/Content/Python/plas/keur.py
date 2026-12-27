"""Na het bouwen: welke modellen in het level geven schaduw zonder Nanite? Grote modellen zonder Nanite maken de schaduwen traag."""
import unreal

from .basis import zeg


def zonder_nanite(level):
    s = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    gevonden = {}
    for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
        for c in a.get_components_by_class(unreal.StaticMeshComponent):
            m = c.get_editor_property("static_mesh")
            if not m or not c.get_editor_property("cast_shadow") or s.get_nanite_settings(m).get_editor_property("enabled"):
                continue
            d = m.get_bounding_box()
            maat = max(d.max.x - d.min.x, d.max.y - d.min.y) * 0.01
            gevonden[a.get_actor_label()] = max(maat, gevonden.get(a.get_actor_label(), 0.0))
    lijst = sorted(gevonden.items(), key=lambda q: -q[1])
    zeg("%s: %d modellen met schaduw zonder Nanite. %s" % (level, len(lijst), ", ".join("%s (%.0f m)" % q for q in lijst[:15])))
