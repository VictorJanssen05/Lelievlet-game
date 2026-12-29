"""Maakt Bron/haven_loods_spullen.glb: gereedschap, zwemvesten, laarzen en kratten in de botenloods, van modellen van Poly Haven (CC0: vrij te gebruiken).

    python3 unreal/gereedschap/loods/spullen.py      (heeft de Python-module bpy nodig; haalt ongeveer 30 MB op)
Alles hangt aan de muur, staat op de werkbank of vlak langs de wand, zodat zeilkern/helling/muren.cpp er niets van hoeft te weten.
"""
import os
import sys
import tempfile

import bpy
import bmesh      # pas na bpy
from mathutils import Matrix, Vector

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "meubels")]
from binnenkant import X0, X1, Z0      # noqa: E402
from bouwer import BRON, LANGS, UIT, op_kaart      # noqa: E402
from polyhaven import model      # noqa: E402

PLAAT, MOOI = 512, 4000      # beeldpunten per foto; driehoeken per ding
WATER, WERF = (1, 0), (0, 1)      # kijkrichting: naar het water, of langs de kade naar de helling
BANK = 0.91
# ding: [(plek (d, hoogte, a - 12), voorkant (d, a), schaal)]; (delen) die niet mee hoeven
SPUL = {
    "bench_vice_01": ([((X0 + 0.24, BANK, -5.72), WATER, 1)], ("Icosphere",)),
    "metal_toolbox": ([((X0 + 0.185, BANK, -7.7), WATER, 1)], ()),
    "hand_plane_no4": ([((X0 + 0.20, BANK, -6.45), (1, 0.25), 1)], ()),
    "Drill_01": ([((X0 + 0.22, BANK, -7.12), (1, -0.6), 1)], ()),
    "handsaw_wood": ([((X0 + 0.045, 1.66, -7.2), WERF, 1)], ()),
    "cross_pein_hammer": ([((X0 + 0.035, 1.60, -6.42), WATER, 1)], ()),
    "plastic_broom": ([((X0 + 0.54, 0.05, 0.93), WATER, 1)], ()),
    "rubber_boots": ([((X0 + 0.15, 0.05, 0.10), WATER, 1), ((X0 + 0.17, 0.05, 0.44), (1, 0.2), 0.86)], ("rubber_boots_dirty_l", "rubber_boots_dirt_r")),
    "life_jacket": ([((X0 + 0.10, 1.67, -3.2 + i * 0.62), WATER, 0.76) for i in range(4)], ()),
    "lifebuoy": ([((X0 + 0.075, 1.62, 0.15), WATER, 0.9)], ()),
    "plastic_crate_02": ([((-17.25, 0.05, Z0 + 0.23), WERF, 1), ((-17.23, 0.288, Z0 + 0.225), (0.08, 1), 1), ((-16.62, 0.05, Z0 + 0.24), (-0.05, 1), 1)], ()),
    "metal_jerrycan_green": ([((-18.02, 0.05, Z0 + 0.13), WERF, 1)], ()),
    "boombox": ([((-18.67, 0.932, -9.24), (0.12, 1), 1)], ()),      # op het olievat; klus_radio.cpp speelt daar de muziek
    "wall_clock": ([((X1 - 0.002, 2.36, 0.575), (-1, 0), 1)], ()),
}


def matrix(plek, voor, schaal):
    p = op_kaart([plek])[0]
    f = UIT * voor[0] + LANGS * voor[1]
    y = -Vector((f[0], -f[1], 0)).normalized()
    x = Vector((y.y, -y.x, 0))
    m = Matrix((x, y, (0, 0, 1))).transposed().to_4x4()
    return Matrix.Translation((p[0], -p[2], p[1])) @ m @ Matrix.Scale(schaal, 4)


def main():
    tijd, map_ = [], tempfile.mkdtemp()
    for naam, (plekken, weg) in SPUL.items():
        d = {k: o for k, o in model(naam).items() if k not in weg}
        for o in d.values():      # zonder ouders en zonder eigen plek
            m = o.matrix_world.copy()
            o.parent = None
            o.data.transform(m)
            o.matrix_world = Matrix()
        if naam == "bench_vice_01":
            d["bench_vice_bar"].data.transform(Matrix.Translation((0, 0, 0.09)))      # anders steekt hij door de werkbank
        if naam == "rubber_boots":
            for o in d.values():
                o.data.transform(Matrix.Translation((0.30, 0, 0)))
        delen = list(d.values())
        for o in delen:      # het glas van de klok weg: doorzichtig kan niet samen met nanite
            nrs = [i for i, m in enumerate(o.data.materials) if m.name.endswith("_glass")]
            if nrs:
                bm = bmesh.new()
                bm.from_mesh(o.data)
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index in nrs], context="FACES")
                bm.to_mesh(o.data)
                o.data.materials.pop(index=nrs[0])
        for o in bpy.context.scene.objects:
            o.select_set(o in delen)
        bpy.context.view_layer.objects.active = o = delen[0]
        if len(delen) > 1:
            bpy.ops.object.join()
        o.data.calc_loop_triangles()
        n = len(o.data.loop_triangles)
        if n > MOOI:
            dun = o.modifiers.new("dun", "DECIMATE")
            dun.ratio = MOOI / n
            bpy.ops.object.modifier_apply(modifier="dun")
        while len(o.data.uv_layers) > 1:
            o.data.uv_layers.remove(o.data.uv_layers[-1])
        o.data.uv_layers[0].name, o.name, o.data.name = "uv", naam, naam
        for i in bpy.data.images:
            if i.size[0] > PLAAT:
                i.scale(PLAAT, PLAAT)
        pad = os.path.join(map_, naam + ".blend")
        tijd.append((pad, naam, plekken))
        for i in bpy.data.images:
            if i.size[0]:
                i.pack()
        bpy.data.libraries.write(pad, {o})
    bpy.ops.wm.read_factory_settings(use_empty=True)
    alles = []
    for pad, naam, plekken in tijd:
        with bpy.data.libraries.load(pad) as (_, naar):
            naar.objects = [naam]
        for p in plekken:
            o = naar.objects[0].copy()
            o.data = o.data.copy()
            o.data.transform(matrix(*p))
            bpy.context.scene.collection.objects.link(o)
            alles.append(o)
    for o in alles:
        o.select_set(True)
    bpy.context.view_layer.objects.active = o = alles[0]
    bpy.ops.object.join()
    o.name = o.data.name = "haven_loods_spullen"
    for m in o.data.materials:      # hun foto's hebben geen doorzichtige delen, en Nanite kan die niet tekenen
        alfa = m.node_tree.nodes["Principled BSDF"].inputs["Alpha"]
        for lijn in list(alfa.links):
            m.node_tree.links.remove(lijn)
        alfa.default_value = 1.0
    pad = os.path.join(BRON, "haven_loods_spullen.glb")
    bpy.ops.export_scene.gltf(filepath=pad, use_selection=True, export_image_format="JPEG", export_jpeg_quality=85, export_yup=True)
    o.data.calc_loop_triangles()
    print(len(o.data.loop_triangles), "driehoeken,", len(o.data.materials), "stoffen,", os.path.getsize(pad) // 1024, "kB")


if __name__ == "__main__":
    main()
