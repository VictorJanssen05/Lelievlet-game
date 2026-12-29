"""Maakt de bamischijven: Bron/loods_bami.glb (een schijf), loods_vlek.glb (wat er op de grond van overblijft) en haven_loods_frituur.glb (de tafel, en de
schijven in de manden en op het bord).

    python3 unreal/gereedschap/balkon/bami.py      (heeft de Python-module bpy nodig; haalt ongeveer 5 MB op)
De tafel is "wooden_table_02" en de korst een foto van meel, "macro_flour", allebei van Poly Haven (CC0). Een los model van een bamischijf of een frituurpan
was er niet vrij te vinden. Een schijf is 9,5 cm breed, 1,9 cm dik en ongeveer 100 g.
"""
import os
import sys
import tempfile

import bpy
import numpy as np
from mathutils import Matrix, noise, Vector

HIER = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HIER, os.path.join(HIER, "..", "loods"), os.path.join(HIER, "..", "meubels")]
from bouwer import BRON, LANGS, UIT, op_kaart      # noqa: E402
from maak_balkon import DEK, TAFEL, TAFEL_H      # noqa: E402
from polyhaven import haal, model      # noqa: E402

STRAAL, HALF = 0.0475, 0.0095
FOTO = "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/macro_flour/macro_flour_%s_1k.jpg"
MAP = os.path.join(tempfile.gettempdir(), "polyhaven", "macro_flour")
KORST, DIEP = np.array([0.80, 0.33, 0.065]), np.array([0.36, 0.105, 0.018])      # lineair: goudoranje, en donkerder waar hij harder gebakken is
SLIERT = np.array([0.88, 0.55, 0.18])


def srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def stof(naam, vlek):
    """De korrels van het meel, met de kleur van een gebakken korst; in een vlek zitten slierten bami."""
    os.makedirs(MAP, exist_ok=True)
    n = 512
    foto = bpy.data.images.load(haal(FOTO % "diff", os.path.join(MAP, "kleur.jpg")))
    grijs = np.asarray(foto.pixels[:]).reshape(foto.size[1], foto.size[0], 4)[:n, :n, 1]
    grof = (grijs - grijs.mean()) / grijs.std()
    r = np.random.default_rng(5)
    y, x = np.mgrid[0:n, 0:n] / n
    wolk = sum(np.sin(2 * np.pi * (a * x + b * y) + f) for a, b, f in zip(r.integers(-4, 5, 9), r.integers(-4, 5, 9), r.random(9) * 6.3)) / 5
    w = np.clip(0.62 + 0.20 * grof + 0.17 * wolk, 0, 1)[..., None]
    kleur = DIEP + (KORST - DIEP) * w
    if vlek:
        kleur = kleur * 0.55 + np.array([0.85, 0.27, 0.03]) * 0.45
        for _ in range(46):
            p, h, bocht = r.random(2) * n, r.random() * 6.3, r.normal(0, 0.05)
            for _ in range(r.integers(50, 150)):
                h += bocht + r.normal(0, 0.05)
                p = p + (np.cos(h), np.sin(h))
                i, j = int(p[0]) % n, int(p[1]) % n
                for di in range(-2, 3):
                    for dj in range(-2, 3):
                        if di * di + dj * dj < 6:
                            kleur[(j + dj) % n, (i + di) % n] = SLIERT * (0.75 + 0.25 * (di <= 0))
    p = bpy.data.images.new(naam, n, n)
    p.pixels = np.dstack([srgb(kleur), np.ones((n, n))]).astype(np.float32).ravel()
    p.scale(256, 256)
    p.pack()
    m = bpy.data.materials.new(naam)
    m.use_nodes = True
    k, li = m.node_tree.nodes, m.node_tree.links
    b = k["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.42 if vlek else 0.55
    t = k.new("ShaderNodeTexImage")
    t.image = p
    li.new(t.outputs[0], b.inputs["Base Color"])
    q, nm = k.new("ShaderNodeTexImage"), k.new("ShaderNodeNormalMap")
    q.image = bpy.data.images.load(haal(FOTO % "nor_gl", os.path.join(MAP, "normaal.jpg")))
    q.image.scale(256, 256)
    q.image.pack()
    q.image.colorspace_settings.name = "Non-Color"
    nm.inputs[0].default_value = 1.6
    li.new(q.outputs[0], nm.inputs[1]), li.new(nm.outputs[0], b.inputs["Normal"])
    return m


def omwenteling(naam, straal, hoogte, ringen, hoeken, m, maat):
    """straal(t, hoek) en hoogte(t, hoek) met t van 0 (midden boven) tot 1 (midden onder, of de rand)."""
    p, v = [], []
    for i in range(ringen + 1):
        for j in range(hoeken):
            h = j / hoeken * 2 * np.pi
            r = straal(i / ringen, h)
            p.append((np.cos(h) * r, np.sin(h) * r, hoogte(i / ringen, h)))
    for i in range(ringen):
        for j in range(hoeken):
            a, b = i * hoeken + j, i * hoeken + (j + 1) % hoeken
            v.append((a, a + hoeken, b + hoeken, b))
    d = bpy.data.meshes.new(naam)
    d.from_pydata(p, [], v)
    d.validate()
    uv = d.uv_layers.new(name="uv")
    for vlak in d.polygons:
        vlak.use_smooth = True
        for q in vlak.loop_indices:
            c = d.vertices[d.loops[q].vertex_index].co
            uv.data[q].uv = (0.5 + (c.x + c.z * 0.7) / maat, 0.5 + (c.y + c.z * 0.7) / maat)
    d.materials.append(m)
    o = bpy.data.objects.new(naam, d)
    bpy.context.scene.collection.objects.link(o)
    return o


def schijf(m):
    def vorm(t):      # een platte schijf met een bolle rand
        s = t * 2 * (STRAAL + HALF)
        if s < STRAAL - HALF * 0.6:
            return s, HALF
        if s > STRAAL + 2 * HALF + HALF * 0.6:
            return 2 * (STRAAL + HALF) - s, -HALF
        q = (s - STRAAL + HALF * 0.6) / (HALF * 3.2) * np.pi
        return STRAAL - HALF * 0.6 + HALF * 0.6 * np.sin(q), HALF * np.cos(q)

    def bult(t, h):
        r, z = vorm(t)
        q = Vector((np.cos(h) * r, np.sin(h) * r, z))
        return 1 + 0.02 * noise.noise(q * 45), 0.0011 * noise.noise(q * 90) + 0.0006 * noise.noise(q * 230)
    return omwenteling("loods_bami", lambda t, h: vorm(t)[0] * bult(t, h)[0] + (bult(t, h)[1] if 0.3 < t < 0.7 else 0), lambda t, h: vorm(t)[1] + bult(t, h)[1], 22, 40, m, 0.16)


def vlek(m):
    """Uit elkaar gespat: een platte plak met een rafelige rand."""
    def rand(h):
        q = Vector((np.cos(h), np.sin(h), 0.3))
        return 0.072 * (1 + 0.35 * noise.noise(q * 1.3) + 0.30 * noise.noise(q * 3.4) + 0.12 * noise.noise(q * 8))
    return omwenteling("loods_vlek", lambda t, h: t * rand(h), lambda t, h: 0.009 * (1 - t ** 4) + (0.0025 * noise.noise(Vector((np.cos(h) * t, np.sin(h) * t, 2)) * 5) if t < 0.95 else 0.0), 7, 36, m, 0.20)


def bewaar(o, naam):
    for i in bpy.context.scene.objects:
        i.select_set(i == o)
    bpy.context.view_layer.objects.active = o
    o.name = o.data.name = naam
    pad = os.path.join(BRON, naam + ".glb")
    bpy.ops.export_scene.gltf(filepath=pad, use_selection=True, export_image_format="JPEG", export_jpeg_quality=85, export_yup=True)
    o.data.calc_loop_triangles()
    print(naam, len(o.data.loop_triangles), "driehoeken", os.path.getsize(pad) // 1024, "kB")


def op_plek(plek, hoek=0.0, scheef=(0.0, 0.0)):
    p = op_kaart([plek])[0]
    x, y = Vector((UIT[0], -UIT[1], 0)), Vector((-LANGS[0], LANGS[1], 0))
    m = Matrix((x, y, (0, 0, 1))).transposed().to_4x4()
    return Matrix.Translation((p[0], -p[2], p[1])) @ m @ Matrix.Rotation(hoek, 4, "Z") @ Matrix.Rotation(scheef[0], 4, "X") @ Matrix.Rotation(scheef[1], 4, "Y")


def main():
    tafel = list(model("wooden_table_02").values())[0]
    tafel.data.transform(tafel.matrix_world)
    tafel.matrix_world = Matrix()
    hoog = max(v.co.z for v in tafel.data.vertices)
    tafel.data.transform(op_plek((TAFEL[0], DEK, TAFEL[1]), np.pi / 2) @ Matrix.Diagonal((1.0, 0.92, TAFEL_H / hoog, 1.0)))
    for i in bpy.data.images:
        if i.size[0] > 512:
            i.scale(512, 512)
    een = schijf(stof("bami", False))
    bewaar(een, "loods_bami")
    bewaar(vlek(stof("bamivlek", True)), "loods_vlek")
    r = np.random.default_rng(3)
    x, z, y = TAFEL[0], TAFEL[1], DEK + TAFEL_H
    alles = [tafel]
    plekken = [((x + 0.02 + dx, y + 0.215 - 0.012 + 0.012 + k * 0.019, z + 0.15 + dz), 0.12) for k, (dx, dz) in enumerate(((-0.06, 0.04), (0.055, -0.045), (0.0, 0.03)))]
    plekken += [((x + 0.02 + dx, y + 0.215 - 0.058, z - 0.15 + dz), 0.10) for dx, dz in ((-0.065, -0.045), (0.06, -0.05), (-0.05, 0.052), (0.065, 0.05))]      # drijven half in het vet
    plekken += [((x + 0.02 + dx, y + 0.008 + 0.010 + k * 0.0195, z - 0.475 + dz), 0.05) for k, (dx, dz) in enumerate(((-0.01, 0.0), (0.012, 0.01), (0.0, -0.012)))]
    for p, schuin in plekken:
        o = een.copy()
        o.data = een.data.copy()
        o.data.transform(op_plek(p, r.random() * 6.3, r.normal(0, schuin * 0.5, 2)))
        bpy.context.scene.collection.objects.link(o)
        alles.append(o)
    for o in bpy.context.scene.objects:
        o.select_set(o in alles)
    bpy.context.view_layer.objects.active = tafel
    bpy.ops.object.join()
    while len(tafel.data.uv_layers) > 1:
        tafel.data.uv_layers.remove(tafel.data.uv_layers[-1])
    bewaar(tafel, "haven_loods_frituur")


if __name__ == "__main__":
    main()
