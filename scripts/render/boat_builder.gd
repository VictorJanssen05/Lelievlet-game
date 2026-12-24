class_name BoatBuilder
extends RefCounted
## Builds the 3D Scouting Lelievlet (nr. 95) from ModelData + dynamic woven mainsail/jib,
## windvane, rigging, raked rudder, pivoting centreboard, and hiking crew.

const SAIL_NU := 14
const SAIL_NV := 12

var model: ModelData
var _hull_mat: ShaderMaterial = null
var _part_mats: Dictionary = {}
var _hull_shader: Shader = null
var _vhull_mat: ShaderMaterial = null
var _sun_dir: Vector3 = Vector3(-0.47, 0.45, 0.76)


# ---- wat per boottype anders is; SchouwBuilder vult het in voor de lelieschouw
## Het zichtbare model van deze boot (null = de oude onderdelen uit lelievlet.json).
func _vm() -> ModelData:
	return vis_model()


func _tg() -> Dictionary:
	return tuig()


## Hoekpunten van de fok [hals, top, schoothoorn], leeg = schatten uit het model.
func _fok_hoeken() -> Array[Vector3]:
	tuig()
	return _jib_corners


func _zeil_tekening(mc: Array, uv_f: Dictionary, k: Color, logo: bool, spiegel: bool, nummer: String) -> Array:
	return SailArt.grootzeil(mc, uv_f, k, logo, spiegel, nummer)


## Materiaal van paletkleur 0 op de romp (de antifouling begint op de waterlijn van dit model).
func _romp_verf(m: Material) -> Material:
	(m as ShaderMaterial).set_shader_parameter("u_anti", float(_vm().meta.get("antifoulY", 0.019)))
	return m


func _bouw_zwaard(parts: Dictionary, group: Node3D, vm: ModelData) -> void:
	var pv_arr: Array = model.meta.get("pivot", [0.807, -0.317, 0.0])
	var pv := Vector3(float(pv_arr[0]), float(pv_arr[1]), float(pv_arr[2]))
	var brd_piv := Node3D.new()
	brd_piv.position = pv
	var brd_mi := _make_mesh_node("vboard" if vm != null else "board", 0.5, pv, vm)
	if brd_mi != null:
		brd_piv.add_child(brd_mi)
	group.add_child(brd_piv)
	parts["board"] = brd_piv
	var beslag := group.get_node_or_null("vfit")
	if beslag == null or beslag.get_node_or_null("Zwaardhendel") == null:
		return
	var plaatje := beslag.get_node_or_null("Zwaardplaatje") as MeshInstance3D
	if plaatje != null:
		plaatje.visibility_range_end = FIJN_VER
	var stang := Node3D.new()
	stang.name = "Zwaardstang"
	group.add_child(stang)
	var gat := pv + LOPER_GAT
	var scharnier := Node3D.new()      # hier scharniert het bovenste deel van de loper, met de hendel, aan het onderste
	scharnier.name = "Scharnier"
	scharnier.position = LOPER_PEN - gat
	stang.add_child(scharnier)
	for naam: String in ["ZwaardloperOnder", "ZwaardloperBoven", "Zwaardhendel"]:
		var stuk := beslag.get_node(naam) as MeshInstance3D
		beslag.remove_child(stuk)
		stuk.visibility_range_end = FIJN_VER
		var aan := stang if naam == "ZwaardloperOnder" else scharnier
		stuk.position = -gat if aan == stang else -LOPER_PEN
		aan.add_child(stuk)
	parts["zwaardstang"] = stang
	parts["loperpen"] = scharnier


const LOPER_GAT := Vector3(-0.874, 0.047, 0.0)      # waar de lopers aan het zwaard zitten, vanaf de zwaardbout (zwaard als in het model)
const LOPER_PEN := Vector3(-0.048, 0.066, 0.0)      # pen tussen onderste en bovenste deel van de loper (stang rechtop, als in het model)
const KAST_RAND := Vector2(-0.073, 0.230)      # achterrand van de zwaardkast, plus de halve breedte van een loper
const KLAP_BOVEN := Vector2(0.10, 0.25)      # stand van het zwaard waarbij het bovenste deel achterover gaat; eerst dit, dan blijft het vrij van de doft
const KLAP_ONDER := 0.12           # en vanaf hier het onderste deel
const BOVEN_LIGT := 2.40           # rad achterover: het bovenste deel als de hendel op de vlonders ligt


## standen = hoe ver elk zwaard neer staat (0 op .. 1 neer), zie BoatPhysics.zwaard_standen.
func _zet_zwaard(parts: Dictionary, standen: Array) -> void:
	var hoek := zwaard_hoek(float(standen[0]))
	(parts["board"] as Node3D).rotation.z = hoek
	# Zwaard neer: de lopers zakken de kast in tot de hendel op de kast ligt. Zwaard op: de lopers klappen over de achterrand
	# van de kast naar achteren en de hendel ligt op de vlonders.
	if parts.has("zwaardstang"):
		var stang := parts["zwaardstang"] as Node3D
		stang.position = (parts["board"] as Node3D).position + LOPER_GAT.rotated(Vector3.BACK, hoek)
		var over_rand := PI * 0.5 - atan2(KAST_RAND.y - stang.position.y, stang.position.x - KAST_RAND.x)
		stang.rotation.z = over_rand * (1.0 - smoothstep(0.0, KLAP_ONDER, float(standen[0])))
		(parts["loperpen"] as Node3D).rotation.z = BOVEN_LIGT * (1.0 - smoothstep(KLAP_BOVEN.x, KLAP_BOVEN.y, float(standen[0]))) - stang.rotation.z


## Het fokkenkettinkje tussen de hanenkam en de hals van de fok.
func _bouw_fokhals(group: Node3D, jib_t: Vector3, vm: ModelData) -> void:
	var eye := ModelData.FRONT_EYE
	var direction := eye.direction_to(jib_t)
	if _fok_chain == null:
		var start := eye + direction * ModelData.SHACKLE
		_fok_chain = _links(start, jib_t) if start.distance_to(jib_t) > 0.004 else ArrayMesh.new()
	if _fok_chain.get_surface_count() > 0:
		var chain := MeshInstance3D.new()
		chain.name = "Fokkenkettinkje"
		chain.mesh = _fok_chain
		chain.material_override = BoatMaterials.haal("beslag")
		group.add_child(chain)
		if vm == null:
			var shackle := MeshInstance3D.new()
			shackle.name = "HarpSluiting"
			shackle.mesh = _shackle(eye, direction)
			shackle.material_override = chain.material_override
			group.add_child(shackle)


## Wat er alleen bij dit type op zit (naam en nummer op de romp van de schouw).
func _versier(group: Node3D, _parts: Dictionary, opts: Dictionary) -> void:
	if str(opts.get("romp_naam", "")) != "":
		NaamPlaat.zet(group, str(opts["romp_naam"]))


func _init(model_data: ModelData, sun_dir: Vector3) -> void:
	model = model_data
	_sun_dir = sun_dir.normalized()
	_hull_shader = load("res://shaders/hull.gdshader")


func _get_hull_material() -> ShaderMaterial:
	if _hull_mat != null:
		return _hull_mat
	var mat := ShaderMaterial.new()
	mat.shader = _hull_shader
	var sheer: PackedFloat32Array = PackedFloat32Array()
	var rail: PackedFloat32Array = PackedFloat32Array()
	sheer.resize(64)
	rail.resize(64)
	var st: Array = model.meta.get("stations", [])
	for i in range(64):
		var q: Array = st[mini(i, st.size() - 1)] if st.size() > 0 else [0.0, 0.8, 0.5, -0.2, -0.2, 0.25]
		sheer[i] = float(q[2])
		rail[i] = float(q[5]) if q.size() > 5 else float(q[2]) - 0.25
	mat.set_shader_parameter("u_sheer", sheer)
	mat.set_shader_parameter("u_rail", rail)
	var sx0 := float(st[0][0]) if st.size() > 1 else -2.85
	var sdx := (float(st[1][0]) - sx0) if st.size() > 1 else 0.1
	mat.set_shader_parameter("u_sx", Vector2(sx0, sdx))
	mat.set_shader_parameter("u_red", ModelData.COL_HULL)
	mat.set_shader_parameter("u_yel", ModelData.COL_STRIPE)
	mat.set_shader_parameter("u_bei", ModelData.COL_BEIGE)
	mat.set_shader_parameter("u_eyes", EYES)
	mat.set_shader_parameter("u_eye_radius", EYE_R)
	mat.set_shader_parameter("u_roughness", 0.5)
	var paint := BoatMaterials.haal("casco_rood") as ShaderMaterial
	mat.set_shader_parameter("u_huid", paint.get_shader_parameter("u_huid"))
	_hull_mat = mat
	return mat


## Het zichtbare 3D-model (data/lelievlet_3d.json, gemaakt door tools/build_vlet_3dm.py). Eenmalig ingelezen en
## gedeeld door alle boten. Zonder dat bestand valt de bouwer terug op de onderdelen uit lelievlet.json.
static var _tuig: Dictionary = {}
static var _jib_corners: Array[Vector3] = []
static var _fok_chain: ArrayMesh


static var _dolboord: Material
static var _hanenkam: Material
static var _vis_model: ModelData
static var _vis_tried := false
const EYES := ModelData.EYES
const EYE_R := ModelData.EYE_R

## Extra rotation of the centreboard about its bolt. The 3D model has the blade 27.5 deg below level; the
## handbook (p. 36) lowers it to 41 deg. Raised it lies in the case at -2.3 deg.
static func zwaard_hoek(stand: float) -> float:
	return deg_to_rad(lerpf(-2.3, 41.0, stand) - 27.5)



static func _shackle(eye: Vector3, direction: Vector3) -> ArrayMesh:
	# A transverse pin through the eye and a bow over the plate.
	var path := [eye + Vector3.BACK*0.021, eye + Vector3.FORWARD*0.021]
	var arch := []
	for i in 25:
		var angle := PI*i/24.0
		arch.append(eye + direction * (ModelData.SHACKLE * sin(angle)) + Vector3.BACK * (0.018 * cos(angle)))
	return SailArt.buizen([path,arch],0.0026)


static func _links(start: Vector3, end: Vector3) -> ArrayMesh:
	var distance := start.distance_to(end)
	var axis := start.direction_to(end)
	var side := axis.cross(Vector3.BACK if absf(axis.z) < 0.9 else Vector3.UP).normalized()
	var count := maxi(1, roundi(distance / 0.021))
	var step := distance / count
	var lines := []
	for i in count:
		var centre := start + axis * step * (i + 0.5)
		var across := side if i % 2 == 0 else axis.cross(side)
		var ring := []
		for j in 17:
			var a := TAU * j / 16.0
			ring.append(centre + axis * (0.5 * step + 0.002) * cos(a) + across * 0.0065 * sin(a))
		lines.append(ring)
	return SailArt.buizen(lines, 0.0019)



## Marling on boom and gaff through the eyelets of foot and head, and the lacing line round the mast
## through the luff eyelets (same eyelet spacing as SailArt draws them on the cloth).
func _build_lacing(parts: Dictionary, boom_node: Node3D, gaff_mi: MeshInstance3D, tg: Dictionary, throat_y: float, g_ang: float) -> void:
	var lo := float(tg.get("voorlijk_achter_mast", 0.10))
	var fdy := float(tg.get("onderlijk_boven_giek", 0.028))
	var hdy := float(tg.get("bovenlijk_onder_gaffel", 0.027))
	var bl := float(tg.get("giek_lengte_achter_mast", 2.77))
	var gl := float(tg.get("gaffel_lengte", 2.54))
	var mat := BoatMaterials.haal("marl")
	var oog := SailArt.TAPE_M * 0.5          # eyelets sit in the middle of the tape
	# boom (round, r 25 mm in the model): marline hitch through every eyelet of the foot
	var xs := []
	for f in SailArt.oog_t(bl - lo):
		xs.append(-lo - f * (bl - lo))
	var bm := MeshInstance3D.new()
	bm.name = "MarlGiek"
	bm.mesh = SailArt.buizen(SailArt.marlsteek(xs, fdy + oog, 0.025))
	bm.material_override = mat
	boom_node.add_child(bm)
	parts["marl_boom"] = bm
	# gaff (r 24 mm): gaff mesh frame has the axis along local y, the sail under it at local -x
	if gaff_mi != null:
		var y0 := lo / cos(g_ang) - hdy * tan(g_ang)
		var ys := []
		for f in SailArt.oog_t(gl):
			ys.append(y0 + f * gl)
		var lijn: Array = SailArt.marlsteek(ys, hdy + oog, 0.024)[0]
		var in_gaffel := []
		for p: Vector3 in lijn:
			in_gaffel.append(Vector3(-p.y, p.x, p.z))
		var gm := MeshInstance3D.new()
		gm.name = "MarlGaffel"
		gm.mesh = SailArt.buizen([in_gaffel])
		gm.material_override = mat
		gaff_mi.add_child(gm)
		parts["marl_gaff"] = gm
		parts["marl_origin"] = y0
	# mast: lacing from the tack up to the throat of the sail. Mast in the boom frame (from the model):
	# centre 18 mm behind mast-x and r 39 mm just above the gooseneck, 9 mm and r 35 mm under the hounds.
	var ty := throat_y + lo * tan(g_ang) - hdy / cos(g_ang)
	var ls := []
	for f in SailArt.oog_t(ty - fdy):
		ls.append(fdy + f * (ty - fdy))
	var mast := func(y: float) -> Vector2:
		var t := clampf((y - 0.017) / 2.83, 0.0, 1.0)
		return Vector2(lerpf(-0.018, -0.009, t), lerpf(0.0394, 0.0353, t))
	var rl := MeshInstance3D.new()
	rl.name = "Rijglijn"
	rl.mesh = SailArt.buizen(SailArt.rijglijn(ls, -lo - oog, mast))
	rl.material_override = mat
	boom_node.add_child(rl)
	parts["rijglijn"] = rl
	parts["rijg_top"] = ty
	parts["rijg_gegevens"] = {"ys": ls, "x": -lo - oog, "mast": mast}


## Rig measurements shared with the sail physics (data/vlet_physics.json "tuig").
static func tuig() -> Dictionary:
	if _tuig.is_empty():
		var f := FileAccess.open("res://data/vlet_physics.json", FileAccess.READ)
		if f != null:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_tuig = (d as Dictionary).get("tuig", {"_leeg": true})
				var hp: Array = d.get("zeilen", {}).get("fok", {}).get("hoekpunten_xz", [])
				_jib_corners = ModelData.jib_geometry(hp)
		if _tuig.is_empty():
			_tuig = {"_leeg": true}
	return _tuig


static func vis_model() -> ModelData:
	if not _vis_tried:
		_vis_tried = true
		if FileAccess.file_exists("res://data/lelievlet_3d.json"):
			var loaded_model := ModelData.new()
			if loaded_model.load_from_file("res://data/lelievlet_3d.json"):
				_vis_model = loaded_model
	return _vis_model


func _get_vhull_material() -> ShaderMaterial:
	if _vhull_mat != null:
		return _vhull_mat
	var mat: ShaderMaterial = _get_hull_material().duplicate()
	mat.set_shader_parameter("u_bands", false)
	var vm := _vm()
	if vm != null:
		mat.set_shader_parameter("u_anti", float(vm.meta.get("antifoulY", -0.062)))
	_vhull_mat = mat
	return mat


func _get_part_material(rough: float) -> StandardMaterial3D:
	var key := "%.2f" % rough
	if _part_mats.has(key):
		return _part_mats[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	# Strakke hoogglans (lak), geen matte plekken
	m.roughness = minf(rough, 0.12)
	m.metallic = 0.0
	m.clearcoat_enabled = true
	m.clearcoat = 1.0
	m.clearcoat_roughness = 0.04
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part_mats[key] = m
	return m


func _make_mesh_node(part_name: String, rough: float = 0.42, pivot: Vector3 = Vector3.ZERO, src: ModelData = null) -> MeshInstance3D:
	if src != null and src == _vm():
		return _make_vis_node(part_name, pivot, src)
	var mesh := (src if src != null else model).get_part_mesh(part_name, pivot)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	if part_name.begins_with("vhull"):
		mi.material_override = _get_vhull_material()
	elif part_name.begins_with("hull"):
		mi.material_override = _get_hull_material()
	else:
		mi.material_override = _get_part_material(rough)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


## Grain axis per palette index for each part of the new model (0 = x, 1 = y, 2 = z in the part's
## own frame): mast and gaff run along y, boom along x, thwarts athwartships (z), floorboards along x.
const VIS_NERF := {
	"vmast": {3: 1}, "vgaff": {3: 1}, "vboom": {3: 0}, "vrudder": {3: 0}, "vboard_sb": {3: 0}, "vboard_bb": {3: 0}, "vspriet": {3: 0},
	"vhull": {12: 2, 13: 0, 3: 0}, "vhull_lo": {12: 2, 13: 0, 3: 0}, "vfit": {3: 0, 11: 1}, "vriem": {3: 0},
}


## New 3D model: one surface per colour, each with its own shared material from res://materials/.
## colour of the steel on mast and boom for the boat being built (its bak); set by build_lelievlet
var _bak_kleur := ModelData.COL_SPARFIT
## andere verf voor deze boot (opts "romp_kleur" en "binnen_kleur"); doorzichtig = gewoon rood met beige
var _romp_kleur := Color.TRANSPARENT
var _binnen_kleur := Color.TRANSPARENT
const ROERKOP := 0.374                # m boven de oorsprong van het roer: daar begint het hoedje
var _onder_zwart := false             # opts "onder_zwart" (Bootjes van de zeilschool): romp zwart onder het berghout, zwaard en zwaardloper zwart, hendel in de bootkleur


## Materiaal voor paletkleur k van een boot in andere kleuren: romp, binnenkant en berghout; de rest blijft m.
func _andere_verf(k: int, m: Material) -> Material:
	if k == 0:
		var lak := BoatMaterials.in_kleur("casco_rood", _romp_kleur) as ShaderMaterial
		lak.set_shader_parameter("u_anti", (m as ShaderMaterial).get_shader_parameter("u_anti"))
		lak.set_shader_parameter("u_onder_zwart", _onder_zwart)
		return lak
	return BoatMaterials.in_kleur("casco_binnen", _binnen_kleur) if k in [1, 2] else m


func _make_vis_node(part_name: String, pivot: Vector3, src: ModelData) -> MeshInstance3D:
	var sf := src.get_part_surfaces(part_name, pivot, VIS_NERF.get(part_name, {}))
	if sf.is_empty():
		return null
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = sf["mesh"]
	var keys: Array = sf["keys"]
	for i in range(keys.size()):
		var k: int = keys[i]
		var m := BoatMaterials.voor_palet(k)
		if k == 14:
			m = BoatMaterials.in_kleur("beslag_rondhout", _bak_kleur)
		var roer := part_name == "vrudder" and k in [0, 9]
		if roer:
			# The model colours the blade red or black per triangle, which gives a slanted edge. Paint both with
			# the hull lacquer instead: its shader draws the antifouling line at the height of the one on the hull.
			m = BoatMaterials.in_kleur("casco_rood", _romp_kleur if _romp_kleur.a > 0.0 else ModelData.COL_HULL,
				pivot.y + ROERKOP if _onder_zwart else float(src.meta.get("antifoulY", 0.019)), pivot.y)
		elif k == 0:
			m = _romp_verf(m)
		if _onder_zwart and part_name == "vboard":
			m = BoatMaterials.haal("antifouling")
		elif _romp_kleur.a > 0.0 and not roer:
			m = _andere_verf(k, m)
		mi.set_surface_override_material(i, m if m != null else _get_part_material(0.1))
	# Each removable part owns a mesh and independent material. Reuse
	# across the fleet without sharing beige paint with the interior.
	var trim: Dictionary = sf["trim"].duplicate()
	if part_name == "vhull_lo":
		# The simplified hull omits the bow plate. Reuse the actual
		# plate and pin so the forestay still terminates on the hull.
		var fittings: Dictionary = src.get_part_surfaces("vfit",pivot,VIS_NERF["vfit"]).get("trim",{})
		for key in ["Hanenkam","HarpSluiting"]:
			if fittings.has(key):
				trim[key] = fittings[key]
	for key in trim:
		var item := MeshInstance3D.new()
		item.name = key
		item.mesh = trim[key]
		match key:
			"Berghout":
				item.material_override = BoatMaterials.haal("berghout_geel")
			"Dolboord":
				if _dolboord == null:
					_dolboord = BoatMaterials.haal("casco_binnen").duplicate()
					_dolboord.resource_name = "Dolboord"
				item.material_override = _dolboord
			"Hanenkam":
				if _hanenkam == null:
					_hanenkam = BoatMaterials.haal("casco_binnen").duplicate()
					_hanenkam.resource_name = "Hanenkam"
				item.material_override = _hanenkam
			"HarpSluiting", "Zwaardhendel":
				item.material_override = BoatMaterials.haal("beslag")
			"ZwaardloperOnder", "ZwaardloperBoven":
				item.material_override = BoatMaterials.haal("casco_binnen")
			"Zwaardplaatje":
				item.set_surface_override_material(0, BoatMaterials.in_kleur("beslag_rondhout", _bak_kleur))
		if _romp_kleur.a > 0.0 and not key in ["HarpSluiting", "Zwaardhendel", "Zwaardplaatje"]:
			item.material_override = BoatMaterials.in_kleur("casco_binnen", _binnen_kleur)
		if _onder_zwart and str(key).begins_with("Zwaardloper"):
			item.material_override = BoatMaterials.haal("antifouling")
		elif _onder_zwart and key == "Zwaardhendel":      # als het plaatje: in de kleur van de boot, en die wisselt mee (restyle)
			item.material_override = null
			item.set_surface_override_material(0, BoatMaterials.in_kleur("beslag_rondhout", _bak_kleur))
		mi.add_child(item)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return mi


static func _draw_thick_line(img: Image, p0: Vector2, p1: Vector2, col: Color, radius: float) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var d := p0.distance_to(p1)
	var steps := maxi(1, int(ceilf(d * 1.5)))
	var r_i := int(ceilf(radius))
	var r2 := radius * radius
	for s_i in range(steps + 1):
		var p := p0.lerp(p1, float(s_i) / float(steps))
		var cx := int(roundf(p.x))
		var cy := int(roundf(p.y))
		for dy in range(-r_i, r_i + 1):
			var py := cy + dy
			if py < 0 or py >= h:
				continue
			for dx in range(-r_i, r_i + 1):
				var px := cx + dx
				if px < 0 or px >= w:
					continue
				if float(dx * dx + dy * dy) <= r2:
					var cur := img.get_pixel(px, py)
					img.set_pixel(px, py, cur.lerp(col, col.a))


static func _draw_filled_poly(img: Image, pts: PackedVector2Array, col: Color) -> void:
	var n := pts.size()
	if n < 3:
		return
	var w := img.get_width()
	var h := img.get_height()
	var y_min := h
	var y_max := 0
	for p in pts:
		y_min = mini(y_min, int(floorf(p.y)))
		y_max = maxi(y_max, int(ceilf(p.y)))
	y_min = clampi(y_min, 0, h - 1)
	y_max = clampi(y_max, 0, h - 1)
	for y in range(y_min, y_max + 1):
		var yf := float(y) + 0.5
		var xs: Array[float] = []
		for i in range(n):
			var a := pts[i]
			var b := pts[(i + 1) % n]
			if (a.y <= yf and b.y > yf) or (b.y <= yf and a.y > yf):
				xs.append(a.x + (yf - a.y) / (b.y - a.y) * (b.x - a.x))
		xs.sort()
		var k := 0
		while k + 1 < xs.size():
			var x0 := clampi(int(ceilf(xs[k])), 0, w - 1)
			var x1 := clampi(int(floorf(xs[k + 1])), 0, w - 1)
			for x in range(x0, x1 + 1):
				var cur := img.get_pixel(x, y)
				img.set_pixel(x, y, cur.lerp(col, col.a))
			k += 2


static func _draw_fleur_de_lis(img: Image, cx: float, cy: float, sc: float, col: Color) -> void:
	# Clean scouting heraldic fleur-de-lis silhouette
	var center_petal := PackedVector2Array()
	for i in range(21):
		var t := float(i) / 20.0
		var y := lerpf(-6.0, 62.0, t)
		var half_w := sin(t * PI) * 16.0 * (1.0 - 0.35 * t) + 5.0 * (1.0 - t)
		center_petal.append(Vector2(cx + half_w * sc, cy - y * sc))
	for i in range(20, -1, -1):
		var t := float(i) / 20.0
		var y := lerpf(-6.0, 62.0, t)
		var half_w := sin(t * PI) * 16.0 * (1.0 - 0.35 * t) + 5.0 * (1.0 - t)
		center_petal.append(Vector2(cx - half_w * sc, cy - y * sc))
	_draw_filled_poly(img, center_petal, col)

	# Side petals & lower tails
	for s in [-1.0, 1.0]:
		var side_p := PackedVector2Array([
			Vector2(cx + 7.0 * s * sc, cy - 2.0 * sc),
			Vector2(cx + 22.0 * s * sc, cy - 16.0 * sc),
			Vector2(cx + 40.0 * s * sc, cy - 16.0 * sc),
			Vector2(cx + 44.0 * s * sc, cy - 2.0 * sc),
			Vector2(cx + 38.0 * s * sc, cy + 10.0 * sc),
			Vector2(cx + 27.0 * s * sc, cy + 6.0 * sc),
			Vector2(cx + 33.0 * s * sc, cy - 5.0 * sc),
			Vector2(cx + 24.0 * s * sc, cy - 8.0 * sc),
			Vector2(cx + 8.0 * s * sc, cy + 5.0 * sc),
		])
		_draw_filled_poly(img, side_p, col)
		var tail := PackedVector2Array([
			Vector2(cx + 4.0 * s * sc, cy + 14.0 * sc),
			Vector2(cx + 15.0 * s * sc, cy + 28.0 * sc),
			Vector2(cx + 16.0 * s * sc, cy + 44.0 * sc),
			Vector2(cx + 7.0 * s * sc, cy + 34.0 * sc),
			Vector2(cx + 2.0 * s * sc, cy + 24.0 * sc),
		])
		_draw_filled_poly(img, tail, col)

	# Tie bar
	var bar := PackedVector2Array([
		Vector2(cx - 22.0 * sc, cy + 6.0 * sc),
		Vector2(cx + 22.0 * sc, cy + 6.0 * sc),
		Vector2(cx + 22.0 * sc, cy + 14.0 * sc),
		Vector2(cx - 22.0 * sc, cy + 14.0 * sc),
	])
	_draw_filled_poly(img, bar, col)


## Zeilnummer (elk aantal cijfers) in dikke strepen, zodat het aan beide kanten van het zeil goed leest.
const _SEG := {"0": "abcdef", "1": "bc", "2": "abged", "3": "abgcd", "4": "fgbc", "5": "afgcd",
	"6": "afgedc", "7": "abc", "8": "abcdefg", "9": "abcdfg"}

static func _draw_sail_number(img: Image, cx: float, cy: float, h_px: float, mirror_x: bool, col: Color, tekst: String) -> void:
	var w_d := h_px * 0.55
	var gap := h_px * 0.18
	var stroke := h_px * 0.15
	var sgn := -1.0 if mirror_x else 1.0
	var n := tekst.length()
	var breed := n * w_d + (n - 1) * gap
	var top := -h_px * 0.5
	var bot := h_px * 0.5
	for i in n:
		var segs: String = _SEG.get(tekst[i], "")
		var xc := -breed * 0.5 + w_d * 0.5 + i * (w_d + gap)
		var l := xc - w_d * 0.45
		var r := xc + w_d * 0.45
		var lijnen := {"a": [l, top, r, top], "b": [r, top, r, 0.0], "c": [r, 0.0, r, bot], "d": [l, bot, r, bot],
			"e": [l, 0.0, l, bot], "f": [l, top, l, 0.0], "g": [l, 0.0, r, 0.0]}
		for sg in segs:
			var q: Array = lijnen[sg]
			_draw_thick_line(img, Vector2(cx + float(q[0]) * sgn, cy + float(q[1])), Vector2(cx + float(q[2]) * sgn, cy + float(q[3])), col, stroke * 0.5)


static func _sail_uv_frame(corners: Array) -> Dictionary:
	var x0 := INF
	var x1 := -INF
	var y0 := INF
	var y1 := -INF
	for p in corners:
		x0 = minf(x0, float(p[0]))
		x1 = maxf(x1, float(p[0]))
		y0 = minf(y0, float(p[1]))
		y1 = maxf(y1, float(p[1]))
	return {"x0": x0, "y0": y0, "s": maxf(x1 - x0, y1 - y0) * 1.02}


static func _to_uv(frame: Dictionary, p: Array) -> Array:
	return [(float(p[0]) - float(frame["x0"])) / float(frame["s"]), (float(p[1]) - float(frame["y0"])) / float(frame["s"])]


## Per sail a copy of the shared Dacron material (res://materials/zeil.tres) with its own artwork.
func _make_sail_mat(tex: Array, _front_side: bool) -> ShaderMaterial:
	var m: ShaderMaterial = BoatMaterials.haal("zeil").duplicate()
	m.set_shader_parameter("u_albedo", tex[0])
	m.set_shader_parameter("u_dikte", tex[1])
	return m


func _create_sail_node(corners: Array, tex_front: Array, tex_back: Array, is_triangle: bool) -> Dictionary:
	var n_verts := (SAIL_NU + 1) * (SAIL_NV + 1)
	var uvs := PackedVector2Array()
	uvs.resize(n_verts)
	var uvs_back := PackedVector2Array()
	uvs_back.resize(n_verts)

	var frame := _sail_uv_frame(corners) if corners.size() >= 3 else {}
	for j in range(SAIL_NV + 1):
		for i in range(SAIL_NU + 1):
			var u := float(i) / float(SAIL_NU)
			var v := float(j) / float(SAIL_NV)
			var k := j * (SAIL_NU + 1) + i
			var uv_x := u
			var uv_y := 1.0 - v
			if corners.size() == 4 and not is_triangle:
				var x := lerpf(lerpf(float(corners[0][0]), float(corners[1][0]), u), lerpf(float(corners[3][0]), float(corners[2][0]), u), v)
				var y := lerpf(lerpf(float(corners[0][1]), float(corners[1][1]), u), lerpf(float(corners[3][1]), float(corners[2][1]), u), v)
				uv_x = (x - float(frame["x0"])) / float(frame["s"])
				uv_y = 1.0 - (y - float(frame["y0"])) / float(frame["s"])
			elif corners.size() == 3 and is_triangle:
				# jib: planar UVs in its own plane (tack, clew, head), same mapping as the cloth grid
				var pj: Vector2 = SailArt._v(corners[0]).lerp(SailArt._v(corners[1]), u).lerp(SailArt._v(corners[2]), v)
				uv_x = (pj.x - float(frame["x0"])) / float(frame["s"])
				uv_y = 1.0 - (pj.y - float(frame["y0"])) / float(frame["s"])
			uvs[k] = Vector2(uv_x, uv_y)
			uvs_back[k] = Vector2(1.0 - uv_x, uv_y)

	var idx_front := PackedInt32Array()
	var idx_back := PackedInt32Array()
	for j in range(SAIL_NV):
		for i in range(SAIL_NU):
			var a := j * (SAIL_NU + 1) + i
			var b := a + SAIL_NU + 1
			# Front (CW in Godot = port face)
			idx_front.append_array([a, b, a + 1, a + 1, b, b + 1])
			# Back (opposite winding = starboard face)
			idx_back.append_array([a, a + 1, b, a + 1, b + 1, b])

	var root := Node3D.new()
	var front_mi := MeshInstance3D.new()
	var back_mi := MeshInstance3D.new()
	front_mi.mesh = ArrayMesh.new()
	back_mi.mesh = ArrayMesh.new()
	front_mi.material_override = _make_sail_mat(tex_front, true)
	back_mi.material_override = _make_sail_mat(tex_back, false)
	# The two faces lie on top of each other: if they cast the shadow themselves, the sail shades
	# itself and the sun can't shine through it (BACKLIGHT is shadowed too). So a shadow-only copy of
	# the same mesh, a few cm away from the sun (_zeil_schaduw), casts the shadow on deck and water.
	front_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(front_mi)
	root.add_child(back_mi)
	var sch := MeshInstance3D.new()
	sch.name = "ZeilSchaduw"
	sch.mesh = front_mi.mesh
	var sch_mat := StandardMaterial3D.new()
	sch_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	sch.material_override = sch_mat
	sch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	root.add_child(sch)

	return {
		"node": root,
		"front": front_mi,
		"back": back_mi,
		"schaduw": sch,
		"uvs_front": uvs,
		"uvs_back": uvs_back,
		"idx_front": idx_front,
		"idx_back": idx_back,
		"corners": corners,
		"triangle": is_triangle,
	}


static func _update_sail_buffers(sail_data: Dictionary, verts: PackedVector3Array, cols: PackedColorArray = PackedColorArray()) -> void:
	var n := verts.size()
	var norms_f := PackedVector3Array()
	var norms_b := PackedVector3Array()
	norms_f.resize(n)
	norms_b.resize(n)
	for i in range(n):
		norms_f[i] = Vector3.ZERO
	var idx_f: PackedInt32Array = sail_data["idx_front"]
	var t_cnt := idx_f.size() / 3
	for t in range(t_cnt):
		var i0 := idx_f[t * 3]
		var i1 := idx_f[t * 3 + 1]
		var i2 := idx_f[t * 3 + 2]
		var fn := (verts[i2] - verts[i0]).cross(verts[i1] - verts[i0])
		norms_f[i0] += fn
		norms_f[i1] += fn
		norms_f[i2] += fn
	for i in range(n):
		var nv := norms_f[i]
		var nn := nv.normalized() if nv.length_squared() > 1e-10 else Vector3(0.0, 0.0, 1.0)
		norms_f[i] = nn
		norms_b[i] = -nn

	var has_col := cols.size() == n
	var front_mesh: ArrayMesh = sail_data["front"].mesh
	front_mesh.clear_surfaces()
	var af := []
	af.resize(Mesh.ARRAY_MAX)
	af[Mesh.ARRAY_VERTEX] = verts
	af[Mesh.ARRAY_NORMAL] = norms_f
	af[Mesh.ARRAY_TEX_UV] = sail_data["uvs_front"]
	if has_col:
		af[Mesh.ARRAY_COLOR] = cols
	af[Mesh.ARRAY_INDEX] = idx_f
	front_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, af)

	var back_mesh: ArrayMesh = sail_data["back"].mesh
	back_mesh.clear_surfaces()
	var ab := []
	ab.resize(Mesh.ARRAY_MAX)
	ab[Mesh.ARRAY_VERTEX] = verts
	ab[Mesh.ARRAY_NORMAL] = norms_b
	ab[Mesh.ARRAY_TEX_UV] = sail_data["uvs_back"]
	if has_col:
		ab[Mesh.ARRAY_COLOR] = cols
	ab[Mesh.ARRAY_INDEX] = sail_data["idx_back"]
	back_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ab)


static func shape_sail(sail_data: Dictionary, side_sign: float, camber: float, flap_amt: float, t: float) -> void:
	var corners: Array = sail_data["corners"]
	var a_c: Array = corners[0]
	var b_c: Array = corners[1]
	var c_c: Array = corners[2]
	var d_c: Array = corners[3]
	var is_tri: bool = bool(sail_data["triangle"])
	var verts := PackedVector3Array()
	verts.resize((SAIL_NU + 1) * (SAIL_NV + 1))
	for j in range(SAIL_NV + 1):
		var v := float(j) / float(SAIL_NV)
		for i in range(SAIL_NU + 1):
			var u := float(i) / float(SAIL_NU)
			var k := j * (SAIL_NU + 1) + i
			var bx := lerpf(float(a_c[0]), float(b_c[0]), u)
			var by := lerpf(float(a_c[1]), float(b_c[1]), u)
			var tx := float(c_c[0]) if is_tri else lerpf(float(d_c[0]), float(c_c[0]), u)
			var ty := float(c_c[1]) if is_tri else lerpf(float(d_c[1]), float(c_c[1]), u)
			var x := lerpf(bx, tx, v)
			var y := lerpf(by, ty, v)
			var prof := sin(PI * pow(u, 0.8)) * (0.35 + 0.65 * sin(PI * minf(1.0, v * 0.85 + 0.15)))
			var z := side_sign * camber * prof
			if flap_amt > 0.0:
				z += flap_amt * 0.16 * sin(t * 15.0 + u * 9.0 - v * 4.0) * u * (1.0 - v * 0.5)
			if not is_tri and (j == 0 or j == SAIL_NV or i == 0):
				z = 0.0
			verts[k] = Vector3(x, y, z)
	_update_sail_buffers(sail_data, verts)


static func shape_jib(sail_data: Dictionary, angle: float, side_sign: float, camber: float, flap_amt: float, t: float) -> void:
	var jb: Dictionary = sail_data["jib"]
	var t_pt: Vector3 = jb["T"]
	var h_pt: Vector3 = jb["H"]
	var c0: Vector3 = jb["C0"]
	var ja := (h_pt - t_pt).normalized()
	var jv := c0 - t_pt
	var cs := cos(angle)
	var sn := sin(angle)
	var jc := jv * cs + ja.cross(jv) * sn + ja * (ja.dot(jv) * (1.0 - cs)) + t_pt
	var jn := (jc - t_pt).cross(h_pt - t_pt).normalized()
	var sg := side_sign * (-1.0 if jn.z < 0.0 else 1.0)
	var verts := PackedVector3Array()
	verts.resize((SAIL_NU + 1) * (SAIL_NV + 1))
	for j in range(SAIL_NV + 1):
		var v := float(j) / float(SAIL_NV)
		var vv := minf(v, ModelData.JIB_TOP)
		for i in range(SAIL_NU + 1):
			var u := float(i) / float(SAIL_NU)
			var k := j * (SAIL_NU + 1) + i
			var prof := sin(PI * pow(u, 0.8)) * (1.0 - v * 0.85)
			var off := sg * camber * prof
			if flap_amt > 0.0:
				off += flap_amt * 0.14 * sin(t * 16.0 + u * 9.0 - v * 4.0) * u
			var b_pt := t_pt.lerp(jc, u)
			verts[k] = b_pt.lerp(h_pt, vv) + jn * off
	_update_sail_buffers(sail_data, verts)


## end of the tiller (grip), in the rudder pivot's local space: the point furthest forward of the upper part of the
## rudder mesh. Only the upper part: the blade under water reaches almost as far forward as the tiller.
func _tiller_tip(rm: MeshInstance3D) -> Vector3:
	if rm == null or rm.mesh == null:
		return Vector3(1.1, 0.3, 0.0)
	var box := rm.mesh.get_aabb()
	var grens := box.position.y + box.size.y * 0.72
	var best := Vector3(-1e9, 0, 0)
	for k in rm.mesh.get_surface_count():
		var verts: PackedVector3Array = rm.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]
		for v in verts:
			if v.y > grens and v.x > best.x:
				best = v
	return rm.transform * Vector3(best.x - 0.06, best.y, 0.0)


## helmsman's aft hand on the tiller (follows the rudder)
func _hold_tiller(parts: Dictionary, sl: Sailor, side: float) -> void:
	if not parts.has("tiller_tip") or not sl.is_inside_tree():
		return
	var rud: Node3D = parts["rud"]
	sl.reach(0 if side >= 0.0 else 1, rud.to_global(parts["tiller_tip"]))


func _build_wind_vane() -> Dictionary:
	var wire := StandardMaterial3D.new()
	wire.albedo_color = Color.html("#b8bcc0")
	wire.metallic = 0.8
	wire.roughness = 0.35
	var red := StandardMaterial3D.new()
	red.albedo_color = Color(0.95, 0.18, 0.1)
	red.roughness = 0.6
	red.cull_mode = BaseMaterial3D.CULL_DISABLED

	var root := Node3D.new()
	var leg := MeshInstance3D.new()
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.004
	leg_m.bottom_radius = 0.004
	leg_m.height = 0.62
	leg.mesh = leg_m
	leg.material_override = wire
	leg.position = Vector3(0.0, 0.06, 0.0)
	root.add_child(leg)

	var vane := Node3D.new()
	vane.position = Vector3(0.0, 0.37, 0.0)
	root.add_child(vane)

	# Vaste pen met rood dopje. Alleen de twee ogen, draad en vlag draaien.
	var cap := MeshInstance3D.new()
	var rubber := CapsuleMesh.new()
	rubber.radius = 0.006
	rubber.height = 0.032
	rubber.radial_segments = 12
	rubber.rings = 4
	cap.mesh = rubber
	cap.material_override = red
	cap.position.y = 0.385
	root.add_child(cap)

	# Eén mesh voor het gebogen rvs-draad en beide lagerogen.
	# De open neus ligt aan -X, het rode doek loopt met de wind mee naar +X.
	var frame := SurfaceTool.new()
	var path := PackedVector2Array([
		Vector2(0.253, 0), Vector2(-0.248, 0),
		Vector2(-0.251, -0.001), Vector2(-0.253, -0.004),
		Vector2(-0.253, -0.008), Vector2(-0.251, -0.011),
		Vector2(-0.248, -0.012), Vector2(-0.175, -0.026),
		Vector2(-0.014, -0.136), Vector2(0.014, -0.136),
		Vector2(0.017, -0.133), Vector2(0.017, 0)
	])
	var tube := CylinderMesh.new()
	tube.radial_segments = 8
	tube.rings = 0
	tube.top_radius = 0.0016
	tube.bottom_radius = 0.0016
	tube.cap_top = false
	tube.cap_bottom = false
	for i in range(1, path.size()):
		var d := path[i] - path[i - 1]
		var mid := (path[i] + path[i - 1]) * 0.5
		tube.height = d.length() + 0.0007
		var axis := Basis(Vector3.BACK, d.angle() - PI * 0.5)
		frame.append_from(tube, 0, Transform3D(axis, Vector3(mid.x, mid.y, 0)))
	var eye := TorusMesh.new()
	eye.inner_radius = 0.0042
	eye.outer_radius = 0.008
	eye.rings = 16
	eye.ring_segments = 8
	for y in [0.0, -0.136]:
		frame.append_from(eye, 0, Transform3D(Basis.IDENTITY, Vector3(0, y, 0)))
	var metal := MeshInstance3D.new()
	metal.mesh = frame.commit()
	metal.material_override = wire
	vane.add_child(metal)

	var flag := MeshInstance3D.new()
	var cloth := QuadMesh.new()
	cloth.size = Vector2(0.236, 0.126)
	flag.mesh = cloth
	flag.material_override = red
	flag.position = Vector3(0.135, -0.063, 0.0)
	vane.add_child(flag)
	return {"root": root, "vane": vane, "flag": flag}


## De wind projecteert op het vlak haaks op de vaste mastpen.
static func _aim_vane(data: Dictionary, flow: Vector3, mast_local: bool) -> void:
	var pivot: Node3D = data["vane"]
	var air := flow
	if not mast_local:
		# AI en netwerk leveren horizontale koerscomponenten.
		var boat: Node3D = data["root"].get_parent()
		var axes := boat.basis.orthonormalized()
		var forward := Vector3(axes.x.x, 0.0, axes.x.z).normalized()
		air = axes.transposed() * (forward * flow.x + forward.cross(Vector3.UP) * flow.z)
	if air.x * air.x + air.z * air.z > 0.0001:
		pivot.rotation.y = atan2(-air.z, air.x)


func _build_rigging_lines(lines: Array) -> MeshInstance3D:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES)
	for seg in lines:
		im.surface_add_vertex(seg[0])
		im.surface_add_vertex(seg[1])
	im.surface_end()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.22, 0.22, 0.22, 0.8)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Every lelievlet is in this group; WaterSystem keeps the lake out of all of them.
const GROEP := &"lelievletten"


func build_lelievlet(opts: Dictionary = {}) -> Dictionary:
	var with_logo: bool = bool(opts.get("logo", true))
	var with_crew: bool = bool(opts.get("crew", true))
	var low_detail: bool = bool(opts.get("low_detail", false))
	var white_sails: bool = bool(opts.get("white", false))
	var show_sails: bool = bool(opts.get("sails", true))
	# steel on mast and boom in the colour of the bak that owns the boat (boats are told apart by it)
	_bak_kleur = Color.html(str(opts.get("bak_kleur", ModelData.COL_SPARFIT.to_html(false))))
	_romp_kleur = opts.get("romp_kleur", Color.TRANSPARENT)
	_binnen_kleur = opts.get("binnen_kleur", Color.TRANSPARENT)
	_onder_zwart = bool(opts.get("onder_zwart", false))

	var group := Node3D.new()
	group.add_to_group(GROEP)
	if model.meta.has("soort"):
		group.set_meta("soort", model.meta["soort"])
	var parts: Dictionary = {"crew": []}
	var mm: Dictionary = model.meta

	var mast_x := float(mm.get("mastX", 0.895))
	var mast_top := float(mm.get("mastFoot", -0.17)) + float(mm.get("mastLen", 5.388))
	var tg := _tg()
	var boom_y := float(tg.get("giek_y", 1.027))
	var stem_arr: Array = mm.get("stem", [2.855, 0.754, 0.0])
	var stem := Vector3(float(stem_arr[0]), float(stem_arr[1]), float(stem_arr[2]))

	# Het nieuwe 3D-model (romp met beslag, katrollen en lijnen) als het er is; anders de oude onderdelen.
	var vm := _vm()
	if vm != null:
		mast_top = float(vm.meta.get("mastTop", mast_top))

	# Hull + Mast
	var hull_mi := _make_mesh_node(("vhull_lo" if low_detail else "vhull") if vm != null else ("hull_lo" if low_detail else "hull"), 0.42, Vector3.ZERO, vm)
	if hull_mi != null:
		group.add_child(hull_mi)
	if vm != null and not low_detail:
		var fit_mi := _make_mesh_node("vfit", 0.4, Vector3.ZERO, vm)
		if fit_mi != null:
			group.add_child(fit_mi)
		_bouw_wrikriem(group, vm, parts)
	var mast_mi := _make_mesh_node("vmast" if vm != null else "mast", 0.4, Vector3.ZERO, vm)
	var mast_delen: Array[Node3D] = []      # wat meegaat als de mast plat gaat (RouteGids)
	if mast_mi != null:
		group.add_child(mast_mi)
		mast_delen.append(mast_mi)

	# Thwarts (doften) — deep varnished mahogany
	var brown_m := StandardMaterial3D.new()
	brown_m.albedo_color = ModelData.COL_BROWN
	brown_m.roughness = 0.34
	brown_m.clearcoat_enabled = true
	brown_m.clearcoat = 0.55
	brown_m.clearcoat_roughness = 0.20
	for tx: float in ([] if vm != null else [-0.575, 0.375]):
		var t_n: float = (tx - model.xs) / model.hl
		var w := 2.0 * (model.hull_hb(t_n) - 0.075)
		var d_mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.26, 0.035, w)
		d_mi.mesh = bm
		d_mi.material_override = brown_m
		d_mi.position = Vector3(tx, 0.392, 0.0)
		group.add_child(d_mi)

	# Oars (high detail)
	if not low_detail and vm == null:
		for oar_spec in [["oar", -0.8, 0.44, 0.5, 0.0], ["oar", -0.8, 0.44, -0.5, 0.0], ["soar", 1.3, 0.5, -0.27, 0.075]]:
			var o_mi := _make_mesh_node(str(oar_spec[0]), 0.45)
			if o_mi != null:
				o_mi.position = Vector3(float(oar_spec[1]), float(oar_spec[2]), float(oar_spec[3]))
				o_mi.rotation.z = float(oar_spec[4])
				group.add_child(o_mi)

	# Windvane
	var vane := _build_wind_vane()
	vane["root"].position = Vector3(mast_x, mast_top - 0.02, 0.0)
	group.add_child(vane["root"])
	mast_delen.append(vane["root"])
	parts["mast_delen"] = mast_delen
	parts["vane"] = vane

	# Rigging
	var hounds := mast_top - 0.12
	var t_s := (mast_x - 0.15 - model.xs) / model.hl
	var rig_lines := [
		[Vector3(mast_x, hounds, 0.0), stem],
		[Vector3(mast_x, hounds, 0.0), Vector3(mast_x - 0.15, model.hull_ys(t_s), model.hull_hb(t_s) - 0.02)],
		[Vector3(mast_x, hounds, 0.0), Vector3(mast_x - 0.15, model.hull_ys(t_s), -(model.hull_hb(t_s) - 0.02))],
	]
	if vm == null:
		var verstaging := _build_rigging_lines(rig_lines)
		group.add_child(verstaging)
		parts["verstaging"] = verstaging

	# Boom + Gaff + Mainsail
	var boom_node := Node3D.new()
	boom_node.position = Vector3(mast_x, boom_y, 0.0)
	group.add_child(boom_node)
	var bm_mi := _make_mesh_node("vboom" if vm != null else "boom", 0.4, Vector3.ZERO, vm)
	if bm_mi != null:
		boom_node.add_child(bm_mi)

	var throat_y := float(tg.get("gaffel_y", 3.597)) - boom_y
	var g_ang := deg_to_rad(float(tg.get("gaffel_hoek_gr", 47.7)))
	var lo := float(tg.get("voorlijk_achter_mast", 0.10))
	var fdy := float(tg.get("onderlijk_boven_giek", 0.028))
	var ty := throat_y + lo * tan(g_ang) - float(tg.get("bovenlijk_onder_gaffel", 0.027)) / cos(g_ang)
	var gl := float(tg.get("gaffel_lengte", 2.54))
	var tack := [-lo, fdy]
	var clew := [-float(tg.get("giek_lengte_achter_mast", 2.77)), fdy]
	var throat := [-lo, ty]
	var peak := [-lo - cos(g_ang) * gl, ty + sin(g_ang) * gl]
	# Gaff (rotates with physical gaff_twist_rad for FSI mainsail)
	var gaff_piv := Node3D.new()
	gaff_piv.position = Vector3(0.0, throat_y, 0.0)
	boom_node.add_child(gaff_piv)
	var gaff_mi := _make_mesh_node("vgaff" if vm != null else "gaff", 0.4, Vector3.ZERO, vm)
	if gaff_mi != null:
		gaff_mi.rotation.z = PI * 0.5 - g_ang
		gaff_mi.visible = show_sails
		gaff_piv.add_child(gaff_mi)
	parts["gaff_piv"] = gaff_piv
	parts["gaff_mi"] = gaff_mi
	parts["gaff_base_ang"] = g_ang
	parts["gaff_throat_y"] = throat_y

	var sail_hex := str(opts.get("sail_col", "#eae0cc" if white_sails else "#7d1f24"))
	var mc := [tack, clew, peak, throat]
	var uv_f := _sail_uv_frame(mc)

	var sail_k := Color.html(sail_hex)
	# Opgerolde grootzeil-bundel op de giek (zichtbaar tijdens/na oprollen)
	var roll_len := maxf(1.8, absf(float(clew[0])) - absf(float(tack[0])))
	var roll_pivot := Node3D.new()
	roll_pivot.name = "MainSailRollPivot"
	roll_pivot.position = Vector3(float(clew[0]), 0.085, 0.0)
	roll_pivot.visible = false
	boom_node.add_child(roll_pivot)
	var roll_mat := StandardMaterial3D.new()
	roll_mat.albedo_color = sail_k
	roll_mat.roughness = 0.85
	var roll_cyl := CylinderMesh.new()
	roll_cyl.top_radius = 0.072
	roll_cyl.bottom_radius = 0.086
	roll_cyl.height = roll_len
	roll_cyl.radial_segments = 14
	var roll_mi := MeshInstance3D.new()
	roll_mi.mesh = roll_cyl
	roll_mi.material_override = roll_mat
	roll_mi.rotation.z = -PI * 0.5
	roll_mi.position = Vector3(roll_len * 0.5, 0.0, 0.0)
	roll_pivot.add_child(roll_mi)
	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.92, 0.89, 0.80)
	band_mat.roughness = 0.9
	var band_nodes: Array[MeshInstance3D] = []
	for bf in [0.28, 0.72]:
		var bc := CylinderMesh.new()
		bc.top_radius = 0.088
		bc.bottom_radius = 0.088
		bc.height = 0.045
		bc.radial_segments = 14
		var bmi := MeshInstance3D.new()
		bmi.mesh = bc
		bmi.material_override = band_mat
		bmi.rotation.z = -PI * 0.5
		bmi.position = Vector3(roll_len * bf, 0.0, 0.0)
		bmi.visible = false
		roll_pivot.add_child(bmi)
		band_nodes.append(bmi)
	parts["main_roll_node"] = roll_pivot
	parts["main_roll_bands"] = band_nodes
	parts["main_roll_len"] = roll_len
	parts["main_roll_clew_x"] = float(clew[0])
	parts["mast_x"] = mast_x
	parts["boom_y"] = boom_y
	# front mesh = port face (UVs as is), back mesh = starboard face (UVs mirrored)
	var nummer := str(opts.get("nummer", "95"))
	var port_t := _zeil_tekening(mc, uv_f, sail_k, with_logo and not white_sails, false, nummer)
	var stbd_t := _zeil_tekening(mc, uv_f, sail_k, with_logo and not white_sails, true, nummer)
	var main_sail := _create_sail_node(mc, port_t, stbd_t, false)
	parts["stijl"] = {"bak": _bak_kleur, "mc": mc, "uv_f": uv_f, "sail_k": sail_k, "logo": with_logo and not white_sails, "nummer": nummer,
		"romp": _romp_kleur}
	if bool(opts.get("fsi", false)):
		# FSI sails live directly in boat-local coordinates so cloth nodes map 1-to-1!
		group.add_child(main_sail["node"])

		# 1. 3D pressure vector arrows + CG/CB stability lever overlay (toggleable with P key / Drukkaart)
		var arrow_im := ImmediateMesh.new()
		var arrow_mat := StandardMaterial3D.new()
		arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		arrow_mat.vertex_color_use_as_albedo = true
		arrow_mat.no_depth_test = false
		var arrow_mi := MeshInstance3D.new()
		arrow_mi.name = "PressureArrows"
		arrow_mi.mesh = arrow_im
		arrow_mi.material_override = arrow_mat
		arrow_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arrow_mi.visible = false
		group.add_child(arrow_mi)
		parts["pressure_arrows_mi"] = arrow_mi
		parts["pressure_arrows_im"] = arrow_im

		# 2. 3D Animated Dual-Side Telltales ("wolletjes": port=red, stbd=green) — always live on sails!
		var tt_im := ImmediateMesh.new()
		var tt_mat := StandardMaterial3D.new()
		tt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tt_mat.vertex_color_use_as_albedo = true
		var tt_mi := MeshInstance3D.new()
		tt_mi.name = "SailTelltales"
		tt_mi.mesh = tt_im
		tt_mi.material_override = tt_mat
		tt_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(tt_mi)
		parts["telltales_mi"] = tt_mi
		parts["telltales_im"] = tt_im

		# 3. 3D Live VLM Biot-Savart Slot Streamlines (toggleable with O key / Stroom button)
		var sl_im := ImmediateMesh.new()
		var sl_mat := StandardMaterial3D.new()
		sl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sl_mat.vertex_color_use_as_albedo = true
		var sl_mi := MeshInstance3D.new()
		sl_mi.name = "SlotStreamlines"
		sl_mi.mesh = sl_im
		sl_mi.material_override = sl_mat
		sl_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sl_mi.visible = false
		group.add_child(sl_mi)
		parts["streamlines_mi"] = sl_mi
		parts["streamlines_im"] = sl_im
		parts["streamlines_tick"] = 0

		# 4. 3D Live CG (Orange) & CB (Cyan-Blue) Stability Markers (visible through hull when Drukkaart is ON)
		var cg_mat := StandardMaterial3D.new()
		cg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cg_mat.albedo_color = Color(1.0, 0.52, 0.08)
		cg_mat.no_depth_test = true
		var cg_sp := SphereMesh.new()
		cg_sp.radius = 0.11; cg_sp.height = 0.22
		var cg_mi := MeshInstance3D.new()
		cg_mi.name = "MarkerCG"
		cg_mi.mesh = cg_sp; cg_mi.material_override = cg_mat
		cg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cg_mi.visible = false
		group.add_child(cg_mi)

		var cb_mat := StandardMaterial3D.new()
		cb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cb_mat.albedo_color = Color(0.15, 0.72, 1.0)
		cb_mat.no_depth_test = true
		var cb_sp := SphereMesh.new()
		cb_sp.radius = 0.11; cb_sp.height = 0.22
		var cb_mi := MeshInstance3D.new()
		cb_mi.name = "MarkerCB"
		cb_mi.mesh = cb_sp; cb_mi.material_override = cb_mat
		cb_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cb_mi.visible = false
		group.add_child(cb_mi)

		var stab_im := ImmediateMesh.new()
		var stab_mat := StandardMaterial3D.new()
		stab_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		stab_mat.vertex_color_use_as_albedo = true
		stab_mat.no_depth_test = true
		var stab_mi := MeshInstance3D.new()
		stab_mi.name = "StabilityVector"
		stab_mi.mesh = stab_im; stab_mi.material_override = stab_mat
		stab_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stab_mi.visible = false
		group.add_child(stab_mi)

		parts["cg_mi"] = cg_mi
		parts["cb_mi"] = cb_mi
		parts["stab_mi"] = stab_mi
		parts["stab_im"] = stab_im

		# 5. Live Jib Sheet Rope & Movable Fairlead Car Visual
		var js_im := ImmediateMesh.new()
		var js_mat := StandardMaterial3D.new()
		js_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		js_mat.albedo_color = ModelData.COL_SHEET
		var js_mi := MeshInstance3D.new()
		js_mi.name = "JibSheetLine"
		js_mi.mesh = js_im; js_mi.material_override = js_mat
		js_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(js_mi)
		parts["jib_sheet_im"] = js_im
	else:
		boom_node.add_child(main_sail["node"])
	main_sail["node"].visible = show_sails

	# Jib on the forestay
	var jib_t := Vector3(stem.x - 0.04, stem.y + 0.02, 0.0)
	var jib_h := jib_t.lerp(Vector3(mast_x + 0.04, mast_top - 0.1, 0.0), 0.97)
	var jc0 := Vector3(1.25, 0.95, 0.0)
	var fh := _fok_hoeken()
	if fh.size() == 3:
		jib_t = fh[0]
		jib_h = fh[1]
		jc0 = fh[2]
	if not low_detail or vm != null:
		_bouw_fokhals(group, jib_t, vm)
	# Gestreken fok: het fokkenpakketje op de voorsteven
	var jroll_piv := FokPakket.maak(roll_mat)
	jroll_piv.position = Vector3(jib_t.x - 0.05, stem.y, 0.0)
	jroll_piv.visible = false
	group.add_child(jroll_piv)
	parts["jib_roll_node"] = jroll_piv
	parts["jib_roll_x"] = jib_t.x - 0.10
	parts["jib_roll_y"] = stem.y + FokPakket.HOOG
	# jib in its own plane: tack at the origin, foot along +x towards the clew, head above
	var jf := jc0 - jib_t
	var je1 := jf.normalized()
	var jl := jib_h - jib_t
	var jh2 := Vector2(jl.dot(je1), (jl - je1 * jl.dot(je1)).length())
	var jcorn := [Vector2(0.0, 0.0), Vector2(jf.length(), 0.0), jh2]
	var jf_frame := _sail_uv_frame(jcorn)
	var jib_sail := _create_sail_node(jcorn, SailArt.fok(jcorn, jf_frame, sail_k, false), SailArt.fok(jcorn, jf_frame, sail_k, true), true)
	jib_sail["jib"] = {"T": jib_t, "H": jib_h, "C0": jc0}
	group.add_child(jib_sail["node"])
	jib_sail["node"].visible = show_sails

	# Raked rudder + pivoting centreboard
	var hinge: Array = mm.get("hinge", [[-2.255, -0.091, 0.0], [-2.865, 0.729, 0.0]])
	var ha := Vector3(float(hinge[0][0]), float(hinge[0][1]), float(hinge[0][2]))
	var hb := Vector3(float(hinge[1][0]), float(hinge[1][1]), float(hinge[1][2]))
	var hp := ha.lerp(hb, 0.5)
	var rud_piv := Node3D.new()
	rud_piv.position = hp
	var rm := _make_mesh_node("vrudder" if vm != null else "rudder", 0.42, hp, vm)
	if rm != null:
		rud_piv.add_child(rm)
	group.add_child(rud_piv)
	parts["rud"] = rud_piv
	parts["tiller_tip"] = _tiller_tip(rm)
	parts["rud_axis"] = (hb - ha).normalized()

	_bouw_zwaard(parts, group, vm)

	# Hiking crew (2 primary + 2 optional scouts for 2/3/4 crew load!): Sailor figures (scripts/render/sailor.gd).
	# opts "helm_look": the look of the helmsman (your own sailor), the others get a random look.
	if with_crew:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(opts.get("crew_seed", randi()))
		var helm := Sailor.new(opts.get("helm_look", Sailor.random_look(rng)))
		group.add_child(helm)
		var mate := Sailor.new(Sailor.random_look(rng))
		group.add_child(mate)
		parts["crew"].append({"node": helm, "x": -1.6, "s": 1.0})
		parts["crew"].append({"node": mate, "x": -0.25, "s": 1.0})
		if bool(opts.get("fsi", false)):
			var s3 := Sailor.new(Sailor.random_look(rng))
			s3.visible = false
			group.add_child(s3)
			var s4 := Sailor.new(Sailor.random_look(rng))
			s4.visible = false
			group.add_child(s4)
			parts["crew"].append({"node": s3, "x": -0.75, "s": 1.0})
			parts["crew"].append({"node": s4, "x": 0.35, "s": 1.0})

	# Echte mensen aan boord (Joe). Alleen in de vlet: van de schouw zijn de zitplekken nog niet opgemeten.
	if vm != null and str(mm.get("soort", "vlet")) == "vlet":
		for c: Dictionary in parts["crew"]:
			if (c["node"] as Sailor).word_mens():
				c["zit"] = MensZit.new()

	parts["boom"] = boom_node
	parts["main"] = main_sail
	if not low_detail:
		_build_lacing(parts, boom_node, gaff_mi, tg, throat_y, g_ang)

	# Lijnen die met giek en gaffel meebewegen (grootschoot, piek- en klauwval)
	if vm != null and not low_detail:
		parts["ropes"] = _build_ropes(group, vm.meta.get("ropes", []))
	parts["jib"] = jib_sail
	parts["soort"] = str(mm.get("soort", "vlet"))
	_versier(group, parts, opts)
	if bool(opts.get("opgedoekt", false)):
		_doek_op(parts, vm)
	else:
		update_ropes(parts)      # anders staan ze rechtop midden in de boot tot die voor het eerst beweegt

	# Initial sail shape
	if show_sails:
		shape_sail(main_sail, 1.0, 0.16, 0.0, 0.0)
		shape_jib(jib_sail, 0.3, 1.0, 0.14, 0.0, 0.0)

	return {"group": group, "parts": parts}


const FIJN_VER := 60.0           # m: verder weg zie je het losse beslag van een afgemeerde vlet niet meer
const LIJN_VER := 30.0


## Afgemeerd: zeilen eraf en opgerold op giek en voordek, gaffel op de giek. Beslag en lijnen alleen van dichtbij.
func _doek_op(parts: Dictionary, vm: ModelData) -> void:
	(parts["main"]["node"] as Node3D).visible = false
	(parts["jib"]["node"] as Node3D).visible = false
	for k: String in ["main_roll", "jib_roll"]:
		(parts[k + "_node"] as Node3D).visible = true
		for b: MeshInstance3D in parts.get(k + "_bands", []):
			b.visible = true
	(parts["gaff_piv"] as Node3D).position.y = 0.20      # boven op het opgerolde zeil
	if parts["gaff_mi"] != null:
		(parts["gaff_mi"] as Node3D).visible = true
		(parts["gaff_mi"] as Node3D).rotation.z = PI * 0.5 - 0.02
	for k: String in ["rijglijn", "marl_boom", "marl_gaff"]:      # de zeilen zitten er niet aan
		if parts.has(k):
			(parts[k] as Node3D).visible = false
	_zet_zwaard(parts, [0.0, 0.0])
	update_ropes(parts)
	for r: Dictionary in parts.get("ropes", []):
		(r["mi"] as GeometryInstance3D).visibility_range_end = LIJN_VER
	var fit := ((parts["boom"] as Node).get_parent()).get_node_or_null("vfit") as GeometryInstance3D
	if vm != null and fit != null:
		fit.visibility_range_end = FIJN_VER


## Een andere boot van de vloot op dezelfde romp: nieuwe beslagkleur (stalen beslag op mast en giek) en een nieuw
## zeilnummer op het grootzeil. Romp, schoten, fysica en doekzeilen blijven dezelfde.
func restyle(boat: Dictionary, opts: Dictionary) -> void:
	var parts: Dictionary = boat["parts"]
	if not parts.has("stijl"):
		return
	var st: Dictionary = parts["stijl"]
	var nieuw := Color.html(str(opts.get("bak_kleur", (st["bak"] as Color).to_html(false))))
	var m_oud := BoatMaterials.in_kleur("beslag_rondhout", st["bak"])
	var m_nieuw := BoatMaterials.in_kleur("beslag_rondhout", nieuw)
	var verf: bool = opts.has("romp_kleur") and (st.get("romp", Color.TRANSPARENT) as Color).a > 0.0 and st["romp"] != opts["romp_kleur"]
	var stapel: Array[Node] = [boat["group"]]
	while not stapel.is_empty():
		var n: Node = stapel.pop_back()
		stapel.append_array(n.get_children())
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			for i in mi.get_surface_override_material_count():
				if mi.get_surface_override_material(i) == m_oud:
					mi.set_surface_override_material(i, m_nieuw)
				elif verf:
					var lak := BoatMaterials.andere_kleur(mi.get_surface_override_material(i), "casco_rood", st["romp"], opts["romp_kleur"])
					if lak != null:
						var zwart := bool(opts.get("onder_zwart", false))
						if mi.name == "vrudder":
							var y := float((lak as ShaderMaterial).get_shader_parameter("u_hoogte"))
							lak = BoatMaterials.in_kleur("casco_rood", opts["romp_kleur"], y + ROERKOP if zwart else float(_vm().meta.get("antifoulY", 0.019)), y)
						else:
							(lak as ShaderMaterial).set_shader_parameter("u_onder_zwart", zwart)
						mi.set_surface_override_material(i, lak)
	st["bak"] = nieuw
	if verf:
		st["romp"] = opts["romp_kleur"]
	if opts.has("romp_naam") and str(boat["group"].get_meta("soort", BootType.VLET)) == BootType.VLET:
		NaamPlaat.zet(boat["group"], str(opts["romp_naam"]), boat["group"].get_meta("kuilen", []))
	var nummer := str(opts.get("nummer", st["nummer"]))
	if nummer != str(st["nummer"]):
		st["nummer"] = nummer
		var ms: Dictionary = parts["main"]
		for kant: Array in [["front", false], ["back", true]]:
			var tx: Array = _zeil_tekening(st["mc"], st["uv_f"], st["sail_k"], st["logo"], kant[1], nummer)
			var m := (ms[kant[0]] as MeshInstance3D).material_override as ShaderMaterial
			if m != null:
				m.set_shader_parameter("u_albedo", tx[0])
				m.set_shader_parameter("u_dikte", tx[1])


func _build_ropes(group: Node3D, defs: Array) -> Array:
	var out: Array = []
	for d in defs:
		var mat := BoatMaterials.lijn_cilinder(str(d.get("soort", "val")))
		var cyl := CylinderMesh.new()
		var r := float(d.get("r", 0.0035))
		cyl.top_radius = r
		cyl.bottom_radius = r
		cyl.height = 1.0
		cyl.radial_segments = 6
		cyl.rings = 1
		cyl.cap_top = false
		cyl.cap_bottom = false
		var mi := MeshInstance3D.new()
		mi.name = "Rope"
		mi.mesh = cyl
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(mi)
		var a: Array = d["a"]
		var b: Array = d["b"]
		out.append({"mi": mi, "fa": str(a[0]), "a": Vector3(a[1][0], a[1][1], a[1][2]), "fb": str(b[0]), "b": Vector3(b[1][0], b[1][1], b[1][2])})
	return out


static func _rope_frame(parts: Dictionary, frame: String) -> Transform3D:
	var boom_node: Node3D = parts["boom"]
	if frame == "boom":
		return boom_node.transform
	if frame == "gaff" and parts.get("gaff_mi") != null:
		var gp: Node3D = parts["gaff_piv"]
		var gm: Node3D = parts["gaff_mi"]
		return boom_node.transform * gp.transform * gm.transform
	return Transform3D.IDENTITY


## Zet elke bewegende lijn als dunne cilinder tussen zijn twee aanhechtpunten (romp, giek of gaffel).
static func update_ropes(parts: Dictionary) -> void:
	if not parts.has("ropes"):
		return
	for rp in parts["ropes"]:
		var pa: Vector3 = _rope_frame(parts, rp["fa"]) * (rp["a"] as Vector3)
		var pb: Vector3 = _rope_frame(parts, rp["fb"]) * (rp["b"] as Vector3)
		var mi: MeshInstance3D = rp["mi"]
		var d := pb - pa
		var ln := d.length()
		if ln < 1e-4:
			mi.visible = false
			continue
		mi.visible = true
		var y_ax := d / ln
		var x_ax := y_ax.cross(Vector3.FORWARD if absf(y_ax.z) < 0.9 else Vector3.RIGHT).normalized()
		var z_ax := x_ax.cross(y_ax)
		mi.transform = Transform3D(Basis(x_ax, y_ax * ln, z_ax), (pa + pb) * 0.5)


func pose_boat(parts: Dictionary, st: Dictionary, t: float, anim_sails: bool = true) -> void:
	_zeil_schaduw(parts)
	var boom_node: Node3D = parts["boom"]
	boom_node.rotation.y = float(st.get("boom", 0.0))
	if st.has("rif"):
		var rif_m := float(st["rif"]) * float(RifBeeld.maten()["diepte"])
		RifBeeld.werk_bij(parts, rif_m, bool(st.get("stormfok", false)))
		(parts["gaff_piv"] as Node3D).position.y = float(parts["gaff_throat_y"]) - rif_m

	var rud_piv: Node3D = parts["rud"]
	var rud_axis: Vector3 = parts["rud_axis"]
	rud_piv.basis = Basis(rud_axis, float(st.get("rudder", 0.0)) * float(st.get("rudder_max_angle_rad", deg_to_rad(85.0))))

	var stand := float(st.get("board", 1.0))
	_zet_zwaard(parts, [stand, stand])
	update_ropes(parts)

	var sf := float(st.get("sail_force", 160.0))
	var load_f := clampf(sf / 260.0, 0.15, 1.0)
	var fl := float(st.get("flap", 0.0))
	var sd := float(st.get("side", 1.0))
	if anim_sails:
		shape_sail(parts["main"], sd, 0.06 + 0.2 * load_f * (1.0 - fl), fl, t)
	var jf_load := clampf(float(st.get("jib_f", sf * 0.3)) / 80.0, 0.15, 1.0)
	var jfl := float(st.get("jflap", fl))
	var jsd := float(st.get("jside", sd))
	shape_jib(parts["jib"], float(st.get("jib", 0.0)), jsd, (0.04 + 0.17 * jf_load * (1.0 - jfl)) if anim_sails else 0.15, (jfl * 1.3) if anim_sails else 0.0, t + 0.7)

	# Windvane
	var vane_d: Dictionary = parts["vane"]
	var fa_v := float(st.get("fa", -1.0))
	var fr_v := float(st.get("fr", 0.0))
	_aim_vane(vane_d, Vector3(fa_v, 0.0, fr_v), false)

	# Crew automatically shifts to windward side and hikes out
	var fm := maxf(sqrt(fa_v * fa_v + fr_v * fr_v), 1e-4)
	var cur_side := float(st.get("crew_side", -(1.0 if fr_v >= 0.0 else -1.0)))
	if absf(fr_v) / fm > 0.35:
		var want := -1.0 if fr_v >= 0.0 else 1.0
		cur_side = want
	st["crew_side"] = cur_side
	var heel_v := absf(float(st.get("heel", 0.0)))
	if _heeft_mensen(parts):
		var xs: Array = []
		var kanten: Array = []
		for c: Dictionary in parts["crew"]:
			xs.append(float(c["x"]))
			kanten.append(cur_side)
		_zet_mensen(parts, xs, kanten, t, true)
		return
	for i in range(parts["crew"].size()):
		var c: Dictionary = parts["crew"][i]
		var d := cur_side - float(c["s"])
		c["s"] = float(c["s"]) + signf(d) * minf(absf(d), 0.045)
		var sl := c["node"] as Sailor
		if sl == null:
			continue
		sl.seat_on(model, float(c["x"]), float(c["s"]), "helm" if i == 0 else "hike", t + i * 3.0, heel_v)
		if i == 0:
			_hold_tiller(parts, sl, float(c["s"]))


static func _panel_pressure_color(dp_lee: float, luff: float, backwind: float, stall: float, ruim: bool = false) -> Color:
	# Violet = drukzeil (schijnbare wind achterlijker dan 110 graden): the main stands against the shroud, the
	# flow is separated and the sail pushes by pressure (drag). Easing cannot reattach it, so this is not
	# "te strak". Brighter = more pressure difference across the cloth.
	if ruim and stall > 0.30:
		return Color(0.42, 0.30, 0.78).lerp(Color(0.86, 0.52, 1.0), clampf(absf(dp_lee) / 20.0, 0.0, 1.0))
	# Deep cyan/blue = backwinding (bakken, Δp < 0)
	if backwind > 0.12 or dp_lee < -0.5:
		var t_bw := clampf(maxf(backwind, -dp_lee / 18.0), 0.0, 1.0)
		return Color(0.25, 0.80, 1.0).lerp(Color(0.08, 0.30, 1.0), t_bw)
	# Pale cream/yellow = luffing / fluttering (klapperen, Δp ≈ 0)
	if luff > 0.42:
		return Color(0.60, 0.92, 0.40).lerp(Color(1.0, 0.95, 0.55), clampf((luff - 0.42) / 0.58, 0.0, 1.0))
	# Red/orange = stalled / separated while easing would help (overtrek: te strak)
	if stall > 0.30:
		return Color(1.0, 0.68, 0.14).lerp(Color(1.0, 0.18, 0.12), clampf((stall - 0.30) / 0.55, 0.0, 1.0))
	# Vibrant emerald green -> bright lime = healthy attached aerodynamic lift!
	var lift_t := clampf(dp_lee / 28.0, 0.0, 1.0)
	return Color(0.10, 0.52, 0.35).lerp(Color(0.18, 0.96, 0.45), lift_t)


static func _update_fsi_sail_mesh(sail_data: Dictionary, cloth: SailCloth, vlm: SailVLM, panel_offset: int, heatmap_blend: float, hoist: float = 1.0, ruim: bool = false, spars: Dictionary = {}) -> void:
	# Smoothly upsample FSI cloth node grid (cloth.nu x cloth.nv) onto the 14x12 visual sail mesh + per-panel VLM pressure colors!
	var c_nu := cloth.nu
	var c_nv := cloth.nv
	var c_stride := c_nu + 1
	var c_pos := cloth.pos
	var fixed_edges := not spars.is_empty()
	var foot_frame := Transform3D.IDENTITY
	var head_frame := Transform3D.IDENTITY
	var h0 := 0.0
	var foot_length := 0.0
	if fixed_edges:
		foot_frame = spars["boom"].transform
		head_frame = foot_frame * spars["gaff_piv"].transform * spars["gaff_mi"].transform
		var elev := PI * 0.5 - float(spars["gaff_mi"].rotation.z)
		h0 = cloth.luff_off / cos(elev) - cloth.head_dy * tan(elev)
		foot_length = c_pos[0].distance_to(c_pos[c_nu])

	# First build panel color grid (c_nu x c_nv)
	var p_cols: Array[Color] = []
	p_cols.resize(c_nu * c_nv)
	for j in range(c_nv):
		for i in range(c_nu):
			var k := panel_offset + j * c_nu + i
			p_cols[j * c_nu + i] = _panel_pressure_color(vlm.panel_dp_lee[k], vlm.panel_luff[k], vlm.panel_backwind[k], vlm.panel_stall[k], ruim)

	var n_v := (SAIL_NU + 1) * (SAIL_NV + 1)
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(n_v)
	cols.resize(n_v)

	for j in range(SAIL_NV + 1):
		var v_f := float(j) / float(SAIL_NV)
		var fv := v_f * float(c_nv)
		var j0 := mini(int(floorf(fv)), c_nv - 1)
		var tv := fv - float(j0)
		var pj := mini(int(floorf(v_f * float(c_nv))), c_nv - 1)
		for i in range(SAIL_NU + 1):
			var u_f := float(i) / float(SAIL_NU)
			var fu := u_f * float(c_nu)
			var i0 := mini(int(floorf(fu)), c_nu - 1)
			var tu := fu - float(i0)
			var k_v := j * (SAIL_NU + 1) + i

			var p00 := c_pos[j0 * c_stride + i0]
			var p10 := c_pos[j0 * c_stride + i0 + 1]
			var p01 := c_pos[(j0 + 1) * c_stride + i0]
			var p11 := c_pos[(j0 + 1) * c_stride + i0 + 1]
			verts[k_v] = p00.lerp(p10, tu).lerp(p01.lerp(p11, tu), tv)
			if hoist < 0.999:
				# Gestreken: het doek zakt in elkaar op het onderlijk (giek / voordek).
				var foot := c_pos[i0].lerp(c_pos[i0 + 1], tu)
				verts[k_v] = foot.lerp(verts[k_v], maxf(hoist, 0.03))

			if fixed_edges:
				# Apply only the difference between raised and displayed spar
				# positions. Keep the solved belly while lowering or reefing.
				var foot := foot_frame * Vector3(-cloth.luff_off-u_f*foot_length,cloth.foot_dy,0)
				if cloth.losse_broek:      # het onderlijk bolt vrij uit; gestreken ligt het op de giek
					foot += (c_pos[i0].lerp(c_pos[i0 + 1], tu) - c_pos[0].lerp(c_pos[c_nu], u_f)) * clampf(hoist, 0.0, 1.0)
				var head := head_frame * Vector3(-cloth.head_dy+cloth.kop_uitwijking(u_f),h0+u_f*cloth.gaff_len,0)
				var old_foot := c_pos[i0].lerp(c_pos[i0+1],tu)
				var old_head := c_pos[c_nv*c_stride+i0].lerp(c_pos[c_nv*c_stride+i0+1],tu)
				var lift := maxf(hoist,0.03) if hoist < 0.999 else 1.0
				verts[k_v] += foot.lerp(head,v_f) - old_foot.lerp(old_head,v_f*lift)
			# Smooth bilinear color interpolation across adjacent VLM panels
			var pfu := clampf(u_f * float(c_nu) - 0.5, 0.0, float(c_nu - 1))
			var pfv := clampf(v_f * float(c_nv) - 0.5, 0.0, float(c_nv - 1))
			var pi0 := int(floorf(pfu)); var pi1 := mini(pi0 + 1, c_nu - 1); var ctu := pfu - float(pi0)
			var pj0 := int(floorf(pfv)); var pj1 := mini(pj0 + 1, c_nv - 1); var ctv := pfv - float(pj0)
			var c00 := p_cols[pj0 * c_nu + pi0]
			var c10 := p_cols[pj0 * c_nu + pi1]
			var c01 := p_cols[pj1 * c_nu + pi0]
			var c11 := p_cols[pj1 * c_nu + pi1]
			cols[k_v] = c00.lerp(c10, ctu).lerp(c01.lerp(c11, ctu), ctv)

	_update_sail_buffers(sail_data, verts, cols)
	var fm: ShaderMaterial = sail_data["front"].material_override
	var bm: ShaderMaterial = sail_data["back"].material_override
	fm.set_shader_parameter("u_heatmap_blend", heatmap_blend)
	bm.set_shader_parameter("u_heatmap_blend", heatmap_blend)


func _draw_telltale_ribbon(im: ImmediateMesh, origin: Vector3, flow_dir: Vector3, normal: Vector3, col: Color, disorder: float, phase: float) -> void:
	# Draw a 4-segment waving wool ribbon (len 0.24 m); streams smoothly when disorder < 0.2, lifts & twirls when luffing/stalled!
	var p := origin
	var seg_len := 0.06
	for s_i in range(1, 5):
		var frac := float(s_i) / 4.0
		var lift_up := disorder * (0.55 + 0.45 * sin(phase + frac * 5.0))
		var whip_lat := (0.04 + 0.55 * disorder) * sin(phase * 1.35 + frac * 6.5)
		var seg_d := (flow_dir * (1.0 - 0.55 * disorder) + Vector3.UP * lift_up + normal * whip_lat).normalized()
		var p_next := p + seg_d * seg_len
		im.surface_set_color(col); im.surface_add_vertex(p)
		im.surface_set_color(col); im.surface_add_vertex(p_next)
		p = p_next


func _update_telltales(parts: Dictionary, phys: BoatPhysics, t: float) -> void:
	if not parts.has("telltales_im"):
		return
	var im: ImmediateMesh = parts["telltales_im"]
	var vlm := phys.vlm
	im.clear_surfaces()
	if phys.main_hoist <= 0.9 and phys.jib_hoist <= 0.9:
		return   # beide zeilen (deels) gestreken: geen wolletjes
	im.surface_begin(Mesh.PRIMITIVE_LINES)

	var col_port := Color(1.0, 0.22, 0.20)  # Port ribbon = Red
	var col_stbd := Color(0.18, 0.95, 0.38) # Starboard ribbon = Green

	# Twee wolletjes per zeil, net achter het voorlijk: een laag en een hoog (zoals op het echte zeil).
	# Wolletjes alleen op een gehesen zeil.
	var main_tt_coords := [[0, vlm.n_main_v / 4], [0, (vlm.n_main_v * 3) / 4]] if phys.main_hoist > 0.9 else []
	for c in main_tt_coords:
		var i_p: int = c[0]; var j_p: int = c[1]
		if i_p >= vlm.n_main_u or j_p >= vlm.n_main_v:
			continue
		var k := j_p * vlm.n_main_u + i_p
		var ctr := vlm.panel_center[k]
		var n_vec := vlm.panel_normal[k]
		var c_dir := vlm.panel_chord_dir[k]
		var lee_s := phys.side
		# Normal pointing to starboard (+Z) vs port (-Z)
		var n_stbd := n_vec if n_vec.z >= 0.0 else -n_vec
		var dis_stbd := vlm.panel_tt_leeward[k] if lee_s > 0.0 else vlm.panel_tt_windward[k]
		var dis_port := vlm.panel_tt_windward[k] if lee_s > 0.0 else vlm.panel_tt_leeward[k]
		var ph := t * 18.0 + float(k) * 1.9
		_draw_telltale_ribbon(im, ctr + n_stbd * 0.03, c_dir, n_stbd, col_stbd, dis_stbd, ph)
		_draw_telltale_ribbon(im, ctr - n_stbd * 0.03, c_dir, -n_stbd, col_port, dis_port, ph + 1.1)

	var jib_tt_coords := [[0, vlm.n_jib_v / 4], [0, (vlm.n_jib_v * 3) / 4]] if phys.jib_hoist > 0.9 else []
	for c in jib_tt_coords:
		var i_p: int = c[0]; var j_p: int = c[1]
		if i_p >= vlm.n_jib_u or j_p >= vlm.n_jib_v:
			continue
		var k := vlm.n_main + j_p * vlm.n_jib_u + i_p
		var ctr := vlm.panel_center[k]
		var n_vec := vlm.panel_normal[k]
		var c_dir := vlm.panel_chord_dir[k]
		var lee_s := phys.jside
		var n_stbd := n_vec if n_vec.z >= 0.0 else -n_vec
		var dis_stbd := vlm.panel_tt_leeward[k] if lee_s > 0.0 else vlm.panel_tt_windward[k]
		var dis_port := vlm.panel_tt_windward[k] if lee_s > 0.0 else vlm.panel_tt_leeward[k]
		var ph := t * 19.5 + float(k) * 2.3
		_draw_telltale_ribbon(im, ctr + n_stbd * 0.03, c_dir, n_stbd, col_stbd, dis_stbd, ph)
		_draw_telltale_ribbon(im, ctr - n_stbd * 0.03, c_dir, -n_stbd, col_port, dis_port, ph + 1.3)

	im.surface_end()


## One line is traced per frame and the others are kept: tracing all ten at once cost ~50 ms.
const STROOM_HOOGTES: Array[float] = [1.8, 3.0]
const STROOM_BANEN := 5

func _update_slot_streamlines(parts: Dictionary, phys: BoatPhysics) -> void:
	if not parts.has("streamlines_im"):
		return
	var tick := int(parts.get("streamlines_tick", 0))
	parts["streamlines_tick"] = tick + 1
	var n_lijn := STROOM_HOOGTES.size() * STROOM_BANEN
	if not parts.has("streamlines_pts"):
		var leeg_p := []
		var leeg_c := []
		for i in range(n_lijn):
			leeg_p.append(PackedVector3Array())
			leeg_c.append(PackedColorArray())
		parts["streamlines_pts"] = leeg_p
		parts["streamlines_cols"] = leeg_c

	# Start the lines from a wind direction that is smoothed over ~1 s, so gusts do not make them jump.
	var v_ref := phys.eval_wind_at_local(Vector3(phys.mast_x_local, 2.5, 0.0))
	var v_new := Vector3(v_ref.x, 0.0, v_ref.z).normalized()
	if v_new.length_squared() < 0.01:
		v_new = Vector3(-1.0, 0.0, 0.0)
	var v_hat: Vector3 = parts.get("streamlines_vhat", v_new)
	v_hat = v_hat.lerp(v_new, 0.03).normalized()
	parts["streamlines_vhat"] = v_hat

	var lijn := (tick * 3) % n_lijn
	_trek_stroomlijn(parts, phys, lijn, v_hat)

	var im: ImmediateMesh = parts["streamlines_im"]
	im.clear_surfaces()
	var begonnen := false
	for i in range(n_lijn):
		var pts: PackedVector3Array = parts["streamlines_pts"][i]
		var cols: PackedColorArray = parts["streamlines_cols"][i]
		for k in range(pts.size() - 1):
			if not begonnen:
				im.surface_begin(Mesh.PRIMITIVE_LINES)
				begonnen = true
			im.surface_set_color(cols[k]); im.surface_add_vertex(pts[k])
			im.surface_set_color(cols[k]); im.surface_add_vertex(pts[k + 1])
	if begonnen:
		im.surface_end()


## Calm streamlines at 2 heights, spread across BOTH sails as the wind sees them: on a run the main
## stands far out to the side, so the tracks must cover the main as well as the jib (and the slot).
func _trek_stroomlijn(parts: Dictionary, phys: BoatPhysics, lijn: int, v_hat: Vector3) -> void:
	var vlm := phys.vlm
	var perp := Vector3(-v_hat.z, 0.0, v_hat.x) * phys.side  # + = toward leeward
	var h_y := STROOM_HOOGTES[lijn / STROOM_BANEN]
	var o := Vector3(phys.mast_x_local, h_y, 0.0)
	var lat_min := 1e9
	var lat_max := -1e9
	var up_min := 1e9
	for cl: SailCloth in [phys.main_cloth, phys.jib_cloth]:
		if cl == null:
			continue
		for p: Vector3 in cl.pos:
			if absf(p.y - h_y) > 0.7:
				continue
			var d := p - o
			lat_min = minf(lat_min, d.dot(perp)); lat_max = maxf(lat_max, d.dot(perp))
			up_min = minf(up_min, d.dot(v_hat))
	if lat_min > lat_max:
		lat_min = -0.45; lat_max = 0.72; up_min = 0.0
	var lat := lerpf(lat_min - 0.35, lat_max + 0.35, float(lijn % STROOM_BANEN) / float(STROOM_BANEN - 1))
	var pt := o + perp * lat + v_hat * (up_min - 1.2)
	var dir_prev := v_hat
	var pts := PackedVector3Array([pt])
	var cols := PackedColorArray()
	for s_i in range(30):
		var v_free := phys.eval_wind_at_local(pt)
		var v_tot := vlm.eval_velocity_at(pt, v_free)
		var spd := v_tot.length()
		if spd < 0.08:
			break
		# follow the flow, but bend gently (no kinks from single panels close to the line)
		var dir := dir_prev.slerp(v_tot / spd, 0.64).normalized()
		dir_prev = dir
		pt += dir * 0.25
		var ratio := spd / maxf(v_free.length(), 0.4)
		if ratio < 1.0:
			cols.append(Color(0.30, 0.50, 0.95).lerp(Color(0.45, 0.85, 0.95), clampf((ratio - 0.65) / 0.35, 0.0, 1.0)))
		else:
			cols.append(Color(0.45, 0.85, 0.95).lerp(Color(0.95, 0.88, 0.45), clampf((ratio - 1.0) / 0.35, 0.0, 1.0)))
		pts.append(pt)
	parts["streamlines_pts"][lijn] = pts
	parts["streamlines_cols"][lijn] = cols


## Keep the sails' shadow copies 6 cm away from the sun (see _create_sail_node).
func _zeil_schaduw(parts: Dictionary) -> void:
	for k in ["main", "jib"]:
		if not parts.has(k):
			continue
		var sd: Dictionary = parts[k]
		var sch: MeshInstance3D = sd.get("schaduw")
		var root: Node3D = sd["node"]
		if sch != null and root.is_inside_tree():
			sch.position = root.global_basis.inverse() * (-_sun_dir * 0.06)


func pose_boat_fsi(parts: Dictionary, phys: BoatPhysics, t: float, heatmap_on: bool, streamlines_on: bool = false, main_roll: float = 0.0, jib_roll: float = 0.0) -> void:
	_zeil_schaduw(parts)
	if phys.kan_reven():
		RifBeeld.werk_bij(parts, phys.main_cloth.rif_m, phys.stormfok)
	# Boom & gaff physical angles (gaff rotates with gaff_twist_rad and pitches with piekeval!)
	# Bij gestreken grootzeil wordt de grootschoot strak vastgezet: giek en gaffel blijven midscheeps.
	var hoist_swing := clampf(phys.main_hoist, 0.0, 1.0)
	var boom_node: Node3D = parts["boom"]
	boom_node.rotation.y = phys.main_cloth.boom_angle * hoist_swing
	if parts.has("gaff_piv"):
		parts["gaff_piv"].rotation.y = phys.main_cloth.gaff_twist_rad * hoist_swing
		# Grootzeil strijken: de gaffel zakt langs de mast en komt plat op de giek te liggen.
		if parts.has("gaff_throat_y"):
			var klauw := float(parts["gaff_throat_y"]) - phys.main_cloth.rif_m
			parts["gaff_piv"].position.y = lerpf(0.12, klauw, phys.main_hoist)
			# the lacing line follows the luff when the sail is lowered
			if parts.has("rijglijn"):
				(parts["rijglijn"] as Node3D).scale.y = maxf(0.03, parts["gaff_piv"].position.y / klauw)
		if parts.has("gaff_mi") and parts["gaff_mi"] != null:
			var elev := float(parts["gaff_base_ang"]) + lerpf(-0.18, 0.14, phys.piekeval)
			elev = lerpf(0.04, elev, phys.main_hoist)
			parts["gaff_mi"].rotation.z = PI * 0.5 - elev
			var cloth := phys.main_cloth
			if parts.has("marl_gaff"):
				var first := cloth.luff_off / cos(elev) - cloth.head_dy * tan(elev)
				parts["marl_gaff"].position.y = first - float(parts["marl_origin"])
			if parts.has("marl_boom"):
				var span := cloth.boom_len - cloth.luff_off
				var ratio := cloth.pos[cloth.nu].distance_to(cloth.pos[0]) / span
				parts["marl_boom"].scale.x = ratio
				parts["marl_boom"].position.x = cloth.luff_off * (ratio - 1.0)

	# Rudder & Centreboard
	var rud_piv: Node3D = parts["rud"]
	var rud_axis: Vector3 = parts["rud_axis"]
	rud_piv.basis = Basis(rud_axis, phys.rudder * phys.rudder_max_angle_rad)
	_zet_zwaard(parts, phys.zwaard_standen)
	update_ropes(parts)

	# Update FSI mainsail & jib meshes with live cloth deformation + pressure heatmap
	var hm_blend := 0.88 if heatmap_on else 0.0
	var roll_clamped := clampf(main_roll, 0.0, 1.0)
	var show_roll := phys.main_hoist < 0.08 and roll_clamped > 0.01
	if parts.has("main_roll_node"):
		var rn: Node3D = parts["main_roll_node"]
		rn.visible = show_roll
		if show_roll:
			rn.scale = Vector3(maxf(0.08, roll_clamped), lerpf(0.65, 1.0, roll_clamped), lerpf(0.65, 1.0, roll_clamped))
			var bands: Array = parts.get("main_roll_bands", [])
			for bi in range(bands.size()):
				(bands[bi] as MeshInstance3D).visible = roll_clamped >= (0.45 if bi == 0 else 0.82)
	var main_node: Node3D = parts["main"]["node"]
	main_node.visible = not (show_roll and roll_clamped >= 0.96)
	var jroll_clamped := clampf(jib_roll, 0.0, 1.0)
	var show_jroll := phys.jib_hoist < 0.08 and jroll_clamped > 0.01
	if parts.has("jib_roll_node"):
		var jrn: Node3D = parts["jib_roll_node"]
		jrn.visible = show_jroll
		if show_jroll:
			jrn.scale = Vector3.ONE * lerpf(0.30, 1.0, sqrt(jroll_clamped))      # steeds meer doek erbij gepropt
	var jib_node: Node3D = parts["jib"]["node"]
	jib_node.visible = not (show_jroll and jroll_clamped >= 0.96)
	var aw := phys.eval_wind_at_local(Vector3(phys.mast_x_local, 2.5, 0.0))
	var ruim := aw.length() > 0.3 and -aw.x / aw.length() < cos(deg_to_rad(110.0))   # schijnbare wind van achter 110 graden
	_update_fsi_sail_mesh(parts["main"], phys.main_cloth, phys.vlm, 0, hm_blend, phys.main_hoist, ruim, parts if parts.get("gaff_mi") != null else {})
	_update_fsi_sail_mesh(parts["jib"], phys.jib_cloth, phys.vlm, phys.vlm.n_main, hm_blend, phys.jib_hoist, ruim)

	# Live Jib Sheet Rope to movable fairlead car
	if parts.has("jib_sheet_im"):
		var jim: ImmediateMesh = parts["jib_sheet_im"]
		jim.clear_surfaces()
		jim.surface_begin(Mesh.PRIMITIVE_LINES)
		var clew_p := phys.jib_cloth.pos[phys.jib_cloth.nu]
		var lead_p := phys.jib_cloth.jib_lead_pt
		jim.surface_add_vertex(clew_p)
		jim.surface_add_vertex(lead_p)
		# Small cross tick at fairlead car on gunwale
		jim.surface_add_vertex(lead_p + Vector3(-0.08, 0.03, 0.0))
		jim.surface_add_vertex(lead_p + Vector3(0.08, 0.03, 0.0))
		jim.surface_end()

	# 3D Animated Dual-Side Telltales ("wolletjes")
	_update_telltales(parts, phys, t)

	# 3D Live VLM Biot-Savart Slot Streamlines (key O)
	if parts.has("streamlines_mi"):
		var smi: MeshInstance3D = parts["streamlines_mi"]
		smi.visible = streamlines_on
		if streamlines_on:
			_update_slot_streamlines(parts, phys)

	# 3D Live CG (Orange) vs CB (Cyan-Blue) Stability Markers & Force Arrows (visible with Drukkaart P)
	if parts.has("cg_mi"):
		var cg_mi: MeshInstance3D = parts["cg_mi"]
		var cb_mi: MeshInstance3D = parts["cb_mi"]
		var stab_mi: MeshInstance3D = parts["stab_mi"]
		cg_mi.visible = heatmap_on
		cb_mi.visible = heatmap_on
		stab_mi.visible = heatmap_on
		if heatmap_on:
			var cg_p := phys.hydro.cg_local
			var cb_p := phys.hydro.cb_local
			cg_mi.position = cg_p
			cb_mi.position = cb_p
			var sim: ImmediateMesh = parts["stab_im"]
			sim.clear_surfaces()
			sim.surface_begin(Mesh.PRIMITIVE_LINES)
			# Connecting lever line CG <-> CB
			var col_line := Color(1.0, 0.95, 0.35)
			sim.surface_set_color(col_line); sim.surface_add_vertex(cg_p)
			sim.surface_set_color(col_line); sim.surface_add_vertex(cb_p)
			# Gravity vector down from CG (orange)
			var col_g := Color(1.0, 0.52, 0.08)
			sim.surface_set_color(col_g); sim.surface_add_vertex(cg_p)
			sim.surface_set_color(col_g); sim.surface_add_vertex(cg_p + Vector3(0.0, -0.75, 0.0))
			# Buoyancy vector up from CB (cyan-blue)
			var col_b := Color(0.15, 0.72, 1.0)
			sim.surface_set_color(col_b); sim.surface_add_vertex(cb_p)
			sim.surface_set_color(col_b); sim.surface_add_vertex(cb_p + Vector3(0.0, 0.75, 0.0))
			sim.surface_end()

	# 3D Local Pressure Vector Arrows on every VLM panel (when heatmap_on)
	if parts.has("pressure_arrows_mi"):
		var ami: MeshInstance3D = parts["pressure_arrows_mi"]
		ami.visible = heatmap_on
		if heatmap_on:
			var im: ImmediateMesh = parts["pressure_arrows_im"]
			im.clear_surfaces()
			im.surface_begin(Mesh.PRIMITIVE_LINES)
			var vlm := phys.vlm
			for k in range(vlm.n_total):
				var p0 := vlm.panel_center[k]
				var n_vec := vlm.panel_normal[k]
				var dp_n := vlm.panel_dp_n[k]
				var len_a := clampf(dp_n * 0.028, -1.1, 1.1)
				if absf(len_a) < 0.04:
					len_a = 0.05 * (1.0 if dp_n >= 0.0 else -1.0)
				var p1 := p0 + n_vec * len_a
				var col := _panel_pressure_color(vlm.panel_dp_lee[k], vlm.panel_luff[k], vlm.panel_backwind[k], vlm.panel_stall[k], ruim)
				im.surface_set_color(col)
				im.surface_add_vertex(p0)
				im.surface_set_color(col)
				im.surface_add_vertex(p1)
				# Arrowhead barbs
				var dir := (p1 - p0).normalized()
				var side_v := dir.cross(Vector3.UP)
				if side_v.length_squared() < 1e-4:
					side_v = Vector3.RIGHT
				else:
					side_v = side_v.normalized()
				var tip_back := p1 - dir * 0.10
				im.surface_set_color(col); im.surface_add_vertex(p1)
				im.surface_set_color(col); im.surface_add_vertex(tip_back + side_v * 0.05)
				im.surface_set_color(col); im.surface_add_vertex(p1)
				im.surface_set_color(col); im.surface_add_vertex(tip_back - side_v * 0.05)
			im.surface_end()

	# Masthead Windvane — includes real VLM sail upwash at masthead via eval_velocity_at()!
	var vane_d: Dictionary = parts["vane"]
	var vane_pt: Vector3 = vane_d.get("plek", vane_d["root"].position) + vane_d["vane"].position
	var v_vane := phys.vlm.eval_velocity_at(vane_pt, phys.eval_wind_at_local(vane_pt))
	_aim_vane(vane_d, v_vane, true)

	# Move 3D crew figures to their EXACT dynamic 3D physics weight positions (2..4 scouts, fore/aft + port/stbd!)
	var crew_pos := phys.hydro.crew_positions
	var heel_abs := absf(phys.phi)
	var mensen := _heeft_mensen(parts)
	if mensen:
		var xs: Array = []
		var kanten: Array = []
		for i in mini(crew_pos.size(), parts["crew"].size()):
			var hb: float = maxf(0.3, model.hull_hb(clampf((crew_pos[i].x - model.xs) / model.hl, 0.04, 0.96)) - 0.16)
			xs.append(crew_pos[i].x)
			kanten.append(clampf(crew_pos[i].z / hb, -1.0, 1.0))
		parts["fok_oog"] = phys.jib_cloth.jib_lead_pt if phys.jib_hoist > 0.5 else Vector3.ZERO
		parts["fok_lengte"] = phys.jib_cloth.pos[phys.jib_cloth.nu].distance_to(phys.jib_cloth.jib_lead_pt)
		if not kanten.is_empty():      # de roerganger zit altijd aan loef; alleen de bemanning verplaatst zich voor het trimmen
			parts["loef"] = loef_kant(float(parts.get("loef", signf(float(kanten[0])))), aw, boom_node.rotation.y if phys.main_hoist > 0.5 else 0.0)
			if phys.main_hoist < 0.08 and roll_clamped > 0.01 and roll_clamped < 0.99:
				for i in range(1, kanten.size()):
					kanten[i] = -0.6       # grootzeil inpakken gebeurt aan stuurboord: de rest maakt ruimte
			kanten[0] = float(parts["loef"]) * maxf(0.75, absf(float(kanten[0])))
		_zet_mensen(parts, xs, kanten, t, phys.main_hoist > 0.5)
	for i in range(parts["crew"].size()):
		var c: Dictionary = parts["crew"][i]
		var node: Node3D = c["node"]
		if i >= crew_pos.size():
			node.visible = false
			continue
		node.visible = true
		var target_p := crew_pos[i]
		var cx := target_p.x
		var t2 := clampf((cx - model.xs) / model.hl, 0.04, 0.96)
		var max_w := maxf(0.15, model.hull_hb(t2) - 0.16)
		var cz := clampf(target_p.z, -max_w, max_w)
		# side -1..1 from the physics weight position, smoothed (crossing the boat = ducking under the boom)
		var want_s := clampf(cz / maxf(max_w, 0.2), -1.0, 1.0)
		c["s"] = lerpf(float(c["s"]), want_s, 0.25)
		var sl := node as Sailor
		if sl == null:
			continue
		if i == 0 and bool(parts.get("wrik_actief", false)):
			_wrikker(parts, sl, t)
			continue
		var rolling_now := i == 0 and phys.main_hoist < 0.08 and roll_clamped > 0.01 and roll_clamped < 0.99
		var jib_rolling_now := i == 1 and phys.jib_hoist < 0.08 and jroll_clamped > 0.01 and jroll_clamped < 0.99
		if rolling_now:
			var mx := float(parts.get("mast_x", 1.1))
			var rlen := float(parts.get("main_roll_len", 2.4))
			var clew_x := float(parts.get("main_roll_clew_x", -2.5))
			var roll_x := mx + lerpf(clew_x + 0.15, clew_x + rlen - 0.15, roll_clamped)
			var rx := clampf(roll_x - 0.12, model.xs + 0.55, mx - 0.25)
			var by := float(parts.get("boom_y", 0.9)) + 0.08
			var rz := 0.34
			if mensen:
				if rx < MensZit.DEK_ACHTER:      # op het achterdek nooit staan: op zijn knieën
					_kniel(sl, t)
					sl.position = Vector3(rx, MensZit.vloer(rx, 0.42) + 0.45 - sl.hips.position.y, 0.42)
				else:                            # staand naast de giek, voeten op de vloer
					var sx := MensZit.op_vloer(rx)
					c["sta_x"] = move_toward(float(c.get("sta_x", sx)), sx, 0.02)
					sl.mens.vast_op_heup = false
					sl.position = Vector3(float(c["sta_x"]), MensZit.vloer(sx, 0.42), 0.42)
					sl.pose({"mode": "klus", "phase": t * 7.5, "t": t})
			else:
				sl.seat_on(model, rx, 0.72, "sit", t, 0.0, rz)
			sl.rotation = Vector3(0.0, PI * 0.5, 0.0)  # kijk naar de giek
			var grp_node: Node3D = parts["boom"].get_parent() as Node3D
			if grp_node != null and sl.is_inside_tree():
				var ph := t * 7.5
				var roll_pt_l := Vector3(roll_x, by + 0.06 + sin(ph) * 0.09, 0.05 * cos(ph))
				var roll_pt_r := Vector3(roll_x + 0.16, by + 0.06 + sin(ph + PI) * 0.09, -0.05 * cos(ph))
				sl.reach(0, grp_node.to_global(roll_pt_l))
				sl.reach(1, grp_node.to_global(roll_pt_r))
		elif jib_rolling_now:
			# De voorste zit op zijn knieën op het voordek en propt de fok tot een pakketje
			var jx := float(parts.get("jib_roll_x", 2.5))
			var jy := float(parts.get("jib_roll_y", 0.9))
			sl.position = Vector3(jx - 0.72, jy - 0.36, 0.0)
			sl.rotation = Vector3(0.0, 0.0, 0.0) # gezicht naar voren
			_kniel(sl, t)
			if mensen:             # geknield op het voordek
				sl.position.y = MensZit.vloer(jx - 0.72, 0.0) + 0.45 - sl.hips.position.y
			var grp_j: Node3D = parts["boom"].get_parent() as Node3D
			if grp_j != null and sl.is_inside_tree():
				var jph := t * 8.5
				sl.reach(0, grp_j.to_global(Vector3(jx - 0.16, jy + sin(jph) * 0.08, -0.17)))
				sl.reach(1, grp_j.to_global(Vector3(jx - 0.16, jy + sin(jph + PI) * 0.08, 0.17)))
		elif not mensen:
			sl.seat_on(model, cx, float(c["s"]), "helm" if i == 0 else "hike", t + i * 3.0, heel_abs, cz)
			if i == 0:
				_hold_tiller(parts, sl, float(c["s"]))


## Op de knieën, bovenlijf iets naar voren (zeil inpakken op een dek).
func _kniel(sl: Sailor, t: float) -> void:
	sl.pose({"mode": "sit", "lean": 0.0, "t": t})
	sl.hips.position.y = Sailor.HIP_H - 0.34
	for li in range(sl.legs.size()):
		(sl.legs[li]["thigh"] as Node3D).rotation.z = 0.18
		(sl.legs[li]["knee"] as Node3D).rotation.z = -1.68
	sl.chest.rotation.z = -0.38
	sl.neck.rotation.z = 0.24
	if sl.mens != null:
		sl.mens.vast_op_heup = true


# ---------------------------------------------------------------- echte mensen in de vlet
func _heeft_mensen(parts: Dictionary) -> bool:
	return parts["crew"].size() > 0 and parts["crew"][0].has("zit")


## Zet iedereen op zijn plek (MensZit): xs en kanten = waar de fysica zijn gewicht rekent (kant -1..1).
## Loefzijde (-1 = bakboord, 1 = stuurboord). Wind (bijna) recht van voren of achteren: de kant tegenover de giek,
## en anders blijft het zoals het was.
static func loef_kant(was: float, wind: Vector3, giek: float) -> float:
	var w := Vector2(wind.x, wind.z)
	if w.length() > 0.5 and absf(w.y) / w.length() > 0.2:
		return -signf(w.y)
	if absf(giek) > 0.15:
		return -signf(giek)      # giek > 0: het eind staat aan stuurboord
	return was if was != 0.0 else -1.0


func _zet_mensen(parts: Dictionary, xs: Array, kanten: Array, t: float, zeil: bool) -> void:
	var zitters: Array = []
	for i in xs.size():
		zitters.append(parts["crew"][i]["zit"])
	var boom_node: Node3D = parts["boom"]
	var grp := boom_node.get_parent() as Node3D
	var op := Vector3.UP
	var ver := 0.0
	if grp.is_inside_tree():
		op = (grp.global_basis.inverse() * Vector3.UP).normalized()
		var cam := grp.get_viewport().get_camera_3d()
		if cam != null:
			ver = cam.global_position.distance_to(grp.global_position)
	if ver > Mens.VER and (parts["crew"][0]["zit"] as MensZit).plek >= 0:
		return
	if xs.size() > 0:              # er moet iemand sturen: de stuurman blijft bij de helmstok
		xs[0] = minf(float(xs[0]), -1.58)
	MensZit.verdeel(zitters, xs)
	var giek := boom_node.transform.basis * Vector3(-3.2, 0.0, 0.0) if zeil else Vector3.ZERO
	for i in xs.size():
		var c: Dictionary = parts["crew"][i]
		var z: MensZit = c["zit"]
		if z.heup == Vector3.ZERO:      # eerste beeldje: meteen de goede hand aan de helmstok
			z.kant = -1.0 if float(kanten[i]) < 0.0 else 1.0
		if ver > 40.0 and (Engine.get_process_frames() + i) % 5 != 0 and z.plek >= 0 and z.heup != Vector3.ZERO:
			continue               # ver weg: om de paar beeldjes is genoeg
		var sl := c["node"] as Sailor
		var grijp := {}
		var stok := Vector3.ZERO
		var schoot := Vector3.ZERO                 # waar de lijn vandaan komt die hij vasthoudt
		if i == 0 and parts.has("tiller_tip"):
			var rud: Node3D = parts["rud"]
			stok = rud.transform * (parts["tiller_tip"] as Vector3)
			grijp[z.stuurhand(stok)] = z.greep_op(stok, rud.transform * Vector3(0.0, (parts["tiller_tip"] as Vector3).y, 0.0))
			if zeil and parts.has("ropes"):        # vrije hand: het eind van de grootschoot, uit het blok op de vloer
				schoot = parts["ropes"][0]["a"]
		elif i == 1 and z.plek in MensZit.DOFT_PLEK and z.duik < 0.3:
			schoot = parts.get("fok_oog", Vector3.ZERO)
		var vrij := 1 - z.stuurhand(stok) if i == 0 else (1 if z.kant < 0.0 else 0)
		if schoot != Vector3.ZERO and z.heup != Vector3.ZERO and not z.loopt_nu():
			var lengte := schoot.length()
			if i == 0:
				var rp: Dictionary = parts["ropes"][0]
				lengte = ((_rope_frame(parts, rp["fb"]) * (rp["b"] as Vector3)) - schoot).length()
			else:
				lengte = float(parts.get("fok_lengte", 0.0))
			grijp[vrij] = z.schoot_hand(vrij, lengte, t - z.vorige_t(), t)
		z.werk_bij(sl, model, t, float(kanten[i]), op, boom_node.position, giek, i == 0, stok, grijp)
		_schoot_in_hand(parts, grp, i, schoot if grijp.has(vrij) and schoot != Vector3.ZERO else Vector3.ZERO, sl.transform * sl.mens.palm_plek(vrij))


## Dunne lijn van het blok of leioog naar de hand die de schoot vasthoudt; van = nul: niet te zien.
func _schoot_in_hand(parts: Dictionary, grp: Node3D, i: int, van: Vector3, naar: Vector3) -> void:
	var c: Dictionary = parts["crew"][i]
	var lijn: MeshInstance3D = c.get("lijn")
	if van == Vector3.ZERO or van.distance_to(naar) < 0.05:
		if lijn != null:
			lijn.visible = false
		return
	if lijn == null:
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.005
		cyl.bottom_radius = 0.005
		cyl.height = 1.0
		cyl.radial_segments = 6
		cyl.rings = 1
		lijn = MeshInstance3D.new()
		lijn.name = "SchootInHand%d" % i
		lijn.mesh = cyl
		lijn.material_override = BoatMaterials.lijn_cilinder("schoot")
		lijn.visibility_range_end = LIJN_VER
		lijn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		grp.add_child(lijn)
		c["lijn"] = lijn
	var d := naar - van
	var y_as := d.normalized()
	var x_as := y_as.cross(Vector3.FORWARD if absf(y_as.z) < 0.9 else Vector3.RIGHT).normalized()
	lijn.visible = true
	lijn.transform = Transform3D(Basis(x_as, y_as * d.length(), x_as.cross(y_as)), (van + naar) * 0.5)


# ---------------------------------------------------------------- wrikken
## Wrikken met riem 141 uit het 3D-model door het wrikgat: de inkeping in de spiegellijst (object 218) op
## stuurboord, 0,29 m uit het midden (roerkop en helmstok zitten midden). De wrikker staat aan dezelfde kant. De riem draait in het gat: het handvat zwaait
## over het achterdek heen en weer, het blad onder water andersom, en bij elk keerpunt draai je de riem om zijn
## as zodat het blad schuin op zijn beweging staat (invalshoek) en het water naar achteren duwt.
var wrikgat := Vector3(-2.730, 0.640, 0.290)   # as van de riem in het wrikgat: bodem inkeping 914 mm + straal riem 17 mm
const WRIK_BINNEN := 1.02        # m riem binnenboord: handvat tot wrikgat
const WRIK_HELLING := 0.66       # rad (38°) onder de horizon: blad grotendeels onder water, handvat op heuphoogte
const WRIK_SLAG := 0.40          # rad zwaai naar elke kant bij vol wrikken (handvat ~0,32 m opzij)
const WRIK_PERIODE := 1.6        # s per heen-en-weer
const WRIK_INVAL := 0.55         # rad: blad staat ~30° schuin op zijn beweging
var wrik_dek := 0.473       # bovenkant achterdek (3D-model, object 166)


func _bouw_wrikriem(group: Node3D, vm: ModelData, parts: Dictionary) -> void:
	var mi := _make_mesh_node("vriem", 0.4, Vector3.ZERO, vm)
	if mi == null:
		return
	var piv := Node3D.new()
	piv.name = "Wrikriem"
	var rust: Array = (vm.meta.get("riem", {}) as Dictionary).get("rust", [1.374, 0.414, 0.576])
	piv.position = Vector3(float(rust[0]), float(rust[1]), float(rust[2]))
	piv.add_child(mi)
	group.add_child(piv)
	parts["riem"] = {"node": piv, "rust": piv.transform, "fase": 0.0, "mix": 0.0, "slag": 0.0}


## Elk beeldje: actief = de riem ligt in het wrikgat (zeilen gestreken, los van de wal, iemand aan boord).
## wrik -1..1 = hoe hard je wrikt (< 0 = achteruit: het blad staat andersom schuin), stuur -1..1 = roer (de riem gaat schuin en de boot draait mee).
func update_wrik(parts: Dictionary, actief: bool, wrik: float, stuur: float, dt: float) -> void:
	if not parts.has("riem"):
		return
	var r: Dictionary = parts["riem"]
	var piv: Node3D = r["node"]
	r["mix"] = move_toward(float(r["mix"]), 1.0 if actief else 0.0, dt / 0.8)
	var mix := float(r["mix"])
	parts["wrik_actief"] = mix > 0.5
	if mix <= 0.0:
		piv.transform = r["rust"]
		return
	# vaste slag (tempo), grootte volgt hoe hard je wrikt
	r["slag"] = move_toward(float(r["slag"]), WRIK_SLAG * (0.35 + 0.65 * absf(wrik)) if wrik != 0.0 else 0.0, dt * 0.6)
	var amp := float(r["slag"])
	if amp > 0.0:
		r["fase"] = fmod(float(r["fase"]) + dt * TAU / WRIK_PERIODE, TAU)
	var f := float(r["fase"])
	var theta := 0.35 * stuur + amp * sin(f)                          # + = blad naar stuurboord
	var beta := WRIK_HELLING + 0.04 * (amp / WRIK_SLAG) * sin(2.0 * f) # handvat beschrijft een platte acht
	var d := Vector3(-cos(beta) * cos(theta), -sin(beta), cos(beta) * sin(theta))   # van handvat naar blad
	var zij := Vector3.UP.cross(d).normalized()                         # richting waarin het blad beweegt bij + theta
	var achter := (Vector3(-1.0, 0.0, 0.0) + d * d.x).normalized()      # naar achteren, loodrecht op de riem
	# richting van de bladbeweging (dtheta/dt ~ cos f); bij het keerpunt draait de riem om zijn as
	var richting := clampf(cos(f) * 4.0, -1.0, 1.0) if amp > 0.0 else 0.0
	if wrik != 0.0:
		r["kant"] = move_toward(float(r.get("kant", 1.0)), signf(wrik), dt * 5.0)      # vooruit <-> achteruit: riem omdraaien
	var a := WRIK_INVAL * richting * float(r.get("kant", 1.0))
	var n := (achter * cos(a) + zij * sin(a)).normalized()             # normaal van het blad
	var X := -d                                                          # riem-mesh: +x van blad naar handvat
	var bas := Basis(X, n, X.cross(n))
	var hand := wrikgat - d * WRIK_BINNEN
	var t_wrik := Transform3D(bas, hand)
	piv.transform = (r["rust"] as Transform3D).interpolate_with(t_wrik, mix)
	parts["wrik_hand"] = [hand + d * 0.04, hand + d * 0.17]


## De stuurman staat op het achterdek met het gezicht naar achteren en heeft het handvat in twee handen.
func _wrikker(parts: Dictionary, sl: Sailor, t: float) -> void:
	var h: Array = parts["wrik_hand"]
	var h0: Vector3 = h[0]
	var dek := wrik_dek if sl.mens == null else MensZit.vloer(h0.x + 0.34, wrikgat.z)
	sl.position = Vector3(h0.x + 0.34, dek, wrikgat.z + 0.06 + 0.55 * (h0.z - wrikgat.z))   # stuurboord, achter het wrikgat
	sl.rotation = Vector3(0.0, PI, 0.0)
	sl.pose({"mode": "stand", "t": t})
	sl.hips.position.y = Sailor.HIP_H - 0.05
	for li in range(sl.legs.size()):
		(sl.legs[li]["thigh"] as Node3D).rotation.z = 0.18
		(sl.legs[li]["knee"] as Node3D).rotation.z = -0.32
	sl.chest.rotation.z = -0.32       # voorover, naar de riem toe
	sl.head.rotation.y = 0.0
	sl.neck.rotation.z = 0.15
	var grp := (parts["riem"]["node"] as Node3D).get_parent() as Node3D
	if grp != null and sl.is_inside_tree():
		sl.reach(0, grp.to_global(h[1] if h0.z >= 0.0 else h0))
		sl.reach(1, grp.to_global(h0 if h0.z >= 0.0 else h[1]))


func set_sun_direction(direction: Vector3) -> void:
	_sun_dir = direction
