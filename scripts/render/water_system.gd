class_name WaterSystem
extends Node3D
## Stretched 150 m inner wave grid + 9000 m outer water plane, propeller wash (Schroefwater),
## and live shader uniform sync with EnvState & LakeData.

const WATER_HALF := 150.0
const HULL_MAX := 32          # arrays in water.gdshader
const LAAG_ZON := 1 << 18          # de zon met schaduwen: voor alle camera's behalve de spiegelcamera
const LAAG_SPIEGELZON := 1 << 19   # dezelfde zon zonder schaduwen: alleen voor de spiegelcamera
const SLUIS_ZIET := 700.0      # m, zo dichtbij een sluis is het water aan de andere kant te zien
const SPIEGEL_MARGE := 0.08   # m, zoveel onder de waterlijn spiegelt nog mee, anders komt er in een golfdal een kier
const HULL_DIST := 400.0      # m, further away the inside of a boat is not visible

var _rib_actief := false
var boeg_golf := BoegGolf.new()   # the V behind the boats
var _golf_t := 0.0
var env: EnvState
var lake: LakeData
var water_inner: MeshInstance3D
var water_outer: MeshInstance3D
var mat_inner: ShaderMaterial
var mat_outer: ShaderMaterial
var refl_vp: SubViewport = null
var refl_cam: Camera3D = null
var _refl_schaal := 0.5       # deel van de schermgrootte
var _refl_aan := true         # beeldinstelling waterspiegel
var _water_in_beeld := true   # kijk je alleen naar land, dan tekenen we de spiegeling niet
var _let_op_water := false
var _los_water := PackedVector2Array()   # stukjes water die niet in de oeverkaart staan
var _droog_t := 0.0

var schroefwater := Schroefwater.new()
var bob_smooth: float = 0.0
var _paint: ShaderMaterial
var boat_waves: BoatWaves = null
var _far_waves: ImageTexture
var _zon: DirectionalLight3D = null
var _spiegelzon: DirectionalLight3D = null
# bij een sluis: het water aan de andere kant en dat in de kolk
var _buur_inner: MeshInstance3D
var _buur_outer: MeshInstance3D
var _kolken: Array[MeshInstance3D] = []


## Zet een waarde op de romplak van alle vletten: rood (de vloot) en andere kleuren (Stella Maris).
func _verf_zet(naam: String, waarde: Variant) -> void:
	_paint.set_shader_parameter(naam, waarde)
	for m in BoatMaterials.rompen:
		m.set_shader_parameter(naam, waarde)


func setup(env_state: EnvState, lake_data: LakeData, sun_dir: Vector3, sun_col: Color) -> void:
	env = env_state
	_paint = BoatMaterials.haal("casco_rood") as ShaderMaterial
	lake = lake_data

	var sh: Shader = load("res://shaders/water.gdshader")
	mat_inner = ShaderMaterial.new()
	mat_inner.shader = sh
	mat_outer = ShaderMaterial.new()
	mat_outer.shader = sh

	# Real-time Planar Reflection SubViewport (renders layer 1: sky, boat, sails, trees, windmills, skyline)
	refl_vp = SubViewport.new()
	refl_vp.name = "WaterReflectionViewport"
	refl_vp.size = Vector2i(640, 360)
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	refl_vp.msaa_3d = Viewport.MSAA_DISABLED
	refl_vp.use_occlusion_culling = false
	refl_vp.positional_shadow_atlas_size = 0
	add_child(refl_vp)

	refl_cam = Camera3D.new()
	refl_cam.name = "WaterReflectionCamera"
	refl_cam.cull_mask = 1 | 16 | LAAG_SPIEGELZON # Exclude water (layer 2) from reflections; 16 = player boat (main.gd _boot_spiegel)
	refl_cam.fov = 55.0
	refl_cam.near = 0.35
	refl_cam.far = 12000.0
	refl_cam.current = true
	refl_vp.add_child(refl_cam)

	var refl_tex := refl_vp.get_texture()

	var ver := lake.ver_beeld()
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_sdf", lake.sdf_tex)
		m.set_shader_parameter("u_sdf_xf", lake.sdf_xf)
		m.set_shader_parameter("u_amp", lake.amp_tex)
		if not ver.is_empty():
			m.set_shader_parameter("u_sdf_ver", ver[0])
			m.set_shader_parameter("u_ver_half", ver[1])
		lake.droog_naar(m)

		if lake.route != null:
			m.set_shader_parameter("u_sdf_route", Vaarroute.sdf_beeld())
			m.set_shader_parameter("u_sdf_route_xf", Vaarroute.sdf_xf())
			m.set_shader_parameter("u_amp_route_xf", lake.route.amp_xf())
		m.set_shader_parameter("u_sun", sun_dir.normalized())
		m.set_shader_parameter("u_sun_col", Vector3(sun_col.r, sun_col.g, sun_col.b))
		m.set_shader_parameter("u_refl", refl_tex)
		m.set_shader_parameter("u_inner", Vector3(0.0, 0.0, WATER_HALF))
	mat_inner.set_shader_parameter("u_outer", 0.0)
	mat_outer.set_shader_parameter("u_outer", 1.0)

	water_inner = MeshInstance3D.new()
	water_inner.name = "WaterInner"
	water_inner.layers = 2
	water_inner.mesh = _make_inner_water_mesh(int(Grafisch.wil("golfdetail")), WATER_HALF)
	water_inner.material_override = mat_inner
	water_inner.extra_cull_margin = 500.0
	water_inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_inner)

	water_outer = MeshInstance3D.new()
	water_outer.name = "WaterOuter"
	water_outer.layers = 2
	var outer_plane := PlaneMesh.new()
	outer_plane.size = Vector2(9000.0, 9000.0)
	outer_plane.subdivide_width = 8
	outer_plane.subdivide_depth = 8
	water_outer.mesh = outer_plane
	water_outer.material_override = mat_outer
	water_outer.extra_cull_margin = 5000.0
	water_outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water_outer)

	if lake.route != null:
		_maak_sluiswater()

	boat_waves = BoatWaves.new()
	boat_waves.name = "Bootgolven"
	add_child(boat_waves)
	boat_waves.setup(int(Grafisch.wil("bootgolven")))
	var bw_drawn := boat_waves.texture() != null
	if bw_drawn:
		var data := FileAccess.get_file_as_bytes("res://data/bootgolf_ver.bin")
		if data.size() == 128 * 48 * 16 * 3:
			_far_waves = ImageTexture.create_from_image(Image.create_from_data(128, 48 * 16, false, Image.FORMAT_RGB8, data))
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_bw_on", bw_drawn)
		if bw_drawn:
			m.set_shader_parameter("u_bw", boat_waves.texture())
			m.set_shader_parameter("u_far_bw", _far_waves)

	add_child(schroefwater)
	schroefwater.setup(512 if int(Grafisch.wil("bootgolven")) <= 128 else 1024)
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_schroef", schroefwater.texture())

	sync_wave_uniforms()
	Grafisch.luister(_pas_beeld_toe)


## Beeldinstellingen (scripts/core/beeld_lijst.gd, groep "water"), ook tijdens het spelen.
func _pas_beeld_toe() -> void:
	var aan: bool = Grafisch.wil("waterspiegel")
	_refl_schaal = Grafisch.wil("waterspiegel_schaal")
	_refl_aan = aan
	aan = aan and _water_in_beeld
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if aan else SubViewport.UPDATE_DISABLED
	refl_vp.mesh_lod_threshold = 3.0   # rimpels vervormen de spiegeling, lichtere modellen zie je daar niet
	# zonder gladde randen vallen masten en touwen in de spiegeling uit elkaar in losse, knipperende stippen
	refl_vp.msaa_3d = clampi(int(Grafisch.wil("msaa")), Viewport.MSAA_2X, Viewport.MSAA_4X) as Viewport.MSAA
	refl_cam.far = Grafisch.wil("waterspiegel_ver")
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_has_refl", aan)
		m.set_shader_parameter("u_detail", int(Grafisch.wil("watereffecten")))   # alleen water_woest.gdshader


func _maak_sluiswater() -> void:
	var ab: Array[Vector4] = []
	for s: Dictionary in Vaarroute.sluizen:
		ab.append(Vector4(s["a"].x, s["a"].y, s["b"].x, s["b"].y))
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_sluis", ab)
		m.set_shader_parameter("u_sluis_half", Vector2(Vaarroute.sluizen[0]["half"], Vaarroute.sluizen[1]["half"]))
	_buur_inner = water_inner.duplicate()
	_buur_outer = water_outer.duplicate()
	for s: Dictionary in Vaarroute.sluizen:
		var k: MeshInstance3D = water_inner.duplicate()
		var vlak := PlaneMesh.new()
		vlak.size = Vector2(float(s["lang"]) + 4.0, float(s["half"]) * 2.0 + 1.0)
		vlak.subdivide_width = int(vlak.size.x * 2.0)
		vlak.subdivide_depth = 12
		k.mesh = vlak
		k.extra_cull_margin = 2.0
		var m: Vector2 = (s["a"] + s["b"]) * 0.5
		k.position = Vector3(m.x, 0.0, m.y)
		k.rotation.y = -(s["r"] as Vector2).angle()
		_kolken.append(k)
	for n: MeshInstance3D in [_buur_inner, _buur_outer] + _kolken:
		n.visible = false
		add_child(n)


## Zet de watervlakken op hoogte. Geeft de waterstand bij p.
func _zet_peil(p: Vector2) -> float:
	if lake.route == null:
		return 0.0
	var g := Vaarroute.gebied(p.x, p.y)
	var s: Dictionary = Vaarroute.sluizen[0]
	var ver := INF
	for q: Dictionary in Vaarroute.sluizen:
		var d := Geometry2D.get_closest_point_to_segment(p, q["a"], q["b"]).distance_to(p)
		if d < ver:
			ver = d
			s = q
	var nr: int = s["nr"]
	var hier := g
	if g >= Vaarroute.KOLK:
		hier = Vaarroute.water_aan(nr, 0 if p.distance_squared_to(s["a"]) < p.distance_squared_to(s["b"]) else 1)
	var bij := ver < SLUIS_ZIET
	var ander := Vaarroute.water_aan(nr, 0)
	if ander == hier:
		ander = Vaarroute.water_aan(nr, 1)
	for w: MeshInstance3D in [water_inner, water_outer]:
		w.position.y = Vaarroute.PEIL[hier]
		w.set_instance_shader_parameter("gebied", hier if bij else -1)
	for w: MeshInstance3D in [_buur_inner, _buur_outer]:
		w.visible = bij and (w == _buur_outer or ver < WATER_HALF + 20.0)
		if w.visible:
			w.position = Vector3(water_inner.position.x if w == _buur_inner else 0.0, Vaarroute.PEIL[ander], water_inner.position.z if w == _buur_inner else 0.0)
			w.set_instance_shader_parameter("gebied", ander)
	for i in _kolken.size():
		_kolken[i].visible = i == nr and ver < SLUIS_ZIET * 0.5
		if _kolken[i].visible:
			_kolken[i].position.y = lake.route.kolk_peil(i, env.sim_time)
			_kolken[i].set_instance_shader_parameter("gebied", Vaarroute.KOLK + i)
	return Vaarroute.PEIL[g] if g < Vaarroute.KOLK else lake.route.kolk_peil(g - Vaarroute.KOLK, env.sim_time)


# Keep the existing vertex budget. At 220 segments the first 12 m use
# 25 cm spacing, then stretch smoothly towards the distant lake.
static func _grid_offset(u: float, half: float) -> float:
	var outer := maxf(absf(u) - 0.44, 0.0) / 0.56
	return signf(u) * (27.5 * absf(u) + (half - 27.5) * outer * outer)


func _make_inner_water_mesh(seg: int, half: float) -> ArrayMesh:
	var n := (seg + 1) * (seg + 1)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(n)
	norms.resize(n)
	for j in range(seg + 1):
		var uz := (float(j) / float(seg)) * 2.0 - 1.0
		var pz := _grid_offset(uz, half)
		for i in range(seg + 1):
			var ux := (float(i) / float(seg)) * 2.0 - 1.0
			var px := _grid_offset(ux, half)
			var k := j * (seg + 1) + i
			verts[k] = Vector3(px, 0.0, pz)
			norms[k] = Vector3.UP

	var indices := PackedInt32Array()
	indices.resize(seg * seg * 6)
	var p_idx := 0
	for j in range(seg):
		for i in range(seg):
			var a := j * (seg + 1) + i
			var b := a + seg + 1
			indices[p_idx] = a
			indices[p_idx + 1] = a + 1
			indices[p_idx + 2] = b
			indices[p_idx + 3] = a + 1
			indices[p_idx + 4] = b + 1
			indices[p_idx + 5] = b
			p_idx += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func sync_wave_uniforms() -> void:
	var w1: Array[Vector4] = []
	var w2: Array[Vector3] = []
	for w in env.waves:
		w1.append(Vector4(float(w["dx"]), float(w["dz"]), float(w["k"]), float(w["a"])))
		w2.append(Vector3(float(w["w"]), float(w["q"]), float(w["ph"])))
	_verf_zet("u_waves", w1)
	_verf_zet("u_waves2", w2)
	# woeste golven hebben een eigen shader; "Echt" houdt shaders/water.gdshader
	var sh: Shader = load("res://shaders/water_woest.gdshader" if GolfSpectrum.woest > 0 else "res://shaders/water.gdshader")
	for m in [mat_inner, mat_outer]:
		if m.shader != sh:
			m.shader = sh
			_pas_beeld_toe()
		m.set_shader_parameter("u_waves", w1)
		m.set_shader_parameter("u_waves2", w2)
		m.set_shader_parameter("u_amp", lake.amp_tex)
		if lake.route != null:
			m.set_shader_parameter("u_amp_route", lake.route.amp_tex)
		if GolfSpectrum.woest > 0:
			m.set_shader_parameter("u_woest", 1.0 if GolfSpectrum.woest >= 2 else 0.5)
		m.set_shader_parameter("u_spec_on", env.spec_on and GolfSpectrum.woest == 0)
		m.set_shader_parameter("u_rimpel", GolfVeld.rimpels(env.wind_base_from))
		if env.spec_on:
			env.zet_golf_shader(m)


## Shape of the open hull (the same for every lelievlet). From then on update_water() keeps the lake out of
## every boat in the group BoatBuilder.GROEP: your own, the moored ones, the AI boats and other players.
func set_hull(hull: HullInterior) -> void:
	for m in [mat_inner, mat_outer]:
		if hull == null or hull.width_tex == null:
			m.set_shader_parameter("u_hull_on", false)
			continue
		m.set_shader_parameter("u_hull_on", true)
		m.set_shader_parameter("u_hull_w", hull.width_tex)
		m.set_shader_parameter("u_hull_box", hull.box)


## Rompvorm van de lelieschouw; zijn boten hebben de meta "soort" = "schouw".
func set_schouw(hull: HullInterior) -> void:
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_schouw_w", hull.width_tex)
		m.set_shader_parameter("u_schouw_box", hull.box)


## Hull shape of the tug Thor (ThorBuilder.masker); her node is in the same group, with the meta "thor".
func set_thor(masker: Dictionary) -> void:
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_thor_w", masker["tex"])
		m.set_shader_parameter("u_thor_box", masker["box"])


## Rompvormen van de open motorboten (Bijboot.maskers), een laag per soort; hun node heeft de meta "bijboot" met de soort.
func set_bijboten(maskers: Dictionary) -> void:
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_bijboot_w", maskers["tex"])
		m.set_shader_parameter("u_bijboot_box", maskers["boxen"])


## The HULL_MAX nearest visible lelievletten, as they are placed right now.
func _sync_hulls(cam_pos: Vector3) -> void:
	var boats: Array = []
	for n in get_tree().get_nodes_in_group(BoatBuilder.GROEP):
		var b := n as Node3D
		if b == null or not b.is_visible_in_tree():
			continue
		var d := b.global_position.distance_squared_to(cam_pos)
		if d < HULL_DIST * HULL_DIST:
			boats.append([d, b])
	boats.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var n_hulls := mini(boats.size(), HULL_MAX)
	var pos := PackedVector4Array()
	var rows := PackedVector4Array()
	pos.resize(HULL_MAX)
	rows.resize(HULL_MAX * 3)
	for i in range(n_hulls):
		var xf: Transform3D = (boats[i][1] as Node3D).global_transform
		var inv := xf.affine_inverse()
		var bn := boats[i][1] as Node3D
		var vorm := 1.0 if bn.has_meta("thor") else 3.0 + Bijboot.SOORTEN.find(bn.get_meta("bijboot")) if bn.has_meta("bijboot") else (2.0 if bn.get_meta("soort", BootType.VLET) == BootType.SCHOUW else 0.0)
		pos[i] = Vector4(xf.origin.x, xf.origin.y, xf.origin.z, vorm)
		for r in range(3):
			rows[i * 3 + r] = Vector4(inv.basis.x[r], inv.basis.y[r], inv.basis.z[r], inv.origin[r])
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_hull_n", n_hulls)
		m.set_shader_parameter("u_hull_pos", pos)
		m.set_shader_parameter("u_hull_inv", rows)


func clear_wake() -> void:
	schroefwater.wis()
	boeg_golf.wis()
	if boat_waves != null:
		boat_waves.clear()


## Boat waves (scripts/render/boat_waves.gd): boats = [{id, press, vel}] (player first, id "self"),
## center = where the square of drawn waves goes.
## alle = every other sailing boat, nearest first: {id, xf, vel, voor (m, bow ahead of its origin), vlet}. They get the V;
## the vlets outside the square also the ready-made wave field.
## Call once per frame after the boats moved.
func update_boat_waves(t: float, center: Vector2, boats: Array, alle: Array = []) -> void:
	if boat_waves == null or not boat_waves.on:
		return
	boat_waves.update(t, center, boats)
	var dom := boat_waves.domain()
	var fleet := PackedVector4Array()
	var speeds := PackedVector3Array()
	if _far_waves != null and boat_waves.draw_others:
		for b in alle:
			var v: Vector2 = b.vel
			var speed := v.length()
			if b.get("soort", "vlet") != "vlet" or speed < 0.5 or fleet.size() >= 7:
				continue
			var p: Vector3 = b.xf.origin
			var dir := v / speed
			fleet.append(Vector4(p.x, p.z, dir.x, dir.y))
			speeds.append(Vector3(speed, 1.0 if boat_waves.has_track(b.id) else 0.0, Kielzog.ver_schaal(speed)))
	var ids := ["self"]
	for b in alle:
		var v: Vector2 = b.vel
		if ids.size() < BoegGolf.BOTEN and (v.length() > 0.3 or boeg_golf.kent(str(b.id))):
			var p: Vector3 = b.xf.origin
			var kop := Vector2(b.xf.basis.x.x, b.xf.basis.x.z).normalized()
			boeg_golf.volg(str(b.id), Vector2(p.x, p.z), v.normalized() if v.length() > 0.3 else kop, v.length(), _golf_t, float(b.get("voor", BoegGolf.BOEG)))
			ids.append(str(b.id))
	boeg_golf.houd(ids)
	var count := fleet.size()
	fleet.resize(7)
	speeds.resize(7)
	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_bw_dom", dom)
		m.set_shader_parameter("u_far_count", count)
		if count > 0:
			m.set_shader_parameter("u_far_boats", fleet)
			m.set_shader_parameter("u_far_speed", speeds)


## De spiegeling hoeft geen eigen schaduwkaart: dat was elke frame alles nog een keer tekenen. Daarom krijgt
## de spiegelcamera een kopie van de zon zonder schaduw; de lagen houden de twee uit elkaar.
func volg_zon(zon: DirectionalLight3D) -> void:
	_zon = zon
	_zon.layers = LAAG_ZON
	_spiegelzon = DirectionalLight3D.new()
	_spiegelzon.name = "SpiegelZon"
	_spiegelzon.layers = LAAG_SPIEGELZON
	_spiegelzon.shadow_enabled = false
	_spiegelzon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(_spiegelzon)


## De spiegelcamera hangt onder water. Zonder dit ziet hij ook het stuk van een paal of romp onder de waterlijn, en dat
## kwam als spiegelbeeld boven en achter de paal te staan. Daarom begint zijn beeld pas bij het wateroppervlak.
func _snij_af_bij_water(peil: float) -> void:
	var rid := refl_cam.get_camera_rid()
	var vlak := peil - SPIEGEL_MARGE
	if refl_cam.global_position.y > vlak - 0.01:      # de speler kijkt van onder water of precies langs het oppervlak
		RenderingServer.camera_set_perspective(rid, refl_cam.fov, refl_cam.near, refl_cam.far)
		return
	var proj := schuin_voorvlak(refl_cam.get_camera_projection(), refl_cam.global_transform, vlak)
	RenderingServer.camera_set_xr_projections(rid, [proj])


## Projectie met een schuin voorvlak (methode van Lengyel): alles onder wereldhoogte y valt buiten beeld, de rest blijft
## op precies dezelfde plek in beeld. De camera zelf moet onder y staan.
static func schuin_voorvlak(proj: Projection, cam: Transform3D, y: float) -> Projection:
	var n := cam.basis.inverse() * Vector3.UP
	var c := Vector4(n.x, n.y, n.z, cam.origin.y - y)
	var hoek := proj.inverse() * Vector4(signf(c.x), signf(c.y), 1.0, 1.0)
	c *= 2.0 / c.dot(hoek)
	for k in 4:
		var kolom: Vector4 = proj[k]
		kolom.z = c[k] - kolom.w
		proj[k] = kolom
	return proj


## Vanaf nu de spiegeling overslaan zolang er geen water in beeld is. los = midden van water dat niet in LakeData staat.
func kijk_naar_water(los: PackedVector2Array) -> void:
	_los_water = los
	_let_op_water = true


## Water in beeld: meteen aan. Geen water: pas na een halve seconde uit.
func _kijk_uit(cam: Camera3D, dt: float) -> void:
	_droog_t = 0.0 if ziet_water(cam) else _droog_t + dt
	var nat := _droog_t < 0.5
	if nat != _water_in_beeld:
		_water_in_beeld = nat
		_pas_beeld_toe()


## Ligt er ergens in de kijkrichting water? Gebouwen en bomen tellen niet mee, dus bij twijfel is het ja.
func ziet_water(cam: Camera3D) -> bool:
	var p := cam.global_position
	var oog := Vector2(p.x, p.z)
	var kijk := -cam.global_basis.z
	# van bovenaf of recht omlaag of omhoog: geen gewone horizon in beeld
	if p.y > 8.0 or absf(kijk.y) > 0.6 or lake.land_sdf(oog.x, oog.y) < 3.0:
		return true
	var vs := cam.get_viewport().get_visible_rect().size
	var half := atan(tan(deg_to_rad(cam.fov * 0.5)) * vs.x / maxf(vs.y, 1.0)) + deg_to_rad(12.0) + absf(asin(clampf(kijk.y, -1.0, 1.0))) * 0.6
	var voor := Vector2(kijk.x, kijk.z).normalized()
	for w in _los_water:
		if w.distance_to(oog) < 80.0 and (w.distance_to(oog) < 15.0 or absf(voor.angle_to(w - oog)) < half + 0.15):
			return true
	const STRALEN := 14
	var tussen := 2.0 * half / STRALEN
	for i in STRALEN + 1:
		var r := voor.rotated(-half + tussen * i)
		var t := 0.0
		while t < 3000.0:
			# s = afstand tot het water: zo ver kun je veilig vooruit, en zo breed is de straal vrij
			var x := oog.x + r.x * t
			var s := lake.land_sdf(x, oog.y + r.y * t)
			if s < 1.0 + t * tussen * 0.5:
				return true
			# de kaart van de plas en die van de vaarroute kennen elkaars water niet: nooit over de rand heen springen,
			# en buiten de routekaart (daar is s altijd 600) kleine stappen
			if lake.route != null:
				s = minf(s, absf(x - lake.sdf_min) / 0.8 + 1.0) if x > lake.sdf_min or s < 599.0 else 25.0
			t += maxf(s * 0.8, 1.5)
	return false


## Call after all boats have been placed for this frame (world_builder.update_world).
func update_water(cam_pos: Vector3, boat_pos: Vector3, boat_dir_xz: Vector2, boat_speed: float, boat_vy: float, boat_ang_xz: float, dt: float, main_cam: Camera3D = null, rib: RibPhysics = null, zeilt := true) -> void:
	if _rib_actief != (rib != null):
		clear_wake()
		_rib_actief = rib != null
	_sync_hulls(cam_pos)
	# Keep the waterline in the detailed region in chase view and the live menu.
	var focus := boat_pos if cam_pos.distance_squared_to(boat_pos) < 24.0 * 24.0 else cam_pos
	const SNAP := 4.0
	var ix := roundf(focus.x / SNAP) * SNAP
	var iz := roundf(focus.z / SNAP) * SNAP
	water_inner.position = Vector3(ix, 0.0, iz)
	var peil := _zet_peil(Vector2(focus.x, focus.z))
	RenderingServer.global_shader_parameter_set("waterpeil", peil)

	if _let_op_water and _refl_aan and main_cam != null:
		_kijk_uit(main_cam, dt)

	# Sync real-time planar reflection camera (mirrored across the water you are on)
	if main_cam != null and _spiegelzon != null:
		main_cam.cull_mask &= ~LAAG_SPIEGELZON
		_spiegelzon.global_basis = _zon.global_basis
		_spiegelzon.light_color = _zon.light_color
		_spiegelzon.light_energy = _zon.light_energy
	if main_cam != null and refl_vp != null and refl_cam != null:
		var root_vp := get_viewport()
		if root_vp != null:
			if refl_vp.world_3d != root_vp.world_3d:
				refl_vp.world_3d = root_vp.world_3d
			var vs := root_vp.get_visible_rect().size
			# in stappen van 5%, anders maakt elke kleine wijziging het beeld opnieuw aan
			var deel := _refl_schaal * snappedf(clampf(Grafisch.auto_schaal, 0.5, 1.0), 0.05)
			var tw := maxi(320, int(vs.x * deel))
			var th := maxi(180, int(vs.y * deel))
			if refl_vp.size.x != tw or refl_vp.size.y != th:
				refl_vp.size = Vector2i(tw, th)
		var p := main_cam.global_position
		var fwd := -main_cam.global_transform.basis.z
		var r_pos := Vector3(p.x, 2.0 * peil - p.y, p.z)
		var r_fwd := Vector3(fwd.x, -fwd.y, fwd.z).normalized()
		if absf(r_fwd.y) < 0.995:
			refl_cam.fov = main_cam.fov
			refl_cam.look_at_from_position(r_pos, r_pos + r_fwd * 20.0, Vector3.UP)
			_snij_af_bij_water(peil)

	# The V: bow positions of this frame; the other boats came in with update_boat_waves
	_golf_t += dt
	var midden := Vector2(boat_pos.x, boat_pos.z)
	if rib != null:
		boeg_golf.volg("self", rib.golfstart(boat_dir_xz), boat_dir_xz, boat_speed, _golf_t, 0.0)
	else:
		boeg_golf.volg("self", midden, boat_dir_xz.normalized(), maxf(boat_speed, 0.0), _golf_t)
	boeg_golf.zet([mat_inner, mat_outer])

	# Schroefwater: de schroeven die main.gd meldde. Zonder schroef laat de romp alleen een strook glad water achter.
	if schroefwater.bronnen.is_empty() and rib != null:
		schroefwater.bronnen.append(SchroefBronnen.rib("rib", rib))
	if zeilt and rib == null:
		var hek := boat_pos - Vector3(boat_dir_xz.x, 0.0, boat_dir_xz.y) * 2.3
		schroefwater.bronnen.append({"id": "zelf", "soort": "vlet", "p": Vector2(hek.x, hek.z), "straal": Vector2.ZERO,
			"wit": 0.0, "glad": clampf(boat_speed / 2.5, 0.0, 1.0)})
	var kijk := -main_cam.global_basis.z if main_cam != null else Vector3.ZERO
	schroefwater.update(dt, Vector2(focus.x, focus.z), Vector2(kijk.x, kijk.z))
	schroefwater.bronnen.clear()

	var bob_now := absf(boat_vy) * 2.0 + boat_ang_xz * 0.3
	bob_smooth = lerpf(bob_smooth, clampf(bob_now, 0.0, 1.5), minf(1.0, dt * 3.0))

	_verf_zet("u_time", env.sim_time)
	_verf_zet("u_sun", mat_inner.get_shader_parameter("u_sun"))
	_verf_zet("u_sun_col", mat_inner.get_shader_parameter("u_sun_col"))
	var wv := env.wind_vec()
	var inner_v := Vector3(ix, iz, WATER_HALF)
	var boat_v := Vector4(boat_pos.x, boat_pos.z, 1.0 if rib != null else 0.0, boat_speed)

	for m in [mat_inner, mat_outer]:
		m.set_shader_parameter("u_inner", inner_v)
		m.set_shader_parameter("u_time", env.sim_time)
		m.set_shader_parameter("u_wind", wv)
		m.set_shader_parameter("u_wind_spd", env.wind_speed)
		m.set_shader_parameter("u_schroef_aan", schroefwater.aan)
		m.set_shader_parameter("u_schroef_dom", schroefwater.domein())
		m.set_shader_parameter("u_boat", boat_v)
		m.set_shader_parameter("u_boat_bob", bob_smooth)
