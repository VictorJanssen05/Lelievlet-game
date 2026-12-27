"""De knobbelzwaan (Bron/zwaan.glb, uit gereedschap/zwaan/maak_zwaan.py) met botten in zijn hals. Source/VletZwanen.cpp zet er een stuk of twaalf neer."""
import unreal

from .basis import MAP, eal, probeer, zeg
from .inlezen import importeer, plaatje
from .mensverf import reliefplaat, verfstof

LICHTER = 4                 # het model zelf en drie lichtere versies voor verder weg
PAD = MAP + "/vlet/zwaan"


def zwanen():
    relief = plaatje("zwaan_relief", ".jpg")
    reliefplaat(relief)
    stof = verfstof("M_zwaan", plaatje("zwaan_kleur", ".jpg"), 0.6, relief=relief, skelet=True)
    if eal.does_asset_exist(PAD):
        eal.delete_asset(PAD)
    if eal.does_directory_exist(MAP + "/zwaan"):
        eal.delete_directory(MAP + "/zwaan")
    unreal.SystemLibrary.collect_garbage()
    modellen = [a for a in importeer("zwaan.glb", MAP + "/zwaan") if isinstance(a, unreal.SkeletalMesh)]
    if len(modellen) != 1:
        raise RuntimeError("%d modellen met een skelet in zwaan.glb, dat moet er een zijn" % len(modellen))
    m = modellen[0]
    b = m.get_imported_bounds()
    maat = [2.0 * getattr(b.box_extent, as_) for as_ in "xyz"]
    if not (90.0 < maat[0] < 110.0 and 45.0 < maat[1] < 65.0 and 75.0 < maat[2] < 95.0):      # hij hoort langs x te liggen, met zijn kop omhoog
        raise RuntimeError("de zwaan ligt verkeerd of heeft een andere maat: %.0f x %.0f x %.0f cm" % tuple(maat))
    vakken = list(m.get_editor_property("materials"))
    for vak in vakken:
        vak.set_editor_property("material_interface", stof)
    m.set_editor_property("materials", vakken)
    s = unreal.get_editor_subsystem(unreal.SkeletalMeshEditorSubsystem)
    probeer("lichtere zwanen", s.regenerate_lod, m, LICHTER)
    eal.save_directory(MAP + "/zwaan")
    k = eal.duplicate_loaded_asset(m, PAD)
    if not k:
        raise RuntimeError("kon %s niet bewaren" % PAD)
    eal.save_loaded_asset(k)
    zeg("zwaan: %.0f cm lang, punten per versie %s" % (maat[0], ", ".join(str(s.get_num_verts(m, i)) for i in range(s.get_lod_count(m)))))
