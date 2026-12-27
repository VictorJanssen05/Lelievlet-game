"""Modellen en plaatjes uit de map Bron in Unreal zetten."""
import os

import unreal

from .basis import BRON, GELUID, MAP, eal, zeg


def importeer(bestand, map_):
    t = unreal.AssetImportTask()
    t.set_editor_property("filename", os.path.join(BRON, bestand))
    t.set_editor_property("destination_path", map_)
    t.set_editor_property("automated", True)
    t.set_editor_property("replace_existing", True)
    t.set_editor_property("save", True)
    t.set_editor_property("async_", False)
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
    return [eal.load_asset(p) for p in eal.list_assets(map_, recursive=True)]


def mesh(naam):
    # eerst alles van de vorige keer weg: Unreal vernieuwt bij opnieuw inlezen wel het model, maar niet de materialen
    if eal.does_directory_exist(MAP + "/" + naam):
        eal.delete_directory(MAP + "/" + naam)
        unreal.SystemLibrary.collect_garbage()
    alles = importeer(naam + ".glb", MAP + "/" + naam)
    meshes = [a for a in alles if isinstance(a, unreal.StaticMesh)]
    if not meshes:
        raise RuntimeError("geen model gevonden in " + naam)
    zeg("ingelezen: %s (%d model, %d onderdelen)" % (naam, len(meshes), len(alles)))
    return meshes[0]


KLAAR = {}      # modellen en materialen die meer onderdelen delen; plas/stand.py onthoudt ze als Unreal opnieuw start


def mesh_eens(naam):
    """Zoals mesh, maar een tweede level krijgt hetzelfde model."""
    if naam not in KLAAR:
        KLAAR[naam] = mesh(naam)
        eal.save_loaded_asset(KLAAR[naam])
    return KLAAR[naam]


def mesh_eerst(naam, eerste):
    """Voor een model dat eerst op de plas (eerste) en daarna in Harderhaven staat: (model, of het nu ingelezen is en dus nog een materiaal moet krijgen)."""
    vers = eerste or naam not in KLAAR
    if vers:
        KLAAR[naam] = mesh(naam)
    return KLAAR[naam], vers


def plaatje(naam, eind=".png"):
    for a in importeer(naam + eind, MAP + "/plaatjes"):
        if isinstance(a, unreal.Texture2D) and a.get_name() == os.path.basename(naam):
            return a
    raise RuntimeError("plaatje niet gevonden: " + naam)


def opname(naam, lus):
    """Geluid uit assets/geluid van het Godot-spel; bronnen staan daar in BRONNEN.md."""
    for a in importeer(os.path.join(GELUID, naam + ".ogg"), MAP + "/geluid"):
        if isinstance(a, unreal.SoundWave) and a.get_name() == naam:
            a.set_editor_property("looping", lus)
            eal.save_loaded_asset(a)
            return a
    raise RuntimeError("geluid niet ingelezen: " + naam)


def nanite(m, aan=True, blad=False):
    s = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    n = s.get_nanite_settings(m)
    n.set_editor_property("enabled", aan)
    if blad:
        try:      # houdt de kronen in de verte even vol; de naam verschilt per versie van Unreal
            n.set_editor_property("shape_preservation", unreal.NaniteShapePreservation.PRESERVE_AREA)
        except Exception:
            zeg("LET OP: kronen kunnen in de verte dunner worden")
    s.set_nanite_settings(m, n, True)


def slots(m):
    return [str(s.get_editor_property("material_slot_name")) for s in m.get_editor_property("static_materials")]


def bewaar_als(m, naam):
    """Vaste plek voor modellen die de C++-code laadt: /Game/Plas/vlet/<naam>."""
    pad = MAP + "/vlet/" + naam
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    k = eal.duplicate_loaded_asset(m, pad)
    if not k:
        raise RuntimeError("kon %s niet bewaren" % pad)
    eal.save_loaded_asset(k)
    return k
