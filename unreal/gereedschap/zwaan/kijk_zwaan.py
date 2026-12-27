#!/usr/bin/env python3
"""Bekijk een vogel zonder Unreal: buigt zijn hals in de houdingen van zeilkern/spel/zwaan_houding.cpp (de zwaan) of vogel_soorten.cpp
(eend, gans, reiger) en maakt er een plaatje van.

    pip install bpy numpy pillow; python3 kijk_zwaan.py plaatje.png [zwaan]
"""
import json
import math
import os
import re
import struct
import sys
import tempfile

import bpy
import mathutils
import numpy as np
from PIL import Image

HIER = os.path.dirname(os.path.abspath(__file__))
BRON = os.path.join(HIER, "..", "..", "LelievletUnreal", "Bron")
SPEL = os.path.join(HIER, "..", "..", "zeilkern", "spel")
BREED, HOOG = 900, 700


def lees(naam):
    with open(os.path.join(SPEL, naam), encoding="utf-8") as f:
        return f.read()


def getallen(tekst):
    return [float(x) for x in re.findall(r"-?\d+\.?\d*", tekst)]


def draai(graden, as_):
    return np.array(mathutils.Matrix.Rotation(math.radians(graden), 4, as_))


def buig(kop, inhoud, omhoog, opzij, gewrichten):
    """Zoals ZwaanHouding::botten, en dan elk punt met zijn botten mee."""
    def rij(naam, soort, breed):
        a = kop["accessors"][kop["meshes"][0]["primitives"][0]["attributes"][naam]]
        return np.frombuffer(inhoud, soort, a["count"] * breed, kop["bufferViews"][a["bufferView"]]["byteOffset"]).reshape(-1, breed)

    standen = [np.eye(4), np.eye(4)]
    for (x, y), a, b in zip(gewrichten, omhoog, opzij):
        heen = np.array(mathutils.Matrix.Translation((x, y, 0.0)))
        standen.append(standen[-1] @ heen @ draai(-b, "Y") @ draai(a, "Z") @ np.linalg.inv(heen))
    p = rij("POSITION", "<f4", 3)
    m = np.einsum("nk,nkij->nij", rij("WEIGHTS_0", "u1", 4) / 255.0, np.array(standen)[rij("JOINTS_0", "u1", 4)])
    return np.einsum("nij,nj->ni", m, np.c_[p, np.ones(len(p))])[:, :3]


def stof(naam, kleur, ruw, beeld=None, dekking=1.0):
    m = bpy.data.materials.new(naam)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Alpha"].default_value = kleur, ruw, dekking
    if beeld:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(beeld)
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    return m


def main():
    dier_naam = sys.argv[2] if len(sys.argv) > 2 else "zwaan"
    zwaan = dier_naam == "zwaan"
    tekst = lees("zwaan_houding.cpp" if zwaan else "vogel_soorten.cpp")
    houdingen = [(getallen(a), getallen(b) or [0.0] * 7) for a, b in re.findall(r"static const ZwaanHouding " + ("" if zwaan else dier_naam.upper()) + r"\w+\{\{([^}]*)\}, \{([^}]*)\}\}", tekst)]
    gewrichten = np.array(getallen(re.search(dier_naam.upper() + r"_HALS\[\d\]\[2\] = (.*);", lees("zwaan_botten.h" if zwaan else "vogel_botten.h")).group(1))).reshape(-1, 2)
    with open(os.path.join(BRON, dier_naam + ".glb"), "rb") as f:
        ruw = f.read()
    lang = struct.unpack("<I", ruw[12:16])[0]
    kop, inhoud = json.loads(ruw[20:20 + lang]), ruw[28 + lang:]

    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine, s.cycles.samples = "CYCLES", 48
    s.render.resolution_x, s.render.resolution_y = BREED, HOOG
    s.world = bpy.data.worlds.new("lucht")
    s.world.use_nodes = True
    s.world.node_tree.nodes["Background"].inputs[0].default_value = (0.35, 0.47, 0.62, 1.0)
    zon = bpy.data.objects.new("zon", bpy.data.lights.new("zon", "SUN"))
    zon.data.energy, zon.rotation_euler = 3.0, (0.7, 0.3, 0.4)
    oog = bpy.data.objects.new("oog", bpy.data.cameras.new("oog"))
    oog.data.lens = 60
    s.collection.objects.link(zon)
    s.collection.objects.link(oog)
    s.camera = oog
    bpy.ops.mesh.primitive_plane_add(size=60)
    bpy.context.object.data.materials.append(stof("water", (0.03, 0.07, 0.08, 1.0), 0.12, None, 0.85))
    wit = stof("zwaan", (1.0, 1.0, 1.0, 1.0), 0.6, os.path.join(BRON, dier_naam + "_kleur.jpg"))
    bpy.ops.import_scene.gltf(filepath=os.path.join(BRON, dier_naam + ".glb"))
    dier = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.name.startswith(dier_naam))
    dier.modifiers.clear()
    dier.data.materials.clear()
    dier.data.materials.append(wit)
    uit = Image.new("RGB", (BREED * 3, HOOG * ((len(houdingen) + 2) // 3)))
    with tempfile.TemporaryDirectory() as map_:
        for i, (omhoog, opzij) in enumerate(houdingen):
            p = buig(kop, inhoud, omhoog, opzij, gewrichten)
            dier.data.vertices.foreach_set("co", np.stack([p[:, 0], -p[:, 2], p[:, 1]], axis=1).astype(np.float32).ravel())
            dier.data.update()
            if dier.data.has_custom_normals:
                dier.data.normals_split_custom_set([(0.0, 0.0, 0.0)] * len(dier.data.loops))
            maat = np.ptp(p, axis=0).max()
            oog.location = (1.6 * maat, -2.2 * maat, 0.75 * maat)
            oog.rotation_euler = (mathutils.Vector((0.1 * maat, 0.0, p[:, 1].max() * 0.45)) - oog.location).to_track_quat("-Z", "Y").to_euler()
            s.render.filepath = os.path.join(map_, "%d.png" % i)
            bpy.ops.render.render(write_still=True)
            with Image.open(s.render.filepath) as b:
                uit.paste(b.convert("RGB"), (i % 3 * BREED, i // 3 * HOOG))
    uit.save(sys.argv[1])


main()
