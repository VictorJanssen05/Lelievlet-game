class_name BoatPhysics
extends RefCounted
## Superior fused 6-DOF sailing physics engine for the scouting Lelievlet.
## Combines:
##  - VletSim naval-architecture core (vlet_physics.json): multi-slice mainsail (4) & jib (3) with
##    altitude wind shear, twist, camber, 3D finite-AR lift/drag, smooth tanh+sigmoid stall, luffing,
##    slot effect (spleetwerking) & backwinding (bakken); ITTC-1957 viscous drag + Delft Froude
##    wave-making resistance + heel penalty; JONSWAP / Faltinsen-Fujii-Takahashi added wave resistance;
##    3D mirror-plane foils (centreboard, lateral hull, rudder) with Prandtl downwash, rudder rate AoA,
##    added-mass rudder kick, 6-strip hull cross-flow drag, Munk moment, anisotropic added mass,
##    exact KN/GZ stability cross-curves, per-crew hiking, and open-boat flooding.
##  - Lelievlet-game 6-DOF live world physics: 15-point Gerstner wave buoyancy for heave, pitch, and
##    wave-slope roll excitation; spatial domain-warped gusts/lulls & local wind shifts; shore shelter
##    and live local fetch feeding JONSWAP; normal/bak/los jib modes; smooth landSDF beaching.
##
## World axes (Godot / Three.js): +X = East, +Y = Up, -Z = North (+Z = South).
## Boat local axes: +X = Bow, +Y = Up, +Z = Starboard (-Z = Port).

const G := 9.81
const RHO_W := 1000.0
const RHO_A := 1.225
const NU_W := 1.14e-6

# ---- Loaded vlet_physics.json parameters & derived hydrostatics ----
var cfg: Dictionary = {}
var mass: float = 900.0
var x_cg: float = 2.75
var kg: float = 0.54
var z_wl: float = 0.295
var lwl: float = 4.06
var bwl: float = 1.54
var awp: float = 4.98
var kb: float = 0.186
var volume: float = 0.90
var s_nat: float = 5.73
var gm: float = 0.72
var phi_dek: float = deg_to_rad(33.2)
var kn_hoeken: PackedFloat64Array = PackedFloat64Array()
var kn_vals: PackedFloat64Array = PackedFloat64Array()
var has_kn: bool = false

var m_x: float = 945.0
var m_y: float = 1350.0
var i_z: float = 2460.0
var i_x: float = 346.0
var c_roll: float = 500.0
var golf_segmenten: Array = []
var zeilen: Dictionary = {}

# ---- 15 hull-station buoyancy points (in Godot boat local frame) ----
var hull_pts: Array = []

# ---- Dynamic 6-DOF state ----
var pos: Vector3 = Vector3(0.0, 0.05, 0.0)   # World position (x East, y Up, z South)
var yaw: float = 0.0                          # Godot Y-rotation: 0 = bow East (+X), +PI/2 = bow North (-Z)
var pitch: float = 0.0                        # Nose-up pitch about local +Z (rad)
var phi: float = 0.0                          # Heel angle (rad): >0 = heeled to starboard (+Z down, port up)

var u: float = 0.0                            # Surge velocity along bow (m/s)
var v: float = 0.0                            # Sway velocity along port (-Z local, m/s)
var r: float = 0.0                            # Yaw rate (rad/s, >0 = turning to port)
var p_roll: float = 0.0                       # Roll rate d(phi)/dt (rad/s)
var vy: float = 0.0                           # Heave velocity (m/s, +Y up)
var q_pitch: float = 0.0                      # Pitch rate (rad/s)

# ---- Sail, rudder, board smoothed state (also read by visuals & HUD) ----
var zeilkant_main: int = -1                   # VletSim convention: -1 = starboard (+Z), +1 = port (-Z)
var zeilkant_jib: int = -1
var boom: float = 0.3                         # Visual boom angle (rad, + = starboard)
var jib: float = 0.3                          # Visual jib angle (rad, + = starboard)
var rudder: float = 0.0                       # Smoothed rudder command (-1..1, + = starboard)
var rudder_rate: float = 0.0                  # rad/s (VletSim sign: + = port)
var rudder_accel: float = 0.0                 # rad/s^2
var _prev_roer_vs: float = 0.0
var _prev_roer_rate: float = 0.0
var board: float = 1.0                        # Centreboard extension 0..1
var sheet: float = 0.45
var jib_sheet: float = 0.45

# ---- Filtered ambient wind (smooth gust transitions) ----
var _aw_init: bool = false
var awx_world: float = 0.0
var awz_world: float = 0.0

# ---- Outputs & rich combined telemetry for HUD, compass, visuals, and tests ----
var fa: float = -1.0                          # Apparent wind flow along bow (+X)
var fr: float = 0.0                           # Apparent wind flow along starboard (+Z)
var side: float = 1.0                         # +1 = main on starboard, -1 = port
var jside: float = 1.0                        # +1 = jib on starboard, -1 = port
var aoa: float = 0.0                          # Mainsail AoA (rad)
var jaoa: float = 0.0                         # Jib AoA (rad)
var flap: float = 0.0                         # Mainsail luffing 0..1
var jflap: float = 0.0                        # Jib luffing 0..1
var sail_force: float = 0.0                   # Combined sail force magnitude (N)
var main_f: float = 0.0
var jib_f: float = 0.0
var drive: float = 0.0                        # Forward sail drive (N)
var heel: float = 0.0                         # Web convention: -phi (+ = starboard up)
var leeway: float = 0.0                       # Leeway angle (rad, + = sliding starboard)
var board_load: float = 0.0                   # >1 = centreboard stalled
var ce: float = 0.3                           # Centre of effort x (Godot local metres)
var clr: float = 0.2                          # Centre of lateral resistance x (Godot local metres)
var lat_force: float = 0.0
var stall_main: bool = false
var stall_jib: bool = false
var on_land: bool = false
var flooded: bool = false                     # volgelopen (|phi| > phi_dek)
var crew_side: float = 1.0                    # +1 = starboard, -1 = port (windward side)
var crew_y_vs: Array = [0.0, 0.0]             # Per-crew hiking distance (m)
var mast_x_local: float = 0.895

## Detailed VletSim naval telemetry dictionary (for telemetry overlay & tests)
var telemetry: Dictionary = {}


func load_config(path: String = "res://data/vlet_physics.json") -> bool:
	if not FileAccess.file_exists(path):
		push_error("BoatPhysics: missing %s" % path)
		return false
	var text := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(text)
	if not (parsed is Dictionary):
		push_error("BoatPhysics: invalid JSON in %s" % path)
		return false
	cfg = parsed
	recalculate()
	return true


func set_hull_points(pts: Array, mast_x: float = 0.895) -> void:
	hull_pts = pts
	mast_x_local = mast_x


static func _interp(x: float, xs: Array, ys: Array) -> float:
	var n := xs.size()
	if n < 2:
		return float(ys[0]) if ys.size() > 0 else 0.0
	var i := 0
	if x <= float(xs[0]):
		i = 0
	elif x >= float(xs[n - 1]):
		i = n - 2
	else:
		for j in range(n - 1):
			if float(xs[j]) <= x:
				i = j
	var denom := float(xs[i + 1]) - float(xs[i])
	var t := (x - float(xs[i])) / denom if absf(denom) > 1e-12 else 0.0
	return float(ys[i]) + t * (float(ys[i + 1]) - float(ys[i]))


static func _interp_f64(x: float, xs: PackedFloat64Array, ys: PackedFloat64Array) -> float:
	var n := xs.size()
	if n < 2:
		return ys[0] if ys.size() > 0 else 0.0
	var i := 0
	if x <= xs[0]:
		i = 0
	elif x >= xs[n - 1]:
		i = n - 2
	else:
		for j in range(n - 1):
			if xs[j] <= x:
				i = j
	var denom := xs[i + 1] - xs[i]
	var t := (x - xs[i]) / denom if absf(denom) > 1e-12 else 0.0
	return ys[i] + t * (ys[i + 1] - ys[i])


static func _smooth01(t: float) -> float:
	var c := clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


static func _zeil_plakjes(hoekpunten: Array, n: int, oppervlak_officieel: float) -> Array:
	var z0 := INF
	var z1 := -INF
	for pt in hoekpunten:
		var z := float(pt[1])
		z0 = minf(z0, z)
		z1 = maxf(z1, z)

	var plakjes: Array = []
	var totaal := 0.0
	var m_verts := hoekpunten.size()
	for k in range(n):
		var za := z0 + (z1 - z0) * float(k) / float(n)
		var zb := z0 + (z1 - z0) * float(k + 1) / float(n)
		var area := 0.0
		var ax := 0.0
		var az := 0.0
		var xl := 0.0
		var sub := 40
		for j in range(sub):
			var z := za + (zb - za) * (float(j) + 0.5) / float(sub)
			var xs_hit: Array[float] = []
			for i in range(m_verts):
				var pa: Array = hoekpunten[i]
				var pb: Array = hoekpunten[(i + 1) % m_verts]
				var xa := float(pa[0])
				var z_a := float(pa[1])
				var xb := float(pb[0])
				var z_b := float(pb[1])
				if (z_a - z) * (z_b - z) <= 0.0 and z_a != z_b:
					xs_hit.append(xa + (z - z_a) / (z_b - z_a) * (xb - xa))
			if xs_hit.size() < 2:
				continue
			var x_min := xs_hit[0]
			var x_max := xs_hit[0]
			for xv in xs_hit:
				x_min = minf(x_min, xv)
				x_max = maxf(x_max, xv)
			var w := (x_max - x_min) * (zb - za) / float(sub)
			area += w
			ax += w * 0.5 * (x_min + x_max)
			az += w * z
			xl += x_max * w
		if area <= 0.0:
			continue
		var xc := ax / area
		var zc := az / area
		var x_luff := xl / area
		plakjes.append({
			"z": zc,
			"A": area,
			"x_voorlijk": x_luff,
			"arm": x_luff - xc,
			"hoogte_fractie": (float(k) + 0.5) / float(n),
		})
		totaal += area
	if totaal > 1e-9:
		for pl in plakjes:
			pl["A"] = float(pl["A"]) * oppervlak_officieel / totaal
	return plakjes


static func _zeil_coefficienten(alpha_deg: float, bolling: float, ar: float, prof: Dictionary, clmax_bonus: float = 0.0) -> Dictionary:
	var a := deg_to_rad(maxf(0.0, alpha_deg))
	var cl_a := TAU * ar / (ar + 2.0)
	var clmax := (float(prof["clmax_basis"]) + float(prof["clmax_per_bolling"]) * bolling) * (1.0 + clmax_bonus)
	var cl_lin := cl_a * a + 2.0 * bolling
	var cl_aan := clmax * tanh(cl_lin / maxf(clmax, 1e-6))
	var cd_aan := float(prof["cd0"]) + 0.5 * bolling * bolling + (cl_aan * cl_aan) / (PI * ar * float(prof["rendement_e"]))

	var a_st := maxf(deg_to_rad(8.0), (clmax - 2.0 * bolling) / cl_a) + deg_to_rad(4.0)
	var w_exp := clampf(-(a - a_st) / deg_to_rad(float(prof["overtrek_breedte_graden"])), -40.0, 40.0)
	var w := 1.0 / (1.0 + exp(w_exp))
	var cn_pl := float(prof["plaat_cn_max"]) * sin(minf(a, PI))
	var cl_pl := cn_pl * cos(a)
	var cd_pl := cn_pl * sin(a) + float(prof["cd0"])

	var cl := (1.0 - w) * cl_aan + w * cl_pl
	var cd := (1.0 - w) * cd_aan + w * cd_pl

	var k_beg := float(prof["klapper_begin_graden"])
	var k_end := float(prof["klapper_eind_graden"])
	var lam := _smooth01((alpha_deg - k_beg) / maxf(k_end - k_beg, 1e-6))
	cl *= lam
	cd = lam * cd + (1.0 - lam) * float(prof["klapper_cd"])
	var cn := cl * cos(a) + cd * sin(a)
	return {"cl": cl, "cd": cd, "cn": cn, "klapper": 1.0 - lam, "overtrek": w}


static func _vleugel_coefficienten(alpha: float, ar: float, clmax: float, cd0: float, eff: float) -> Vector2:
	var s := 1.0 if alpha >= 0.0 else -1.0
	var a := absf(alpha)
	var cl_a := TAU * ar / (ar + 2.0)
	var cl_aan := clmax * tanh(cl_a * a / maxf(clmax, 1e-6))
	var cd_aan := cd0 + (cl_aan * cl_aan) / (PI * ar * eff)
	var a_st := clmax / cl_a + deg_to_rad(3.0)
	var w_exp := clampf(-(a - a_st) / deg_to_rad(3.0), -40.0, 40.0)
	var w := 1.0 / (1.0 + exp(w_exp))
	var cn := 1.2 * sin(minf(a, PI))
	var cl := (1.0 - w) * cl_aan + w * cn * cos(a)
	var cd := (1.0 - w) * cd_aan + w * (cn * sin(a) + cd0)
	return Vector2(s * cl, cd)


static func _bessel_i1(x: float) -> float:
	if x < 3.75:
		var t := pow(x / 3.75, 2.0)
		return x * (0.5 + t * (0.87890594 + t * (0.51498869 + t * (0.15084934 + t * (0.02658733 + t * (0.00301532 + t * 0.00032411))))))
	var t := 3.75 / x
	return exp(x) / sqrt(x) * (0.39894228 + t * (-0.03988024 + t * (-0.00362018 + t * (0.00163801 + t * (-0.01031555 + t * (0.02282967 + t * (-0.02895312 + t * (0.01787654 - t * 0.00420059))))))))


static func _bessel_k1(x: float) -> float:
	var xs := maxf(x, 1e-6)
	if xs <= 2.0:
		var t := pow(xs / 2.0, 2.0)
		return log(xs / 2.0) * _bessel_i1(xs) + (1.0 / xs) * (1.0 + t * (0.15443144 + t * (-0.67278579 + t * (-0.18156897 + t * (-0.01919402 + t * (-0.00110404 - t * 0.00004686))))))
	var t := 2.0 / xs
	return exp(-xs) / sqrt(xs) * (1.25331414 + t * (0.23498619 + t * (-0.03655620 + t * (0.01504268 + t * (-0.00780353 + t * (0.00325614 - t * 0.00068245))))))


static func _golfgetal(omega: float, diepte: float) -> float:
	var k := omega * omega / G
	for _i in range(20):
		var th := tanh(k * diepte)
		var f := G * k * th - omega * omega
		var df := G * th + G * k * diepte * (1.0 - th * th)
		if absf(df) < 1e-12:
			break
		k -= f / df
	return maxf(k, 1e-4)


static func golven_uit_wind(u_wind: float, strijklengte: float, ref_hoogte: float = 4.0, exponent: float = 0.11) -> Vector2:
	## JONSWAP (Hasselmann et al. 1973): returns Vector2(Hs_m, Tp_s)
	var u10 := maxf(0.3, u_wind * pow(10.0 / ref_hoogte, exponent))
	var x_dim := maxf(1.0, G * maxf(strijklengte, 1.0) / (u10 * u10))
	var hs := minf(0.0016 * sqrt(x_dim), 0.2433) * u10 * u10 / G
	var wp := maxf(22.0 * pow(x_dim, -0.33), 0.855) * G / u10
	return Vector2(hs, TAU / wp)


func recalculate() -> void:
	var m_cfg: Dictionary = cfg["massa"]
	var delen: Array = [
		[float(m_cfg["casco_kg"]), float(m_cfg["casco_zwaartepunt"]["x"]), float(m_cfg["casco_zwaartepunt"]["z"])],
		[float(m_cfg["tuigage_kg"]), float(m_cfg["tuigage_zwaartepunt"]["x"]), float(m_cfg["tuigage_zwaartepunt"]["z"])],
	]
	for b in m_cfg["bemanning"]:
		delen.append([float(b["kg"]), float(b["x"]), float(b["z"])])
	mass = 0.0
	var mx_sum := 0.0
	var mz_sum := 0.0
	for d in delen:
		mass += float(d[0])
		mx_sum += float(d[0]) * float(d[1])
		mz_sum += float(d[0]) * float(d[2])
	x_cg = mx_sum / mass
	kg = mz_sum / mass

	var h_cfg: Dictionary = cfg["hydrostatica"]
	var tab: Array = h_cfg["tabel"].duplicate()
	tab.sort_custom(func(a, b): return float(a["massa_kg"]) < float(b["massa_kg"]))
	var mk: Array = []
	var wl_arr: Array = []
	var lwl_arr: Array = []
	var bwl_arr: Array = []
	var awp_arr: Array = []
	var kb_arr: Array = []
	for row in tab:
		mk.append(float(row["massa_kg"]))
		wl_arr.append(float(row["waterlijn_z"]))
		lwl_arr.append(float(row["lwl"]))
		bwl_arr.append(float(row["bwl"]))
		awp_arr.append(float(row["waterlijnoppervlak"]))
		kb_arr.append(float(row["drukkingspunt_z"]))

	z_wl = _interp(mass, mk, wl_arr)
	lwl = _interp(mass, mk, lwl_arr)
	bwl = _interp(mass, mk, bwl_arr)
	awp = _interp(mass, mk, awp_arr)
	kb = _interp(mass, mk, kb_arr)
	volume = mass / RHO_W
	s_nat = float(h_cfg["nat_oppervlak_factor"]) * awp
	var it := float(h_cfg["traagheid_waterlijn_factor"]) * lwl * pow(bwl, 3.0) / 12.0
	gm = kb + it / volume - kg

	has_kn = false
	if h_cfg.has("kn_tabel"):
		var kn_t: Dictionary = h_cfg["kn_tabel"]
		var hoeken: Array = kn_t["hoeken_graden"]
		var kn_m_list: Array = kn_t["massa_kg"]
		var kn_rows: Array = kn_t["kn_m"]
		kn_hoeken.resize(hoeken.size())
		kn_vals.resize(hoeken.size())
		for i in range(hoeken.size()):
			kn_hoeken[i] = deg_to_rad(float(hoeken[i]))
			var col_vals: Array = []
			for r_idx in range(kn_rows.size()):
				col_vals.append(float(kn_rows[r_idx][i]))
			kn_vals[i] = _interp(mass, kn_m_list, col_vals)
		phi_dek = deg_to_rad(_interp(mass, kn_m_list, kn_t["dolboord_onder_graden"]))
		has_kn = true
	else:
		phi_dek = atan2(float(h_cfg["dolboord_z"]) - z_wl, 0.5 * bwl)

	var d_cfg: Dictionary = cfg["dynamica"]
	m_x = mass * (1.0 + float(d_cfg["toegevoegde_massa_vooruit"]))
	m_y = mass * (1.0 + float(d_cfg["toegevoegde_massa_opzij"]))
	i_z = mass * pow(float(d_cfg["gyratiestraal_gieren_m"]), 2.0) * 1.3
	i_x = mass * pow(float(d_cfg["gyratiestraal_hellen_m"]), 2.0)
	c_roll = 2.0 * float(d_cfg["helldemping_ratio"]) * sqrt(maxf(1.0, mass * G * gm * i_x))

	# Waterline polygon segments for Faltinsen added wave resistance
	golf_segmenten.clear()
	if cfg.has("golven"):
		var wl_xy: Array = cfg["golven"]["waterlijn_xy"]
		var rand: Array[Vector2] = []
		for pt in wl_xy:
			rand.append(Vector2(float(pt[0]), float(pt[1])))
		for idx in range(wl_xy.size() - 1, -1, -1):
			var pt: Array = wl_xy[idx]
			rand.append(Vector2(float(pt[0]), -float(pt[1])))
		var rlen := rand.size()
		for i in range(rlen):
			var p0 := rand[i]
			var p1 := rand[(i + 1) % rlen]
			var dl := p0.distance_to(p1)
			if dl < 1e-6:
				continue
			var tx := (p1.x - p0.x) / dl
			var ty := (p1.y - p0.y) / dl
			golf_segmenten.append({
				"xm": 0.5 * (p0.x + p1.x),
				"ym": 0.5 * (p0.y + p1.y),
				"tx": tx,
				"ty": ty,
				"nx": ty,
				"ny": -tx,
				"dl": dl,
			})

	# Slice mainsail & jib polygons
	zeilen.clear()
	var z_all: Dictionary = cfg["zeilen"]
	for naam in ["grootzeil", "fok"]:
		var zc: Dictionary = z_all[naam]
		var pts: Array = zc["hoekpunten_xz"]
		var pl := _zeil_plakjes(pts, int(zc["plakjes"]), float(zc["oppervlak_m2"]))
		var z_min := INF
		var z_max := -INF
		for pt in pts:
			z_min = minf(z_min, float(pt[1]))
			z_max = maxf(z_max, float(pt[1]))
		var hoogte := z_max - z_min
		var ar := hoogte * hoogte / float(zc["oppervlak_m2"])
		zeilen[naam] = {"cfg": zc, "plakjes": pl, "AR": ar}


func _oprichtend_moment(phi_rad: float) -> float:
	var a := absf(phi_rad)
	var gz := 0.0
	if has_kn:
		if a <= phi_dek:
			gz = _interp_f64(a, kn_hoeken, kn_vals) - kg * sin(a)
		else:
			var gz_dek := _interp_f64(phi_dek, kn_hoeken, kn_vals) - kg * sin(phi_dek)
			gz = gz_dek * maxf(0.0, 1.0 - (a - phi_dek) / deg_to_rad(25.0))
	else:
		if a <= phi_dek:
			gz = gm * sin(a)
		else:
			gz = gm * sin(phi_dek) * maxf(0.0, 1.0 - (a - phi_dek) / deg_to_rad(25.0))
	var mag := mass * G * gz
	return -mag if phi_rad >= 0.0 else mag


func _wind_op_hoogte(v_ref: float, h: float) -> float:
	var w_cfg: Dictionary = cfg["wind"]
	return v_ref * pow(maxf(0.3, h) / float(w_cfg["referentiehoogte_m"]), float(w_cfg["profiel_exponent"]))


func _golfkracht(hs: float, tp: float, richting_lichaam: float, u_speed: float) -> Vector3:
	## Faltinsen et al. (1980) x Fujii & Takahashi (1975) JONSWAP added wave resistance.
	## Returns Vector3(Fx_N, Fy_N, N_Nm).
	if hs <= 0.005 or tp <= 0.05 or golf_segmenten.is_empty():
		return Vector3.ZERO
	var gv: Dictionary = cfg["golven"]
	var kx := -cos(richting_lichaam)
	var ky := -sin(richting_lichaam)
	var g1 := Vector3.ZERO
	var g2 := Vector3.ZERO
	for seg in golf_segmenten:
		var kn: float = kx * float(seg["nx"]) + ky * float(seg["ny"])
		if kn >= 0.0:
			continue
		var dl := float(seg["dl"])
		var tx := float(seg["tx"])
		var ty := float(seg["ty"])
		var nx := float(seg["nx"])
		var ny := float(seg["ny"])
		var xm := float(seg["xm"])
		var ym := float(seg["ym"])
		var a1 := kn * kn * dl
		var a2 := (1.0 + tx * (tx * kx + ty * ky)) * dl
		var mom_arm := (xm - x_cg) * ny - ym * nx
		g1.x -= a1 * nx
		g1.y -= a1 * ny
		g1.z -= a1 * mom_arm
		g2.x -= a2 * nx
		g2.y -= a2 * ny
		g2.z -= a2 * mom_arm

	var wp := TAU / tp
	var n_steps := int(gv["spectrum_stappen"])
	var gam := float(gv["spectrum_gamma"])
	var ratio := 3.5 / 0.7
	var ws: PackedFloat64Array = PackedFloat64Array()
	var dw: PackedFloat64Array = PackedFloat64Array()
	var vorm: PackedFloat64Array = PackedFloat64Array()
	ws.resize(n_steps)
	dw.resize(n_steps)
	vorm.resize(n_steps)
	var m0 := 0.0
	for i in range(n_steps):
		var fi := float(i)
		var fn := float(n_steps)
		var w := wp * 0.7 * pow(ratio, (fi + 0.5) / fn)
		var d_w := wp * 0.7 * (pow(ratio, (fi + 1.0) / fn) - pow(ratio, fi / fn))
		var sg := 0.07 if w <= wp else 0.09
		var r_exp := exp(-pow(w - wp, 2.0) / (2.0 * sg * sg * wp * wp))
		var v_s := pow(w, -5.0) * exp(-1.25 * pow(wp / w, 4.0)) * pow(gam, r_exp)
		ws[i] = w
		dw[i] = d_w
		vorm[i] = v_s
		m0 += v_s * d_w
	if m0 <= 1e-12:
		return Vector3.ZERO
	var schaal := hs * hs / 16.0 / m0
	var uv := maxf(u_speed, 0.0)
	var diepte := float(gv["waterdiepte_m"])
	var diepgang := float(gv["diepgang_m"])
	var f_res := Vector3.ZERO
	for i in range(n_steps):
		var w := ws[i]
		var za2 := 2.0 * vorm[i] * schaal * dw[i]
		var k := _golfgetal(w, diepte)
		var kd := k * diepgang
		var i1 := _bessel_i1(kd)
		var k1 := _bessel_k1(kd)
		var alfa := (PI * PI * i1 * i1) / maxf(PI * PI * i1 * i1 + k1 * k1, 1e-12)
		var c := 0.5 * RHO_W * G * za2 * alfa
		var snel := 2.0 * w * uv / G * maxf(0.0, -kx)
		if kx > 0.0:
			var fac := maxf(0.0, 1.0 - uv * kx * k / w)
			c *= fac * fac
		f_res += (g1 + g2 * snel) * c
	return f_res


func reset_state(start_x: float, start_z: float, compass_heading: float) -> void:
	pos = Vector3(start_x, 0.06, start_z)
	yaw = PI * 0.5 - compass_heading
	pitch = 0.0
	phi = 0.0
	u = 0.0
	v = 0.0
	r = 0.0
	p_roll = 0.0
	vy = 0.0
	q_pitch = 0.0
	boom = 0.0
	jib = 0.0
	rudder = 0.0
	rudder_rate = 0.0
	rudder_accel = 0.0
	_prev_roer_vs = 0.0
	_prev_roer_rate = 0.0
	board = 1.0
	_aw_init = false
	flooded = false
	on_land = false
	heel = 0.0


func get_forward_xz() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func get_right_xz() -> Vector3:
	# Boat local +Z (starboard) in world XZ
	return Vector3(sin(yaw), 0.0, cos(yaw))


func get_compass_heading() -> float:
	var f := get_forward_xz()
	return atan2(f.x, -f.z)


func get_boat_basis() -> Basis:
	# Rotate by yaw around +Y, then pitch around local +Z, then phi around local +X (phi>0 = starboard down)
	return Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, phi)


func get_boat_transform() -> Transform3D:
	return Transform3D(get_boat_basis(), pos)


func get_world_velocity() -> Vector3:
	var fwd := get_forward_xz()
	var port := -get_right_xz()
	return fwd * u + port * v + Vector3(0.0, vy, 0.0)


func step(input: Dictionary, env: EnvState, lake: LakeData, dt: float) -> Dictionary:
	## Advance the fused 6-DOF sailing model by dt seconds.
	## input: { rudder: -1..1 (+stbd), sheet: 0..1, jib_sheet: 0..1, jib_mode: "normal"|"bak"|"los", board: 0..1 }
	var t := env.sim_time
	var fwd := get_forward_xz()
	var stbd := get_right_xz()
	var port := -stbd
	var basis := get_boat_basis()

	# ---------------- 1. 15-point live Gerstner wave buoyancy (heave, pitch, wave-slope roll)
	var fy_buoy := 0.0
	var pitch_mom := 0.0
	var wave_roll_mom := 0.0
	var wet := 0
	var h_port_sum := 0.0
	var h_stbd_sum := 0.0
	var n_port := 0
	var n_stbd := 0
	var world_vel := get_world_velocity()
	var omega_world := basis * Vector3(p_roll, r, q_pitch)

	for hp in hull_pts:
		var lp: Vector3 = hp["p"]
		var area: float = float(hp["a"])
		var rel := basis * lp
		var wp := pos + rel
		var wh := env.water_height(wp.x, wp.z, t)
		if lp.z < -0.1:
			h_port_sum += wh
			n_port += 1
		elif lp.z > 0.1:
			h_stbd_sum += wh
			n_stbd += 1
		var sub := clampf(wh - wp.y, 0.0, 0.75)
		if sub <= 0.0:
			continue
		wet += 1
		var pt_v := world_vel + omega_world.cross(rel)
		var fy_pt := RHO_W * G * area * sub - 2600.0 * area * pt_v.y
		fy_buoy += fy_pt
		# Pitch moment about local +Z: positive x (bow) pushed up => positive pitch (bow up)
		pitch_mom += lp.x * fy_pt

	# Wave surface cross-slope gently rocks the boat in roll without overriding KN/GZ hydrostatics
	if n_port > 0 and n_stbd > 0:
		var h_port := h_port_sum / float(n_port)
		var h_stbd := h_stbd_sum / float(n_stbd)
		var wave_slope := clampf((h_port - h_stbd) / maxf(bwl, 1.0), -0.35, 0.35)
		# Port higher than starboard => wave tries to roll boat toward starboard (+phi)
		wave_roll_mom = mass * G * gm * wave_slope * 0.85

	var in_water := 1.0 if wet > 0 else 0.0

	# ---------------- 2. Local spatial wind field (gusts, shifts, shore shelter)
	var wv_world := env.wind_vec_at(pos.x, pos.z, t)
	var gust := env.gust_at(pos.x, pos.z, t)
	var ws_local := env.wind_speed * gust
	var target_wx := wv_world.x * ws_local
	var target_wz := wv_world.y * ws_local
	if not _aw_init:
		awx_world = target_wx
		awz_world = target_wz
		_aw_init = true
	else:
		var kf := minf(1.0, dt / 0.35)
		awx_world += (target_wx - awx_world) * kf
		awz_world += (target_wz - awz_world) * kf

	var ws_eff := sqrt(awx_world * awx_world + awz_world * awz_world)
	var w_dir_world := Vector2(awx_world, awz_world) / maxf(ws_eff, 1e-6)
	# Wind travel direction in VletSim body axes (x fwd, y port)
	var twx := w_dir_world.x * fwd.x + w_dir_world.y * fwd.z
	var twy := w_dir_world.x * port.x + w_dir_world.y * port.z
	var wr := atan2(-twy, -twx) # where wind comes FROM in body frame (>0 = port)

	# ---------------- 3. VletSim multi-slice sails + slot effect + jib modes
	var cphi := cos(phi)
	var sphi := sin(phi)
	var fx_tot := 0.0
	var fy_tot := 0.0
	var k_tot := wave_roll_mom
	var n_tot := 0.0

	var zeil_fy := 0.0
	var zeil_n := 0.0
	var water_fy := 0.0
	var water_n := 0.0

	var sp_cfg: Dictionary = cfg["zeilen"]["spleet"]
	var prof: Dictionary = cfg["zeilen"]["profiel"]
	var gz: Dictionary = zeilen["grootzeil"]
	var fk: Dictionary = zeilen["fok"]

	# Apparent wind at mid-mast (for sail side, slot effect, HUD/vane)
	var hz_ref := 2.5 - z_wl
	var ux0 := u - r * (-hz_ref * sphi)
	var uy0 := v + r * (3.5 - x_cg) - p_roll * (hz_ref * cphi)
	var vw0 := _wind_op_hoogte(ws_eff, hz_ref * cphi)
	var awx0 := vw0 * twx - ux0
	var awy0 := (vw0 * twy - uy0) * cphi
	var gamma0 := atan2(-awy0, -awx0)
	var a_spd := sqrt(awx0 * awx0 + awy0 * awy0)

	# Visual/HUD flow in Web boat frame (+x fwd, +z stbd = -y_vs)
	fa = awx0
	fr = -awy0

	# Control inputs
	sheet = clampf(float(input.get("sheet", 0.45)), 0.0, 1.0)
	jib_sheet = clampf(float(input.get("jib_sheet", 0.45)), 0.0, 1.0)
	var jib_mode: String = str(input.get("jib_mode", "normal"))
	var target_board := clampf(float(input.get("board", 1.0)), 0.0, 1.0)
	board += (target_board - board) * minf(1.0, dt * 0.6)

	# Smooth rudder + angular rate & acceleration for VletSim dynamic rudder effects
	var target_rudder := clampf(float(input.get("rudder", 0.0)), -1.0, 1.0)
	rudder += (target_rudder - rudder) * minf(1.0, dt * 4.5)
	var ro_cfg: Dictionary = cfg["aanhangsels"]["roer"]
	var max_roer_rad := deg_to_rad(float(ro_cfg.get("max_hoek_graden", 40.0)))
	var roer_vs := -rudder * max_roer_rad # VletSim sign: + = turn to port
	var raw_rate := (roer_vs - _prev_roer_vs) / maxf(dt, 1e-4)
	var max_rate := deg_to_rad(float(ro_cfg.get("max_draaisnelheid_graden_s", 150.0)))
	rudder_rate = clampf(raw_rate, -max_rate, max_rate)
	rudder_accel = clampf((rudder_rate - _prev_roer_rate) / maxf(dt, 1e-4), -12.0, 12.0)
	_prev_roer_vs = roer_vs
	_prev_roer_rate = rudder_rate

	# Sail side flip on tack/gybe (with hysteresis at 3 deg)
	if (gamma0 < -deg_to_rad(3.0) and zeilkant_main == -1) or (gamma0 > deg_to_rad(3.0) and zeilkant_main == 1):
		zeilkant_main = -zeilkant_main
	if jib_mode == "bak":
		# Held to windward: opposite of leeward side
		zeilkant_jib = 1 if gamma0 >= 0.0 else -1
	else:
		if (gamma0 < -deg_to_rad(3.0) and zeilkant_jib == -1) or (gamma0 > deg_to_rad(3.0) and zeilkant_jib == 1):
			zeilkant_jib = -zeilkant_jib

	var gz_cfg: Dictionary = gz["cfg"]
	var fk_cfg: Dictionary = fk["cfg"]
	var schoot_gz_deg := lerpf(float(gz_cfg.get("min_schoothoek_graden", 8.0)), float(gz_cfg["max_schoothoek_graden"]), sheet)
	# Allow jib easing up to 58 deg for broad/beam reach trim while keeping close-hauled min at 22 deg
	var fk_max_deg := maxf(float(fk_cfg["max_schoothoek_graden"]), 58.0)
	var schoot_fk_deg := lerpf(float(fk_cfg.get("min_schoothoek_graden", 22.0)), fk_max_deg, jib_sheet)

	var dm := minf(schoot_gz_deg, rad_to_deg(absf(gamma0)))
	var dj := minf(schoot_fk_deg, rad_to_deg(absf(gamma0)))
	if jib_mode == "bak":
		dj = 28.0
	elif jib_mode == "los":
		dj = rad_to_deg(absf(gamma0))

	# Slot effect (spleetwerking) & backwinding (bakken)
	var spleet_valid := false
	var spleet_m := 0.0
	var s_fac := 0.0
	var bak_val := 0.0
	if bool(sp_cfg["aan"]) and jib_mode == "normal" and zeilkant_jib == zeilkant_main:
		spleet_valid = true
		var fk_plakjes: Array = fk["plakjes"]
		var mid: Dictionary = fk_plakjes[fk_plakjes.size() / 2]
		var koorde := 2.0 * float(mid["arm"])
		var x_al := float(mid["x_voorlijk"]) - koorde * cos(deg_to_rad(dj))
		var y_al := koorde * sin(deg_to_rad(dj))
		var achter_mast := float(gz_cfg["draaipunt_x"]) - x_al
		var y_gr := maxf(0.0, achter_mast) * tan(deg_to_rad(dm))
		var overtrim := float(sp_cfg.get("overtrim_gevoeligheid_m", 0.5)) * maxf(0.0, sin(deg_to_rad(dm)) - sin(deg_to_rad(dj)))
		spleet_m = y_al - y_gr - overtrim
		var opt_sp := float(sp_cfg["optimale_spleet_m"])
		var br_sp := float(sp_cfg["spleet_breedte_m"])
		s_fac = exp(-pow((spleet_m - opt_sp) / br_sp, 2.0))
		s_fac *= _smooth01((float(sp_cfg["werkt_tot_windhoek_graden"]) - rad_to_deg(absf(gamma0))) / float(sp_cfg.get("afbouw_graden", 30.0)))
		var bak_onder := float(sp_cfg["bakken_onder_m"])
		bak_val = clampf((bak_onder - spleet_m) / bak_onder, 0.0, 1.0)

	# Slice-by-slice sail integration
	var main_tel := {}
	var jib_tel := {}
	var total_drive := 0.0

	for naam in ["grootzeil", "fok"]:
		var z_obj: Dictionary = zeilen[naam]
		var zc: Dictionary = z_obj["cfg"]
		var ar: float = float(z_obj["AR"])
		var kant: int = zeilkant_main if naam == "grootzeil" else zeilkant_jib
		var d_root: float = dm if naam == "grootzeil" else dj
		var twist: float = float(zc["twist_basis_graden"]) + float(zc["twist_per_graad_gevierd"]) * d_root
		var is_jib_bak: bool = (naam == "fok" and jib_mode == "bak")
		var is_jib_los: bool = (naam == "fok" and jib_mode == "los")

		var s_drive := 0.0
		var s_dwars := 0.0
		var s_area := 0.0
		var s_druk_a := 0.0
		var s_alpha_a := 0.0
		var s_cl_a := 0.0
		var s_cd_a := 0.0
		var s_klap_a := 0.0
		var s_ovt_a := 0.0

		for pl in z_obj["plakjes"]:
			var h: float = float(pl["z"]) - z_wl
			var d_i_max: float = d_root + twist * (float(pl["hoogte_fractie"]) - 0.3)
			var x_ce0: float = float(pl["x_voorlijk"]) - float(pl["arm"])
			var y_h := -h * sphi
			var z_h := h * cphi
			var ux := u - r * y_h
			var uy := v + r * (x_ce0 - x_cg) - p_roll * z_h
			var vw := _wind_op_hoogte(ws_eff, z_h)
			var awx := vw * twx - ux
			var awy := (vw * twy - uy) * cphi
			var q_snel := sqrt(awx * awx + awy * awy)
			if q_snel < 1e-6:
				continue
			var gamma := atan2(-awy, -awx)
			var ga := absf(gamma)
			var sg := 1.0 if gamma >= 0.0 else -1.0

			var d_i := 0.0
			var alpha := 0.0
			var force_sign := 1.0
			if is_jib_los:
				d_i = rad_to_deg(ga)
				alpha = 0.0
			elif is_jib_bak:
				# Backed jib held on windward side: flow strikes the back face and pushes bow to leeward
				d_i = d_root
				alpha = minf(85.0, rad_to_deg(ga) + d_i)
				force_sign = -1.0 # lift pushes bow away from wind (toward leeward)
			else:
				var max_allowed := (fk_max_deg if naam == "fok" else float(zc["max_schoothoek_graden"])) + 10.0
				d_i = clampf(d_i_max, 0.0, minf(max_allowed, rad_to_deg(ga)))
				alpha = rad_to_deg(ga) - d_i

			var alpha_eff := alpha
			var bonus := 0.0
			var qf := 1.0
			if naam == "grootzeil":
				alpha_eff = alpha - float(sp_cfg["grootzeil_neerstroming_graden"]) * s_fac
				bonus = float(sp_cfg["grootzeil_clmax_bonus"]) * s_fac
			elif naam == "fok" and not is_jib_bak and not is_jib_los:
				qf = 1.0 + float(sp_cfg["fok_windversterking"]) * s_fac

			var coef := _zeil_coefficienten(alpha_eff, float(zc["bolling"]), ar, prof, bonus)
			var cl: float = float(coef["cl"])
			var cd: float = float(coef["cd"])
			var cn: float = float(coef["cn"])
			var klap: float = float(coef["klapper"])
			var ovt: float = float(coef["overtrek"])
			if is_jib_los:
				cl = 0.0
				klap = 1.0
			if naam == "grootzeil" and bak_val > 0.0:
				cl *= 1.0 - float(sp_cfg["bakken_liftverlies"]) * bak_val
				cd += 0.03 * bak_val

			var q_dyn := 0.5 * RHO_A * q_snel * q_snel * qf
			var area_pl := float(pl["A"])
			var l_f := q_dyn * area_pl * cl
			var d_f := q_dyn * area_pl * cd

			var wx_dir := -cos(ga)
			var wy_dir := -sg * sin(ga)
			var lx_dir := sin(ga) * force_sign
			var ly_dir := -sg * cos(ga)
			var f_x := d_f * wx_dir + l_f * lx_dir
			var f_h := d_f * wy_dir + l_f * ly_dir

			var x_ce := float(pl["x_voorlijk"]) - float(pl["arm"]) * cos(deg_to_rad(d_i))
			var y_ce0 := float(kant) * float(pl["arm"]) * sin(deg_to_rad(d_i))
			var y_ce := y_ce0 * cphi - h * sphi
			var z_ce := y_ce0 * sphi + h * cphi

			var fy_p := f_h * cphi
			var fz_p := f_h * sphi
			fx_tot += f_x
			fy_tot += fy_p
			k_tot += y_ce * fz_p - z_ce * fy_p
			var dn := (x_ce - x_cg) * fy_p - y_ce * f_x
			n_tot += dn
			zeil_fy += fy_p
			zeil_n += dn

			s_drive += f_x
			s_dwars += f_h
			s_area += area_pl
			s_druk_a += q_dyn * cn * area_pl
			s_alpha_a += alpha * area_pl
			s_cl_a += cl * area_pl
			s_cd_a += cd * area_pl
			s_klap_a += klap * area_pl
			s_ovt_a += ovt * area_pl

		var a_den := maxf(s_area, 1e-9)
		total_drive += s_drive
		var t_dict := {
			"zeilhoek_graden": d_root,
			"twist_graden": twist,
			"invalshoek_graden": s_alpha_a / a_den,
			"CL": s_cl_a / a_den,
			"CD": s_cd_a / a_den,
			"drukverschil_Pa": s_druk_a / a_den,
			"aandrijving_N": s_drive,
			"dwarskracht_N": s_dwars,
			"klapper": s_klap_a / a_den,
			"overtrek": s_ovt_a / a_den,
			"kant": kant,
			"F": sqrt(s_drive * s_drive + s_dwars * s_dwars),
		}
		if naam == "grootzeil":
			main_tel = t_dict
		else:
			jib_tel = t_dict

	# ---------------- 4. Windage of hull, crew & rig
	var w_cfg: Dictionary = cfg["weerstand"]
	var h_hull := 0.5
	var uxh := u
	var uyh := v - p_roll * h_hull
	var vwh := _wind_op_hoogte(ws_eff, h_hull)
	var awxh := vwh * twx - uxh
	var awyh := vwh * twy - uyh
	var sph := sqrt(awxh * awxh + awyh * awyh)
	var qah := 0.5 * RHO_A * float(w_cfg["windvang_cd"]) * float(w_cfg["windvang_romp_bemanning_m2"]) * sph
	var fh_hull := qah * awyh / maxf(cphi, 0.2)
	fx_tot += qah * awxh
	fy_tot += fh_hull * cphi
	k_tot += -h_hull * fh_hull * cphi

	var h_rig := float(w_cfg.get("windvang_tuig_hoogte_m", 3.0)) - z_wl
	var y_rig := -h_rig * sphi
	var z_rig := h_rig * cphi
	var uxr := u - r * y_rig
	var uyr := v + r * (3.6 - x_cg) - p_roll * z_rig
	var vwr := _wind_op_hoogte(ws_eff, z_rig)
	var awxr := vwr * twx - uxr
	var awyr := (vwr * twy - uyr) * cphi
	var qar := 0.5 * RHO_A * 1.1 * float(w_cfg.get("windvang_tuig_m2", 0.6)) * sqrt(awxr * awxr + awyr * awyr)
	var fx_r := qar * awxr
	var fh_r := qar * awyr
	fx_tot += fx_r
	fy_tot += fh_r * cphi
	k_tot += y_rig * (fh_r * sphi) - z_rig * (fh_r * cphi)
	n_tot += (3.6 - x_cg) * (fh_r * cphi) - y_rig * fx_r

	# ---------------- 5. Hull resistance (ITTC-1957 + Delft Froude + heel penalty)
	var v_abs := absf(u)
	var re := maxf(1e4, v_abs * lwl / NU_W)
	var log_re := log(re) / log(10.0)
	var cf := 0.075 / pow(log_re - 2.0, 2.0)
	var r_wrijving := 0.5 * RHO_W * v_abs * v_abs * s_nat * cf * (1.0 + float(w_cfg["vormfactor"]))
	var fn_num := v_abs / sqrt(G * lwl)
	var r_golf := mass * G * _interp(fn_num, w_cfg["golf_froude"], w_cfg["golf_per_gewicht"])
	r_golf *= 1.0 + float(w_cfg["hellingtoeslag_per_rad2"]) * phi * phi
	var r_tot := (r_wrijving + r_golf) * in_water
	if v_abs > 1e-6:
		fx_tot += (-r_tot if u > 0.0 else r_tot)

	# ---------------- 6. JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance
	var fetch_m := env.fetch_at(pos.x, pos.z)
	var jonswap := golven_uit_wind(ws_eff, fetch_m)
	var hs := jonswap.x
	var tp := jonswap.y
	var golf_f := Vector3.ZERO
	if in_water > 0.5 and hs > 0.01:
		golf_f = _golfkracht(hs, tp, wr, u)
		fx_tot += golf_f.x
		fy_tot += golf_f.y
		n_tot += golf_f.z

	# ---------------- 7. 3D Foils (centreboard, lateral hull, rudder) + 6-strip cross-flow + downwash + rudder kick
	var ah: Dictionary = cfg["aanhangsels"]
	var diep := -(z_wl - float(cfg["hydrostatica"]["kiel_z"])) * 0.5

	# Helper closure via inline calls
	var zw_cfg: Dictionary = ah["zwaard"]
	var opp_z := float(zw_cfg["oppervlak_m2"]) * maxf(0.03, board)
	var diep_z := float(zw_cfg["diepte_m"]) * (0.25 + 0.75 * board)
	var x_z := float(zw_cfg["x"]) - (1.0 - board) * 0.25
	var z_z := diep - diep_z * 0.5
	var y_z := -z_z * sphi
	var uxz := u - r * y_z
	var uyz := (v + r * (x_z - x_cg) - p_roll * z_z) * cphi
	var vl_z := sqrt(uxz * uxz + uyz * uyz)
	var fz_val := 0.0
	var a_z := 0.0
	var cl_z := 0.0
	var ar_z := 2.0 * diep_z * diep_z / maxf(opp_z, 1e-4)
	if vl_z >= 1e-4 and opp_z > 0.0 and in_water > 0.5:
		a_z = atan2(uyz, absf(uxz))
		var cdcl := _vleugel_coefficienten(a_z, ar_z, float(zw_cfg["clmax"]), float(zw_cfg["cd0"]), float(zw_cfg["rendement_e"]))
		cl_z = cdcl.x
		var cd_z := cdcl.y
		var q_z := 0.5 * RHO_W * vl_z * vl_z * opp_z
		var ex := uxz / vl_z
		var ey := uyz / vl_z
		var sg_z := 1.0 if uxz >= 0.0 else -1.0
		var fx_z := q_z * (-cd_z * ex + sg_z * cl_z * ey)
		var fh_z := q_z * (-cd_z * ey - sg_z * cl_z * ex)
		fz_val = fh_z
		var fy_z := fh_z * cphi
		fx_tot += fx_z
		fy_tot += fy_z
		k_tot += y_z * (fh_z * sphi) - z_z * fy_z
		var dn_z := (x_z - x_cg) * fy_z - y_z * fx_z
		n_tot += dn_z
		water_fy += fy_z
		water_n += dn_z

	# Hull lateral foil
	var rl_cfg: Dictionary = ah["romp_lateraal"]
	var opp_rl := float(rl_cfg["oppervlak_m2"])
	var x_rl := float(rl_cfg["x"])
	var y_rl := -diep * sphi
	var uxrl := u - r * y_rl
	var uyrl := (v + r * (x_rl - x_cg) - p_roll * diep) * cphi
	var vl_rl := sqrt(uxrl * uxrl + uyrl * uyrl)
	var fr_val := 0.0
	if vl_rl >= 1e-4 and opp_rl > 0.0 and in_water > 0.5:
		var a_rl := atan2(uyrl, absf(uxrl))
		var ar_rl := 2.0 * pow(float(rl_cfg["diepte_m"]), 2.0) / opp_rl
		var cdcl_rl := _vleugel_coefficienten(a_rl, ar_rl, float(rl_cfg["clmax"]), float(rl_cfg["cd0"]), float(rl_cfg["rendement_e"]))
		var q_rl := 0.5 * RHO_W * vl_rl * vl_rl * opp_rl
		var ex := uxrl / vl_rl
		var ey := uyrl / vl_rl
		var sg_rl := 1.0 if uxrl >= 0.0 else -1.0
		var fx_rl := q_rl * (-cdcl_rl.y * ex + sg_rl * cdcl_rl.x * ey)
		var fh_rl := q_rl * (-cdcl_rl.y * ey - sg_rl * cdcl_rl.x * ex)
		fr_val = fh_rl
		var fy_rl := fh_rl * cphi
		fx_tot += fx_rl
		fy_tot += fy_rl
		k_tot += y_rl * (fh_rl * sphi) - diep * fy_rl
		var dn_rl := (x_rl - x_cg) * fy_rl - y_rl * fx_rl
		n_tot += dn_rl
		water_fy += fy_rl
		water_n += dn_rl

	# 6-strip hull cross-flow drag
	var som_dw := 0.0
	if ah.has("romp_dwarsstroming") and in_water > 0.5:
		var dw_cfg: Dictionary = ah["romp_dwarsstroming"]
		var n_str := int(dw_cfg["stroken"])
		var diepgang_h := z_wl - float(cfg["hydrostatica"]["kiel_z"])
		var a_strook := lwl * diepgang_h * float(dw_cfg.get("oppervlak_factor", 1.0)) / float(n_str)
		var x_achter := float(dw_cfg["midden_x"]) - 0.5 * lwl
		var cd_dw := float(dw_cfg["cd"])
		var y_dw := -diep * sphi
		for i in range(n_str):
			var xi := x_achter + (float(i) + 0.5) * lwl / float(n_str)
			var uy_i := (v + r * (xi - x_cg) - p_roll * diep) * cphi
			var f_i := -0.5 * RHO_W * cd_dw * a_strook * absf(uy_i) * uy_i
			var fy_i := f_i * cphi
			fy_tot += fy_i
			k_tot += y_dw * (f_i * sphi) - diep * fy_i
			var dn_i := (xi - x_cg) * fy_i
			n_tot += dn_i
			water_fy += fy_i
			water_n += dn_i
			som_dw += f_i

	# Rudder with Prandtl centreboard downwash + angular rate AoA + added-mass kick
	var x_ro := float(ro_cfg["x"])
	var opp_ro := float(ro_cfg["oppervlak_m2"])
	var diep_ro := float(ro_cfg["diepte_m"])
	var koorde_ro := float(ro_cfg["koorde_m"])
	var z_ro := diep - diep_ro * 0.5
	var y_ro := -z_ro * sphi
	var ux_ro := u - r * y_ro
	var uy_ro := (v + r * (x_ro - x_cg) - p_roll * z_ro) * cphi
	var vl_ro := sqrt(ux_ro * ux_ro + uy_ro * uy_ro)

	var extra_aoa := rudder_rate * 0.75 * koorde_ro / maxf(0.3, absf(ux_ro))
	var lim_aoa := deg_to_rad(float(ro_cfg.get("max_extra_invalshoek_graden", 8.0)))
	extra_aoa = clampf(extra_aoa, -lim_aoa, lim_aoa)

	var neer := 0.0
	if board > 0.05 and opp_z > 0.0:
		neer = float(ro_cfg.get("neerstroming_factor", 0.8)) * 2.0 * cl_z / (PI * ar_z)

	var froer := 0.0
	var a_roer := 0.0
	if vl_ro >= 1e-4 and opp_ro > 0.0 and in_water > 0.5:
		var sg_ro := 1.0 if ux_ro >= 0.0 else -1.0
		a_roer = atan2(uy_ro, absf(ux_ro)) - neer + sg_ro * (roer_vs + extra_aoa)
		var ar_ro := 2.0 * diep_ro * diep_ro / opp_ro
		var cdcl_ro := _vleugel_coefficienten(a_roer, ar_ro, float(ro_cfg["clmax"]), float(ro_cfg["cd0"]), float(ro_cfg["rendement_e"]))
		var q_ro := 0.5 * RHO_W * vl_ro * vl_ro * opp_ro
		var ex := ux_ro / vl_ro
		var ey := uy_ro / vl_ro
		var fx_ro := q_ro * (-cdcl_ro.y * ex + sg_ro * cdcl_ro.x * ey)
		var fh_ro := q_ro * (-cdcl_ro.y * ey - sg_ro * cdcl_ro.x * ex)
		froer = fh_ro
		var fy_ro := fh_ro * cphi
		fx_tot += fx_ro
		fy_tot += fy_ro
		k_tot += y_ro * (fh_ro * sphi) - z_ro * fy_ro
		n_tot += (x_ro - x_cg) * fy_ro - y_ro * fx_ro

	# Added-mass rudder kick on rapid tiller push
	var m_a_ro := RHO_W * PI * 0.25 * koorde_ro * koorde_ro * diep_ro
	var f_kick := clampf(-m_a_ro * rudder_accel * koorde_ro * 0.5, -float(ro_cfg.get("max_kick_N", 300.0)), float(ro_cfg.get("max_kick_N", 300.0))) * in_water
	fy_tot += f_kick * cphi
	k_tot += -diep * (f_kick * cphi)
	n_tot += (x_ro - x_cg) * (f_kick * cphi)

	# ---------------- 8. KN/GZ hull stability, per-crew hiking, damping, Munk & heel weather helm
	k_tot += _oprichtend_moment(phi)
	var m_cfg: Dictionary = cfg["massa"]
	var bem_list: Array = m_cfg["bemanning"]
	crew_y_vs.clear()
	for bm in bem_list:
		var max_y := float(bm.get("max_uitzit_y", m_cfg["bemanning_max_uitzit_y"]))
		var y_b := max_y * tanh(phi / deg_to_rad(10.0))
		crew_y_vs.append(y_b)
		k_tot += -float(bm["kg"]) * G * y_b * cphi

	var d_cfg: Dictionary = cfg["dynamica"]
	k_tot += -c_roll * p_roll
	n_tot += -float(d_cfg["gierdemping"]) * r

	# Munk moment (slender body instability -> natural weather helm when drifting)
	var munk := -float(d_cfg.get("munk_factor", 0.5)) * (m_y - m_x) * u * v * in_water
	n_tot += munk

	# Asymmetric heeled hull weather helm
	var ty_heel := 420.0 * phi * u * absf(u) * in_water # phi > 0 (heeled stbd) => luffs to port (+r)
	n_tot += ty_heel

	# ---------------- 9. Shore beaching collision (landSDF)
	on_land = false
	if lake != null:
		var sdf_val := lake.land_sdf(pos.x, pos.z)
		if sdf_val > -2.2:
			on_land = true
			var grad := lake.land_grad(pos.x, pos.z)
			var push := 2600.0 * (sdf_val + 2.2)
			var wv_cur := get_world_velocity()
			var push_world := Vector2(-grad.x * push - 900.0 * wv_cur.x, -grad.y * push - 900.0 * wv_cur.z)
			fx_tot += push_world.x * fwd.x + push_world.y * fwd.z
			fy_tot += push_world.x * port.x + push_world.y * port.z

	# ---------------- 10. Integrate 6-DOF equations of motion (semi-implicit Euler)
	var du := (fx_tot + m_y * v * r) / m_x
	var dv := (fy_tot - m_x * u * r) / m_y
	var dr := n_tot / i_z
	var dp := k_tot / i_x

	u += du * dt
	v += dv * dt
	r += dr * dt
	p_roll += dp * dt
	phi = clampf(phi + p_roll * dt, -1.35, 1.35)
	yaw += r * dt

	# Heave & Pitch integration from 15-point Gerstner buoyancy
	var ay := (fy_buoy - mass * G) / (mass * 1.35)
	vy = (vy + ay * dt) * (1.0 - 0.5 * dt)
	pos.y = clampf(pos.y + vy * dt, -1.5, 2.5)

	var i_pitch := mass * 2.2
	var a_pitch := (pitch_mom - 2400.0 * q_pitch - 3200.0 * pitch) / i_pitch
	q_pitch += a_pitch * dt
	pitch = clampf(pitch + q_pitch * dt, -0.45, 0.45)

	# Horizontal world position update
	var fwd_new := get_forward_xz()
	var port_new := -get_right_xz()
	pos.x += (u * fwd_new.x + v * port_new.x) * dt
	pos.z += (u * fwd_new.z + v * port_new.z) * dt

	# ---------------- 11. Update visual states & combined telemetry
	var target_boom := -float(zeilkant_main) * deg_to_rad(dm)
	boom += (target_boom - boom) * minf(1.0, dt * 6.0)
	var target_jib := -float(zeilkant_jib) * deg_to_rad(dj)
	jib += (target_jib - jib) * minf(1.0, dt * 6.0)

	side = -float(zeilkant_main) # +1 = starboard, -1 = port
	jside = -float(zeilkant_jib)
	heel = -phi                  # Web sign convention
	aoa = deg_to_rad(float(main_tel.get("invalshoek_graden", 0.0)))
	jaoa = deg_to_rad(float(jib_tel.get("invalshoek_graden", 0.0)))
	flap = float(main_tel.get("klapper", 0.0))
	jflap = float(jib_tel.get("klapper", 0.0))
	main_f = float(main_tel.get("F", 0.0))
	jib_f = float(jib_tel.get("F", 0.0))
	sail_force = main_f + jib_f
	drive = total_drive
	stall_main = float(main_tel.get("overtrek", 0.0)) > 0.5
	stall_jib = float(jib_tel.get("overtrek", 0.0)) > 0.5 and jib_mode == "normal"

	# Leeway (+ = sliding starboard = -v in VletSim)
	leeway = atan2(-v, maxf(0.05, absf(u)))
	var a_stall_z := float(zw_cfg["clmax"]) / (TAU * ar_z / (ar_z + 2.0)) + deg_to_rad(3.0)
	board_load = absf(a_z) / maxf(a_stall_z, 0.05)

	# CE (D) and CLR (L) converted from VletSim x (from transom) to Godot local x (from midship)
	var x_off := 2.85
	var zp_vs := (x_cg + zeil_n / zeil_fy) if absf(zeil_fy) > 1.0 else x_cg
	var lp_vs := (x_cg + water_n / water_fy) if absf(water_fy) > 1.0 else x_cg
	ce = zp_vs - x_off
	clr = lp_vs - x_off
	lat_force = -water_fy
	flooded = absf(phi) > phi_dek

	telemetry = {
		"schijnbare_wind_hoek": rad_to_deg(gamma0),
		"schijnbare_wind": a_spd,
		"spleet_geldig": spleet_valid,
		"spleet_m": spleet_m,
		"spleet_factor": s_fac,
		"bakken": bak_val,
		"grootzeil": main_tel,
		"fok": jib_tel,
		"R_wrijving_N": r_wrijving,
		"R_golf_N": r_golf,
		"froude": fn_num,
		"golf_Hs": hs,
		"golf_Tp": tp,
		"golf_kracht_x_N": golf_f.x,
		"golf_kracht_y_N": golf_f.y,
		"drifthoek_graden": rad_to_deg(leeway),
		"zwaard_N": fz_val,
		"zwaard_invalshoek": rad_to_deg(a_z),
		"romp_dwars_N": fr_val,
		"romp_dwarsstroming_N": som_dw,
		"roer_N": froer,
		"roer_invalshoek": rad_to_deg(a_roer),
		"roer_neerstroming_graden": rad_to_deg(neer),
		"roer_kick_N": f_kick,
		"munk_moment_Nm": munk,
		"zeilpunt_x": zp_vs,
		"lateraalpunt_x": lp_vs,
		"helling_graden": rad_to_deg(phi),
		"volgelopen": flooded,
		"versnelling_vooruit": du,
	}

	return {
		"apparent": a_spd,
		"awa": atan2(fr, -fa),
		"gust": gust,
		"speed": sqrt(u * u + v * v),
		"vx": u,
	}
