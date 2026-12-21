class_name BoatWaves
extends Node
## Boat waves: the Kelvin wake, bow and stern waves and the rings of a turn, from linear water-wave
## theory (Havelock; Cauchy-Poisson). A hull presses on the water with its weight, p = rho g d. That
## press is split into SOURCES Gaussian sources along the hull, weighted by vertical hydrostatic pressure.
## Every EMIT_DT seconds each source leaves a press V dt on its track; the field is the sum of the
## tabulated impulse response T(r, age) of all presses of the last 20 s
## (shaders/bootgolven_sim.gdshader, table from tools/build_wave_green.py).
##
## Slot 0 is the player's boat, slots 1.. the nearest other boats. Two GPU passes use the same sum:
## a height field on a square around the player for the water shaders, and the heights at the 15
## points where the player's hydrostatics samples the water (read back to the CPU, a frame late), so
## the boat really rides the waves of other boats and its own old wake.

const SOURCES := 7
const SLOTS := 4
const EMIT_DT := 0.2            # s between presses; converged within 2 % against 0.05 s (Python check)
const GREEN_BIN := "res://data/bootgolf_green.bin"
const GREEN_JSON := "res://data/bootgolf_green.json"
const RHO_W := 1000.0
const PROFILE_TAU := 2.0        # s, the hull profile is averaged over passing wind waves
## The player's hull feels only the unsteady part of its own waves: its real presses minus those it
## would have left sailing straight on at its present velocity. The steady part is its own wave system,
## whose force is the wave resistance already in the physics (R_wave). Sailing straight it feels
## nothing of its own; after a turn, a speed change or crossing its old wake it does.
const POINTS := 16

var on := false
var n_grid := 192
var size_m := 56.0
var origin := Vector2.ZERO
var keep := 100                 # presses kept per source (tau_max / EMIT_DT)
var tab := Vector4(60.0, 20.0, 384.0, 256.0)
var footprint_a := 0.45
var depth := 2.0
var draw_others := true
var own_vel := Vector2.ZERO      # player mean velocity (m/s), for the steady part of its own waves
var own_pose := Vector3.ZERO     # player hull x, z and heading (rad, atan2 of the bow in x-z)
var _t_last := -1.0
var _vel_hull := Vector2.ZERO

var _vp: SubViewport
var _mat: ShaderMaterial
var _pvp: SubViewport
var _pmat: ShaderMaterial
var _track_img: Image
var _track_tex: ImageTexture
var _last_frame := -1.0
var _ring := 0
var _t_emit := -1.0
var _slot_id: Array = []         # boat id per slot, "" = free
var _slot_press: Array = []      # Array[Vector3] per slot: current sources (x, z, V)
var _now := PackedVector4Array()
var _profile := PackedFloat32Array()
var _moments := PackedVector3Array()
var felt := PackedFloat32Array() # heights (m) at the points of the last request, for the physics
var felt_points := PackedVector2Array()
var _rb_busy := false


## n: texels per side of the drawn field (0 = not drawn). Size in metres follows so a texel stays
## ~0.29 m: the shortest divergent waves at 3-5 knots are ~1-2 m long. others: draw other boats' waves.
func setup(n: int, others: bool = true) -> void:
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string(GREEN_JSON))
	var raw := FileAccess.get_file_as_bytes(GREEN_BIN)
	if not (meta is Dictionary) or raw.is_empty():
		push_warning("BoatWaves: %s ontbreekt, geen bootgolven" % GREEN_BIN)
		return
	var nr := int(meta["nr"])
	var nt := int(meta["nt"])
	if raw.size() != nr * nt * 4:
		push_warning("BoatWaves: tabel heeft de verkeerde grootte")
		return
	tab = Vector4(float(meta["r_max"]), float(meta["tau_max"]), nr, nt)
	footprint_a = float(meta["A"])
	depth = float(meta["diepte"])
	keep = int(ceil(tab.y / EMIT_DT))
	n_grid = maxi(n, 0)
	size_m = 0.29 * maxf(n_grid, 1)
	draw_others = others

	var green := ImageTexture.create_from_image(Image.create_from_data(nr, nt, false, Image.FORMAT_RF, raw))
	# Row 0: the presses (x, z, time, V dt). Row 1, first keep texels: the player's hull pose at each
	# press time (x, z, heading), so its steady wave system can be carried along a straight line.
	_track_img = Image.create(SLOTS * SOURCES * keep, 2, false, Image.FORMAT_RGBAF)
	_track_img.fill(Color(0, 0, 0, 0))
	_track_tex = ImageTexture.create_from_image(_track_img)
	_slot_id.resize(SLOTS)
	_slot_id.fill("")
	_slot_press.resize(SLOTS)
	for s in range(SLOTS):
		_slot_press[s] = []
	_now.resize(SLOTS * SOURCES)
	felt.resize(POINTS)
	felt.fill(0.0)

	var sh: Shader = load("res://shaders/bootgolven_sim.gdshader")
	if n_grid > 0:
		_mat = _make_pass(sh, green, false)
		_vp = _make_viewport("BootgolvenViewport", Vector2i(n_grid, n_grid), _mat)
	_pmat = _make_pass(sh, green, true)
	_pvp = _make_viewport("BootgolvenVoelViewport", Vector2i(POINTS, 1), _pmat)
	on = true


func _make_pass(sh: Shader, green: Texture2D, points: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("u_green", green)
	m.set_shader_parameter("u_track", _track_tex)
	m.set_shader_parameter("u_per_slot", SOURCES * keep)
	m.set_shader_parameter("u_tab", tab)
	m.set_shader_parameter("u_a", footprint_a)
	m.set_shader_parameter("u_cmax", sqrt(9.81 * depth))
	m.set_shader_parameter("u_points_mode", points)
	m.set_shader_parameter("u_keep", keep)
	return m


func _make_viewport(nm: String, sz: Vector2i, m: ShaderMaterial) -> SubViewport:
	var vp := SubViewport.new()
	vp.name = nm
	vp.size = sz
	vp.disable_3d = true
	vp.transparent_bg = true
	vp.use_hdr_2d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var rect := ColorRect.new()
	rect.size = Vector2(sz)
	rect.material = m
	vp.add_child(rect)
	return vp


func texture() -> Texture2D:
	return _vp.get_texture() if on and _vp != null else null


## Domain as the water shaders want it: origin x, origin z, size, texel.
func domain() -> Vector4:
	return Vector4(origin.x, origin.y, size_m, size_m / float(maxi(n_grid, 1)))


## Forget all tracks (after a reset or a jump). The next update starts every boat as if it had been
## sailing like this for 20 s, so no ring of a suddenly appearing hull.
func clear() -> void:
	if not on:
		return
	_track_img.fill(Color(0, 0, 0, 0))
	_track_tex.update(_track_img)
	_slot_id.fill("")
	_t_emit = -1.0
	felt.fill(0.0)
	_profile.clear()
	_t_last = -1.0


## Filter volume and first moment together. Normalise to weight / (rho g)
## so passing wind waves cannot pump extra volume into the wake.
func player_sources(xf: Transform3D, hydro: HullHydrostatics, dt: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	if hydro.wave_volume.size() != SOURCES:
		return out
	var k := 1.0 - exp(-maxf(dt, 0.0) / PROFILE_TAU)
	if _profile.is_empty():
		_profile.resize(SOURCES)
		_moments.resize(SOURCES)
		k = 1.0
	var tot := 0.0
	for s in range(SOURCES):
		_profile[s] = lerpf(_profile[s], hydro.wave_volume[s], k)
		_moments[s] = _moments[s].lerp(hydro.wave_moment[s], k)
		if _profile[s] > 1e-5:
			tot += _profile[s]
	if tot < 1e-4:
		return out
	var vol := hydro.total_mass / RHO_W
	for s in range(SOURCES):
		if _profile[s] <= 1e-5:
			continue
		var w := xf * (_moments[s] / _profile[s])
		out.append(Vector3(w.x, w.z, vol * _profile[s] / tot))
	return out


## Steady wave resistance of the moving Gaussian pressure distribution.
## Integrate the outgoing poles of omega² = g k tanh(kh) = (k dot U)².
## The finite-depth residue is 1/(1-2kh/sinh(2kh)). D is pressure/(rho g)
## in Fourier space [m³]. Integrate both port and starboard for a heeled hull.
func pressure_drag(src: Array, vel: Vector2) -> float:
	var speed := vel.length()
	if speed < 0.01 or src.is_empty():
		return 0.0
	var axis := vel / speed
	var center := Vector2(src[0].x,src[0].y)
	var integral := 0.0
	const N := 32
	for i in N:
		var theta := PI * ((float(i)+0.5)/N - 0.5)
		var c := cos(theta)
		var u := speed * c
		if u*u >= 9.81*depth or 9.81*footprint_a/(u*u) > 4.0:
			continue
		var k := EigenGolf.golfgetal_stil(u,depth)
		if not is_finite(k):
			continue
		var q := axis.rotated(theta) * k
		var d := Vector2.ZERO
		for p in src:
			var phase := q.dot(Vector2(p.x,p.y)-center)
			d += Vector2(cos(phase),sin(phase)) * p.z
		var kh2 := 2.0*k*depth
		var residue := 1.0 - kh2/sinh(kh2)
		integral += k*k*k*c*d.length_squared()*exp(-2.0*pow(k*footprint_a,2.0))/residue
	return RHO_W*9.81*integral/(2.0*N)


## Linear wave power is quadratic in forcing. Do not radiate more steady
## power than the hull resistance model takes out. Never amplify it.
func radiating_sources(src: Array, vel: Vector2, resistance: float) -> Array:
	var drag := pressure_drag(src, vel)
	if resistance < 0.0 or drag <= resistance or drag < 1e-6:
		return src
	var ratio := sqrt(resistance/drag)
	var result: Array[Vector3] = []
	for p in src:
		result.append(Vector3(p.x,p.y,p.z*ratio))
	return result


## Sources of a boat seen from outside (AI boats): the same lelievlet, its weight spread along a 4.7 m
## waterline like a Wigley hull (1 - (2x/L)^2), 0.90 m3 (boat with two scouts).
static func generic_sources(xf: Transform3D, vol: float = 0.90) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var tot := 0.0
	var ws: Array[float] = []
	for s in range(SOURCES):
		var xo := -2.35 + 4.7 * (s + 1.0) / (SOURCES + 1.0)
		var w := 1.0 - pow(2.0 * xo / 4.7, 2.0)
		ws.append(w)
		tot += w
	for s in range(SOURCES):
		var xo := -2.35 + 4.7 * (s + 1.0) / (SOURCES + 1.0)
		var p := xf * Vector3(xo, 0.0, 0.0)
		out.append(Vector3(p.x, p.z, vol * ws[s] / tot))
	return out


## boats: [{id: String, press: Array[Vector3], vel: Vector2}], the player first (id "self").
## Others beyond SLOTS - 1 are dropped (pass the nearest). points: where the player's hull wants
## heights (world x, z), at most POINTS. Once per frame, after the boats moved.
func update(t: float, center: Vector2, boats: Array, points: PackedVector2Array) -> void:
	if not on:
		return
	var previous := _slot_press.duplicate()
	var prev_pose := own_pose
	var last := _last_frame
	_last_frame = t
	# Slots: keep boats that are still here, free the rest, give new boats a free slot (prefilled).
	var want := {}
	for b in boats:
		want[str(b["id"])] = b
	for s in range(SLOTS):
		if _slot_id[s] != "" and not want.has(_slot_id[s]):
			_slot_id[s] = ""
			_fill_slot(s, [], Vector2.ZERO, t)
	var fresh := _t_emit < 0.0 or t < _t_emit
	if fresh:
		_t_emit = t
	for b in boats:
		var id := str(b["id"])
		var s := _slot_id.find(id)
		var emitted: Array = b["press"]
		if id == "self":
			# Mean velocity over PROFILE_TAU: the surge and sway the wind waves give the hull (a few cm/s
			# back and forth) are no change of course, and the steady wave system follows the mean.
			# Averaged in the hull's own frame (surge, sway), so in a turn it still turns with the bow.
			var v_now: Vector2 = b["vel"]
			own_pose = b.get("pose", Vector3(center.x, center.y, atan2(v_now.y, v_now.x)))
			var k := 1.0 if s < 0 or _t_last < 0.0 else clampf((t - _t_last) / PROFILE_TAU, 0.0, 1.0)
			_vel_hull = _vel_hull.lerp(v_now.rotated(-own_pose.z), k)
			own_vel = _vel_hull.rotated(own_pose.z)
			_t_last = t
			if b.has("wave_n"):
				emitted = radiating_sources(emitted, own_vel, float(b.wave_n))
		if s < 0:
			s = 0 if id == "self" else _slot_id.find("", 1)
			if s < 0:
				continue
			previous[s] = null
			_slot_id[s] = id
			_fill_slot(s, emitted, b["vel"], t)
		_slot_press[s] = emitted
	if fresh:
		_track_tex.update(_track_img)

	var dirty := false
	while t - _t_emit >= EMIT_DT - 1e-8:
		_t_emit += EMIT_DT
		# Sample the trajectory at the exact quadrature time, even at irregular frame rates.
		var alpha := clampf((_t_emit - last) / maxf(t - last, 1e-8), 0.0, 1.0)
		var pose := own_pose
		if previous[0] != null:
			pose = prev_pose.lerp(own_pose, alpha)
			pose.z = lerp_angle(prev_pose.z, own_pose.z, alpha)
		for s in range(SLOTS):
			var press: Array = _slot_press[s] if _slot_id[s] != "" else []
			for j in range(SOURCES):
				var c := Color(0, 0, 0, 0)
				if j < press.size():
					var q: Vector3 = press[j]
					if previous[s] != null and previous[s].size() == press.size():
						q = (previous[s][j] as Vector3).lerp(q, alpha)
					c = Color(q.x, q.y, _t_emit, q.z * EMIT_DT)
				_track_img.set_pixel((s * SOURCES + j) * keep + _ring, 0, c)
		_track_img.set_pixel(_ring, 1, Color(pose.x, pose.y, pose.z, 0.0))
		_ring = (_ring + 1) % keep
		dirty = true
	if dirty:
		_track_tex.update(_track_img)

	var draw := Vector4.ZERO
	for s in range(SLOTS):
		var press: Array = _slot_press[s] if _slot_id[s] != "" else []
		for j in range(SOURCES):
			_now[s * SOURCES + j] = Vector4(press[j].x, press[j].y, press[j].z, 0.0) if j < press.size() else Vector4.ZERO
		draw[s] = 1.0 if _slot_id[s] != "" and (s == 0 or draw_others) else 0.0
	for m in [_mat, _pmat]:
		if m == null:
			continue
		m.set_shader_parameter("u_time", t)
		m.set_shader_parameter("u_now", _now)
		m.set_shader_parameter("u_own_vel", own_vel)
		m.set_shader_parameter("u_own_pose", own_pose)
	if _mat != null:
		var texel := size_m / float(n_grid)
		origin = Vector2(snappedf(center.x, texel), snappedf(center.y, texel)) - Vector2(size_m, size_m) * 0.5
		_mat.set_shader_parameter("u_dom", Vector4(origin.x, origin.y, size_m, 0.0))
		_mat.set_shader_parameter("u_draw", draw)
	var slot_on := Vector4.ZERO
	for s in range(SLOTS):
		slot_on[s] = 1.0 if _slot_id[s] != "" else 0.0
	_pmat.set_shader_parameter("u_draw", slot_on)
	var pts := PackedVector2Array()
	pts.resize(POINTS)
	for i in range(mini(points.size(), POINTS)):
		pts[i] = points[i]
	_pmat.set_shader_parameter("u_pts", pts)
	_read_back(pts)


## The track of a boat that has sailed straight at vel for the last 20 s (or lain still).
func _fill_slot(s: int, press: Array, vel: Vector2, t: float) -> void:
	for k in range(keep):
		var age := float(k) * EMIT_DT
		for j in range(SOURCES):
			var c := Color(0, 0, 0, 0)
			if j < press.size():
				c = Color(press[j].x - vel.x * age, press[j].y - vel.y * age, t - age, press[j].z * EMIT_DT)
			_track_img.set_pixel((s * SOURCES + j) * keep + posmod(_ring - 1 - k, keep), 0, c)
		if s == 0:
			_track_img.set_pixel(posmod(_ring - 1 - k, keep), 1, Color(own_pose.x - vel.x * age, own_pose.y - vel.y * age, own_pose.z, 0.0))


## Heights at the hull points: read the 16x1 pass back without stalling the GPU when the renderer
## allows it (RenderingDevice async), so the physics gets them a frame or two late.
func _read_back(pts: PackedVector2Array) -> void:
	if _rb_busy or _pvp == null:
		return
	var rd := RenderingServer.get_rendering_device()
	if rd == null or not rd.has_method("texture_get_data_async"):
		return
	var tex_rid := RenderingServer.texture_get_rd_texture(_pvp.get_texture().get_rid())
	if not tex_rid.is_valid():
		return
	_rb_busy = true
	var asked := pts
	RenderingServer.call_on_render_thread(func() -> void:
		var err := rd.texture_get_data_async(tex_rid, 0, func(data: PackedByteArray) -> void:
			_take_heights.call_deferred(data, asked))
		if err != OK:
			_rb_busy = false)


func _take_heights(data: PackedByteArray, asked: PackedVector2Array) -> void:
	_rb_busy = false
	# The pass is POINTS wide and at least 2 high (Godot's smallest viewport); read the first row.
	# RGBA16F (8 bytes a pixel) with HDR 2D, RGBA32F (16) otherwise.
	var px := data.size() / (POINTS * maxi(_pvp.size.y, 1))
	if px != 8 and px != 16:
		return
	for i in range(POINTS):
		felt[i] = data.decode_half(i * px) if px == 8 else data.decode_float(i * px)
	felt_points = asked


## Same sum on the CPU for one point (tests and checks; the game uses the GPU). For the drawn field.
## CPU copy of the points pass for the player's own hull: its real presses minus the same presses
## carried along a straight course at its present velocity (the unsteady part it feels). For tests.
func own_felt_at(p: Vector2, t: float, green: PackedFloat32Array) -> float:
	var eta := 0.0
	for i in range(SOURCES * keep):
		var e := _track_img.get_pixel(i, 0)
		var age := t - e.b
		if e.a <= 0.0 or age <= 0.0 or age >= tab.y:
			continue
		var w := 1.0 - smoothstep(tab.y - 5.0, tab.y, age)
		eta -= e.a * w * _green_at(p.distance_to(Vector2(e.r, e.g)), age, green)
		eta += e.a * w * _green_at(p.distance_to(_steady_pos(Vector2(e.r, e.g), _track_img.get_pixel(i % keep, 1), age)), age, green)
	return eta

## Where a press of the player would lie had the hull sailed straight on at its present velocity: the
## same place on the hull (offset from the hull then, turned with the heading since), carried back.
func _steady_pos(e: Vector2, pose_then: Color, age: float) -> Vector2:
	var rel := (e - Vector2(pose_then.r, pose_then.g)).rotated(own_pose.z - pose_then.b)
	return Vector2(own_pose.x, own_pose.y) + rel - own_vel * age

func _green_at(r: float, age: float, green: PackedFloat32Array) -> float:
	if r >= tab.x:
		return 0.0
	var nr := int(tab.z)
	var nt := int(tab.w)
	var fr := r / tab.x * (nr - 1)
	var ft := age / tab.y * (nt - 1)
	var ir := int(fr)
	var it := int(ft)
	var ar := fr - ir
	var at := ft - it
	var ir1 := mini(ir + 1, nr - 1)
	var it1 := mini(it + 1, nt - 1)
	return lerpf(lerpf(green[it * nr + ir], green[it * nr + ir1], ar), lerpf(green[it1 * nr + ir], green[it1 * nr + ir1], ar), at)

func height_at(p: Vector2, t: float, green: PackedFloat32Array) -> float:
	var eta := 0.0
	var nr := int(tab.z)
	var nt := int(tab.w)
	for i in range(_track_img.get_width()):
		var e := _track_img.get_pixel(i, 0)
		var age := t - e.b
		if e.a <= 0.0 or age <= 0.0 or age >= tab.y:
			continue
		var r := p.distance_to(Vector2(e.r, e.g))
		if r >= tab.x:
			continue
		var fr := r / tab.x * (nr - 1)
		var ft := age / tab.y * (nt - 1)
		var ir := int(fr)
		var it := int(ft)
		var ar := fr - ir
		var at := ft - it
		var ir1 := mini(ir + 1, nr - 1)
		var it1 := mini(it + 1, nt - 1)
		var v := lerpf(lerpf(green[it * nr + ir], green[it * nr + ir1], ar), lerpf(green[it1 * nr + ir], green[it1 * nr + ir1], ar), at)
		var w := 1.0 - smoothstep(tab.y - 5.0, tab.y, age)
		eta -= e.a * w * v
	var k4 := 4.0 * footprint_a * footprint_a
	for s in range(SLOTS):
		if _slot_id[s] == "":
			continue
		for src in _slot_press[s]:
			eta += src.z * exp(-p.distance_squared_to(Vector2(src.x, src.y)) / k4) / (PI * k4)
	return eta
