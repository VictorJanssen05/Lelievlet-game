class_name BoatWaves
extends Node
## Boat waves: the Kelvin wake, bow and stern waves and the rings of a turn, from linear water-wave
## theory (Havelock; Cauchy-Poisson). A hull presses on the water with its weight, p = rho g d. That
## press is split into SOURCES Gaussian sources along the hull, weighted by its underwater side profile.
## Every EMIT_DT seconds each source leaves a press V dt on its track; the field is the sum of the
## tabulated impulse response T(r, age) of all presses of the last 20 s
## (shaders/bootgolven_sim.gdshader, table from tools/build_wave_green.py).
##
## Slot 0 is the player's boat, slots 1.. the nearest other boats. This field is only DRAWN. What hulls feel
## of each other's waves is summed on the CPU, on the fixed clock, from the same table
## (scripts/physics/golf_sporen.gd), so graphics settings never touch the physics.

const SOURCES := 7
const SLOTS := 4
const EMIT_DT := 0.2            # s between presses; converged within 2 % against 0.05 s (Python check)
const GREEN_BIN := "res://data/bootgolf_spits.bin"
const GREEN_JSON := "res://data/bootgolf_spits.json"
const RHO_W := 1000.0
const PROFILE_TAU := 2.0        # s, the hull profile is averaged over passing wind waves

var on := false
var n_grid := 192
var size_m := 56.0
var origin := Vector2.ZERO
var keep := 100                 # presses kept per source (tau_max / EMIT_DT)
var tab := Vector4(60.0, 20.0, 384.0, 256.0)
var footprint_a := 0.45
var depth := 2.0
var draw_others := true
var tempo := 0.0                 # s tussen twee keer tekenen van het golfveld (0 = elke frame)
var _t_veld := -1.0

var _vp: SubViewport
var _mat: ShaderMaterial
var _track_img: Image
var _track_tex: ImageTexture
var _ring := 0
var _rib_vorig := {}             # slot -> vorig drukpunt van een RIB (x, z, m³)
var _rib_t := {}                 # slot -> tijd daarvan
var _t_emit := -1.0
var _slot_id: Array = []         # boat id per slot, "" = free
var _slot_press: Array = []      # Array[Vector3] per slot: current sources (x, z, V)
## Een stilliggende romp drukt een kuil die hij zelf vult; die laten we weg (u_now). Glijdt een planerende boot over het water, dan
## krijgt die kuil geen tijd om te ontstaan en zou weglaten juist een bult geven. Per slot: welk deel van de kuil er is.
var _kuil_deel := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
const KUIL_V := {"baldur": [3.0, 8.0]}      # m/s: tot hier helemaal, vanaf hier niet meer
var _now := PackedVector4Array()
var _profile := PackedFloat32Array()
var _profile_x := PackedFloat32Array()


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
	# The presses (x, z, time, V dt).
	_track_img = Image.create(SLOTS * SOURCES * keep, 1, false, Image.FORMAT_RGBAF)
	_track_img.fill(Color(0, 0, 0, 0))
	_track_tex = ImageTexture.create_from_image(_track_img)
	_slot_id.resize(SLOTS)
	_slot_id.fill("")
	_slot_press.resize(SLOTS)
	for s in range(SLOTS):
		_slot_press[s] = []
	_now.resize(SLOTS * SOURCES)

	var sh: Shader = load("res://shaders/bootgolven_sim.gdshader")
	if n_grid > 0:
		_mat = _make_pass(sh, green)
		_vp = _make_viewport("BootgolvenViewport", Vector2i(n_grid, n_grid), _mat)
	on = true


func _make_pass(sh: Shader, green: Texture2D) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.set_shader_parameter("u_green", green)
	m.set_shader_parameter("u_track", _track_tex)
	m.set_shader_parameter("u_per_slot", SOURCES * keep)
	m.set_shader_parameter("u_tab", tab)
	m.set_shader_parameter("u_a", footprint_a)
	m.set_shader_parameter("u_cmax", sqrt(9.81 * depth))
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
	_t_veld = -1.0
	_rib_t.clear()
	_profile.clear()


## Sources of the player's hull: the 14 bins of its live underwater side profile paired into 7, averaged
## over PROFILE_TAU so the wind waves running along the hull do not make the sources breathe. The total
## is the boat's weight over rho g: the press a hull puts on the water is its weight. (The displaced
## volume against the wavy surface swings +-11 % as waves pass; a hull that rides the waves radiates
## almost nothing from that, and using it drew rings around the boat.)
func player_sources(xf: Transform3D, hydro: HullHydrostatics, dt: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var per := int(ceil(float(hydro.LAT_BINS) / float(SOURCES)))
	if _profile.size() != SOURCES:
		_profile.resize(SOURCES)
		_profile_x.resize(SOURCES)
		_profile.fill(-1.0)
	var k := 1.0 - exp(-maxf(dt, 0.0) / PROFILE_TAU)
	var tot := 0.0
	for s in range(SOURCES):
		var a := 0.0
		var xs := 0.0
		for b in range(s * per, mini((s + 1) * per, hydro.LAT_BINS)):
			a += hydro.lat_bin_area[b]
			xs += hydro.lat_bin_xsum[b]
		var x := xs / a if a > 1e-5 else -2.35 + 4.7 * (s + 0.5) / SOURCES
		if _profile[s] < 0.0:
			_profile[s] = a
			_profile_x[s] = x
		else:
			_profile[s] += (a - _profile[s]) * k
			_profile_x[s] += (x - _profile_x[s]) * k
		tot += _profile[s]
	if tot < 1e-4:
		return out
	var vol := hydro.total_mass / RHO_W
	for s in range(SOURCES):
		if _profile[s] < 1e-5:
			continue
		var w := xf * Vector3(_profile_x[s], 0.0, 0.0)
		out.append(Vector3(w.x, w.z, vol * _profile[s] / tot))
	return out


## Sources of a boat seen from outside (AI boats): the same lelievlet, its weight spread along a 4.7 m
## waterline like a Wigley hull (1 - (2x/L)^2), 0.90 m3 (boat with two scouts).
static func generic_sources(xf: Transform3D, vol: float = 0.90, lwl: float = 4.7) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var tot := 0.0
	var ws: Array[float] = []
	for s in range(SOURCES):
		var xo := lwl * -0.5 + lwl * (s + 1.0) / (SOURCES + 1.0)
		var w := 1.0 - pow(2.0 * xo / lwl, 2.0)
		ws.append(w)
		tot += w
	for s in range(SOURCES):
		var xo := lwl * -0.5 + lwl * (s + 1.0) / (SOURCES + 1.0)
		var p := xf * Vector3(xo, 0.0, 0.0)
		out.append(Vector3(p.x, p.z, vol * ws[s] / tot))
	return out


func has_track(id: String) -> bool:
	return draw_others and _slot_id.has(id)


## The press that gives waves of a realistic height (GolfSporen.naar_buiten): the same as other boats feel.
static func _hoger(b: Dictionary) -> Array:
	return GolfSporen.naar_buiten(str(b.get("soort", "rib" if b.get("rib", false) else "vlet")), b["press"], (b["vel"] as Vector2).length())


## boats: [{id: String, press: Array[Vector3], vel: Vector2, rib: bool, soort: String (GolfSporen.HOGER, default
## "vlet")}], the player first (id "self").
## Others beyond SLOTS - 1 are dropped (pass the nearest). Once per frame, after the boats moved.
func update(t: float, center: Vector2, boats: Array) -> void:
	if not on:
		return
	# Slots: keep boats that are still here, free the rest, give new boats a free slot (prefilled).
	var dirty := false
	var want := {}
	boats = boats.map(func(b: Dictionary) -> Dictionary: return b.merged({"press": _hoger(b)}, true))
	for b in boats:
		want[str(b["id"])] = b
	for s in range(SLOTS):
		if _slot_id[s] != "" and not want.has(_slot_id[s]):
			_slot_id[s] = ""
			_fill_slot(s, [], Vector2.ZERO, t)
			dirty = true
	var fresh := _t_emit < 0.0 or t < _t_emit
	if fresh:
		_t_emit = t
	for b in boats:
		var id := str(b["id"])
		var s := _slot_id.find(id)
		var added := s < 0
		if s < 0:
			s = 0 if id == "self" else _slot_id.find("", 1)
			if s < 0:
				continue
			_slot_id[s] = id
		var prev: Array = _slot_press[s]
		var jumped: bool = not prev.is_empty() and not b.press.is_empty() and prev[0].distance_to(b.press[0]) > 8.0
		if fresh or added or jumped or prev.is_empty() != b.press.is_empty():
			dirty = true
			_fill_slot(s, b["press"], b["vel"], t)
			_rib_t.erase(s)
		if b.get("rib", false) and not b.press.is_empty():
			if not _rib_t.has(s):
				_rib_vorig[s] = drukpunt(b.press)
				_rib_t[s] = t
		else:
			_rib_t.erase(s)
		_slot_press[s] = b["press"]

	while t - _t_emit >= EMIT_DT:
		_t_emit += EMIT_DT
		for s in range(SLOTS):
			var press: Array = _slot_press[s] if _slot_id[s] != "" else []
			if _rib_t.has(s) and not press.is_empty():
				# Bij 14 m/s is 0,2 s bijna drie meter. Verdeel dezelfde geïntegreerde
				# druk over zeven tijdstippen langs de baan van het drukmiddelpunt.
				var nu := drukpunt(press)
				var f := clampf((_t_emit - float(_rib_t[s])) / maxf(t - float(_rib_t[s]), 0.00001), 0.0, 1.0)
				var eind := (_rib_vorig[s] as Vector3).lerp(nu, f)
				var snel: bool = (want[_slot_id[s]].vel as Vector2).length() * EMIT_DT > 0.9
				if snel:
					for j in SOURCES:
						var c := rib_impuls(_rib_vorig[s], eind, _t_emit, j)
						_track_img.set_pixel((s * SOURCES + j) * keep + _ring, 0, c)
				_rib_vorig[s] = eind
				_rib_t[s] = _t_emit
				if snel:
					continue
			for j in range(SOURCES):
				var c := Color(0, 0, 0, 0)
				if j < press.size():
					# Stamped with the time the positions belong to (this frame), not the grid time.
					c = Color(press[j].x, press[j].y, t, press[j].z * EMIT_DT)
				_track_img.set_pixel((s * SOURCES + j) * keep + _ring, 0, c)
		_ring = (_ring + 1) % keep
		dirty = true
	if dirty:
		_track_tex.update(_track_img)

	var kuil := Vector4.ZERO
	for s in range(1, SLOTS):
		if _slot_id[s] != "":
			kuil[s] = float(want[_slot_id[s]].get("kuil", 0.0))
	var draw := Vector4.ZERO
	for s in range(SLOTS):
		var press: Array = _slot_press[s] if _slot_id[s] != "" else []
		_kuil_deel[s] = _kuil_van(want[_slot_id[s]]) if _slot_id[s] != "" else 1.0
		for j in range(SOURCES):
			_now[s * SOURCES + j] = Vector4(press[j].x, press[j].y, press[j].z * _kuil_deel[s], 0.0) if j < press.size() else Vector4.ZERO
		draw[s] = 1.0 if _slot_id[s] != "" and (s == 0 or draw_others) else 0.0
	# The drawn field is a sum over 700 presses per boat for every texel: 30 times a second is enough for
	# waves of a few m/s. The field lies still in the world in between (origin does not move either).
	var teken := tempo <= 0.0 or _t_veld < 0.0 or t < _t_veld or t - _t_veld >= tempo - 0.002
	if teken:
		_t_veld = t
	if tempo > 0.0 and _vp != null:
		_vp.render_target_update_mode = SubViewport.UPDATE_ONCE if teken else SubViewport.UPDATE_DISABLED
	if _mat != null and teken:
		_mat.set_shader_parameter("u_time", t)
		_mat.set_shader_parameter("u_now", _now)
		var texel := size_m / float(n_grid)
		origin = Vector2(snappedf(center.x, texel), snappedf(center.y, texel)) - Vector2(size_m, size_m) * 0.5
		_mat.set_shader_parameter("u_dom", Vector4(origin.x, origin.y, size_m, 0.0))
		_mat.set_shader_parameter("u_draw", draw)
		_mat.set_shader_parameter("u_kuil", kuil)


static func _kuil_van(b: Dictionary) -> float:
	var grens: Array = KUIL_V.get(str(b.get("soort", "")), [])
	return 1.0 if grens.is_empty() else 1.0 - smoothstep(grens[0], grens[1], (b["vel"] as Vector2).length())


## The track of a boat that has sailed straight at vel for the last 20 s (or lain still).
func _fill_slot(s: int, press: Array, vel: Vector2, t: float) -> void:
	for k in range(keep):
		var age := float(k) * EMIT_DT
		for j in range(SOURCES):
			var c := Color(0, 0, 0, 0)
			if j < press.size():
				c = Color(press[j].x - vel.x * age, press[j].y - vel.y * age, t - age, press[j].z * EMIT_DT)
			_track_img.set_pixel((s * SOURCES + j) * keep + posmod(_ring - 1 - k, keep), 0, c)


## Same sum on the CPU for one point (tests and checks; the game draws it on the GPU).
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
			eta += src.z * _kuil_deel[s] * exp(-p.distance_squared_to(Vector2(src.x, src.y)) / k4) / (PI * k4)
	return eta


static func drukpunt(bronnen: Array) -> Vector3:
	var som := Vector3.ZERO
	for b: Vector3 in bronnen:
		som += Vector3(b.x * b.z, b.y * b.z, b.z)
	if som.z <= 1e-8:
		return Vector3(bronnen[0].x, bronnen[0].y, 0.0)
	return Vector3(som.x / som.z, som.y / som.z, som.z)


static func rib_impuls(van: Vector3, naar: Vector3, t: float, j: int) -> Color:
	var f := (j + 0.5) / SOURCES
	var q := van.lerp(naar, f)
	return Color(q.x, q.y, t - (1.0 - f) * EMIT_DT, q.z * EMIT_DT / SOURCES)
