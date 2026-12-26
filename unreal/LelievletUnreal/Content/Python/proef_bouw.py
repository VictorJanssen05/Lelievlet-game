"""Bouwt het kijkproefje: de Draak op de Kralingse Plas, uit de bestanden in de map Bron.

Opnieuw bouwen kan in Unreal onder Output Log > Python:  import proef_bouw; proef_bouw.start()
Alle posities in scene.json zijn in meters in de assen van het spel: x = oost, y = omhoog, z = zuid.
"""
import glob
import json
import math
import os
import shutil
import traceback

import unreal

PROJECT = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir())
BRON = os.path.join(PROJECT, "Bron")
MAP = "/Game/Proef"
VERSIE = 3      # hoger maken als de scène opnieuw gebouwd moet worden
MERK = os.path.join(PROJECT, "Saved", "scene_versie.txt")
LOG = os.path.join(PROJECT, "bouwverslag.txt")

eal = unreal.EditorAssetLibrary
mel = unreal.MaterialEditingLibrary
MP = unreal.MaterialProperty


def zeg(tekst):
    unreal.log("[proef] " + tekst)
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(tekst + "\n")


def probeer(wat, functie, *a):
    """Een onderdeel dat mislukt houdt de rest niet tegen; het staat dan wel in het verslag."""
    try:
        return functie(*a)
    except Exception:
        zeg("MISLUKT: " + wat + "\n" + traceback.format_exc())
        return None


# ------------------------------------------------------------------ inlezen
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
    alles = importeer(naam + ".glb", MAP + "/" + naam)
    meshes = [a for a in alles if isinstance(a, unreal.StaticMesh)]
    if not meshes:
        raise RuntimeError("geen model gevonden in " + naam)
    zeg("ingelezen: %s (%d model, %d onderdelen)" % (naam, len(meshes), len(alles)))
    return meshes[0]


def plaatje(naam):
    for a in importeer(naam + ".png", MAP + "/plaatjes"):
        if isinstance(a, unreal.Texture2D) and a.get_name() == naam:
            return a
    raise RuntimeError("plaatje niet gevonden: " + naam)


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


# ------------------------------------------------------------------ assen
class Assen:
    """Zoekt met een ijkblokje op (1, 2, 3) m uit hoe Unreal de assen van een glb omzet."""

    def __init__(self, blok):
        d = blok.get_bounding_box()
        c = [(getattr(d.min, k) + getattr(d.max, k)) * 0.5 for k in "xyz"]
        schaal = max(abs(q) for q in c) / 3.0
        self.schaal = schaal
        self.rij = []
        for q in c:
            as_ = int(round(abs(q) / schaal)) - 1
            self.rij.append((as_, 1.0 if q > 0 else -1.0))
        zeg("assen: %s, 1 m = %.2f" % (self.rij, schaal))
        if sorted(r[0] for r in self.rij) != [0, 1, 2]:
            raise RuntimeError("ijkblokje niet begrepen: %s" % c)

    def richting(self, p):
        return unreal.Vector(*[p[a] * s for a, s in self.rij])

    def punt(self, p):
        return unreal.Vector(*[p[a] * s * self.schaal for a, s in self.rij])

    def hlsl_naar_spel(self, v):
        """HLSL: Unreal-vector v (cm) naar meters in de assen van het spel."""
        uit = [""] * 3
        for i, (a, s) in enumerate(self.rij):
            uit[a] = "%s.%s*%.8f" % (v, "xyz"[i], s / self.schaal)
        return "float3(%s)" % ", ".join(uit)

    def hlsl_naar_unreal(self, v, schaal=True):
        k = self.schaal if schaal else 1.0
        return "float3(%s)" % ", ".join("%s.%s*%.4f" % (v, "xyz"[a], s * k) for a, s in self.rij)


# ------------------------------------------------------------------ materialen
def nieuw_materiaal(naam):
    pad = MAP + "/materialen/" + naam
    if eal.does_asset_exist(pad):
        eal.delete_asset(pad)
    return unreal.AssetToolsHelpers.get_asset_tools().create_asset(naam, MAP + "/materialen", unreal.Material, unreal.MaterialFactoryNew())


def knoop(m, soort, x=0, y=0, **eig):
    e = mel.create_material_expression(m, soort, x, y)
    for k, w in eig.items():
        e.set_editor_property(k, w)
    return e


def getal(m, w, y=0):
    return knoop(m, unreal.MaterialExpressionConstant, -300, y, r=w)


def kleur(m, r, g, b, y=0):
    return knoop(m, unreal.MaterialExpressionConstant3Vector, -300, y, constant=unreal.LinearColor(r, g, b, 1.0))


def vast(e, uit, eigenschap):
    if not mel.connect_material_property(e, uit, eigenschap):
        zeg("LET OP: verbinding niet gelukt: %s" % eigenschap)


def hlsl(m, code, invoer, soort, y):
    """Eigen stukje code; invoer = [(naam, knoop, uitgang)]."""
    lijst = []
    for naam, _, _ in invoer:
        i = unreal.CustomInput()
        i.set_editor_property("input_name", naam)
        lijst.append(i)
    e = knoop(m, unreal.MaterialExpressionCustom, -600, y, code=code, output_type=soort, inputs=lijst)
    for naam, k, uit in invoer:
        if not mel.connect_material_expressions(k, uit, e, naam):
            zeg("LET OP: invoer %s niet verbonden" % naam)
    return e


def bewaar(m):
    fout = mel.recompile_material(m)
    if fout:
        zeg("LET OP: materiaal %s: %s" % (m.get_name(), fout))
    eal.save_loaded_asset(m)
    return m


def doorschijnend(naam, tex, tint, door, ruw, masker, wind=0.0, dubbel=True):
    """Blad of zeildoek: het licht van de zon schijnt erdoorheen."""
    m = nieuw_materiaal(naam)
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_TWO_SIDED_FOLIAGE)
    m.set_editor_property("two_sided", dubbel)
    m.set_editor_property("used_with_nanite", True)
    m.set_editor_property("used_with_instanced_static_meshes", True)
    t = knoop(m, unreal.MaterialExpressionTextureSample, -900, 0, texture=tex)
    k = knoop(m, unreal.MaterialExpressionMultiply, -500, 0)
    mel.connect_material_expressions(t, "RGB", k, "A")
    mel.connect_material_expressions(kleur(m, *tint, y=200), "", k, "B")
    vast(k, "", MP.MP_BASE_COLOR)
    s = knoop(m, unreal.MaterialExpressionMultiply, -300, 300)
    mel.connect_material_expressions(k, "", s, "A")
    mel.connect_material_expressions(kleur(m, *door, y=400), "", s, "B")
    vast(s, "", MP.MP_SUBSURFACE_COLOR)
    vast(getal(m, ruw, 500), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.2, 600), "", MP.MP_SPECULAR)
    if masker:
        m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
        m.set_editor_property("opacity_mask_clip_value", 0.4)
        vast(t, "A", MP.MP_OPACITY_MASK)
    if wind > 0.0:
        w = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 800,
                  world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
        n = naar_lokaal(m, w, 800)
        tijd = knoop(m, unreal.MaterialExpressionTime, -900, 900)
        code = ("float3 q = P * 0.01;\nfloat a = dot(floor(q * 0.7), float3(1.7, 2.9, 2.3));\n"
                "return %.3f * float3(sin(T * 1.9 + a), cos(T * 1.7 + a), 0.6 * sin(T * 2.3 + a * 1.3) + 0.5 * sin(T * 6.5 + dot(q, float3(3.1, 2.3, 4.7))));" % wind)
        vast(hlsl(m, code, [("P", n, ""), ("T", tijd, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 800), "", MP.MP_WORLD_POSITION_OFFSET)
    return bewaar(m)


def naar_lokaal(m, plek, y):
    e = knoop(m, unreal.MaterialExpressionTransformPosition, -760, y,
              transform_source_type=unreal.MaterialPositionTransformSource.TRANSFORMPOSSOURCE_WORLD,
              transform_type=unreal.MaterialPositionTransformSource.TRANSFORMPOSSOURCE_LOCAL)
    for pin in ("", "Input"):
        if mel.connect_material_expressions(plek, "", e, pin):
            return e
    zeg("LET OP: plek niet verbonden met de omrekening")
    return e


def water_code(s, assen):
    """Dezelfde 48 golven als in het spel (GolfVeld), plus fijne rimpels voor het licht."""
    n = len(s["golven"])
    g1 = ", ".join("float4(%.6f, %.6f, %.6f, %.6f)" % (g[0], g[1], g[2], math.fmod(g[3], 2 * math.pi)) for g in s["golven"])
    g2 = ", ".join("float3(%.7f, %.6f, %.6f)" % (g[4], g[5], g[6]) for g in s["golven"])
    kop = "static const float4 G[%d] = {%s};\nstatic const float3 H[%d] = {%s};\n" % (n, g1, n, g2)
    kop += "float3 p = %s;\nfloat3 oog = %s;\nfloat ver = length(p - oog);\n" % (assen.hlsl_naar_spel("P"), assen.hlsl_naar_spel("C"))
    lus = ("for (int i = 0; i < %d; i++) {\n  float k = length(G[i].xy);\n"
           "  float a = H[i].x * (1.0 - smoothstep(62.8, 163.4, ver * k));\n"
           "  float ph = dot(G[i].xy, p.xz) - G[i].z * T + G[i].w;\n") % n
    schuif = kop + "float3 d = 0;\n" + lus + "  d += float3(-%.5f * H[i].y * a * sin(ph), a * cos(ph), -%.5f * H[i].z * a * sin(ph));\n}\nreturn %s;" % (
        s["lam"], s["lam"], assen.hlsl_naar_unreal("d"))
    r = s["rimpels"]
    rim = "static const float4 R[%d] = {%s};\n" % (len(r), ", ".join("float4(%.5f, %.5f, %.4f, %.4f)" % tuple(q) for q in r))
    normaal = kop + rim + "float2 h = 0;\n" + lus + "  h -= a * sin(ph) * G[i].xy;\n}\n"
    normaal += ("for (int j = 0; j < %d; j++) {\n  float k = R[j].z;\n  float a = 0.016 * (1.0 - smoothstep(150.0, 900.0, ver * k));\n"
                "  h += a * cos(k * dot(R[j].xy, p.xz) - sqrt(9.81 * k) * T + R[j].w) * R[j].xy;\n}\n") % len(r)
    normaal += "float3 n = normalize(float3(-h.x, 1.0, -h.y));\nreturn %s;" % assen.hlsl_naar_unreal("n", False)
    q = s["romp"]
    hb = q["half"]
    masker = "static const float B[%d] = {%s};\nfloat3 p = %s;\n" % (len(hb), ", ".join("%.4f" % w for w in hb), assen.hlsl_naar_spel("P"))
    masker += "float2 d = p.xz - float2(%.4f, %.4f);\nfloat2 v = float2(%.6f, %.6f);\n" % (q["plek"][0], q["plek"][2], q["voor"][0], q["voor"][2])
    masker += ("float x = dot(d, v);\nfloat z = abs(d.x * v.y - d.y * v.x);\nfloat f = (x - %.4f) / %.4f * %d.0 - 0.5;\n"
               "int i = clamp((int)floor(f), 0, %d);\nfloat b = lerp(B[i], B[i + 1], saturate(f - i)) - 0.015;\n"
               "return (x > %.4f && x < %.4f && z < b) ? 0.0 : 1.0;") % (
        q["xmin"], q["xmax"] - q["xmin"], len(hb), len(hb) - 2, q["xmin"] + 0.04, q["xmax"] - 0.04)
    return schuif, normaal, masker


def water(s, assen):
    m = nieuw_materiaal("M_Water")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_SINGLE_LAYER_WATER)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    m.set_editor_property("tangent_space_normal", False)
    w = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 0,
              world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    p = naar_lokaal(m, w, 0)
    c = naar_lokaal(m, knoop(m, unreal.MaterialExpressionCameraPositionWS, -900, 200), 200)
    t = knoop(m, unreal.MaterialExpressionTime, -900, 400)
    schuif, normaal, masker = water_code(s, assen)
    drie = unreal.CustomMaterialOutputType.CMOT_FLOAT3
    pct = [("P", p, ""), ("C", c, ""), ("T", t, "")]
    vast(hlsl(m, schuif, pct, drie, 0), "", MP.MP_WORLD_POSITION_OFFSET)
    vast(hlsl(m, normaal, pct, drie, 300), "", MP.MP_NORMAL)
    vast(hlsl(m, masker, [("P", p, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT1, 600), "", MP.MP_OPACITY_MASK)
    vast(kleur(m, 0.0, 0.0, 0.0, 700), "", MP.MP_BASE_COLOR)
    vast(getal(m, 0.05, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.255, 900), "", MP.MP_SPECULAR)
    vast(getal(m, 0.0, 950), "", MP.MP_METALLIC)
    uit = knoop(m, unreal.MaterialExpressionSingleLayerWaterMaterialOutput, 0, 1100)
    pinnen = [str(q) for q in mel.get_material_expression_input_names(uit)]
    zeg("water-ingangen: %s" % pinnen)
    waarden = {"scatter": kleur(m, 0.020, 0.050, 0.038, 1100), "absor": kleur(m, 0.62, 0.36, 0.46, 1200), "phase": getal(m, 0.3, 1300)}
    for pin in pinnen:
        for begin, k in waarden.items():
            if pin.lower().startswith(begin):
                if not mel.connect_material_expressions(k, "", uit, pin):
                    zeg("LET OP: water-ingang %s niet verbonden" % pin)
    return bewaar(m)


# ------------------------------------------------------------------ neerzetten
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


def slots(m):
    return [str(s.get_editor_property("material_slot_name")) for s in m.get_editor_property("static_materials")]


def bomen(s, assen):
    per = {}
    for t in s["bomen"]:
        per.setdefault(int(t[1]), []).append(t)
    for i, lijst in sorted(per.items()):
        soort = s["boomsoorten"][i]
        probeer("boom " + soort, _boom, soort, lijst, s, assen)


def _boom(soort, lijst, s, assen):
    m = mesh("boom_" + soort)
    tint = s["bladtint"][soort]
    blad = doorschijnend("M_Blad_" + soort, plaatje("blad_" + soort), tint, (0.78, 1.0, 0.42), 0.6, True, 3.0)
    namen = slots(m)
    zeg("%s: %d bomen, materialen %s" % (soort, len(lijst), namen))
    for i, n in enumerate(namen):
        if "blad" in n.lower() or (i == 1 and len(namen) == 2):
            m.set_material(i, blad)
    probeer("nanite " + soort, nanite, m, True, True)
    eal.save_loaded_asset(m)
    plekken = []
    for t in lijst:      # afstand, soort, x, y, z, hoogte, breedte, draaiing
        plekken.append(unreal.Transform(assen.punt(t[2:5]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[7]), unreal.Vector(t[6], t[6], t[5])))
    drager = zet(unreal.StaticMeshActor, naam="Bomen " + soort)
    sub = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem)
    ouder = sub.k2_gather_subobject_data_for_instance(drager)[0]
    par = unreal.AddNewSubobjectParams()
    par.set_editor_property("parent_handle", ouder)
    par.set_editor_property("new_class", unreal.HierarchicalInstancedStaticMeshComponent)
    greep, reden = sub.add_new_subobject(par)
    bib = unreal.SubobjectDataBlueprintFunctionLibrary
    comp = bib.get_object(bib.get_data(greep))
    if not isinstance(comp, unreal.InstancedStaticMeshComponent):
        zeg("groep maken lukte niet (%s), bomen worden los neergezet" % reden)
        for t in plekken:
            c = zet_model(m, "Boom " + soort)
            c.get_owner().set_actor_transform(t, False, False)
        return
    comp.set_static_mesh(m)
    comp.add_instances(plekken, False, True)


def licht(s, assen):
    z = assen.richting([-q for q in s["zon"]])
    zon = zet(unreal.DirectionalLight, unreal.Vector(0, 0, 3000), unreal.MathLibrary.make_rot_from_x(z), "Zon")
    c = zon.get_component_by_class(unreal.DirectionalLightComponent)
    c.set_mobility(unreal.ComponentMobility.MOVABLE)
    c.set_editor_property("intensity", 9.0)
    c.set_editor_property("atmosphere_sun_light", True)
    c.set_editor_property("light_source_angle", 0.6)
    zet(unreal.SkyAtmosphere, naam="Lucht")
    zet(unreal.VolumetricCloud, naam="Wolken")
    h = zet(unreal.SkyLight, unreal.Vector(0, 0, 2000), naam="Hemellicht").get_component_by_class(unreal.SkyLightComponent)
    h.set_mobility(unreal.ComponentMobility.MOVABLE)
    h.set_editor_property("real_time_capture", True)
    h.set_editor_property("intensity", 1.6)      # de kant van de boot in de schaduw was te donker
    pp = zet(unreal.PostProcessVolume, naam="Beeld")
    pp.set_editor_property("unbound", True)
    i = pp.get_editor_property("settings")
    for k, w in {"motion_blur_amount": 0.0, "vignette_intensity": 0.15, "bloom_intensity": 0.5, "auto_exposure_bias": 0.3,
                 "lumen_scene_lighting_quality": 1.5, "lumen_final_gather_quality": 1.5}.items():
        i.set_editor_property("override_" + k, True)
        i.set_editor_property(k, w)
    pp.set_editor_property("settings", i)


def camera(naam, oog, doel, fov, assen):
    a, b = assen.punt(oog), assen.punt(doel)
    c = zet(unreal.CameraActor, a, unreal.MathLibrary.find_look_at_rotation(a, b), naam)
    k = c.camera_component
    k.set_editor_property("field_of_view", fov)
    k.set_editor_property("aspect_ratio", 16.0 / 9.0)
    return c


def bouw():
    if os.path.exists(LOG):
        os.remove(LOG)
    zeg("Unreal " + unreal.SystemLibrary.get_engine_version())
    with open(os.path.join(BRON, "scene.json"), encoding="utf-8") as f:
        s = json.load(f)
    niveau = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if eal.does_asset_exist(MAP + "/Plas"):
        niveau.load_level(MAP + "/Plas")
        acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        acteurs.destroy_actors([a for a in acteurs.get_all_level_actors() if not isinstance(a, (unreal.WorldSettings, unreal.Brush))])
    elif not niveau.new_level(MAP + "/Plas"):
        raise RuntimeError("nieuw level maken lukte niet")
    assen = Assen(mesh("ijk"))
    stappen = [n for d in ("boot", "stad", "grond") for n in s["bestanden"][d]] + ["zeilvoor", "zeilrug", "water", "licht", "bomen"]
    with unreal.ScopedSlowTask(len(stappen), "De Kralingse Plas bouwen...") as balk:
        balk.make_dialog(False)
        for n in stappen:
            balk.enter_progress_frame(1, "Bezig met: " + n)
            probeer(n, stap, n, s, assen)
    k = s["camera"]
    oog = k["plek"]
    fov = math.degrees(2 * math.atan(math.tan(math.radians(k["fov_v"]) / 2) * 16 / 9))
    cams = [
        camera("Beeld 1 hoofdmenu", oog, [oog[i] + 10 * k["kijk"][i] for i in range(3)], fov, assen),
        camera("Beeld 2 dichtbij", [oog[0] * 0.42, 1.5, oog[2] * 0.42], [0.0, 1.5, 0.0], 62.0, assen),
        camera("Beeld 3 over het water", [oog[0] * 1.6, 5.0, oog[2] * 1.6], [0.0, 2.0, 0.0], 70.0, assen),
    ]
    zet(unreal.PlayerStart, assen.punt([oog[0], 2.0, oog[2]]), cams[0].get_actor_rotation(), "Start")
    probeer("camera kiezen", niveau.pilot_level_actor, cams[0])
    probeer("camera loslaten", niveau.eject_pilot_level_actor)
    niveau.save_current_level()
    eal.save_directory(MAP)
    os.makedirs(os.path.dirname(MERK), exist_ok=True)
    with open(MERK, "w") as f:
        f.write(str(VERSIE))
    zeg("scene staat")
    return cams


def stap(n, s, assen):
    if n == "licht":
        licht(s, assen)
    elif n == "bomen":
        bomen(s, assen)
    elif n == "water":
        m = mesh("water")
        nanite(m, False)
        zet_model(m, "Water", False).set_material(0, water(s, assen))
    elif n.startswith("zeil"):
        m = mesh(n)
        for i, slot in enumerate(slots(m)):
            naam = "zeil_" + slot.split("zeil_")[-1].split("_")[0]
            m.set_material(i, doorschijnend("M_" + naam, plaatje(naam), (1.0, 1.0, 1.0), (0.5, 0.42, 0.34), 0.62, False, dubbel=False))
        # voor- en achterkant liggen op dezelfde plek en zijn elk maar van één kant te zien, anders schijnt de 95 er in spiegelbeeld doorheen
        zet_model(m, n, n == "zeilvoor")      # de achterkant geen schaduw, anders komt er geen licht door het doek
    else:
        m = mesh(n)
        probeer("nanite " + n, nanite, m)
        zet_model(m, n)


# ------------------------------------------------------------------ foto's
class Fotos:
    """Wacht tot alles geladen is en maakt dan van elke camera een beeld van 2560 x 1440."""

    def __init__(self, cams):
        self.cams = cams
        self.nr = 0
        self.tel = 0
        self.taak = None
        self.greep = unreal.register_slate_post_tick_callback(self.tik)

    def tik(self, _dt):
        try:
            self.tel += 1
            if self.taak is not None:
                if self.taak.is_task_done() or self.tel > 3000:
                    self.taak = None
                    self.nr += 1
                    self.tel = 0
                return
            if self.tel < (900 if self.nr == 0 else 240):      # shaders, wolken en belichting laten inlopen
                return
            if self.nr >= len(self.cams):
                self.klaar()
                return
            unreal.AutomationLibrary.finish_loading_before_screenshot()
            self.taak = unreal.AutomationLibrary.take_high_res_screenshot(2560, 1440, "proef_%d.png" % (self.nr + 1), self.cams[self.nr], delay=4.0)
            self.tel = 0
        except Exception:
            zeg("MISLUKT: foto's\n" + traceback.format_exc())
            self.klaar()

    def klaar(self):
        unreal.unregister_slate_post_tick_callback(self.greep)
        doel = os.path.join(PROJECT, "Beelden")
        os.makedirs(doel, exist_ok=True)
        gevonden = glob.glob(os.path.join(PROJECT, "Saved", "Screenshots", "**", "proef_*.png"), recursive=True)
        for f in gevonden:
            shutil.copy(f, doel)
        zeg("klaar: %d beelden in de map Beelden" % len(gevonden))


_fotos = None


def nodig():
    """Staat de scène er nog niet, of is hij van een oudere versie?"""
    if not eal.does_asset_exist(MAP + "/Plas"):
        return True
    try:
        with open(MERK) as f:
            return int(f.read()) < VERSIE
    except (OSError, ValueError):
        return True


def start():
    """Wacht tot de editor helemaal open is en begint dan."""
    stand = {"n": 0}

    def tik(_dt):
        global _fotos
        stand["n"] += 1
        if stand["n"] < 60:
            return
        unreal.unregister_slate_post_tick_callback(greep)
        cams = probeer("bouwen", bouw)
        if cams:
            _fotos = Fotos(cams)

    greep = unreal.register_slate_post_tick_callback(tik)
