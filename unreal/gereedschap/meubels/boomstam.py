"""Maakt Bron/boomstam_<nr>.glb: de lange stammen die in een rij rond de eilanden van de Kralingse Plas liggen. Waar: gereedschap/grond/boomstammen.py.

    python3 unreal/gereedschap/meubels/boomstam.py      (heeft de Python-module bpy nodig; haalt ongeveer 5 MB op)
Een ingescande dode stam van Poly Haven, "dead_tree_trunk" (CC0). Langer en dikker gemaakt, want op de luchtfoto zijn ze 5 tot 7 m lang en 30 tot 45 cm dik,
en lichter en grijzer: ze liggen al jaren in de zon. De stam loopt langs x, het midden ligt op 0. Elk model is dezelfde stam, een stuk om zijn as gedraaid.
"""
import math, os
import bpy
import numpy as np
from mathutils import Matrix

from polyhaven import BRON, model

LANG, DIK = 1.84, 1.55            # keer de echte maat: 5,6 m lang, ongeveer 35 cm dik
ROL = (0.0, 130.0, 245.0)         # graden om de as
DRIEHOEKEN = 5000
GRIJS, LICHT = 0.40, 1.35         # hoeveel kleur eruit gaat, en hoeveel lichter


def verweer(o):
    """Alleen de kleurplaat; de andere twee (reliëf, ruwheid) blijven zoals ze zijn."""
    for plaat in {n.image for n in o.data.materials[0].node_tree.nodes if n.type == 'TEX_IMAGE' and 'diff' in n.image.name}:
        a = np.empty(len(plaat.pixels), np.float32)
        plaat.pixels.foreach_get(a)
        k = a.reshape(-1, 4)
        k[:, :3] = np.clip((k[:, :3] * (1 - GRIJS) + k[:, :3].mean(1, keepdims=True) * GRIJS) ** (1 / 1.12) * LICHT ** 0.6, 0, 1)
        plaat.pixels.foreach_set(a)
        plaat.update()


def main():
    for nr, rol in enumerate(ROL):
        o = list(model('dead_tree_trunk').values())[0]
        verweer(o)
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix()
        v = np.empty(len(o.data.vertices) * 3, np.float32)
        o.data.vertices.foreach_get('co', v)
        v = v.reshape(-1, 3)
        o.data.transform(Matrix.Rotation(math.radians(rol), 4, 'X') @ Matrix.Diagonal((LANG, DIK, DIK, 1)) @ Matrix.Translation(-(v.min(0) + v.max(0)).astype(float) / 2))
        d = o.modifiers.new('minder', 'DECIMATE')
        d.ratio = DRIEHOEKEN / len(o.data.polygons)
        o.name = o.data.name = 'boomstam_%d' % nr
        for p in bpy.context.scene.objects:
            p.select_set(p == o)
        pad = os.path.join(BRON, 'boomstam_%d.glb' % nr)
        bpy.ops.export_scene.gltf(filepath=pad, use_selection=True, export_apply=True, export_image_format='JPEG', export_jpeg_quality=85, export_yup=True)
        print(nr, [round(q, 2) for q in o.dimensions], os.path.getsize(pad) // 1024, 'kB')


if __name__ == '__main__':
    main()
