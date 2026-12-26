"""Bouwt het level van de Kralingse Plas en de losse delen van de vlet, uit de bestanden in de map Bron.

Opnieuw bouwen kan in Unreal onder Output Log > Python:  import plas_bouw; plas_bouw.start()
Alle posities in scene.json zijn in meters in de assen van het spel: x = oost, y = omhoog, z = zuid.
De boot, de zeilen en het water zet de C++-code neer (Source/LelievletUnreal/VletPawn.cpp); hier staan alleen hun modellen en materialen klaar.
"""
import json
import os
import shutil
import traceback

import unreal

PROJECT = unreal.Paths.convert_relative_path_to_full(unreal.Paths.project_dir())
BRON = os.path.join(PROJECT, "Bron")
MAP = "/Game/Plas"
NIVEAU = MAP + "/Kralingse_Plas"
LIJNEN_KLAAR = set()      # materialen die deze keer al gemaakt zijn
VERSIE = 12      # hoger maken als de scène opnieuw gebouwd moet worden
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
        if self.rij != [(0, 1.0), (2, 1.0), (1, 1.0)] or abs(schaal - 100.0) > 0.5:
            zeg("LET OP: Unreal zet de assen anders om dan VletPawn.cpp verwacht")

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


def lijn_materiaal(naam, rgb, metaal, ruw):
    """Touw en staaldraad: wordt in de verte dikker, zodat hij minstens een beeldpunt breed blijft en niet in streepjes uiteenvalt."""
    pad = MAP + "/materialen/" + naam
    if naam in LIJNEN_KLAAR:
        return unreal.load_asset(pad)
    m = nieuw_materiaal(naam)
    m.set_editor_property("used_with_nanite", True)
    vast(kleur(m, *rgb), "", MP.MP_BASE_COLOR)
    vast(getal(m, metaal, 200), "", MP.MP_METALLIC)
    vast(getal(m, ruw, 300), "", MP.MP_ROUGHNESS)
    plek = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 400,
                 world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    cam = knoop(m, unreal.MaterialExpressionCameraPositionWS, -900, 500)
    richting = knoop(m, unreal.MaterialExpressionVertexNormalWS, -900, 600)
    # cm; de dunste draad heeft een straal van ongeveer 0.2 cm
    code = "return N * clamp(length(P - C) * 0.0008 - 0.2, 0.0, 4.0);"
    vast(hlsl(m, code, [("P", plek, ""), ("C", cam, ""), ("N", richting, "")], unreal.CustomMaterialOutputType.CMOT_FLOAT3, 400), "", MP.MP_WORLD_POSITION_OFFSET)
    LIJNEN_KLAAR.add(naam)
    return bewaar(m)


def lijnen_dikker(m, bestand):
    """Vervang op dit model de materialen van touw, staaldraad en het vaanstokje."""
    with open(os.path.join(BRON, bestand + ".glb"), "rb") as f:
        lengte = int.from_bytes(f.read(20)[12:16], "little")
        stoffen = {x["name"]: x["pbrMetallicRoughness"] for x in json.loads(f.read(lengte))["materials"]}
    namen = slots(m)
    for i, n in enumerate(namen):
        for naam, stof in stoffen.items():
            if n == naam and (naam.startswith(("lijn_", "staaldraad_")) or naam == "mat_14"):
                m.set_material(i, lijn_materiaal("M_" + naam, stof["baseColorFactor"][:3], stof["metallicFactor"], stof["roughnessFactor"]))
                zeg("%s: %s blijft zichtbaar in de verte" % (bestand, naam))


def naar_lokaal(m, plek, y):
    e = knoop(m, unreal.MaterialExpressionTransformPosition, -760, y,
              transform_source_type=unreal.MaterialPositionTransformSource.TRANSFORMPOSSOURCE_WORLD,
              transform_type=unreal.MaterialPositionTransformSource.TRANSFORMPOSSOURCE_LOCAL)
    for pin in ("", "Input"):
        if mel.connect_material_expressions(plek, "", e, pin):
            return e
    zeg("LET OP: plek niet verbonden met de omrekening")
    return e


def water_code(assen):
    """Dezelfde golven als in de berekening: shaders/plasgolven.gdshaderinc, met alle getallen uit VletSpel::golven.

    P en Q: plek op het net zonder en met de golfslag, C: de camera, alles ten opzichte van het water.
    Plek = (x, z van het water op de kaart, sterkte van de rimpels), Tp = (eerste, laatste rij van Tabel).
    """
    kop = "float3 p = %s;\nfloat ver = length(p - %s);\n" % (assen.hlsl_naar_spel("P"), assen.hlsl_naar_spel("C"))
    kop += """float2 w = clamp((p.xz + Plek.xy + 1190.625) / 18.75, 0.0, 126.999);
int2 w0 = int2(w);
float2 wf = w - float2(w0);
float2 hstp = lerp(lerp(Veld.Load(int3(w0, 0)).xy, Veld.Load(int3(w0 + int2(1, 0), 0)).xy, wf.x),
  lerp(Veld.Load(int3(w0 + int2(0, 1), 0)).xy, Veld.Load(int3(w0 + int2(1, 1), 0)).xy, wf.x), wf.y);
float r = saturate((hstp.y - Tp.x) / max(Tp.y - Tp.x, 0.0001)) * 31.0;
int r0 = min(int(r), 30);
float rf = r - float(r0);
float amp[16];
for (int b = 0; b < 4; b++) {
  float4 t = lerp(Tabel.Load(int3(b, r0, 0)), Tabel.Load(int3(b, r0 + 1, 0)), rf) * hstp.x;
  amp[b * 4] = t.x; amp[b * 4 + 1] = t.y; amp[b * 4 + 2] = t.z; amp[b * 4 + 3] = t.w;
}
float4 rest = lerp(Tabel.Load(int3(4, r0, 0)), Tabel.Load(int3(4, r0 + 1, 0)), rf);
float lam = min(1.0, 0.95 / max(hstp.x * rest.x, 0.0001));
float3 d = float3(0.0, lam * hstp.x * hstp.x * rest.y, 0.0);
float2 h = float2(0.0, 0.0);
float xx = 1.0, zz = 1.0, xz = 0.0;
for (int i = 0; i < 48; i++) {
  float4 g = Golven.Load(int3(i, 0, 0));
  if (ver * g.w > 163.36) break;
  float2 u = lam * Golven.Load(int3(i, 1, 0)).xy;
  float a = amp[i / 3] * (1.0 - smoothstep(62.8, 163.36, ver * g.w));
  float ph = dot(g.xy, p.xz) + g.z;
  float s = a * sin(ph), c = a * cos(ph);
  d += float3(-u.x * s, c, -u.y * s);
  h -= s * g.xy;
  xx -= c * u.x * g.x;
  zz -= c * u.y * g.y;
  xz -= c * u.x * g.y;
}
// de golf achter de boot, uit VletSpel::hekgolf
float2 k = (p.xz - Hek.xy) / Hek.z;
if (all(k >= 0.0) && all(k < 287.0)) {
  int2 k0 = int2(k);
  float2 kf = k - float2(k0);
  float3 e = lerp(lerp(Hekgolf.Load(int3(k0, 0)).xyz, Hekgolf.Load(int3(k0 + int2(1, 0), 0)).xyz, kf.x),
    lerp(Hekgolf.Load(int3(k0 + int2(0, 1), 0)).xyz, Hekgolf.Load(int3(k0 + int2(1, 1), 0)).xyz, kf.x), kf.y);
  d.y += e.x;
  h += e.yz;
}
"""
    schuif = kop + "return %s;" % assen.hlsl_naar_unreal("d")
    normaal = kop + """float3 n = cross(float3(xz, h.y, zz), float3(xx, h.x, xz));
n /= max(n.y, 0.15);
float2 fijn = float2(0.0, 0.0);
for (int j = 0; j < 24; j++) {
  float4 q = Golven.Load(int3(j, 2, 0));
  fijn += cos(q.z * dot(q.xy, p.xz) + q.w) * (1.0 - smoothstep(150.0, 900.0, ver * q.z)) * q.xy;
}
n = normalize(n - float3(fijn.x, 0.0, fijn.y) * 0.02 * Plek.z);
// een golf die van je af helt zou de bodem spiegelen: dat geeft zwarte korrels. Kantel hem tot hij net de lucht spiegelt.
float3 oog = normalize(%s - p);
float3 kaats = reflect(-oog, n);
// Dichtbij ligt die grens boven de bomen, anders liggen er losse groene vlekjes op de golven; ver weg spiegelen ze wel.
kaats.y = max(kaats.y, clamp(oog.y * 0.9, 0.03, 0.13));
n = normalize(normalize(kaats) + oog);
return %s;""" % (assen.hlsl_naar_spel("C"), assen.hlsl_naar_unreal("n", False))
    # binnen de romp geen water: halve breedte van de huid per plek in de lengte en hoogte van de boot
    r = romp_maten()
    masker = "float3 v = %s - Boot;\n" % assen.hlsl_naar_spel("Q")
    masker += "float3 b = float3(dot(v, BootX), dot(v, BootY), dot(v, BootZ));\n"
    masker += "float2 uv = (b.xy - float2(%.5f, %.5f)) / float2(%.5f, %.5f);\n" % (
        r["x0"] - 0.5 * r["dx"], r["y0"] - 0.5 * r["dy"], r["nx"] * r["dx"], r["ny"] * r["dy"])
    masker += "if (any(uv < 0.0) || any(uv > 1.0)) return 1.0;\n"
    masker += "return abs(b.z) < Romp.SampleLevel(RompSampler, uv, 0).r * %.4f - 0.015 ? 0.0 : 1.0;" % r["breedte"]
    return schuif, normaal, masker


def romp_maten():
    with open(os.path.join(BRON, "vlet.json"), encoding="utf-8") as f:
        return json.load(f)["romp"]


def rompplaatje():
    t = plaatje("rompbreedte")
    t.set_editor_property("srgb", False)
    t.set_editor_property("compression_settings", unreal.TextureCompressionSettings.TC_VECTOR_DISPLACEMENTMAP)
    t.set_editor_property("mip_gen_settings", unreal.TextureMipGenSettings.TMGS_NO_MIPMAPS)
    t.set_editor_property("address_x", unreal.TextureAddress.TA_CLAMP)
    t.set_editor_property("address_y", unreal.TextureAddress.TA_CLAMP)
    eal.save_loaded_asset(t)
    return t


def water(assen):
    m = nieuw_materiaal("M_Water")
    m.set_editor_property("shading_model", unreal.MaterialShadingModel.MSM_SINGLE_LAYER_WATER)
    m.set_editor_property("blend_mode", unreal.BlendMode.BLEND_MASKED)
    m.set_editor_property("tangent_space_normal", False)
    stil = knoop(m, unreal.MaterialExpressionWorldPosition, -900, 0,
                 world_position_shader_offset=unreal.WorldPositionIncludedOffsets.WPT_EXCLUDE_ALL_SHADER_OFFSETS)
    p = naar_lokaal(m, stil, 0)
    q = naar_lokaal(m, knoop(m, unreal.MaterialExpressionWorldPosition, -900, 100), 100)
    c = naar_lokaal(m, knoop(m, unreal.MaterialExpressionCameraPositionWS, -900, 200), 200)
    romp = rompplaatje()

    def beeld(naam, y):      # de C++-code vult deze plaatjes; tot die tijd staat er iets neutraals in
        return knoop(m, unreal.MaterialExpressionTextureObjectParameter, -900, y, parameter_name=naam, texture=romp)

    def drie(naam, w, y):
        return knoop(m, unreal.MaterialExpressionVectorParameter, -900, y, parameter_name=naam, default_value=unreal.LinearColor(*w, 0.0))

    golf = [("P", p, ""), ("C", c, ""), ("Golven", beeld("Golven", 300), ""), ("Tabel", beeld("Tabel", 400), ""), ("Veld", beeld("Veld", 500), ""),
            ("Plek", drie("Plek", (0.0, 0.0, 0.0), 600), ""), ("Tp", drie("Tp", (0.5, 1.5, 0.0), 700), ""),
            ("Hekgolf", beeld("Hekgolf", 1300), ""), ("Hek", drie("Hek", (100000.0, 100000.0, 1.0), 1400), "")]
    boot = [("Q", q, ""), ("Romp", beeld("Romp", 800), ""), ("Boot", drie("Boot", (0.0, -100.0, 0.0), 900), ""), ("BootX", drie("BootX", (1.0, 0.0, 0.0), 1000), ""),
            ("BootY", drie("BootY", (0.0, 1.0, 0.0), 1100), ""), ("BootZ", drie("BootZ", (0.0, 0.0, 1.0), 1200), "")]
    schuif, normaal, masker = water_code(assen)
    float3 = unreal.CustomMaterialOutputType.CMOT_FLOAT3
    vast(hlsl(m, schuif, golf, float3, 0), "", MP.MP_WORLD_POSITION_OFFSET)
    vast(hlsl(m, normaal, golf, float3, 300), "", MP.MP_NORMAL)
    vast(hlsl(m, masker, boot, unreal.CustomMaterialOutputType.CMOT_FLOAT1, 600), "", MP.MP_OPACITY_MASK)
    vast(kleur(m, 0.0, 0.0, 0.0, 700), "", MP.MP_BASE_COLOR)
    vast(getal(m, 0.05, 800), "", MP.MP_ROUGHNESS)
    vast(getal(m, 0.255, 900), "", MP.MP_SPECULAR)
    vast(getal(m, 0.0, 950), "", MP.MP_METALLIC)
    # zonder deze 0 telt de kleur van het water zelf niet mee en blijft het zwart
    vast(getal(m, 0.0, 975), "", MP.MP_OPACITY)
    uit = knoop(m, unreal.MaterialExpressionSingleLayerWaterMaterialOutput, 0, 1100)
    pinnen = [str(q) for q in mel.get_material_expression_input_names(uit)]
    zeg("water-ingangen: %s" % pinnen)
    waarden = {"scatter": knoop(m, unreal.MaterialExpressionVectorParameter, -300, 1100, parameter_name="Waterkleur", default_value=unreal.LinearColor(0.010, 0.024, 0.026, 0.0)), "absor": kleur(m, 0.62, 0.42, 0.34, 1200), "phase": getal(m, 0.3, 1300)}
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
        per.setdefault(int(t[0]), []).append(t)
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
    for t in lijst:      # soort, x, y, z, hoogte, breedte, draaiing
        plekken.append(unreal.Transform(assen.punt(t[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-t[6]), unreal.Vector(t[5], t[5], t[4])))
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
        raise RuntimeError("groep maken lukte niet: %s" % reden)
    comp.set_static_mesh(m)
    comp.set_editor_property("world_position_offset_disable_distance", 12000)      # verder dan 120 m zie je het blad niet bewegen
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
    h.set_editor_property("cubemap_resolution", 512)      # de wolken in het water waren blokkerig
    h.set_editor_property("intensity", 1.6)      # de kant van de boot in de schaduw was te donker
    pp = zet(unreal.PostProcessVolume, naam="Beeld")
    pp.set_editor_property("unbound", True)
    i = pp.get_editor_property("settings")
    for k, w in {"motion_blur_amount": 0.0, "vignette_intensity": 0.15, "bloom_intensity": 0.3, "auto_exposure_bias": 0.3,
                 "lumen_scene_lighting_quality": 1.5, "lumen_final_gather_quality": 1.5}.items():
        i.set_editor_property("override_" + k, True)
        i.set_editor_property(k, w)
    pp.set_editor_property("settings", i)


def bouw():
    if os.path.exists(LOG):
        os.remove(LOG)
    zeg("Unreal " + unreal.SystemLibrary.get_engine_version())
    with open(os.path.join(BRON, "scene.json"), encoding="utf-8") as f:
        s = json.load(f)
    niveau = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
    if eal.does_asset_exist(NIVEAU):
        niveau.load_level(NIVEAU)
        acteurs = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
        acteurs.destroy_actors([a for a in acteurs.get_all_level_actors() if not isinstance(a, (unreal.WorldSettings, unreal.Brush))])
    elif not niveau.new_level(NIVEAU):
        raise RuntimeError("nieuw level maken lukte niet")
    assen = Assen(mesh("ijk"))
    b = s["bestanden"]
    vlet = [n for d in b if d.startswith("vlet_") for n in b[d]]
    stappen = vlet + ["zeildoek", "water", "licht"] + [n for d in b if d.startswith("stad_") for n in b[d]] + [n for d in b if d.startswith("haven") for n in b[d]] + b["grond"] + ["bomen"]
    fout = 0
    with unreal.ScopedSlowTask(len(stappen), "De Kralingse Plas bouwen...") as balk:
        balk.make_dialog(False)
        for n in stappen:
            balk.enter_progress_frame(1, "Bezig met: " + n)
            fout += probeer(n, stap, n, s, assen) is None
    gegevens_mee()
    p = s["start"]["plek"]
    zet(unreal.PlayerStart, assen.punt([p[0], 2.0, p[2]]), naam="Start")
    niveau.save_current_level()
    eal.save_directory(MAP)
    if fout:
        zeg("NIET KLAAR: %d onderdelen mislukt" % fout)
        return
    os.makedirs(os.path.dirname(MERK), exist_ok=True)
    with open(MERK, "w") as f:
        f.write(str(VERSIE))
    zeg("scene staat")


def gegevens_mee():
    """De losse versie heeft geen map Bron: zet wat het spel zelf leest in Content/Data, dat gaat mee."""
    doel = os.path.join(PROJECT, "Content", "Data")
    os.makedirs(doel, exist_ok=True)
    for naam in ("lelievlet.json", "vlet_physics.json", "plas.json", "kielzog.json", "kielzog.bin"):
        shutil.copyfile(os.path.join(PROJECT, "..", "..", "data", naam), os.path.join(doel, naam))
    for naam in ("vlet.json", "scene.json"):
        shutil.copyfile(os.path.join(BRON, naam), os.path.join(doel, naam))


def stap(n, s, assen):
    if n == "licht":
        licht(s, assen)
    elif n == "bomen":
        bomen(s, assen)
    elif n == "water":
        m = mesh("water")
        nanite(m, False)
        m.set_material(0, water(assen))
        bewaar_als(m, "water")
    elif n == "zeildoek":
        for naam in ("groot_bb", "groot_sb", "fok_bb", "fok_sb"):
            # voor- en achterkant liggen op dezelfde plek en zijn elk maar van een kant te zien, anders schijnt de 95 er in spiegelbeeld doorheen
            doorschijnend("M_zeil_" + naam, plaatje("zeil_" + naam), (1.0, 1.0, 1.0), (0.5, 0.42, 0.34), 0.62, False, dubbel=False)
    elif n.startswith("vlet_"):
        m = mesh(n)
        if n != "vlet_lijn":      # lijnen worden uitgerekt en zijn te dun voor nanite
            probeer("nanite " + n, nanite, m)
            lijnen_dikker(m, n)
        bewaar_als(m, n[len("vlet_"):])
    elif n.startswith("haven_vlet_"):      # een model, op meer plekken
        m = mesh(n)
        probeer("nanite " + n, nanite, m)
        for nr, p in enumerate(q for q in s["haven_vletten"] if q[0] == n):
            c = zet_model(m, "%s %d" % (n, nr + 1))
            c.get_owner().set_actor_location_and_rotation(assen.punt(p[1:4]), unreal.Rotator(roll=0.0, pitch=0.0, yaw=-p[4]), False, True)
    else:
        m = mesh(n)
        probeer("nanite " + n, nanite, m)
        zet_model(m, n)
    return True


def nodig():
    """Staat de scène er nog niet, of is hij van een oudere versie?"""
    if not eal.does_asset_exist(NIVEAU):
        return True
    try:
        with open(MERK) as f:
            return int(f.read()) < VERSIE
    except (OSError, ValueError):
        return True


def start(daarna=None):
    """Wacht tot de editor helemaal open is en begint dan."""
    stand = {"n": 0}

    def tik(_dt):
        stand["n"] += 1
        if stand["n"] < 60:
            return
        unreal.unregister_slate_post_tick_callback(greep)
        probeer("bouwen", bouw)
        if daarna:
            daarna()

    greep = unreal.register_slate_post_tick_callback(tik)


def sluit_straks(sluit):
    """Er was niets te bouwen: sluit zodra de editor helemaal open is."""
    stand = {"n": 0}

    def tik(_dt):
        stand["n"] += 1
        if stand["n"] >= 60:
            unreal.unregister_slate_post_tick_callback(greep)
            sluit()

    greep = unreal.register_slate_post_tick_callback(tik)
