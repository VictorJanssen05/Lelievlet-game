class_name Sailor
extends Node3D
## A sailor (scout), animated in code — ported from the web version (character.js). What you see is a real human model
## (Mens); the joints and simple shapes here drive its pose and are the fallback when the model is missing.
## Faces +X (like the boat), +Z is its right side, feet at y = 0 when standing, hip joint at HIP_H.
##   var s := Sailor.new(look)      # look: Dictionary, see DEFAULT_LOOK (Sailor.random_look() for a random one)
##   s.pose({"mode": "helm", "lean": 0.3, "t": time})   # stand|wave|walk|run|jump|land|swim|sit|helm|hike|duck
##   s.reach(0, world_point)        # put hand 0 (left) / 1 (right) on a point (two-bone IK), after pose()
## Sailors live on render layer 3 (value 4) so the planar water reflection (cull_mask 1) skips them.

const HIP_H := 0.75
const LAYER := 4
const DETAIL_RANGE := 24.0   # small parts (eyes, thumbs, soles...) are not drawn further away than this
const FAR_RANGE := 170.0     # the whole sailor is not drawn further away than this

const LOOK_SKIN := ["#f7d5bb", "#eab792", "#cd9064", "#94613f", "#5e3b27"]
const LOOK_HAIR := ["kort", "lang", "staart", "krullen", "knot", "kaal", "pony", "stekels"]
const LOOK_HAIRCOL := ["#2a1c13", "#5b3a1f", "#9c6330", "#d8b26a", "#c0442c", "#e7e2d8"]
const LOOK_HAT := ["geen", "pet", "muts", "zonnehoed", "scoutshoed"]
const LOOK_COL := ["#c0392b", "#1f5fa8", "#2e8b57", "#f1c40f", "#e67e22", "#8e44ad", "#1d2b3a", "#ecf0f1", "#16a085", "#d35480"]
const DEFAULT_LOOK := {"skin": 1, "hair": 0, "hairCol": 1, "hat": 1, "hatCol": 1, "jacket": 0, "pants": 6, "vest": true, "das": [3, 1], "shorts": false}

var look: Dictionary = {}
var _m := {}                         # materials
var body: Node3D
var hips: Node3D
var chest: Node3D
var neck: Node3D
var head: Node3D
var legs: Array = []                 # [{thigh, knee}] left, right
var arms: Array = []                 # [{sh, el}] left, right
var _lids: Array[MeshInstance3D] = []
var eyes: Array = []
var mouth: Node3D
var mouth_o: Node3D
var vest: Node3D
var das_tri: Node3D
var das_edge: Node3D
var das_collar: Node3D
var hair_g: Node3D
var hat_g: Node3D
var tail: Node3D = null
var blink_seed := 0.0
var houding := {}                    # wat er het laatst aan pose() gevraagd is
var mens: Mens = null                # echt mens in plaats van de figuur van simpele vormen, zie word_mens()


static func random_look(rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	return {"skin": r.randi() % LOOK_SKIN.size(), "hair": r.randi() % LOOK_HAIR.size(), "hairCol": r.randi() % LOOK_HAIRCOL.size(),
		"hat": r.randi() % LOOK_HAT.size(), "hatCol": r.randi() % LOOK_COL.size(), "jacket": r.randi() % LOOK_COL.size(),
		"pants": r.randi() % LOOK_COL.size(), "vest": r.randf() < 0.7, "das": [r.randi() % LOOK_COL.size(), r.randi() % LOOK_COL.size()],
		"shorts": r.randf() < 0.35}


## fill in missing or broken fields (e.g. an old saved look)
static func clean_look(l) -> Dictionary:
	var o := DEFAULT_LOOK.duplicate(true)
	if l is Dictionary:
		for k in l:
			o[k] = l[k]
	var ok := func(v, n: int) -> int: return int(v) if (v is int or v is float) and int(v) >= 0 and int(v) < n else 0
	o["skin"] = ok.call(o["skin"], LOOK_SKIN.size()); o["hair"] = ok.call(o["hair"], LOOK_HAIR.size())
	o["hairCol"] = ok.call(o["hairCol"], LOOK_HAIRCOL.size()); o["hat"] = ok.call(o["hat"], LOOK_HAT.size())
	o["hatCol"] = ok.call(o["hatCol"], LOOK_COL.size()); o["jacket"] = ok.call(o["jacket"], LOOK_COL.size())
	o["pants"] = ok.call(o["pants"], LOOK_COL.size()); o["vest"] = bool(o["vest"]); o["shorts"] = bool(o["shorts"])
	var d = o["das"]
	o["das"] = [ok.call(d[0], LOOK_COL.size()), ok.call(d[1], LOOK_COL.size())] if d is Array and d.size() >= 2 else [3, 1]
	return o


func _init(look0: Dictionary = {}) -> void:
	blink_seed = randf() * 10.0
	_build()
	set_look(look0)
	word_mens()
	pose({"mode": "stand", "t": 0.0})


## Vervang de figuur door een echt mens (Mens); gebeurt vanzelf bij elke Sailor. De gewrichten hier blijven de
## houding bepalen. False = het model is er niet, dan blijft de figuur van simpele vormen staan.
func word_mens() -> bool:
	if mens == null:
		mens = Mens.maak(self)
		if mens != null:
			body.visible = false
			mens.kleed(look)
			mens.volg()
	return mens != null


# ---------------------------------------------------------------- building
func _mat(col: String, rough: float = 0.75) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(col)
	m.roughness = rough
	return m


func _grp(parent: Node3D, p: Vector3 = Vector3.ZERO) -> Node3D:
	var g := Node3D.new()
	g.position = p
	g.rotation_order = EULER_ORDER_XYZ   # same order as the web version's poses
	parent.add_child(g)
	return g


func _mesh(m: Mesh, mat: Material, parent: Node3D, p: Vector3 = Vector3.ZERO, detail: bool = false, cast: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = p
	mi.layers = LAYER
	mi.visibility_range_end = (DETAIL_RANGE if detail else FAR_RANGE) * float(Grafisch.wil("zicht"))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast and not detail else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _capsule(r: float, len: float) -> CapsuleMesh:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = len + 2.0 * r
	c.radial_segments = 10
	c.rings = 4
	return c


static func _sphere(r: float, seg: int = 12, hemi: bool = false) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * (1.0 if hemi else 2.0)
	s.is_hemisphere = hemi
	s.radial_segments = seg
	s.rings = maxi(4, seg / 2)
	return s


static func _box(x: float, y: float, z: float) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = Vector3(x, y, z)
	return b


static func _cyl(top: float, bottom: float, h: float, seg: int = 12) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return c


static func _torus(r: float, tube: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - tube
	t.outer_radius = r + tube
	t.rings = 16
	t.ring_segments = 6
	return t


# Elliptical sections (depth, height, half-width) follow the ribs and
# shoulders. Share both silhouettes across skins and across boats.
static var _clothing := {}

static func _coat(padded: bool) -> ArrayMesh:
	if _clothing.has(padded):
		return _clothing[padded]
	var profile := [
		Vector3(0.045, 0.038, 0.048), Vector3(0.10, 0.045, 0.125), Vector3(0.132, 0.07, 0.157),
		Vector3(0.14, 0.13, 0.16), Vector3(0.132, 0.20, 0.15),
		Vector3(0.148, 0.34, 0.178), Vector3(0.135, 0.411, 0.202),
		Vector3(0.105, 0.465, 0.186), Vector3(0.069, 0.505, 0.08),
		Vector3(0.037, 0.507, 0.044)]
	const N := 20
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in profile.size():
		var ring: Vector3 = profile[row]
		if padded and row > 0 and row < profile.size() - 1:
			ring.x += 0.032
			ring.z += 0.018
		if padded:
			ring.y += 0.005 if row > 4 else -0.005
		for i in N:
			var a := TAU * i / N
			st.add_vertex(Vector3(ring.x * cos(a), ring.y, ring.z * sin(a)))
			if row > 0:
				var j := row * N + i
				var k := row * N + (i + 1) % N
				for idx in [j - N, k - N, j, j, k - N, k]:
					st.add_index(idx)
	st.generate_normals()
	_clothing[padded] = st.commit()
	return _clothing[padded]


# Narrow the jaw below the cheekbones and bring the chin forward.
# All sailors share this mesh, including the character editor.
static var _face_mesh: ArrayMesh

static func _face() -> ArrayMesh:
	if _face_mesh != null:
		return _face_mesh
	var arrays := _sphere(0.19, 32).surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	for i in vertices.size():
		var v := vertices[i]
		var jaw := smoothstep(0.038, 0.19, -v.y)
		var chin := smoothstep(0.11, 0.19, -v.y)
		v.x += 0.028 * jaw + 0.044 * chin
		v.z *= 1.0 - 0.20 * jaw
		vertices[i] = v
		var n := normals[i]
		n.y += (0.32 * jaw + 0.38 * chin) * n.x
		n.z /= 1.0 - 0.20 * jaw
		normals[i] = n.normalized()
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	_face_mesh = ArrayMesh.new()
	_face_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _face_mesh


# The existing pose and two-bone IK remain the control rig. A single skeleton
# deforms the cloth, so the outside of an elbow stays continuous when steering.
var rig: Skeleton3D
var _drivers: Array[Node3D] = []
static var _sleeves: ArrayMesh
static var _pants: ArrayMesh


func _joint(label: String, driver: Node3D, parent_index: int) -> void:
	var i := _drivers.size()
	_drivers.append(driver)
	rig.add_bone(label)
	rig.set_bone_parent(i, parent_index)
	rig.set_bone_rest(i, driver.transform)
	rig.set_bone_pose(i, driver.transform)


func _sync_rig() -> void:
	if rig == null:
		return
	rig.set_bone_pose_scale(0, chest.scale)
	for i in _drivers.size():
		rig.set_bone_pose_rotation(i, _drivers[i].quaternion)


static func _limbs(sleeve: bool) -> ArrayMesh:
	# Pairs of distance from shoulder/hip and cloth radius, in metres.
	var sections := [
		Vector2(-0.049,0.004),Vector2(-0.038,0.037),Vector2(-0.010,0.059),
		Vector2(0.038,0.065),Vector2(0.095,0.058),Vector2(0.157,0.055),
		Vector2(0.203,0.051),Vector2(0.223,0.055),Vector2(0.245,0.050),
		Vector2(0.26,0.054),Vector2(0.282,0.050),Vector2(0.307,0.053),
		Vector2(0.356,0.050),Vector2(0.402,0.044),Vector2(0.438,0.041),
		Vector2(0.455,0.046),Vector2(0.476,0.035)]
	if not sleeve:
		sections = [
			Vector2(-0.045,0.025),Vector2(-0.010,0.070),Vector2(0.055,0.085),
			Vector2(0.13,0.082),Vector2(0.21,0.076),Vector2(0.26,0.068),
			Vector2(0.295,0.065),Vector2(0.315,0.069),Vector2(0.34,0.068)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 12
	for side in 2:
		var joint := (2 if sleeve else 6) + side * 2
		var pivot := 0.26 if sleeve else 0.34
		var z := (0.215 if sleeve else 0.085) * (side * 2 - 1)
		for row in sections.size():
			var ring: Vector2 = sections[row]
			var weight := smoothstep(pivot - 0.055, pivot + 0.055, ring.x)
			for i in N:
				var a := TAU * i / N
				var r := ring.y * (1.0 + 0.035 * sin(3.0 * a + row * 1.6))
				st.set_bones(PackedInt32Array([joint, joint + 1, 0, 0]))
				st.set_weights(PackedFloat32Array([1.0 - weight, weight, 0.0, 0.0]))
				st.add_vertex(Vector3(r * cos(a), (0.44 if sleeve else 0.0) - ring.x, z + r * sin(a)))
				if row > 0:
					var j := (side * sections.size() + row) * N
					var k := j + (i + 1) % N
					j += i
					for idx in [j - N, j, k - N, j, k, k - N]:
						st.add_index(idx)
	st.generate_normals()
	return st.commit()


func _rig_clothing() -> void:
	rig = Skeleton3D.new()
	rig.name = "Skeleton3D"
	hips.add_child(rig)
	_joint("Spine", chest, -1)
	_joint("Neck", neck, 0)
	for i in 2:
		var side := "Left" if i == 0 else "Right"
		_joint(side + "UpperArm", arms[i]["sh"], 0)
		_joint(side + "LowerArm", arms[i]["el"], 2 + i * 2)
	for i in 2:
		var side := "Left" if i == 0 else "Right"
		_joint(side + "UpperLeg", legs[i]["thigh"], -1)
		_joint(side + "LowerLeg", legs[i]["knee"], 6 + i * 2)
	if _sleeves == null:
		_sleeves = _limbs(true)
		_pants = _limbs(false)
	var skin := rig.create_skin_from_rest_transforms()
	for part in [_mesh(_sleeves, _m["jacket"], rig), _mesh(_pants, _m["pants"], rig)]:
		part.skeleton = NodePath("..")
		part.skin = skin
		part.custom_aabb = AABB(Vector3(-0.8,-0.85,-0.9), Vector3(1.6,1.95,1.8))


func _build() -> void:
	for k in ["skin", "hair", "hat", "jacket", "pants", "shin", "das1", "das2"]:
		_m[k] = _mat("#ffffff", 0.75)
	_m["vest"] = _mat("#ed631e", 0.64)
	for key in ["jacket", "vest", "pants", "hat"]:
		var fabric: StandardMaterial3D = _m[key]
		fabric.rim_enabled = true
		fabric.rim = 0.15
		fabric.rim_tint = 0.7
		fabric.metallic_specular = 0.26
	_m["shoe"] = _mat("#2b2622", 0.6)
	_m["sole"] = _mat("#f1efe8", 0.7)
	_m["eye"] = _mat("#31231d", 0.21)
	_m["sclera"] = _mat("#d7cbba", 0.45)
	_m["white"] = _mat("#ffffff", 0.2)
	_m["mouth"] = _mat("#7a3326", 0.8)
	_m["strap"] = _mat("#1d1d1d", 0.7)
	var metal := _mat("#c9c3b5", 0.35)
	metal.metallic = 0.7
	_m["metal"] = metal
	body = _grp(self)
	hips = _grp(body, Vector3(0, HIP_H, 0))
	var pelvis := _mesh(_sphere(0.15, 14), _m["pants"], hips)
	pelvis.scale = Vector3(0.85, 0.6, 1.05)
	var belt := _mesh(_torus(0.135, 0.022), _m["strap"], hips, Vector3(0, 0.045, 0), true)
	belt.scale = Vector3(0.92, 1, 1.08)
	_mesh(_box(0.02, 0.045, 0.06), _m["metal"], hips, Vector3(0.128, 0.045, 0), true)
	for sd in [-1.0, 1.0]:                       # -1 = left (-z), +1 = right (+z)
		var thigh := _grp(hips, Vector3(0, 0, sd * 0.085))
		var knee := _grp(thigh, Vector3(0, -0.34, 0))
		_mesh(_capsule(0.062, 0.24), _m["shin"], knee, Vector3(0, -0.17, 0))
		_mesh(_box(0.17, 0.075, 0.105), _m["shoe"], knee, Vector3(0.02, -0.365, 0))
		var toe := _mesh(_sphere(0.056, 12), _m["shoe"], knee, Vector3(0.1, -0.375, 0), true)
		toe.scale = Vector3(1.1, 0.72, 0.95)
		_mesh(_box(0.235, 0.026, 0.115), _m["sole"], knee, Vector3(0.04, -0.41, 0), true)
		legs.append({"thigh": thigh, "knee": knee})
	chest = _grp(hips, Vector3(0, 0.02, 0))
	_mesh(_coat(false), _m["jacket"], chest)
	_mesh(_box(0.018, 0.32, 0.012), _m["strap"], chest, Vector3(0.142, 0.25, 0), true)
	_mesh(_torus(0.075, 0.03), _m["jacket"], chest, Vector3(0, 0.5, 0), true)
	vest = _grp(chest)
	_mesh(_coat(true), _m["vest"], vest)
	_mesh(_cyl(0.181, 0.181, 0.038, 24), _m["strap"], vest, Vector3(0, 0.2, 0))
	_mesh(_box(0.016, 0.045, 0.056), _m["metal"], vest, Vector3(0.184, 0.2, 0), true)
	_mesh(_box(0.02, 0.30, 0.013), _m["strap"], vest, Vector3(0.175, 0.25, 0), true)
	for sd in [-1.0, 1.0]:
		var tape := _mesh(_box(0.014, 0.071, 0.042), _m["sole"], vest, Vector3(0.161, 0.364, sd * 0.084), true)
		tape.rotation.y = -sd * 0.40
		tape.rotation.z = 0.13
		var sh := _grp(chest, Vector3(0, 0.42, sd * 0.215))
		var el := _grp(sh, Vector3(0, -0.26, 0))
		_mesh(_cyl(0.048, 0.042, 0.034), _m["strap"], el, Vector3(0, -0.216, 0), true)
		var hand := _mesh(_sphere(0.05, 12), _m["skin"], el, Vector3(0, -0.255, 0))
		hand.scale = Vector3(0.77, 1.04, 0.55)
		var th := _mesh(_sphere(0.022, 8), _m["skin"], el, Vector3(0.03, -0.235, -sd * 0.012), true)
		th.scale = Vector3(0.77, 1.32, 0.73)
		arms.append({"sh": sh, "el": el})
	neck = _grp(chest, Vector3(0, 0.5, 0))
	_mesh(_cyl(0.05, 0.055, 0.08, 10), _m["skin"], neck, Vector3(0, 0.04, 0))
	head = _grp(neck, Vector3(0, 0.165, 0))
	head.scale = Vector3(0.59, 0.74, 0.53)
	var hd := _mesh(_face(), _m["skin"], head)
	hd.scale = Vector3(1, 0.98, 0.96)
	for sd in [-1.0, 1.0]:
		var lid := _mesh(_sphere(0.017, 12), _m["sclera"], head, Vector3(0.176, 0.018, sd * 0.054), true, false)
		lid.scale = Vector3(0.52, 0.59, 1.43)
		lid.rotation.y = -sd * 0.31
		_lids.append(lid)
		var e := _mesh(_sphere(0.012, 12), _m["eye"], head, Vector3(0.182, 0.018, sd * 0.054), true, false)
		e.scale = Vector3(0.49, 0.76, 0.96)
		eyes.append(e)
		eyes.append(_mesh(_sphere(0.003, 6), _m["white"], head, Vector3(0.187, 0.021, sd * 0.054 - 0.003), true, false))
		var br := _mesh(_box(0.009, 0.007, 0.055), _m["hair"], head, Vector3(0.175, 0.044, sd * 0.055), true, false)
		br.rotation = Vector3(sd * 0.13, -sd * 0.30, 0.0)
		var ear := _mesh(_sphere(0.036, 10), _m["skin"], head, Vector3(-0.01, 0, sd * 0.185), true)
		ear.scale = Vector3(0.5, 1, 0.5)
	var nose := _mesh(_sphere(0.021, 10), _m["skin"], head, Vector3(0.185, -0.012, 0), true, false)
	nose.scale = Vector3(0.84, 1.6, 0.84)
	nose.rotation.z = 0.31
	for sd in [-1,1]:
		var wing := _mesh(_sphere(0.011, 8), _m["skin"], head, Vector3(0.188, -0.034, sd * 0.014), true, false)
		wing.scale.y = 0.74
	# smile: a thin curved line from three short pieces
	mouth = _grp(head, Vector3(0.18, -0.066, 0))
	for i in 3:
		var a := (i - 1) * 0.29
		var seg := _mesh(_capsule(0.004, 0.023), _m["mouth"], mouth, Vector3(0, 0.003 * absf(i - 1.0), (i - 1) * 0.024), true, false)
		seg.rotation = Vector3(PI / 2 - a, 0, 0)
	mouth_o = _mesh(_sphere(0.026, 10), _m["mouth"], head, Vector3(0.179, -0.078, 0), true, false)
	mouth_o.scale = Vector3(0.5, 1.2, 1)
	mouth_o.visible = false
	# scouting neckerchief: collar + triangle on the back (two colours) + woggle in front
	var das := _grp(chest, Vector3(0, 0.47, 0))
	das_collar = _mesh(_torus(0.085, 0.024), _m["das1"], das)
	das_tri = _mesh(_cyl(0.0, 0.15, 0.26, 3), _m["das1"], das, Vector3(-0.13, -0.11, 0))
	das_tri.rotation = Vector3(0, 0, PI - 0.2)
	das_tri.scale = Vector3(0.18, 1, 1)
	das_edge = _mesh(_cyl(0.0, 0.155, 0.27, 3), _m["das2"], das, Vector3(-0.137, -0.112, 0))
	das_edge.rotation = Vector3(0, 0, PI - 0.2)
	das_edge.scale = Vector3(0.12, 1, 1)
	var wog := _mesh(_torus(0.025, 0.012), _m["das2"], das, Vector3(0.1, -0.06, 0), true)
	wog.rotation.z = PI / 2
	hair_g = _grp(head)
	hat_g = _grp(head)
	_rig_clothing()


func set_look(l0: Dictionary) -> void:
	var l := clean_look(l0)
	look = l
	if mens != null:
		mens.kleed(l)
	(_m["skin"] as StandardMaterial3D).albedo_color = Color.html(LOOK_SKIN[l["skin"]])
	(_m["hair"] as StandardMaterial3D).albedo_color = Color.html(LOOK_HAIRCOL[l["hairCol"]])
	(_m["hat"] as StandardMaterial3D).albedo_color = Color.html(LOOK_COL[l["hatCol"]])
	(_m["jacket"] as StandardMaterial3D).albedo_color = Color.html(LOOK_COL[l["jacket"]])
	(_m["pants"] as StandardMaterial3D).albedo_color = Color.html(LOOK_COL[l["pants"]])
	(_m["shin"] as StandardMaterial3D).albedo_color = Color.html(LOOK_SKIN[l["skin"]] if l["shorts"] else LOOK_COL[l["pants"]])
	(_m["das1"] as StandardMaterial3D).albedo_color = Color.html(LOOK_COL[l["das"][0]])
	(_m["das2"] as StandardMaterial3D).albedo_color = Color.html(LOOK_COL[l["das"][1]])
	vest.visible = l["vest"]
	das_tri.position.x = -0.19 if l["vest"] else -0.13
	das_edge.position.x = das_tri.position.x - 0.007
	das_collar.scale = Vector3.ONE * (1.4 if l["vest"] else 1.0)
	for c in hair_g.get_children():
		c.queue_free()
		hair_g.remove_child(c)
	for c in hat_g.get_children():
		c.queue_free()
		hat_g.remove_child(c)
	tail = null
	var style: String = LOOK_HAIR[l["hair"]]
	var hat: String = LOOK_HAT[l["hat"]]
	if style != "kaal":
		var cap := _mesh(_sphere(0.2, 22, true), _m["hair"], hair_g, Vector3(-0.012, 0.012, 0))
		cap.rotation.z = 0.32
		if hat != "geen":
			cap.scale = Vector3(0.96, 0.88, 0.96)
	match style:
		"lang":
			var b := _mesh(_capsule(0.13, 0.2), _m["hair"], hair_g, Vector3(-0.1, -0.14, 0))
			b.scale = Vector3(0.7, 1, 1.3)
		"staart":
			tail = _mesh(_capsule(0.055, 0.22), _m["hair"], hair_g, Vector3(-0.24, -0.05, 0))
			tail.rotation.z = -0.5
		"knot":
			_mesh(_sphere(0.085, 12), _m["hair"], hair_g, Vector3(-0.1, 0.17, 0))
		"krullen":
			for i in 11:
				var a := float(i) / 11.0 * TAU
				_mesh(_sphere(0.07, 10), _m["hair"], hair_g, Vector3(-0.03 + cos(a) * 0.15 * (0.6 if cos(a) > 0.3 else 1.0), 0.1 + (i % 2) * 0.05, sin(a) * 0.16), true)
		"pony":
			var f := _mesh(_sphere(0.2, 18, true), _m["hair"], hair_g, Vector3(0.03, 0.0, 0))
			f.rotation.z = -0.95
			f.scale = Vector3(0.75, 0.55, 0.95)
		"stekels":
			for i in 9:
				var a := float(i) / 9.0 * TAU
				var s := _mesh(_cyl(0.0, 0.045, 0.12, 6), _m["hair"], hair_g, Vector3(-0.02 + cos(a) * 0.09, 0.19, sin(a) * 0.09))
				s.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	match hat:
		"pet":
			_mesh(_sphere(0.205, 22, true), _m["hat"], hat_g, Vector3(0, 0.068, 0)).scale.y = 0.81
			var brim := _mesh(_cyl(0.13, 0.13, 0.018, 18), _m["hat"], hat_g, Vector3(0.137, 0.084, 0))
			brim.scale = Vector3(1.2, 1, 0.9)
			brim.rotation.z = -0.085
		"muts":
			var bean := _mesh(_sphere(0.205, 22, true), _m["hat"], hat_g)
			bean.position.y = 0.055
			bean.scale = Vector3(1, 1.12, 1)
			_mesh(_sphere(0.06, 10), _m["white"], hat_g, Vector3(0, 0.27, 0))
		"zonnehoed":
			_mesh(_sphere(0.205, 22, true), _m["hat"], hat_g, Vector3(0, 0.062, 0))
			_mesh(_cyl(0.33, 0.33, 0.016, 26), _m["hat"], hat_g, Vector3(0, 0.06, 0))
		"scoutshoed":
			_mesh(_cyl(0.34, 0.34, 0.016, 26), _m["hat"], hat_g, Vector3(0, 0.075, 0))
			var crown := _mesh(_cyl(0.13, 0.2, 0.17, 4), _m["hat"], hat_g, Vector3(0, 0.17, 0))
			crown.rotation.y = PI / 4
			_mesh(_cyl(0.205, 0.205, 0.035, 22), _m["strap"], hat_g, Vector3(0, 0.1, 0))


# ---------------------------------------------------------------- posing
func _reset_pose() -> void:
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	hips.position = Vector3(0, HIP_H, 0)
	hips.rotation = Vector3.ZERO
	chest.rotation = Vector3.ZERO
	chest.scale = Vector3.ONE
	neck.rotation = Vector3.ZERO
	head.rotation = Vector3.ZERO
	for l in legs:
		(l["thigh"] as Node3D).rotation = Vector3.ZERO
		(l["knee"] as Node3D).rotation = Vector3.ZERO
	for a in arms:
		(a["sh"] as Node3D).rotation = Vector3.ZERO
		(a["el"] as Node3D).rotation = Vector3.ZERO


func _arms_down(out: float = 0.08) -> void:
	arms[0]["sh"].rotation.x = out
	arms[1]["sh"].rotation.x = -out
	arms[0]["el"].rotation.z = 0.15
	arms[1]["el"].rotation.z = 0.15


## rotations around z = swing forward (+) / back, around x = sideways (+ moves a limb to -z)
func pose(st: Dictionary) -> void:
	_reset_pose()
	houding = st
	var t := float(st.get("t", 0.0))
	var ph := float(st.get("phase", 0.0))
	var lean := float(st.get("lean", 0.0))
	var mode: String = st.get("mode", "stand")
	var L: Dictionary = legs[0]
	var R: Dictionary = legs[1]
	var AL: Dictionary = arms[0]
	var AR: Dictionary = arms[1]
	# blinking, sometimes twice
	var bl := fmod(t + blink_seed, 4.3)
	var blink := 0.12 if bl < 0.13 or (blink_seed > 5.0 and bl > 2.1 and bl < 2.2) else 1.0
	for lid in _lids:
		lid.scale.y = 0.59 * blink
	for i in eyes.size():
		eyes[i].scale.y = (0.76 if i % 2 == 0 else 1.0) * blink
	var mood: String = st.get("mood", "happy" if mode == "wave" else ("oh" if mode in ["swim", "jump"] else ""))
	mouth.visible = mood != "oh"
	mouth_o.visible = mood == "oh"
	mouth.scale = Vector3(1, 1.7, 1.25) if mood == "happy" else Vector3.ONE
	if tail != null:
		var sw := 0.35 if mode == "run" else (0.18 if mode == "walk" else 0.04)
		tail.rotation.z = -0.5 + absf(sin(ph)) * sw * 0.8
		tail.rotation.x = sin(ph) * sw
	match mode:
		"walk", "run":
			var run := mode == "run"
			var a := clampf(float(st.get("speed", 0.0)) / (3.2 if run else 1.5), 0.0, 1.25) * (1.25 if run else 1.0)
			L["thigh"].rotation.z = sin(ph) * 0.55 * a
			R["thigh"].rotation.z = -sin(ph) * 0.55 * a
			L["knee"].rotation.z = -a * (0.12 + 0.8 * maxf(0.0, cos(ph)))
			R["knee"].rotation.z = -a * (0.12 + 0.8 * maxf(0.0, -cos(ph)))
			_arms_down(0.1)
			AL["sh"].rotation.z = -sin(ph) * 0.5 * a
			AR["sh"].rotation.z = sin(ph) * 0.5 * a
			AL["el"].rotation.z = 0.25 + (0.9 if run else 0.2) * a
			AR["el"].rotation.z = AL["el"].rotation.z
			hips.position.y = HIP_H - 0.02 * a + absf(cos(ph)) * 0.035 * a
			hips.rotation.y = sin(ph) * 0.12 * a
			chest.rotation.z = -0.06 * a - (0.12 if run else 0.0)
			chest.rotation.y = -sin(ph) * 0.18 * a
			head.rotation.z = 0.05 * a
		"jump":
			L["thigh"].rotation.z = 0.7; R["thigh"].rotation.z = 0.2
			L["knee"].rotation.z = -1.0; R["knee"].rotation.z = -0.5
			AL["sh"].rotation.z = 2.4; AR["sh"].rotation.z = 2.4
			AL["sh"].rotation.x = 0.3; AR["sh"].rotation.x = -0.3
		"land":
			L["thigh"].rotation.z = 0.7; R["thigh"].rotation.z = 0.7
			L["knee"].rotation.z = -1.2; R["knee"].rotation.z = -1.2
			hips.position.y = HIP_H - 0.14
			chest.rotation.z = -0.25
			_arms_down(0.3)
		"duw":    # de kar duwen: voorover, armen gestrekt vooruit, benen lopen
			var tred := float(st.get("speed", 0.0)) * 0.45
			body.rotation.z = -0.22
			L["thigh"].rotation.z = 0.15 + sin(ph) * tred
			R["thigh"].rotation.z = 0.15 - sin(ph) * tred
			L["knee"].rotation.z = -0.15 - tred * (0.2 + maxf(0.0, cos(ph)))
			R["knee"].rotation.z = -0.15 - tred * (0.2 + maxf(0.0, -cos(ph)))
			chest.rotation.z = -0.12
			neck.rotation.z = 0.25
			AL["sh"].rotation.z = 1.55; AR["sh"].rotation.z = 1.55
			AL["el"].rotation.z = 0.2; AR["el"].rotation.z = 0.2
		"klus":   # voorovergebogen aan het werk; de handen gaan daarna met reach() naar het werk
			var druk := sin(ph)
			hips.position.y = HIP_H - 0.02
			hips.rotation.y = 0.05 * druk
			L["thigh"].rotation.z = 0.14; R["thigh"].rotation.z = -0.10
			L["knee"].rotation.z = -0.14; R["knee"].rotation.z = -0.06
			chest.rotation.z = -0.24 - 0.26 * float(st.get("diep", 0.0)) + 0.02 * druk
			neck.rotation.z = -0.16
			head.rotation.y = 0.10 * sin(t * 0.6)
			_arms_down(0.15)
		"buk":    # door de knieen, romp voorover; met speed schuifel je
			var d := float(st.get("diep", 1.0))
			var stap := clampf(float(st.get("speed", 0.0)) / 1.5, 0.0, 1.0)
			body.position.x = -0.10 * d
			hips.position.y = HIP_H - 0.36 * d
			for i in 2:
				var s := sin(ph) * (1.0 if i == 0 else -1.0)
				var c := maxf(0.0, cos(ph) * (1.0 if i == 0 else -1.0))
				legs[i]["thigh"].rotation.z = 1.42 * d + s * 0.30 * stap
				legs[i]["knee"].rotation.z = -1.85 * d - c * 0.35 * stap
				legs[i]["thigh"].rotation.x = (0.16 if i == 0 else -0.16) * d
			chest.rotation.z = -0.42 * d
			neck.rotation.z = 0.30 * d
			_arms_down(0.12)
			AL["sh"].rotation.z = 0.75 * d; AR["sh"].rotation.z = 0.75 * d
			AL["el"].rotation.z = 0.15 + 0.55 * d; AR["el"].rotation.z = 0.15 + 0.55 * d
		"trek":   # touwtrekken: achterover hangen, kont naar achteren, om de beurt een voet verzetten
			var kracht := float(st.get("kracht", 1.0))      # 0 = klaarstaan, 1 = vol trekken
			var stap := float(st.get("speed", 0.0)) * 0.5
			body.rotation.z = 0.12 + 0.30 * kracht
			L["thigh"].rotation.z = 0.45 + sin(ph) * stap
			R["thigh"].rotation.z = 0.15 - sin(ph) * stap
			L["knee"].rotation.z = -0.35 - stap * maxf(0.0, cos(ph))
			R["knee"].rotation.z = -0.55 - stap * maxf(0.0, -cos(ph))
			hips.position.y = HIP_H - 0.07
			chest.rotation.z = -0.25 + 0.12 * kracht
			neck.rotation.z = -0.15 * kracht
			AL["sh"].rotation.z = 1.2; AR["sh"].rotation.z = 1.2
			AL["el"].rotation.z = 0.25; AR["el"].rotation.z = 0.25
		"swim":
			if float(st.get("speed", 0.0)) > Mens.CRAWL_VANAF:
				body.rotation.z = -1.25
				head.rotation.z = 0.9
				AL["sh"].rotation.z = -fmod(ph, TAU); AR["sh"].rotation.z = -fmod(ph + PI, TAU)
				AL["el"].rotation.z = 0.3; AR["el"].rotation.z = 0.3
				L["thigh"].rotation.z = sin(ph * 2.0) * 0.25; R["thigh"].rotation.z = -sin(ph * 2.0) * 0.25
			else:      # watertrappelen: rechtop, hoofd boven water, armen heen en weer voor je langs
				body.position.y = -0.86 + sin(t * 3.0) * 0.02
				chest.rotation.z = -0.12
				neck.rotation.z = 0.10
				for i in 2:
					var kant := 1.0 if i == 0 else -1.0
					var slag := t * 3.6 + (0.0 if i == 0 else PI)
					legs[i]["thigh"].rotation.z = 0.62 + sin(slag) * 0.38
					legs[i]["thigh"].rotation.x = kant * 0.18
					legs[i]["knee"].rotation.z = -0.95 - cos(slag) * 0.45
					arms[i]["sh"].rotation.z = 0.95 + sin(t * 3.0) * 0.08
					arms[i]["sh"].rotation.x = kant * (0.42 + sin(t * 3.0) * 0.38)
					arms[i]["el"].rotation.z = 0.55
		"sit", "helm", "hike":
			L["thigh"].rotation.z = 1.45; R["thigh"].rotation.z = 1.45
			L["knee"].rotation.z = -1.35; R["knee"].rotation.z = -1.35
			if bool(st.get("swing", false)):
				L["knee"].rotation.z += sin(t * 2.1) * 0.35
				R["knee"].rotation.z += sin(t * 2.1 + 2.2) * 0.35
			L["thigh"].rotation.x = 0.12; R["thigh"].rotation.x = -0.12
			chest.rotation.z = -0.05 if mode == "sit" else lean   # + = leaning back (out over the side)
			neck.rotation.z = -lean * 0.6
			if mode == "helm":
				AL["sh"].rotation.z = 0.6; AL["el"].rotation.z = 0.5
				AR["sh"].rotation.z = 1.1; AR["el"].rotation.z = 0.9; AR["sh"].rotation.x = 0.25
			elif mode == "hike":
				AL["sh"].rotation.z = 0.9; AR["sh"].rotation.z = 0.9
				AL["el"].rotation.z = 0.7; AR["el"].rotation.z = 0.7
				AL["sh"].rotation.x = 0.15; AR["sh"].rotation.x = -0.15
			else:
				_arms_down(0.12)
			# Keep the pelvis planted. Counter the heel and alternate between
			# watching the course and a brief glance up at the sail.
			var cycle := t * 1.63 + blink_seed
			var glance := smoothstep(0.67, 0.99, sin(t * 0.57 + blink_seed))
			chest.rotation.z += 0.014 * sin(cycle)
			chest.rotation.y = 0.046 * sin(cycle * 0.51)
			neck.rotation.z += 0.18 * glance - 0.01 * sin(cycle)
			head.rotation.y = sin(t * 0.42 + blink_seed) * 0.23 + 0.19 * glance
			head.rotation.x = -0.04 * sin(cycle * 0.51)
			if mode != "sit":
				L["knee"].rotation.z -= 0.10 + lean * 0.13
				R["thigh"].rotation.z += 0.06 + lean * 0.08
		"duck":   # crossing the boat during a tack or gybe: low, under the boom
			L["thigh"].rotation.z = 1.9; R["thigh"].rotation.z = 1.9
			L["knee"].rotation.z = -2.3; R["knee"].rotation.z = -2.3
			L["thigh"].rotation.x = 0.15; R["thigh"].rotation.x = -0.15
			chest.rotation.z = -0.6; neck.rotation.z = 0.45
			AL["sh"].rotation.z = 0.9; AR["sh"].rotation.z = 0.9
			AL["el"].rotation.z = 0.6; AR["el"].rotation.z = 0.6
			AL["sh"].rotation.x = 0.2; AR["sh"].rotation.x = -0.2
		"wave":
			_arms_down(0.1)
			AR["sh"].rotation.x = -2.5
			AR["el"].rotation.x = sin(t * 10.0) * 0.55
			AR["el"].rotation.z = 0.2
			head.rotation.z = 0.08; head.rotation.x = 0.12
			if bool(st.get("seated", false)):
				L["thigh"].rotation.z = 1.45; R["thigh"].rotation.z = 1.45
				L["knee"].rotation.z = -1.35; R["knee"].rotation.z = -1.35
		_:  # stand: breathing, looking around and shifting weight from one leg to the other
			hips.rotation.x = sin(t * 0.45) * 0.04
			L["knee"].rotation.z = -maxf(0.0, sin(t * 0.45)) * 0.12
			R["knee"].rotation.z = -maxf(0.0, -sin(t * 0.45)) * 0.12
			_arms_down(0.1)
			chest.scale.y = 1.0 + sin(t * 2.2) * 0.012
			head.rotation.y = sin(t * 0.35) * 0.35
			head.rotation.z = sin(t * 0.23) * 0.06
	if mood == "oh" and blink == 1.0:
		for i in range(0, eyes.size(), 2):
			eyes[i].scale.y = 1.05
	if mens != null:
		mens.vuil = true             # overnemen bij reach() of aan het eind van dit beeldje
	else:
		_sync_rig()


## put hand i (0 = left, 1 = right) on a world point (two-bone IK); call after pose()
func reach(i: int, world: Vector3) -> void:
	if not is_inside_tree():
		return
	if mens != null:
		if mens.vuil:
			mens.volg()
		mens.hand(i, to_local(world), 1.0)
		return
	var A: Dictionary = arms[i]
	var sh: Node3D = A["sh"]
	var el: Node3D = A["el"]
	var v: Vector3 = chest.to_local(world) - sh.position
	var l1 := 0.26
	var l2 := 0.255
	var d := clampf(v.length(), 0.1, l1 + l2 - 0.005)
	var dir := v.normalized()
	if dir.length() < 0.5:
		return
	var down := Vector3(0, -1, 0)
	sh.quaternion = Quaternion(down, dir) if absf(down.dot(dir)) < 0.9999 else Quaternion.IDENTITY
	var a := acos(clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0))
	var e := PI - acos(clampf((l1 * l1 + l2 * l2 - d * d) / (2.0 * l1 * l2), -1.0, 1.0))
	sh.rotate_object_local(Vector3(0, 0, 1), -a)
	el.rotation = Vector3(0, 0, e)
	rig.set_bone_pose_rotation(2 + 2 * i, sh.quaternion)
	rig.set_bone_pose_rotation(3 + 2 * i, el.quaternion)


## world position of hand i
func hand_position(i: int) -> Vector3:
	if mens != null:
		return to_global(mens.palm_plek(i))
	return (arms[i]["el"] as Node3D).to_global(Vector3(0, -0.255, 0))


## place the sailor on the side deck of a boat at station x (boat-local), side -1..1 (port..starboard)
## mode: helm | hike | sit (| duck is chosen automatically while crossing). `model` = ModelData (hull_hb/hull_ys/xs/hl).
func seat_on(model, x: float, side: float, mode: String, t: float, heel: float = 0.0, z_override = null) -> void:
	var tt := clampf((x - model.xs) / model.hl, 0.04, 0.96)
	var w: float = model.hull_hb(tt) - 0.14
	var ys: float = model.hull_ys(tt) - 0.04
	var crossing := absf(side) < 0.7 and mode != "sit"
	if crossing:
		mode = "duck"
	var z: float = side * w if z_override == null else float(z_override)
	position = Vector3(x, ys - HIP_H - (0.22 if crossing else 0.0), z)
	rotation = Vector3(0, side * (PI / 2 - 0.45), 0)   # facing in and a bit forward; crossing over = facing forward
	var lean := 0.0 if mode == "sit" else clampf(0.12 + absf(heel) * 1.3, 0.0, 0.75) * absf(side)
	pose({"mode": mode, "lean": lean, "t": t})
