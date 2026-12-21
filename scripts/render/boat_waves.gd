class_name BoatWaves
extends Node
## Boat waves: the Kelvin wake, bow and stern waves and the rings of a turn, from linear water-wave
## theory (Havelock; Cauchy-Poisson). The hull presses on the water with p = rho g d (d = local draft).
## That press is split into SOURCES Gaussian sources along the hull, each weighted by the hull's live
## underwater side profile (hull_hydrostatics lat_bin_*), so heel, heave and trim are in it.
## Every EMIT_DT seconds each source leaves a press V dt on its track; the GPU sums the tabulated
## impulse response T(r, age) of all recent presses on a square around the boat
## (shaders/bootgolven_sim.gdshader, table from tools/build_wave_green.py). The water shaders read
## the result as a height field. Waves are only drawn: the boat's own wave resistance is already in
## the physics (R_wave), so it does not feel this field.

const SOURCES := 7
const EMIT_DT := 0.2            # s between presses; converged within 2 % against 0.05 s (Python check)
const GREEN_BIN := "res://data/bootgolf_green.bin"
const GREEN_JSON := "res://data/bootgolf_green.json"

var on := false
var n_grid := 192
var size_m := 56.0
var origin := Vector2.ZERO
var keep := 100                 # presses kept per source (tau_max / EMIT_DT)
var tab := Vector4(60.0, 20.0, 384.0, 256.0)
var footprint_a := 0.45
var depth := 2.0

var _vp: SubViewport
var _mat: ShaderMaterial
var _track_img: Image
var _track_tex: ImageTexture
var _ring := 0
var _t_emit := -1.0
var _now: Array[Vector4] = []
var _press: Array[Vector3] = []   # current sources: world x, z, volume (m3)


## n: texels per side (0 = off). Size in metres follows so a texel stays ~0.3 m: the shortest
## divergent waves at 3-5 knots are ~1-2 m long.
func setup(n: int) -> void:
	if n <= 0:
		return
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
	n_grid = n
	size_m = 0.29 * n

	var green := ImageTexture.create_from_image(Image.create_from_data(nr, nt, false, Image.FORMAT_RF, raw))
	_track_img = Image.create(SOURCES * keep, 1, false, Image.FORMAT_RGBAF)
	_track_img.fill(Color(0, 0, 0, 0))
	_track_tex = ImageTexture.create_from_image(_track_img)

	_vp = SubViewport.new()
	_vp.name = "BootgolvenViewport"
	_vp.size = Vector2i(n, n)
	_vp.disable_3d = true
	_vp.transparent_bg = true
	_vp.use_hdr_2d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var rect := ColorRect.new()
	rect.size = Vector2(n, n)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/bootgolven_sim.gdshader")
	_mat.set_shader_parameter("u_green", green)
	_mat.set_shader_parameter("u_track", _track_tex)
	_mat.set_shader_parameter("u_n", SOURCES * keep)
	_mat.set_shader_parameter("u_tab", tab)
	_mat.set_shader_parameter("u_a", footprint_a)
	_mat.set_shader_parameter("u_cmax", sqrt(9.81 * depth))
	rect.material = _mat
	_vp.add_child(rect)
	_now.resize(8)
	on = true


func texture() -> Texture2D:
	return _vp.get_texture() if on else null


## Domain as the water shaders want it: origin x, origin z, size, texel.
func domain() -> Vector4:
	return Vector4(origin.x, origin.y, size_m, size_m / float(n_grid))


func clear() -> void:
	if not on:
		return
	_track_img.fill(Color(0, 0, 0, 0))
	_track_tex.update(_track_img)
	_t_emit = -1.0


## Hull sources from the live underwater side profile: the 14 bins of 0.5 m, paired into 7.
## Volume is shared by side area (draft x length), the total is the displaced volume.
static func hull_sources(xf: Transform3D, hydro: HullHydrostatics) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var tot := 0.0
	for a in hydro.lat_bin_area:
		tot += a
	if tot < 1e-4 or hydro.submerged_volume < 1e-3:
		return out
	var per := int(ceil(float(hydro.LAT_BINS) / float(SOURCES)))
	for s in range(SOURCES):
		var a := 0.0
		var xs := 0.0
		for b in range(s * per, mini((s + 1) * per, hydro.LAT_BINS)):
			a += hydro.lat_bin_area[b]
			xs += hydro.lat_bin_xsum[b]
		if a < 1e-5:
			continue
		var w := xf * Vector3(xs / a, 0.0, 0.0)
		out.append(Vector3(w.x, w.z, hydro.submerged_volume * a / tot))
	return out


## Once per frame, after the boat moved. center: where the square goes (the boat).
func update(t: float, center: Vector2, press: Array[Vector3]) -> void:
	if not on:
		return
	_press = press
	# New presses every EMIT_DT of game time (also on a jump back in time after a reset).
	if _t_emit < 0.0 or t < _t_emit:
		_t_emit = t
	var dirty := false
	while t - _t_emit >= EMIT_DT:
		_t_emit += EMIT_DT
		for s in range(SOURCES):
			var c := Color(0, 0, 0, 0)
			if s < press.size():
				c = Color(press[s].x, press[s].y, _t_emit, press[s].z * EMIT_DT)
			_track_img.set_pixel(s * keep + _ring, 0, c)
		_ring = (_ring + 1) % keep
		dirty = true
	if dirty:
		_track_tex.update(_track_img)

	var texel := size_m / float(n_grid)
	origin = Vector2(snappedf(center.x, texel), snappedf(center.y, texel)) - Vector2(size_m, size_m) * 0.5
	for i in range(8):
		_now[i] = Vector4(press[i].x, press[i].y, press[i].z, 0.0) if i < press.size() else Vector4.ZERO
	_mat.set_shader_parameter("u_time", t)
	_mat.set_shader_parameter("u_dom", Vector4(origin.x, origin.y, size_m, 0.0))
	_mat.set_shader_parameter("u_now", _now)
	_mat.set_shader_parameter("u_n_now", mini(press.size(), 8))


## Same sum on the CPU for one point (tests and checks; the game uses the GPU).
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
	for s in _press:
		eta += s.z * exp(-p.distance_squared_to(Vector2(s.x, s.y)) / k4) / (PI * k4)
	return eta
