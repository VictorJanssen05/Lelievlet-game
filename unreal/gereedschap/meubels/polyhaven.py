"""Maakt Bron/straat_bank.glb en Bron/straat_picknick.glb van modellen van Poly Haven (CC0: vrij te gebruiken, ook in een openbare repo).

    python3 unreal/gereedschap/meubels/polyhaven.py      (heeft de Python-module bpy nodig; haalt ongeveer 12 MB op)
De bank komt uit de losse delen van "modular_street_seating", de tafel is "wooden_picnic_table", smaller gemaakt. Voorkant naar +x, voet op y = 0, zoals straat_vormen.py.
"""
import json, math, os, sys, tempfile
HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HIER, '..', '..', '..', 'tools', 'omgeving')]
import bpy
from mathutils import Matrix

from ophalen import haal

BRON = os.path.join(HIER, '..', '..', 'LelievletUnreal', 'Bron')
CACHE = os.path.join(tempfile.gettempdir(), 'polyhaven')
PLAAT = 512      # beeldpunten: je ziet ze vanaf het water
# deel van de bank: (langs de bank, omhoog, gespiegeld), m; in het bestand liggen ze een stukje uit elkaar
BANK = [('seat', 0.0, 0.45, False), ('seat_back', 0.0, 0.445, False), ('crossbar', 0.0, 0.165, False), ('back_support_r', -0.94, 0.45, False), ('back_support_l', 0.94, 0.45, False)] + [
    (deel, kant * 0.96, y, kant > 0) for deel, y in (('legs_single', 0.0), ('arm_rest_01', 0.45)) for kant in (-1, 1)]


def model(naam):
    """Ophalen en inlezen: {naam van het deel: object}."""
    with open(haal('https://api.polyhaven.com/files/' + naam, os.path.join(CACHE, naam, 'bestanden.json'))) as f:
        d = json.load(f)['gltf']['1k']['gltf']
    for deel, v in d['include'].items():
        haal(v['url'], os.path.join(CACHE, naam, deel))
    pad = haal(d['url'], os.path.join(CACHE, naam, naam + '.gltf'))
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=pad)
    return {o.name: o for o in bpy.context.scene.objects if o.type == 'MESH'}


def bewaar(objecten, naam, draai):
    for o in bpy.context.scene.objects:
        o.select_set(o in objecten)
    for o in objecten:
        o.data.transform(draai @ o.matrix_world)
        if (draai @ o.matrix_world).determinant() < 0:
            o.data.flip_normals()
        while len(o.data.uv_layers) > 1:
            o.data.uv_layers.remove(o.data.uv_layers[-1])
        o.data.uv_layers[0].name = 'uv'
        o.matrix_world = Matrix()
    bpy.context.view_layer.objects.active = objecten[0]
    bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = 'straat_' + naam
    for i in bpy.data.images:
        if i.size[0] > PLAAT:
            i.scale(PLAAT, PLAAT)
    pad = os.path.join(BRON, 'straat_%s.glb' % naam)
    bpy.ops.export_scene.gltf(filepath=pad, use_selection=True, export_image_format='JPEG', export_jpeg_quality=85, export_yup=True)
    print(naam, len(o.data.polygons), 'driehoeken', [round(q, 2) for q in o.dimensions], os.path.getsize(pad) // 1024, 'kB')


def main():
    kwart = Matrix.Rotation(math.radians(90), 4, 'Z')      # voorkant van -y naar +x (Blender: z omhoog)
    d = model('modular_street_seating')
    delen = []
    for deel, x, y, spiegel in BANK:
        o = d[deel].copy()
        o.data = d[deel].data.copy()
        bpy.context.scene.collection.objects.link(o)
        plek = o.matrix_world.copy()
        plek.translation = (0, 0, 0)
        o.matrix_world = Matrix.Translation((x, 0, y)) @ (Matrix.Scale(-1, 4, (1, 0, 0)) if spiegel else Matrix()) @ plek
        delen.append(o)
    bpy.context.view_layer.update()
    bewaar(delen, 'bank', kwart)
    t = list(model('wooden_picnic_table').values())
    bewaar(t, 'picknick', kwart @ Matrix.Diagonal((0.70, 0.66, 1.0, 1.0)))


if __name__ == '__main__':
    main()
