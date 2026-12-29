"""Voorproefje van de botenloods met Blender (bpy, op de processor), om te kijken zonder Unreal.

    python3 unreal/gereedschap/loods/proefbeeld.py <map voor de beelden> [naam van een standpunt ...]
De kleuren van de foto's volgen Python/plas/loods.py bij benadering.
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector

from bouwer import BRON, NR, VERF, op_kaart

FOTO = {"loods_vloer": ("loodsvloer", 2.4), "loods_wand": ("pleister", 1.6), "loods_beton": ("hellingbeton", 2.6), "loods_staal": ("staalverf", 1.0),
        "loods_roest": ("roest", 1.0), "loods_hout": ("fijnhout", 1.0), "loods_delen": ("steigerhout", 1.0)}
# oog en doel in de assen van het terrein (d, hoogte, a - 12), brandpunt mm
STANDPUNT = {
    "binnen_ingang": ((-14.4, 1.65, 0.6), (-17.5, 1.2, -9.0), 18), "binnen_ramen": ((-19.6, 1.65, -8.3), (-11.5, 1.2, -1.5), 18), "binnen_werkbank": ((-16.5, 1.65, -4.8), (-20.5, 1.15, -7.4), 24),
    "binnen_radio": ((-16.4, 1.6, -6.6), (-19.0, 1.0, -9.3), 28), "binnen_bord": ((-15.8, 1.6, -5.2), (-11.1, 1.4, 0.2), 24), "buiten_deuren": ((-13.0, 1.7, 9.5), (-15.7, 1.6, 1.3), 24), "buiten_helling": ((-15.5, 1.9, 5.2), (-7.0, -0.9, 9.5), 24),
    "buiten_pui": ((-7.6, 1.6, -2.2), (-11.0, 1.3, -4.4), 22), "kar": ((-14.5, 1.5, 4.6), (-17.2, 0.6, 8.9), 30),
}


def vlak(p):
    q = op_kaart([p])[0]
    return Vector((q[0], -q[2], q[1]))


def stof(m):
    naam = m.name.split(".")[0]
    if not naam.startswith("loods_"):
        return
    m.use_nodes = True
    n, li = m.node_tree.nodes, m.node_tree.links
    n.clear()
    uit, b = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeBsdfPrincipled")
    li.new(b.outputs[0], uit.inputs[0])
    if naam == "loods_licht":
        b.inputs["Emission Color"].default_value, b.inputs["Emission Strength"].default_value = (1, 0.96, 0.88, 1), 25
        return
    if naam == "loods_glas":
        t = n.new("ShaderNodeBsdfTransparent")
        g, mix = n.new("ShaderNodeBsdfGlossy"), n.new("ShaderNodeMixShader")
        g.inputs[1].default_value, mix.inputs[0].default_value = 0.02, 0.08
        li.new(t.outputs[0], mix.inputs[1]), li.new(g.outputs[0], mix.inputs[2]), li.new(mix.outputs[0], uit.inputs[0])
        return
    uv = n.new("ShaderNodeUVMap")
    uv.uv_map = "UVMap"
    if naam == "loods_beeld":
        t = n.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.join(BRON, "loods_beeld.jpg"), check_existing=True)
        li.new(uv.outputs[0], t.inputs[0]), li.new(t.outputs[0], b.inputs["Base Color"])
        return
    # verf uit een strookje van een pixel per nummer, voor kleur en voor metaal en ruwheid
    uv1, sch, deel, plus = n.new("ShaderNodeUVMap"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeMath"), n.new("ShaderNodeCombineXYZ")
    uv1.uv_map = "UVMap.001"
    li.new(uv1.outputs[0], sch.inputs[0])
    om = n.new("ShaderNodeMath")      # Blender leest v ondersteboven
    om.operation, om.inputs[0].default_value = "SUBTRACT", 1.0
    li.new(sch.outputs[1], om.inputs[1])
    deel.operation = "MULTIPLY_ADD"
    deel.inputs[1].default_value, deel.inputs[2].default_value = 1 / len(NR), 0.5 / len(NR)
    li.new(om.outputs[0], deel.inputs[0]), li.new(deel.outputs[0], plus.inputs[0])
    tabel = []
    for k in (0, 1):
        t = n.new("ShaderNodeTexImage")
        i = bpy.data.images.get("verf%d" % k)
        if not i:
            i = bpy.data.images.new("verf%d" % k, len(NR), 1, float_buffer=True, is_data=True)
            i.pixels = [w for v in VERF.values() for w in ((*v[:3], 1) if k == 0 else (v[3], v[4], 0, 1))]
        t.image, t.interpolation = i, "Closest"
        li.new(plus.outputs[0], t.inputs[0])
        tabel.append(t.outputs[0])
    kleur, mr = tabel[0], n.new("ShaderNodeSeparateColor")
    li.new(tabel[1], mr.inputs[0]), li.new(mr.outputs[0], b.inputs["Metallic"]), li.new(mr.outputs[1], b.inputs["Roughness"])
    if naam in FOTO:
        foto, maat = FOTO[naam]
        m1 = n.new("ShaderNodeMapping")
        m1.inputs["Scale"].default_value = (1 / maat,) * 3
        li.new(uv.outputs[0], m1.inputs[0])
        t = n.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(os.path.join(BRON, "ondergrond", foto + "_kleur.jpg"), check_existing=True)
        li.new(m1.outputs[0], t.inputs[0])
        a = np.asarray(t.image.pixels[:]).reshape(-1, 4)[::97, :3]
        gem = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4).mean(0)
        v = n.new("ShaderNodeVectorMath")
        v.operation = "MULTIPLY"
        li.new(t.outputs[0], v.inputs[0])
        v.inputs[1].default_value = (1, 1, 1) if naam in ("loods_vloer", "loods_beton", "loods_roest") else tuple(1 / gem)
        w = n.new("ShaderNodeVectorMath")
        w.operation = "MULTIPLY"
        li.new(v.outputs[0], w.inputs[0]), li.new(kleur, w.inputs[1])
        kleur = w.outputs[0]
        nt, nm = n.new("ShaderNodeTexImage"), n.new("ShaderNodeNormalMap")
        nt.image = bpy.data.images.load(os.path.join(BRON, "ondergrond", foto + "_normaal.jpg"), check_existing=True)
        nt.image.colorspace_settings.name = "Non-Color"
        nm.uv_map = "UVMap"
        li.new(m1.outputs[0], nt.inputs[0]), li.new(nt.outputs[0], nm.inputs[1]), li.new(nm.outputs[0], b.inputs["Normal"])
    li.new(kleur, b.inputs["Base Color"])


def neer(naam, d=None, y=0.0, z=0.0, hoek=0.0):
    voor = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(BRON, naam + ".glb"))
    for o in set(bpy.data.objects) - voor:
        if d is not None and o.type == "MESH":
            o.location, o.rotation_mode = vlak((d, y, z)), "XYZ"
            o.rotation_euler = (0, 0, -math.atan2(0.4132046, 0.9106383) + hoek)


def main(uit, namen):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    for n in ("haven_0", "haven_1", "haven_2", "haven_loods", "haven_loods_glas"):
        neer(n)
    for n in sorted(f[:-4] for f in os.listdir(BRON) if f.startswith("haven_loods_") and f.endswith(".glb") and "glas" not in f):
        neer(n)
    neer("loods_deur_l", -16.65 - 1.9, 0, 1.34)
    neer("loods_deur_r", -14.75 + 1.9, 0, 1.34)
    neer("loods_kar", -17.2, 0.05, 8.9)
    for x in (-1.2, 1.2):
        for z in (-0.75, 0.75):
            neer("loods_wiel", -17.2 + x, 0.05 + 0.27, 8.9 + z)
    neer("loods_verfhoek")
    for m in bpy.data.materials:
        stof(m)
    s = bpy.context.scene
    s.world = bpy.data.worlds.new("lucht")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value, s.world.node_tree.nodes["Background"].inputs[1].default_value = (0.62, 0.76, 1.0, 1), 1.1
    zon = bpy.data.objects.new("zon", bpy.data.lights.new("zon", "SUN"))
    zon.data.energy, zon.data.angle, zon.data.color = 4.5, 0.01, (1, 0.93, 0.82)
    zon.rotation_euler = (math.radians(48), 0, math.radians(-160))
    s.collection.objects.link(zon)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    s.camera, cam.data.clip_start = cam, 0.05
    s.render.engine, s.cycles.samples, s.cycles.use_denoising = "CYCLES", 24, True
    s.cycles.max_bounces, s.cycles.adaptive_threshold = 5, 0.05
    s.render.resolution_x, s.render.resolution_y, s.render.image_settings.file_format = 960, 540, "JPEG"
    for n in namen or STANDPUNT:
        oog, doel, mm = STANDPUNT[n]
        cam.location, cam.data.lens = vlak(oog), mm
        cam.rotation_mode, cam.rotation_quaternion = "QUATERNION", (vlak(doel) - vlak(oog)).to_track_quat("-Z", "Y")
        s.view_settings.exposure = 1.0 if n.startswith("binnen") else 0.0
        s.render.filepath = os.path.join(uit, n + ".jpg")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
