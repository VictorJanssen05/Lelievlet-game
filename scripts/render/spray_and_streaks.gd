class_name SprayAndStreaks
extends Node3D
## Bow water spray droplets (MultiMesh) and drifting airborne wind streaks around the camera.

const SPRAY_N := 160
const STREAKS_N := 200

var _spray_mm: MultiMesh
var _spray_data: Array = []
var _spray_idx: int = 0
var _last_vy: float = 0.0

var _spray_mi: MultiMeshInstance3D
var _romp := RompSpetters.new()
var _streaks_mi: MeshInstance3D
var _streaks_im: ImmediateMesh
var _streaks_mat: StandardMaterial3D
var _streak_data: Array = []


func setup(env: EnvState) -> void:
	# ---- Bow Spray MultiMesh ----
	var drop := SphereMesh.new()
	drop.radius = 0.012
	drop.height = 0.034
	drop.radial_segments = 6
	drop.rings = 4
	var smat := StandardMaterial3D.new()
	smat.roughness = 0.26
	smat.albedo_color = Color(0.88, 0.95, 1.0, 0.48)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.no_depth_test = false
	drop.material = smat

	_spray_mm = MultiMesh.new()
	_spray_mm.transform_format = MultiMesh.TRANSFORM_3D
	_spray_mm.mesh = drop
	_spray_mm.instance_count = SPRAY_N
	for i in range(SPRAY_N):
		_spray_data.append({"p": Vector3(0.0, -999.0, 0.0), "v": Vector3.ZERO, "life": 0.0})
		_spray_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, -999.0, 0.0)))

	var spray_mmi := MultiMeshInstance3D.new()
	spray_mmi.name = "BowSpray"
	spray_mmi.multimesh = _spray_mm
	spray_mmi.extra_cull_margin = 500.0
	spray_mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray_mmi)
	_spray_mi = spray_mmi
	add_child(_romp)

	# ---- Wind Streaks ImmediateMesh ----
	_streaks_im = ImmediateMesh.new()
	_streaks_mat = StandardMaterial3D.new()
	_streaks_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_streaks_mat.albedo_color = Color(1.0, 1.0, 1.0, 0.10)
	_streaks_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_streaks_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_streaks_mi = MeshInstance3D.new()
	_streaks_mi.name = "WindStreaks"
	_streaks_mi.mesh = _streaks_im
	_streaks_mi.material_override = _streaks_mat
	_streaks_mi.extra_cull_margin = 500.0
	_streaks_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_streaks_mi)

	for _i in range(STREAKS_N):
		_streak_data.append({
			"x": (env.rnd() - 0.5) * 80.0,
			"y": 0.5 + env.rnd() * 7.0,
			"z": (env.rnd() - 0.5) * 80.0,
			"l": 0.6 + env.rnd() * 1.6,
		})
	Grafisch.luister(_pas_beeld_toe)


## Beeldinstellingen (scripts/core/beeld_lijst.gd), ook tijdens het spelen.
func _pas_beeld_toe() -> void:
	_spray_mi.visible = Grafisch.wil("spetters")
	_romp.visible = _spray_mi.visible
	_streaks_mi.visible = Grafisch.wil("windstrepen")


func _emit_spray(count: int, bx: float, bz: float, fx: float, fz: float, spd: float, env: EnvState) -> void:
	for _i in range(count):
		_spray_idx = (_spray_idx + 1) % SPRAY_N
		var p: Dictionary = _spray_data[_spray_idx]
		var s := 1.0 if env.rnd() < 0.5 else -1.0
		var lat := 0.6 + env.rnd() * 0.4
		p["p"] = Vector3(bx + fx * (1.6 + env.rnd() * 0.6) - fz * s * lat, 0.15, bz + fz * (1.6 + env.rnd() * 0.6) + fx * s * lat)
		p["v"] = Vector3(fx * spd * 0.5 - fz * s * (0.8 + env.rnd() * 1.4), 1.2 + env.rnd() * 1.8 * spd / 2.5, fz * spd * 0.5 + fx * s * (0.8 + env.rnd() * 1.4))
		p["life"] = 0.8 + env.rnd() * 0.5


func update_effects(env: EnvState, cam_pos: Vector3, boat_pos: Vector3, boat_dir_xz: Vector2, boat_speed: float, boat_vy: float, gust: float, dt: float, rib: RibPhysics = null) -> void:
	if _romp.visible:
		_romp.werk_bij(dt, rib, env)
	var slam := _last_vy - boat_vy
	_last_vy = boat_vy
	if rib == null and boat_speed > 1.3 and (slam > 0.05 or env.rnd() < (boat_speed - 1.3) * 0.25 * dt * 60.0):
		_emit_spray(int(ceilf(1.0 + slam * 30.0 + boat_speed)), boat_pos.x, boat_pos.z, boat_dir_xz.x, boat_dir_xz.y, boat_speed, env)

	for i in range(SPRAY_N):
		var p: Dictionary = _spray_data[i]
		var life := float(p["life"])
		if life > 0.0:
			life -= dt
			var pv: Vector3 = p["v"]
			pv.y -= 9.81 * dt
			var pp: Vector3 = p["p"] + pv * dt
			if pp.y < -0.05:
				life = 0.0
			p["life"] = life
			p["v"] = pv
			p["p"] = pp
			var sc := clampf(life * 1.2, 0.15, 1.0) * (0.6 + 0.12 * (i % 6))
			_spray_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), pp))
		else:
			_spray_mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0.0, -999.0, 0.0)))

	# Wind streaks
	var wv := env.wind_vec()
	var ws := env.wind_speed * gust
	_streaks_im.clear_surfaces()
	_streaks_im.surface_begin(Mesh.PRIMITIVE_LINES)
	for s_d in _streak_data:
		var sx := float(s_d["x"]) + wv.x * ws * dt
		var sz := float(s_d["z"]) + wv.y * ws * dt
		var rx := sx - cam_pos.x
		var rz := sz - cam_pos.z
		if absf(rx) > 40.0:
			sx -= signf(rx) * 80.0
		if absf(rz) > 40.0:
			sz -= signf(rz) * 80.0
		s_d["x"] = sx
		s_d["z"] = sz
		var sy := float(s_d["y"])
		var length := float(s_d["l"]) * ws / 5.0
		_streaks_im.surface_add_vertex(Vector3(sx, sy, sz))
		_streaks_im.surface_add_vertex(Vector3(sx - wv.x * length, sy, sz - wv.y * length))
	_streaks_im.surface_end()
	var op := clampf(env.wind_speed / 95.0, 0.03, 0.10) * (1.0 - EnvState.smooth_step(8.0, 30.0, cam_pos.y))
	_streaks_mat.albedo_color = Color(1.0, 0.88, 0.72, op)
