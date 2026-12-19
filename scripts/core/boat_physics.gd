class_name BoatPhysics
extends RefCounted
## Next-generation 6-DOF sailing physics engine for the Scouting Lelievlet.
## Combines:
##  1. Coupled 3D Vortex Lattice Method (SailVLM): 32 coupled vortex-ring panels (5x4 main + 4x3 jib),
##     exact Biot-Savart mutual induction (true Arvel Gentry circulation slot effect: main upwash on jib,
##     jib downwash on main luff, emergent partial-sail luffing & backwinding), two-way FSI cloth velocity
##     damping, mast wake shadow, wrong-side leeway inflow detection, dual-side telltales, and live 3D velocity query.
##  2. Deformable FSI Mass-Spring Cloth Sails (SailCloth): tension-only woven cloth driven by VLM Δp,
##     real boom/gaff rotational dynamics + grootschoot & fokkenschoot tensions, piekeval (twist),
##     onderlijk (camber), and fok-leioog (slot geometry), plus local front-of-sail luffing & backwinding.
##  3. 3D Waterline-Clipped Hull Hydrostatics (HullHydrostatics): 174 oriented hull triangles built from the
##     58 real Lelievlet stations, exact 2/3-depth center of pressure over live Gerstner waves,
##     dynamic 3D crew weight CG & inertia with scramble speed, bow-down "blok" drag, transom drag,
##     continuous open-boat gunwale flooding + Free-Surface Effect ("vrij vloeistofoppervlak") + bailing.
##  4. VletSim Naval Hydrodynamics: ITTC-1957 viscous drag, Delft Systematic Yacht Hull Series Froude
##     wave-making resistance, JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance, 3D mirror-plane
##     foils (centreboard, lateral hull, rudder with high-heel ventilation), 6-strip cross-flow hull drag,
##     Prandtl centreboard->rudder downwash, dynamic rudder rate AoA & added-mass kick, Munk moment, and landSDF grounding.
##
## World axes (Godot): +X = East, +Y = Up, -Z = North (+Z = South).
## Boat local axes: +X = Bow, +Y = Up, +Z = Starboard (-Z = Port).

const G := 9.81
const RHO_W := 1000.0
const RHO_A := 1.225
const NU_W := 1.14e-6
## Rudder input: +-1 = tiller hard over = aanhangsels.roer.max_hoek_graden (85 deg, rudder flat
## across). A sailor steering normally uses at most ~40 deg: past ~25 deg the blade stalls and
## mostly brakes. Bots and autopilots scale their "full rudder" with this factor.
const HELM_HARD_OVER := 28.0 / 85.0

# Sub-solvers
var vlm: SailVLM = SailVLM.new()
var main_cloth: SailCloth = SailCloth.new()
var jib_cloth: SailCloth = SailCloth.new()
var hydro: HullHydrostatics = HullHydrostatics.new()

# Loaded vlet_physics.json parameters & derived hydrostatics
var cfg: Dictionary = {}
var mass: float = 900.0
var x_cg_vs: float = 2.75
var z_wl: float = 0.295
var draft_body: float = 0.29   # live draft at midships along the boat's vertical (m)
var lwl: float = 4.06
var bwl: float = 1.54
var s_nat: float = 5.73
var m_x: float = 945.0
var m_y: float = 1350.0
var i_z_vs: float = 2460.0
var i_x_vs: float = 346.0
var c_roll: float = 500.0
var golf_segmenten: Array = []

# Dynamic 6-DOF state
var pos: Vector3 = Vector3(0.0, 0.04, 0.0)
var yaw: float = 0.0            # Godot Y-rot: 0 = bow East (+X), +PI/2 = bow North (-Z)
var pitch: float = 0.0          # Nose-up pitch about local +Z (+ = bow up, - = bow down!)
var phi: float = 0.0            # Heel about local +X (+ = heeled to starboard, - = port)

var u: float = 0.0              # Surge velocity along bow (+X, m/s)
var v: float = 0.0              # Sway velocity along port (-Z, m/s)
var r: float = 0.0              # Yaw rate about +Y (+ = turning port, rad/s)
var p_roll: float = 0.0         # Roll rate d(phi)/dt (rad/s)
var vy: float = 0.0             # Heave velocity (+Y up, m/s)
var q_pitch: float = 0.0        # Pitch rate d(pitch)/dt (rad/s)

# Sail, rudder, trim, crew smoothed states
var zeilkant_main: int = -1     # VletSim sign: -1 = starboard (+Z), +1 = port (-Z)
var zeilkant_jib: int = -1
var boom: float = 0.3           # Visual/compass boom angle (rad, + = starboard)
var jib: float = 0.3            # Visual/compass jib angle (rad, + = starboard)
var rudder: float = 0.0         # -1..1 (+ = turn starboard)
var rudder_rate: float = 0.0
var rudder_accel: float = 0.0
var _prev_roer_vs: float = 0.0
var _prev_roer_rate: float = 0.0
var board: float = 1.0
var sheet: float = 0.45
var jib_sheet: float = 0.45
var piekeval: float = 0.55
var outhaul: float = 0.50
var jib_lead: float = 0.45
var crew_trim_x: float = 0.0
var crew_hike_z: float = 0.0
var crew_count: int = 2
var _actual_crew_trim_x: float = 0.0
var _actual_crew_hike_z: float = 0.0
var auto_hike: bool = true
var rudder_ventilation: float = 0.0  # share of the blade's design area that is out of the water
# Rudder blade from the 3D model (init_geometry): spanwise strips along the raked stock, each with its
# leading- and trailing-edge point (boat local, blade at 0 deg). Forces are worked out per strip.
var rud_hinge: Vector3 = Vector3(-2.255, -0.091, 0.0)
var rud_axis: Vector3 = Vector3(-0.596864, 0.802342, 0.0)
var rud_le: PackedVector3Array = PackedVector3Array()
var rud_te: PackedVector3Array = PackedVector3Array()
var rud_ds: float = 0.05
var rud_area_ref: float = 0.0        # blade area below the design waterline (m2)
var rudder_delta: float = 0.0        # actual blade angle about the stock (rad, + = trailing edge to SB)
var rudder_force_local: Vector3 = Vector3.ZERO   # total water force on the blade, boat local (N)
var rudder_helm_Nm: float = 0.0      # moment about the stock that the helmsman holds (N m)
var rudder_aoa_deg: float = 0.0      # area-weighted angle of attack (deg, -180..180)
var rudder_flow_ms: float = 0.0      # area-weighted water speed over the blade (m/s)
var rudder_area_wet: float = 0.0     # immersed blade area (m2)
var rudder_ar: float = 0.0           # effective aspect ratio of the immersed blade
var awa_leeway_shift_deg: float = 0.0
var twa_deg: float = 0.0
var boom_in_water: bool = false
var effective_draft_m: float = 0.72
var last_orb_surge: float = 0.0

var _aw_init: bool = false
var awx_world: float = 0.0
var awz_world: float = 0.0
var _last_ws_eff: float = 6.2
var _last_w_dir_local: Vector3 = Vector3(-1.0, 0.0, 0.0)
var _last_vel_local: Vector3 = Vector3.ZERO
var _last_omega_local: Vector3 = Vector3.ZERO
var _last_basis: Basis = Basis.IDENTITY
var _vlm_counter: int = 0
var _vlm_aic_counter: int = 0
var vlm_rhs_stride: int = 2     # Fast cached-LU RHS VLM solve at 30 Hz (when dt=1/60)
var vlm_aic_stride: int = 6     # Full Biot-Savart AIC + LU rebuild at 10 Hz (when dt=1/60)

# Outputs for HUD, compass, visuals, and tests
var fa: float = -1.0
var fr: float = 0.0
var side: float = 1.0
var jside: float = 1.0
var aoa: float = 0.0
var jaoa: float = 0.0
var flap: float = 0.0
var jflap: float = 0.0
var sail_force: float = 0.0
var main_f: float = 0.0
var jib_f: float = 0.0
var drive: float = 0.0
var heel: float = 0.0
var leeway: float = 0.0
var board_load: float = 0.0
var ce: float = 0.3
var clr: float = 0.2
var lat_force: float = 0.0
var board_side_force: float = 0.0  # N, horizontal sideways force of the centreboard (+ = to port); diagnostic for ExplainOverlays
var rudder_side_force: float = 0.0 # N, horizontal sideways force of the rudder (+ = to port); diagnostic for ExplainOverlays
var stall_main: bool = false
var stall_jib: bool = false
var on_land: bool = false
## WP-3.3 — Vaste obstakels zoals steigers, gezet door het parkoers (CourseMode/DockChecker):
## [{"a": Vector2, "b": Vector2, "r": float}] = capsule in wereld-XZ (x = Oost, y = wereld-Z), r = halve breedte (m).
var obstacles: Array = []
## WP-3.3 — Botsing-uitlezing (alleen gemeten, verandert niets aan de fysica zelf):
## naderingssnelheid loodrecht op de steiger/wal (m/s) bij de laatste nieuwe aanraking.
signal impact(speed: float, kind: String, point: Vector2)
var impact_speed: float = 0.0
var impact_kind: String = ""        # "steiger" | "wal"
var impact_count: int = 0           # +1 bij elke nieuwe aanraking
var in_contact: bool = false        # raakt nu een steiger
var contact_force: float = 0.0      # N, huidige duwkracht van steiger(s)
var _was_on_land: bool = false
var flooded: bool = false
var crew_side: float = 1.0
var mast_x_local: float = 0.895

var telemetry: Dictionary = {}

## WP-3.3 — Romp als capsule voor steigerbotsingen (m) en de "fender"-veer van de steiger.
const HULL_HALF_LEN := 2.2
const HULL_HALF_BEAM := 0.8
const DOCK_K := 30000.0          # N/m
const DOCK_C := 3500.0           # N/(m/s) loodrecht
const DOCK_FRICTION_C := 900.0   # N/(m/s) langs de steiger, max 0,4 × normaalkracht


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


func init_geometry(model: ModelData) -> void:
	var mm: Dictionary = model.meta
	mast_x_local = float(mm.get("mastX", 0.895))
	var mast_foot := float(mm.get("mastFoot", -0.17))
	var mast_len := float(mm.get("mastLen", 5.388))
	var mast_top := mast_foot + mast_len
	var boom_y := 0.95
	var boom_len := float(mm.get("boomLen", 2.88))
	var gaff_len := float(mm.get("gaffLen", 2.84))
	var throat_y := (mast_foot + mast_len * 0.71) - boom_y
	var stem_arr: Array = mm.get("stem", [2.855, 0.754, 0.0])
	var stem := Vector3(float(stem_arr[0]), float(stem_arr[1]), float(stem_arr[2]))

	vlm.configure(5, 4, 4, 3)
	main_cloth.init_mainsail(5, 4, mast_x_local, boom_y, boom_len, throat_y, gaff_len)
	var jib_t := Vector3(stem.x - 0.04, stem.y + 0.02, 0.0)
	var jib_h := jib_t.lerp(Vector3(mast_x_local + 0.04, mast_top - 0.10, 0.0), 0.97)
	jib_cloth.init_jib(4, 3, jib_t, jib_h, Vector3(1.25, 0.95, 0.0))

	hydro.build_from_model(model, cfg)
	mass = hydro.total_mass
	_build_rudder_blade(model)


## Rudder blade planform from the "rudder" mesh: cut into 5 cm strips along the stock (hinge axis from the
## model). Per strip: leading edge = point nearest the stock, trailing edge = furthest point aft, in the
## blade's symmetry plane. Only the blade (chord > 12 cm, below the stock-only part) is kept.
func _build_rudder_blade(model: ModelData) -> void:
	var hinge: Array = model.meta.get("hinge", [[-2.255, -0.091, 0.0], [-2.865, 0.729, 0.0]])
	var ha := Vector3(float(hinge[0][0]), float(hinge[0][1]), float(hinge[0][2]))
	var hb := Vector3(float(hinge[1][0]), float(hinge[1][1]), float(hinge[1][2]))
	rud_hinge = ha
	rud_axis = (hb - ha).normalized()
	var e1 := Vector3(0.0, 0.0, 1.0).cross(rud_axis).normalized()  # chord direction at 0 deg (aft, down)
	rud_le = PackedVector3Array(); rud_te = PackedVector3Array()
	var mesh := model.get_part_mesh("rudder", Vector3.ZERO)
	if mesh == null:
		return
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var lo := {}; var hi := {}
	for p in v:
		var k := int(floorf((p - ha).dot(rud_axis) / rud_ds))
		var c := (p - ha).dot(e1)
		lo[k] = minf(float(lo.get(k, INF)), c)
		hi[k] = maxf(float(hi.get(k, -INF)), c)
	var ks: Array = lo.keys()
	ks.sort()
	var started := false
	for k in ks:
		var chord := float(hi[k]) - float(lo[k])
		if chord < 0.12:
			if started:
				break   # reached the stock: the blade ends here
			continue
		started = true
		var mid := ha + rud_axis * ((float(k) + 0.5) * rud_ds)
		rud_le.append(mid + e1 * float(lo[k]))
		rud_te.append(mid + e1 * float(hi[k]))
	_rudder_ref_area()


## Blade area below the design waterline (reference for the "ventilation" share).
func _rudder_ref_area() -> void:
	rud_area_ref = 0.0
	var y_wl_design := z_wl - 0.291   # VletSim height -> boat local y
	for i in range(rud_le.size()):
		rud_area_ref += _strip_wet_fraction(rud_le[i].y, rud_te[i].y, y_wl_design) * rud_le[i].distance_to(rud_te[i]) * rud_ds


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


## Section force coefficients of a symmetric foil over the full -180..180 deg range (CL, CD on the
## local dynamic pressure; lift is + towards the blade's +normal side, see the rudder block).
## - attached flow, forward (|a| < 90 deg) and reversed (trailing edge first): DATCOM lift slope
##   2 pi A / (2 + sqrt(A^2 (1 + tan^2 sweep) + 4)) with a CLmax limit; induced drag CL^2 / (pi A e)
## - separated flow: flat plate, CN = CN90 sin a (CN90 from Lindenburg 2004: 2 - 0.82 (1 - exp(-17/A))),
##   CL = CN cos a, CD = CN sin a + cd0; a smooth blend from 3 deg past the attached stall angle.
## - reversed flow: CLmax and cd0 scaled (sharp trailing edge leads: Sheldahl & Klimas 1981, NACA 0012).
static func _foil_full_range(alpha: float, ar: float, clmax: float, cd0: float, eff: float, rev_clmax_f: float, rev_cd0_f: float, sweep: float = 0.0) -> Vector2:
	var a := wrapf(alpha, -PI, PI)
	var fwd := absf(a) <= PI * 0.5
	var af := a if fwd else a - PI * signf(a)          # angle to the leading chord line, -90..90 deg
	var cm := clmax if fwd else clmax * rev_clmax_f
	var c0 := cd0 if fwd else cd0 * rev_cd0_f
	# DATCOM lift slope of a swept low-aspect-ratio wing, on the full inflow and its angle to the blade
	var tl := tan(sweep)
	var cla := TAU * ar / (2.0 + sqrt(ar * ar * (1.0 + tl * tl) + 4.0))
	var cl_att := cm * tanh(cla * af / maxf(cm, 1e-6))
	var cd_att := c0 + cl_att * cl_att / (PI * ar * eff)
	var a_st := cm / cla + deg_to_rad(3.0)
	var w := 1.0 / (1.0 + exp(clampf(-(absf(af) - a_st) / deg_to_rad(3.0), -40.0, 40.0)))
	var cn90 := 2.0 - 0.82 * (1.0 - exp(-17.0 / maxf(ar, 0.1)))
	var cn := cn90 * sin(a)
	var cl := (1.0 - w) * cl_att + w * cn * cos(a)
	var cd := (1.0 - w) * cd_att + w * (cn * sin(a) + c0)
	return Vector2(cl, cd)


## Share of a strip's chord (leading edge at height y_le, trailing edge at y_te, boat local) below y_wl.
static func _strip_wet_fraction(y_le: float, y_te: float, y_wl: float) -> float:
	var lo := minf(y_le, y_te); var hi := maxf(y_le, y_te)
	if hi - lo < 1e-6:
		return 1.0 if lo < y_wl else 0.0
	return clampf((y_wl - lo) / (hi - lo), 0.0, 1.0)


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
	var u10 := maxf(0.3, u_wind * pow(10.0 / ref_hoogte, exponent))
	var x_dim := maxf(1.0, G * maxf(strijklengte, 1.0) / (u10 * u10))
	var hs := minf(0.0016 * sqrt(x_dim), 0.2433) * u10 * u10 / G
	var wp := maxf(22.0 * pow(x_dim, -0.33), 0.855) * G / u10
	return Vector2(hs, TAU / wp)


func recalculate() -> void:
	var m_cfg: Dictionary = cfg["massa"]
	mass = float(m_cfg["casco_kg"]) + float(m_cfg["tuigage_kg"])
	for b in m_cfg["bemanning"]:
		mass += float(b["kg"])
	var h_cfg: Dictionary = cfg["hydrostatica"]
	var tab: Array = h_cfg["tabel"].duplicate()
	tab.sort_custom(func(a, b): return float(a["massa_kg"]) < float(b["massa_kg"]))
	var mk: Array = []; var wl_a: Array = []; var lwl_a: Array = []; var bwl_a: Array = []; var awp_a: Array = []
	for row in tab:
		mk.append(float(row["massa_kg"]))
		wl_a.append(float(row["waterlijn_z"]))
		lwl_a.append(float(row["lwl"]))
		bwl_a.append(float(row["bwl"]))
		awp_a.append(float(row["waterlijnoppervlak"]))
	z_wl = _interp(mass, mk, wl_a)
	_rudder_ref_area()
	lwl = _interp(mass, mk, lwl_a)
	bwl = _interp(mass, mk, bwl_a)
	s_nat = float(h_cfg["nat_oppervlak_factor"]) * _interp(mass, mk, awp_a)

	var d_cfg: Dictionary = cfg["dynamica"]
	m_x = mass * (1.0 + float(d_cfg["toegevoegde_massa_vooruit"]))
	m_y = mass * (1.0 + float(d_cfg["toegevoegde_massa_opzij"]))
	i_z_vs = mass * pow(float(d_cfg["gyratiestraal_gieren_m"]), 2.0) * 1.3
	i_x_vs = mass * pow(float(d_cfg["gyratiestraal_hellen_m"]), 2.0)
	c_roll = 2.0 * float(d_cfg["helldemping_ratio"]) * sqrt(maxf(1.0, mass * G * 0.72 * i_x_vs))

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
			golf_segmenten.append({"xm": 0.5 * (p0.x + p1.x), "ym": 0.5 * (p0.y + p1.y), "tx": tx, "ty": ty, "nx": ty, "ny": -tx, "dl": dl})


func _wind_op_hoogte(v_ref: float, h: float) -> float:
	var w_cfg: Dictionary = cfg["wind"]
	return v_ref * pow(maxf(0.3, h) / float(w_cfg["referentiehoogte_m"]), float(w_cfg["profiel_exponent"]))


func _golfkracht(hs: float, tp: float, richting_lichaam: float, u_speed: float) -> Vector3:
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
		var tx := float(seg["tx"]); var ty := float(seg["ty"])
		var nx := float(seg["nx"]); var ny := float(seg["ny"])
		var xm := float(seg["xm"]); var ym := float(seg["ym"])
		var a1 := kn * kn * dl
		var a2 := (1.0 + tx * (tx * kx + ty * ky)) * dl
		var mom_arm := (xm - x_cg_vs) * ny - ym * nx
		g1.x -= a1 * nx; g1.y -= a1 * ny; g1.z -= a1 * mom_arm
		g2.x -= a2 * nx; g2.y -= a2 * ny; g2.z -= a2 * mom_arm

	var wp := TAU / tp
	var n_steps := int(gv["spectrum_stappen"])
	var gam := float(gv["spectrum_gamma"])
	var ratio := 3.5 / 0.7
	var ws: PackedFloat64Array = PackedFloat64Array()
	var dw: PackedFloat64Array = PackedFloat64Array()
	var vorm: PackedFloat64Array = PackedFloat64Array()
	ws.resize(n_steps); dw.resize(n_steps); vorm.resize(n_steps)
	var m0 := 0.0
	for i in range(n_steps):
		var fi := float(i); var fn := float(n_steps)
		var w := wp * 0.7 * pow(ratio, (fi + 0.5) / fn)
		var d_w := wp * 0.7 * (pow(ratio, (fi + 1.0) / fn) - pow(ratio, fi / fn))
		var sg := 0.07 if w <= wp else 0.09
		var r_exp := exp(-pow(w - wp, 2.0) / (2.0 * sg * sg * wp * wp))
		var v_s := pow(w, -5.0) * exp(-1.25 * pow(wp / w, 4.0)) * pow(gam, r_exp)
		ws[i] = w; dw[i] = d_w; vorm[i] = v_s; m0 += v_s * d_w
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
		var i1 := _bessel_i1(kd); var k1 := _bessel_k1(kd)
		var alfa := (PI * PI * i1 * i1) / maxf(PI * PI * i1 * i1 + k1 * k1, 1e-12)
		var c := 0.5 * RHO_W * G * za2 * alfa
		var snel := 2.0 * w * uv / G * maxf(0.0, -kx)
		if kx > 0.0:
			var fac := maxf(0.0, 1.0 - uv * kx * k / w)
			c *= fac * fac
		f_res += (g1 + g2 * snel) * c
	return f_res


func reset_state(start_x: float, start_z: float, compass_heading: float) -> void:
	pos = Vector3(start_x, 0.04, start_z)
	yaw = PI * 0.5 - compass_heading
	pitch = 0.0
	phi = 0.0
	u = 0.0; v = 0.0; r = 0.0; p_roll = 0.0; vy = 0.0; q_pitch = 0.0
	boom = 0.0; jib = 0.0
	rudder = 0.0; rudder_rate = 0.0; rudder_accel = 0.0
	_prev_roer_vs = 0.0; _prev_roer_rate = 0.0
	board = 1.0
	_aw_init = false
	_vlm_counter = 0
	_vlm_aic_counter = 0
	vlm.invalidate_cache()
	_actual_crew_trim_x = crew_trim_x
	_actual_crew_hike_z = crew_hike_z
	hydro.water_in_boat_kg = 0.0
	rudder_ventilation = 0.0
	awa_leeway_shift_deg = 0.0
	flooded = false; on_land = false; heel = 0.0
	_was_on_land = false; in_contact = false; contact_force = 0.0
	main_cloth.reset_to_side(1.0, piekeval, outhaul)
	jib_cloth.reset_to_side(1.0)


## Evaluate live 3D apparent wind velocity at any boat-local point (used by 3D slot streamlines & masthead windvane!).
func eval_wind_at_local(lp: Vector3) -> Vector3:
	var h_above_water := maxf(0.3, (pos + _last_basis * lp).y)
	var v_air_mag := _wind_op_hoogte(_last_ws_eff, h_above_water)
	var v_air := _last_w_dir_local * v_air_mag
	var v_pt := _last_vel_local + _last_omega_local.cross(lp - hydro.cg_local)
	return v_air - v_pt


## WP-3.3 — Dichtstbijzijnde punten tussen segment p1-q1 en p2-q2 (2D): [punt op 1, punt op 2].
static func closest_points_segments(p1: Vector2, q1: Vector2, p2: Vector2, q2: Vector2) -> Array:
	var d1 := q1 - p1
	var d2 := q2 - p2
	var rr := p1 - p2
	var a := d1.dot(d1)
	var e := d2.dot(d2)
	var f := d2.dot(rr)
	var s := 0.0
	var t := 0.0
	if a < 1e-9 and e < 1e-9:
		return [p1, p2]
	if a < 1e-9:
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c := d1.dot(rr)
		if e < 1e-9:
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b := d1.dot(d2)
			var denom := a * e - b * b
			s = clampf((b * f - c * e) / denom, 0.0, 1.0) if denom > 1e-9 else 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	return [p1 + d1 * s, p2 + d2 * t]


func _register_impact(speed: float, kind: String, point: Vector2) -> void:
	impact_speed = speed
	impact_kind = kind
	impact_count += 1
	impact.emit(speed, kind, point)


func get_forward_xz() -> Vector3:
	return Vector3(cos(yaw), 0.0, -sin(yaw))


func get_right_xz() -> Vector3:
	return Vector3(sin(yaw), 0.0, cos(yaw))


func get_compass_heading() -> float:
	var f := get_forward_xz()
	return atan2(f.x, -f.z)


func get_boat_basis() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, phi)


func get_boat_transform() -> Transform3D:
	return Transform3D(get_boat_basis(), pos)


func get_world_velocity() -> Vector3:
	var fwd := get_forward_xz()
	var port := -get_right_xz()
	return fwd * u + port * v + Vector3(0.0, vy, 0.0)


func step(input: Dictionary, env: EnvState, lake: LakeData, dt: float) -> Dictionary:
	var t := env.sim_time
	var fwd := get_forward_xz()
	var stbd := get_right_xz()
	var port := -stbd
	var basis := get_boat_basis()
	var basis_inv := basis.transposed()

	# ---- Read controls ----
	sheet = clampf(float(input.get("sheet", 0.45)), 0.0, 1.0)
	jib_sheet = clampf(float(input.get("jib_sheet", 0.45)), 0.0, 1.0)
	var jib_mode: String = str(input.get("jib_mode", "normal"))
	piekeval = clampf(float(input.get("piekeval", 0.55)), 0.0, 1.0)
	outhaul = clampf(float(input.get("outhaul", 0.50)), 0.0, 1.0)
	jib_lead = clampf(float(input.get("jib_lead", 0.45)), 0.0, 1.0)
	crew_trim_x = clampf(float(input.get("crew_trim_x", 0.0)), -1.0, 1.0)
	crew_hike_z = clampf(float(input.get("crew_hike_z", 0.0)), -1.0, 1.0)
	crew_count = clampi(int(input.get("crew_count", 2)), 2, 4)
	auto_hike = bool(input.get("auto_hike", true))
	var bailing := bool(input.get("bailing", false))
	# Human crew scramble inertia (~2.0/s: realistic 1s weight shift across cockpit/foredeck)
	var max_shift := dt * 2.0
	_actual_crew_trim_x += clampf(crew_trim_x - _actual_crew_trim_x, -max_shift, max_shift)
	_actual_crew_hike_z += clampf(crew_hike_z - _actual_crew_hike_z, -max_shift, max_shift)

	var target_board := clampf(float(input.get("board", 1.0)), 0.0, 1.0)
	board += (target_board - board) * minf(1.0, dt * 0.6)

	var target_rudder := clampf(float(input.get("rudder", 0.0)), -1.0, 1.0)
	rudder += (target_rudder - rudder) * minf(1.0, dt * 4.5)
	var ro_cfg: Dictionary = cfg["aanhangsels"]["roer"]
	var max_roer_rad := deg_to_rad(float(ro_cfg.get("max_hoek_graden", 40.0)))
	var roer_vs := -rudder * max_roer_rad
	rudder_delta = rudder * max_roer_rad
	var max_rate := deg_to_rad(float(ro_cfg.get("max_draaisnelheid_graden_s", 150.0)))
	rudder_rate = clampf((roer_vs - _prev_roer_vs) / maxf(dt, 1e-4), -max_rate, max_rate)
	rudder_accel = clampf((rudder_rate - _prev_roer_rate) / maxf(dt, 1e-4), -12.0, 12.0)
	_prev_roer_vs = roer_vs
	_prev_roer_rate = rudder_rate

	# ---- 1. Dynamic 3D crew weight CG (2..4 scouts) + Gerstner 3D wave orbitals + 102-tri exact waterline hydrostatics ----
	hydro.step_bilge(basis, dt)
	hydro.update_crew_mass(_actual_crew_trim_x, _actual_crew_hike_z, auto_hike, phi, pitch, crew_count)
	mass = hydro.total_mass
	x_cg_vs = hydro.cg_local.x + 2.85
	var vel_w := get_world_velocity()
	var omega_local := Vector3(p_roll, r, q_pitch)
	var omega_w := basis * omega_local
	var v_orb := env.wave_orbital_vel(pos.x, pos.z, -0.15, t)
	var u_orb := v_orb.x * fwd.x + v_orb.z * fwd.z
	var v_orb_port := v_orb.x * port.x + v_orb.z * port.z
	last_orb_surge = u_orb
	hydro.integrate_hydrostatics(pos, basis, vel_w, omega_w, env, v_orb.y)
	hydro.step_flooding(dt, bailing)
	var in_water := 1.0 if hydro.wet_count > 3 else 0.0
	var hydro_torque_local := basis_inv * (hydro.buoy_torque_world + hydro.damp_torque_world)

	# ---- 2. Local spatial wind field (gusts, shifts, shore shelter) ----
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
	var w_dir_w := Vector3(awx_world, 0.0, awz_world) / maxf(ws_eff, 1e-6)
	var w_dir_local := basis_inv * w_dir_w

	# Boat-frame true wind direction (for VletSim windage & JONSWAP)
	var twx := w_dir_w.x * fwd.x + w_dir_w.z * fwd.z
	var twy := w_dir_w.x * port.x + w_dir_w.z * port.z
	var wr := atan2(-twy, -twx)
	twa_deg = rad_to_deg(absf(wr))

	# 3D apparent wind velocity function at any boat-local point (includes altitude wind shear + 6-DOF velocity!)
	var vel_local := basis_inv * vel_w
	var cg_l := hydro.cg_local
	_last_ws_eff = ws_eff
	_last_w_dir_local = w_dir_local
	_last_vel_local = vel_local
	_last_omega_local = omega_local
	_last_basis = basis
	var wind_at_local := func(lp: Vector3) -> Vector3:
		var h_above_water := maxf(0.3, (pos + basis * lp).y)
		var v_air_mag := _wind_op_hoogte(ws_eff, h_above_water)
		var v_air := w_dir_local * v_air_mag
		var v_pt := vel_local + omega_local.cross(lp - cg_l)
		return v_air - v_pt

	# Reference apparent wind at mid-mast (for sail side, HUD, compass, cloth wind vector & explicit leeway AWA shift!)
	var mid_pt := Vector3(mast_x_local, 2.5, 0.0)
	var aw_mid: Vector3 = wind_at_local.call(mid_pt)
	var a_spd := sqrt(aw_mid.x * aw_mid.x + aw_mid.z * aw_mid.z)
	fa = aw_mid.x
	fr = aw_mid.z
	var aw_angle_from_aft := atan2(fr, -fa) # + = blows to starboard (+Z)
	var gamma0 := atan2(fr, -fa)            # >0 = wind from port (blows to starboard)
	# Explicit leeway ("verlijeren") AWA shift: compare full 3D apparent wind vs zero-leeway (v=0) apparent wind!
	var v_air_mid := w_dir_local * _wind_op_hoogte(ws_eff, maxf(0.3, (pos + basis * mid_pt).y))
	var aw_no_lee := v_air_mid - Vector3(vel_local.x, vel_local.y, 0.0) - omega_local.cross(mid_pt - cg_l)
	var gamma_no_lee := atan2(aw_no_lee.z, -aw_no_lee.x)
	awa_leeway_shift_deg = rad_to_deg(absf(gamma0) - absf(gamma_no_lee))

	# Sail side hysteresis (3 deg)
	if (gamma0 < -deg_to_rad(3.0) and zeilkant_main == -1) or (gamma0 > deg_to_rad(3.0) and zeilkant_main == 1):
		zeilkant_main = -zeilkant_main
	if jib_mode == "bak":
		zeilkant_jib = 1 if gamma0 >= 0.0 else -1
	else:
		if (gamma0 < -deg_to_rad(3.0) and zeilkant_jib == -1) or (gamma0 > deg_to_rad(3.0) and zeilkant_jib == 1):
			zeilkant_jib = -zeilkant_jib

	var lee_main := -float(zeilkant_main) # +1 = starboard, -1 = port
	var lee_jib := -float(zeilkant_jib)

	# ---- 3. Coupled 3D VLM Aerodynamics (Kirchhoff stall, Wagner lag, Viola LE suction) + two-way FSI Cloth ----
	if _vlm_counter <= 0:
		var rebuild_aic := (_vlm_aic_counter <= 0)
		var dt_vlm := dt * float(vlm_rhs_stride)
		vlm.solve(main_cloth.pos, jib_cloth.pos, wind_at_local, cg_l, mast_x_local, lee_main, lee_jib, true, jib_mode, rebuild_aic, main_cloth.node_vel, jib_cloth.node_vel, dt_vlm)
		_vlm_counter = vlm_rhs_stride
		if rebuild_aic:
			_vlm_aic_counter = vlm_aic_stride
	_vlm_counter -= 1
	_vlm_aic_counter -= 1

	main_cloth.step_cloth(vlm, 0, dt, t, sheet, lee_main, aw_angle_from_aft, piekeval, outhaul, jib_lead, "normal")
	jib_cloth.step_cloth(vlm, vlm.n_main, dt, t, jib_sheet, lee_jib, aw_angle_from_aft, piekeval, outhaul, jib_lead, jib_mode)

	# ---- 4. Accumulate 6-DOF Forces & Torques (boat-local: +X bow, +Y up, +Z stbd) ----
	# VLM total aerodynamic force & torque (already about dynamic cg_l!)
	var f_local := vlm.total_force
	var t_local := vlm.total_torque

	# Convert into VletSim surge/sway/roll/yaw + Godot pitch/heave
	var fx_tot := f_local.x
	var fy_tot := -f_local.z         # VletSim +y = port = -Z_godot
	var k_tot := t_local.x           # Roll about +X (+ = heel to starboard)
	var n_tot := t_local.y           # Yaw about +Y (+ = turn to port)
	var m_pitch := t_local.z         # Pitch about +Z (+ = bow up, - = bow down!)

	# Add exact 3D submerged hull hydrostatic & damping torques + Analytical Free-Surface Effect + Gybe Impulse + Boom-in-Water!
	# (shipped water is in the mass and CG: its free surface moves the CG to the low side, so the
	#  free-surface loss of stability comes out of the hydrostatic moment itself, no extra term)
	k_tot += hydro_torque_local.x
	m_pitch += hydro_torque_local.z
	n_tot += hydro_torque_local.y * 0.25

	# Accidental gybe ("klapgijp") angular-momentum jolt when boom slams the grootschoot stop
	k_tot += main_cloth.gybe_roll_Nm
	n_tot += main_cloth.gybe_yaw_Nm

	# Boom-in-water drag ("giek in het water"): when heeled with eased sheet, boom tip drags in the waves!
	var bt_w := pos + basis * main_cloth.boom_tip_local
	var boom_sub := env.water_height(bt_w.x, bt_w.z, t) - bt_w.y
	boom_in_water = (boom_sub > 0.0 and in_water > 0.5)
	if boom_in_water:
		var u_bt := u - u_orb
		var f_bm_x := clampf(-0.5 * RHO_W * 1.15 * (0.16 * minf(boom_sub, 0.55)) * u_bt * absf(u_bt), -450.0, 450.0)
		var r_bm := main_cloth.boom_tip_local - cg_l
		var t_bm := r_bm.cross(Vector3(f_bm_x, 0.0, 0.0))
		fx_tot += f_bm_x
		k_tot += t_bm.x
		n_tot += t_bm.y
		m_pitch += t_bm.z

	# ---- 5. Windage of hull, crew & rig ----
	var w_cfg: Dictionary = cfg["weerstand"]
	var cphi := cos(phi); var sphi := sin(phi)
	var aw_hull: Vector3 = wind_at_local.call(Vector3(0.0, 0.5, 0.0))
	var qah := 0.5 * RHO_A * float(w_cfg["windvang_cd"]) * float(w_cfg["windvang_romp_bemanning_m2"]) * aw_hull.length()
	fx_tot += qah * aw_hull.x
	fy_tot += -qah * aw_hull.z
	k_tot += (0.5 - cg_l.y) * (qah * aw_hull.z)

	var aw_rig: Vector3 = wind_at_local.call(Vector3(mast_x_local, 2.8, 0.0))
	var qar := 0.5 * RHO_A * 1.1 * float(w_cfg.get("windvang_tuig_m2", 0.6)) * aw_rig.length()
	var f_rig := aw_rig * qar
	var r_rig := Vector3(mast_x_local, 2.8, 0.0) - cg_l
	var t_rig := r_rig.cross(f_rig)
	fx_tot += f_rig.x; fy_tot += -f_rig.z
	k_tot += t_rig.x; n_tot += t_rig.y; m_pitch += t_rig.z

	# ---- 6. Trim-Coupled Hull Resistance (ITTC-1957 + Delft Froude + Bow Blockage + Transom + Wave Orbital Surfing) ----
	var u_water := u - u_orb
	var v_water := v - v_orb_port
	var v_abs := absf(u_water)
	var lwl_cur := hydro.lwl_live
	var s_nat_cur := hydro.s_nat_live
	var re := maxf(1e4, v_abs * lwl_cur / NU_W)
	var log_re := log(re) / log(10.0)
	var cf := 0.075 / pow(log_re - 2.0, 2.0)
	var r_wrijving := 0.5 * RHO_W * v_abs * v_abs * s_nat_cur * cf * (1.0 + float(w_cfg["vormfactor"]))
	var fn_num := v_abs / sqrt(G * lwl_cur)
	var trim_drag := hydro.compute_trim_drag(u_water, pitch, fn_num)
	var shallow_fac := 1.0
	if lake != null:
		var sdf_sh := lake.land_sdf(pos.x, pos.z)
		if sdf_sh > -12.0:
			var sh_t := clampf((sdf_sh + 12.0) / 9.8, 0.0, 1.0)
			shallow_fac = 1.0 + 0.45 * sh_t * sh_t
	var r_golf := mass * G * _interp(fn_num, w_cfg["golf_froude"], w_cfg["golf_per_gewicht"]) * shallow_fac
	r_golf *= (1.0 + float(w_cfg["hellingtoeslag_per_rad2"]) * phi * phi) * float(trim_drag["wave_trim_factor"])
	var r_bow := float(trim_drag["bow_block_N"])
	var r_transom := float(trim_drag["transom_drag_N"])
	var r_tot := (r_wrijving + r_golf + r_bow + r_transom) * in_water
	if v_abs > 1e-6:
		fx_tot += (-r_tot if u_water > 0.0 else r_tot)

	# ---- 7. JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance ----
	var fetch_m := env.fetch_at(pos.x, pos.z)
	var jonswap := golven_uit_wind(ws_eff, fetch_m)
	var hs := jonswap.x; var tp := jonswap.y
	var golf_f := Vector3.ZERO
	if in_water > 0.5 and hs > 0.01:
		golf_f = _golfkracht(hs, tp, wr, u)
		fx_tot += golf_f.x
		fy_tot += golf_f.y
		n_tot += golf_f.z

	# ---- 8. 3D Hydrodynamic Foils (centreboard, lateral hull, 6-strip cross-flow, rudder + downwash + kick) ----
	var ah: Dictionary = cfg["aanhangsels"]
	# Live draft: the keel at midships, measured to the actual (wavy) water surface, along the boat's
	# own vertical axis. More weight (crew, shipped water) or a wave crest = deeper = more lateral plane.
	var keel_w := pos + basis * Vector3(0.0, hydro.keel_y_local, 0.0)
	var keel_depth := env.water_height(keel_w.x, keel_w.z, t) - keel_w.y
	draft_body = clampf(keel_depth / maxf(cphi * cos(pitch), 0.3), 0.0, 1.2)
	# the configured lateral areas hold at the design float; they scale with the change from it
	var draft_fac := clampf(draft_body / maxf(hydro.rest_keel_depth, 0.05), 0.0, 2.5)
	var draft_ref := z_wl - float(cfg["hydrostatica"]["kiel_z"])   # design draft (config table)
	var diep := -draft_ref * draft_fac * 0.5
	var water_fy := 0.0; var water_n := 0.0

	# Centreboard
	var zw_cfg: Dictionary = ah["zwaard"]
	var opp_z := float(zw_cfg["oppervlak_m2"]) * maxf(0.03, board)
	var diep_z := float(zw_cfg["diepte_m"]) * (0.25 + 0.75 * board)
	var x_z := float(zw_cfg["x"]) - (1.0 - board) * 0.25
	var z_z := diep - diep_z * 0.5
	var y_z := -z_z * sphi
	var uxz := u_water - r * y_z
	var uyz := (v_water + r * (x_z - x_cg_vs) - p_roll * z_z) * cphi
	var vl_z := sqrt(uxz * uxz + uyz * uyz)
	var fz_val := 0.0; var a_z := 0.0; var cl_z := 0.0
	board_side_force = 0.0
	rudder_side_force = 0.0
	var ar_z := 2.0 * diep_z * diep_z / maxf(opp_z, 1e-4)
	if vl_z >= 1e-4 and opp_z > 0.0 and in_water > 0.5:
		a_z = atan2(uyz, absf(uxz))
		var cdcl := _vleugel_coefficienten(a_z, ar_z, float(zw_cfg["clmax"]), float(zw_cfg["cd0"]), float(zw_cfg["rendement_e"]))
		cl_z = cdcl.x; var cd_z := cdcl.y
		var q_z := 0.5 * RHO_W * vl_z * vl_z * opp_z
		var ex := uxz / vl_z; var ey := uyz / vl_z
		var sg_z := 1.0 if uxz >= 0.0 else -1.0
		var fx_z := q_z * (-cd_z * ex + sg_z * cl_z * ey)
		var fh_z := q_z * (-cd_z * ey - sg_z * cl_z * ex)
		fz_val = fh_z
		var fy_z := fh_z * cphi
		board_side_force = fy_z
		fx_tot += fx_z; fy_tot += fy_z
		k_tot += y_z * (fh_z * sphi) - z_z * fy_z
		var dn_z := (x_z - x_cg_vs) * fy_z - y_z * fx_z
		n_tot += dn_z; water_fy += fy_z; water_n += dn_z

	# Hull lateral foil (CLR shifts forward when bow is pushed down -> realistic trim-helm coupling!)
	var rl_cfg: Dictionary = ah["romp_lateraal"]
	# lateral area of the hull grows with the immersed depth (area ~ length x draft)
	var opp_rl := float(rl_cfg["oppervlak_m2"]) * draft_fac
	var x_rl := float(rl_cfg["x"]) - pitch * 2.2
	var y_rl := -diep * sphi
	var uxrl := u_water - r * y_rl
	var uyrl := (v_water + r * (x_rl - x_cg_vs) - p_roll * diep) * cphi
	var vl_rl := sqrt(uxrl * uxrl + uyrl * uyrl)
	var fr_val := 0.0
	if vl_rl >= 1e-4 and opp_rl > 0.0 and in_water > 0.5:
		var a_rl := atan2(uyrl, absf(uxrl))
		var ar_rl := 2.0 * pow(float(rl_cfg["diepte_m"]) * draft_fac, 2.0) / maxf(opp_rl, 1e-4)
		var cdcl_rl := _vleugel_coefficienten(a_rl, ar_rl, float(rl_cfg["clmax"]), float(rl_cfg["cd0"]), float(rl_cfg["rendement_e"]))
		var q_rl := 0.5 * RHO_W * vl_rl * vl_rl * opp_rl
		var ex := uxrl / vl_rl; var ey := uyrl / vl_rl
		var sg_rl := 1.0 if uxrl >= 0.0 else -1.0
		var fx_rl := q_rl * (-cdcl_rl.y * ex + sg_rl * cdcl_rl.x * ey)
		var fh_rl := q_rl * (-cdcl_rl.y * ey - sg_rl * cdcl_rl.x * ex)
		fr_val = fh_rl
		var fy_rl := fh_rl * cphi
		fx_tot += fx_rl; fy_tot += fy_rl
		k_tot += y_rl * (fh_rl * sphi) - diep * fy_rl
		var dn_rl := (x_rl - x_cg_vs) * fy_rl - y_rl * fx_rl
		n_tot += dn_rl; water_fy += fy_rl; water_n += dn_rl

	# 6-strip hull cross-flow drag
	var som_dw := 0.0
	if ah.has("romp_dwarsstroming") and in_water > 0.5:
		var dw_cfg: Dictionary = ah["romp_dwarsstroming"]
		var n_str := int(dw_cfg["stroken"])
		var diepgang_h := draft_ref * draft_fac
		var a_strook := lwl_cur * diepgang_h * float(dw_cfg.get("oppervlak_factor", 1.0)) / float(n_str)
		var x_achter := float(dw_cfg["midden_x"]) - 0.5 * lwl_cur
		var cd_dw := float(dw_cfg["cd"])
		var y_dw := -diep * sphi
		for i in range(n_str):
			var xi := x_achter + (float(i) + 0.5) * lwl_cur / float(n_str)
			var uy_i := (v_water + r * (xi - x_cg_vs) - p_roll * diep) * cphi
			var f_i := -0.5 * RHO_W * cd_dw * a_strook * absf(uy_i) * uy_i
			var fy_i := f_i * cphi
			fy_tot += fy_i
			k_tot += y_dw * (f_i * sphi) - diep * fy_i
			var dn_i := (xi - x_cg_vs) * fy_i
			n_tot += dn_i; water_fy += fy_i; water_n += dn_i; som_dw += f_i

	# Rudder: blade strip theory on the real blade (from the 3D model), every step, up to 85 deg.
	# Per strip: water velocity relative to the blade at its 3/4-chord point = wave orbital water
	# - (boat velocity + omega x r) - stock rotation (d delta/dt x r) + sidewash behind the centreboard,
	# with the hull's wake (Taylor wake fraction) and flow straightening (MMG gamma_R) when sailing
	# ahead. Angle of attack = angle between the water and the blade plane, full -180..180 deg; lift
	# slope DATCOM (aspect ratio + rake); lift, drag and added mass give force, roll/yaw/pitch moment
	# and the helm moment about the stock.
	var froer := 0.0
	var w_t := float(ro_cfg.get("zogfractie", 0.10))
	var gamma_r := float(ro_cfg.get("stroming_rechttrekken", 0.5))
	var eps_cb := (float(ro_cfg.get("neerstroming_factor", 0.8)) * 2.0 * absf(cl_z) / (PI * ar_z)) if (board > 0.05 and opp_z > 0.0) else 0.0
	var cb_side := signf(fz_val)       # centreboard force + = port; its trailing vortices push water the other way
	var rot := Basis(rud_axis, rudder_delta)
	var n_hat := rot * Vector3(0.0, 0.0, 1.0)          # blade normal (+ = SB at 0 deg)
	var cg_w := pos + basis * cg_l
	var f_r := Vector3.ZERO; var t_r := Vector3.ZERO; var helm := 0.0
	var a_wet := 0.0; var a_sum := 0.0; var u_sum := 0.0
	var m_add := RHO_W * PI * 0.25      # 2D added mass of a plate: rho pi c^2 / 4 per metre span
	# blade span (immersed) for the aspect ratio: hull bottom and free surface reflect it (A = 2 b^2 / S)
	var wet: Array[float] = []
	var b_wet := 0.0; var s_wet := 0.0
	for i in range(rud_le.size()):
		var le_w := pos + basis * (rud_hinge + rot * (rud_le[i] - rud_hinge))
		var te_w := pos + basis * (rud_hinge + rot * (rud_te[i] - rud_hinge))
		var mid_w := (le_w + te_w) * 0.5
		var wl := env.water_height(mid_w.x, mid_w.z, t)
		var fr := _strip_wet_fraction(le_w.y, te_w.y, wl) * in_water
		wet.append(fr)
		if fr > 0.0:
			b_wet += rud_ds   # span = extent of the wetted blade: a half-wet strip still spans its width
		s_wet += fr * rud_le[i].distance_to(rud_te[i]) * rud_ds
	var ar_r := 2.0 * b_wet * b_wet / maxf(s_wet, 1e-4)
	rudder_ar = ar_r
	for i in range(rud_le.size()):
		var fr: float = wet[i]
		if fr <= 0.0:
			continue
		var le := rud_hinge + rot * (rud_le[i] - rud_hinge)
		var te := rud_hinge + rot * (rud_te[i] - rud_hinge)
		var chord_v := te - le
		var chord := chord_v.length()
		var c_hat := chord_v / maxf(chord, 1e-6)
		var s_hat := n_hat.cross(c_hat).normalized()
		# immersed part of the chord: from the wetted end
		var c_wet := chord * fr
		var p34 := le + c_hat * (0.75 * chord) if fr >= 0.999 else (le if le.y < te.y else te - c_hat * c_wet) + c_hat * (0.75 * c_wet)
		var p14 := p34 - c_hat * (0.5 * c_wet)
		# velocities, world frame
		var p34_w := pos + basis * p34
		var v_pt_w := vel_w + omega_w.cross(p34_w - cg_w) + basis * ((rud_axis * rudder_rate).cross(p34 - rud_hinge))
		var v_wat_w := env.wave_orbital_vel(p34_w.x, p34_w.z, p34_w.y, t)
		var uu := basis_inv * (v_wat_w - v_pt_w)       # water relative to the blade, boat local
		if uu.x < 0.0:
			uu.x *= (1.0 - w_t)                        # ahead: blade sits in the hull's slowed wake
			uu.z *= gamma_r                            # ahead: the hull straightens the cross-flow (MMG gamma_R)
		uu.z += eps_cb * absf(uu.x) * cb_side          # centreboard sidewash (port force -> water to SB)
		var vn := uu.length()
		var ds := rud_ds
		a_sum += fr * chord * ds
		if vn < 1e-4:
			continue
		# angle between the water and the blade plane, over the full -180..180 deg (reversed flow:
		# water from trailing to leading edge). c_ip = direction of the in-plane flow, + = LE -> TE.
		var u_hat := uu / vn
		var un_n := u_hat.dot(n_hat)
		var u_ip := u_hat - n_hat * un_n
		var ip_len := u_ip.length()
		var c_ip := (u_ip / ip_len) if ip_len > 1e-6 else c_hat
		if c_ip.dot(c_hat) < 0.0:
			c_ip = -c_ip
		var al := atan2(un_n, u_hat.dot(c_ip))
		var sweep := asin(clampf(absf(u_hat.dot(s_hat)), 0.0, 0.95))   # span against the flow
		var cdcl := _foil_full_range(al, ar_r, float(ro_cfg["clmax"]), float(ro_cfg["cd0"]), float(ro_cfg["rendement_e"]),
				float(ro_cfg.get("clmax_achteruit_factor", 0.7)), float(ro_cfg.get("cd0_achteruit_factor", 1.5)), sweep)
		var l_hat := (-sin(al) * c_ip + cos(al) * n_hat)
		var area := c_wet * ds
		var q := 0.5 * RHO_W * vn * vn * area
		var f := q * (cdcl.x * l_hat + cdcl.y * u_hat)
		# added mass: the blade swinging through the water (normal acceleration at mid-chord)
		var p_mid := p14 + c_hat * (0.25 * c_wet)
		var r_ax := (p_mid - rud_hinge) - rud_axis * (p_mid - rud_hinge).dot(rud_axis)
		var a_n := rudder_accel * r_ax.length() * signf(r_ax.dot(rud_axis.cross(n_hat)) if r_ax.length() > 1e-6 else 0.0)
		var f_am := -m_add * c_wet * c_wet * ds * a_n * n_hat
		f_r += f + f_am
		t_r += (p14 - cg_l).cross(f) + (p_mid - cg_l).cross(f_am)
		helm += ((p14 - rud_hinge).cross(f) + (p_mid - rud_hinge).cross(f_am)).dot(rud_axis)
		a_wet += area
		u_sum += vn * area
		rudder_aoa_deg = rad_to_deg(al)   # overwritten below by the area-weighted value
	rudder_area_wet = a_wet
	rudder_flow_ms = u_sum / maxf(a_wet, 1e-6)
	rudder_force_local = f_r
	rudder_helm_Nm = helm
	rudder_ventilation = clampf(1.0 - a_wet / maxf(rud_area_ref, 1e-4), 0.0, 1.0)
	# angle of attack telemetry at the strip with the most wetted chord (the blade's working section)
	if a_wet > 0.0:
		var best := -1.0
		for i in range(rud_le.size()):
			var cw: float = wet[i] * rud_le[i].distance_to(rud_te[i])
			if cw > best:
				best = cw
				var le := rud_hinge + rot * (rud_le[i] - rud_hinge)
				var c_hat := (rot * (rud_te[i] - rud_le[i])).normalized()
				var p_w := pos + basis * (le + c_hat * (0.75 * rud_le[i].distance_to(rud_te[i])))
				var uu := basis_inv * (env.wave_orbital_vel(p_w.x, p_w.z, p_w.y, t) - vel_w - omega_w.cross(p_w - cg_w))
				if uu.x < 0.0:
					uu.x *= (1.0 - w_t)
					uu.z *= gamma_r
				uu.z += eps_cb * absf(uu.x) * cb_side
				var uh := uu.normalized()
				var ip := uh - n_hat * uh.dot(n_hat)
				var ci := ip.normalized() if ip.length() > 1e-6 else c_hat
				if ci.dot(c_hat) < 0.0:
					ci = -ci
				rudder_aoa_deg = rad_to_deg(atan2(uh.dot(n_hat), uh.dot(ci)))
	froer = -f_r.z
	fx_tot += f_r.x; fy_tot += -f_r.z
	rudder_side_force = -f_r.z   # + = to port (VletSim), for ExplainOverlays
	k_tot += t_r.x; n_tot += t_r.y; m_pitch += t_r.z
	water_fy += -f_r.z; water_n += t_r.y

	# Damping and Munk moment (the old empirical heel-asymmetry yaw term 480*asym*u|u| is gone:
	#  it was a fitted shortcut that, with the physical rudder, gave far too much weather helm)
	var d_cfg: Dictionary = cfg["dynamica"]
	k_tot += -c_roll * 0.55 * p_roll
	n_tot += -float(d_cfg["gierdemping"]) * r
	var munk := -float(d_cfg.get("munk_factor", 0.5)) * (m_y - m_x) * u * v * in_water
	n_tot += munk

	# ---- 9. Shore beaching collision (landSDF) ----
	on_land = false
	if lake != null:
		var sdf_val := lake.land_sdf(pos.x, pos.z)
		if sdf_val > -2.2:
			on_land = true
			var grad := lake.land_grad(pos.x, pos.z)
			var push := 2600.0 * (sdf_val + 2.2)
			var push_w := Vector2(-grad.x * push - 900.0 * vel_w.x, -grad.y * push - 900.0 * vel_w.z)
			fx_tot += push_w.x * fwd.x + push_w.y * fwd.z
			fy_tot += push_w.x * port.x + push_w.y * port.z

	if on_land and not _was_on_land:
		var g_in := lake.land_grad(pos.x, pos.z)
		_register_impact(maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), "wal", Vector2(pos.x, pos.z))
	_was_on_land = on_land

	# ---- 9b. WP-3.3 Steigers (capsule-obstakels): veerkracht + demping op het rompcontactpunt ----
	contact_force = 0.0
	var touching := false
	for ob: Dictionary in obstacles:
		var hull_a := Vector2(pos.x - fwd.x * HULL_HALF_LEN, pos.z - fwd.z * HULL_HALF_LEN)
		var hull_b := Vector2(pos.x + fwd.x * HULL_HALF_LEN, pos.z + fwd.z * HULL_HALF_LEN)
		var cp := closest_points_segments(hull_a, hull_b, ob["a"], ob["b"])
		var d_vec: Vector2 = cp[0] - cp[1]
		var dist := d_vec.length()
		var reach := float(ob["r"]) + HULL_HALF_BEAM
		if dist >= reach or dist < 1e-5:
			continue
		var n := d_vec / dist                       # van steiger naar boot
		var rel := Vector2(cp[0].x - pos.x, cp[0].y - pos.z)
		# Snelheid van het contactpunt: omega x rel met omega = (0, r, 0) → (r*rel_z, 0, -r*rel_x)
		var v_pt := Vector2(vel_w.x + r * rel.y, vel_w.z - r * rel.x)
		var vn := v_pt.dot(n)                       # < 0 = nadert de steiger
		if not touching and not in_contact:
			_register_impact(maxf(0.0, -vn), "steiger", cp[1])
		touching = true
		var f_n := maxf(0.0, DOCK_K * (reach - dist) - DOCK_C * vn)
		var tang := Vector2(-n.y, n.x)
		var f_t := clampf(-DOCK_FRICTION_C * v_pt.dot(tang), -0.4 * f_n, 0.4 * f_n)
		var f_w := n * f_n + tang * f_t
		contact_force += f_n
		var f_fwd := f_w.x * fwd.x + f_w.y * fwd.z
		var f_port := f_w.x * port.x + f_w.y * port.z
		fx_tot += f_fwd
		fy_tot += f_port
		n_tot += (rel.x * fwd.x + rel.y * fwd.z) * f_port
	in_contact = touching

	# ---- 10. Integrate 6-DOF Equations of Motion ----
	m_x = mass * (1.0 + float(d_cfg["toegevoegde_massa_vooruit"]))
	m_y = mass * (1.0 + float(d_cfg["toegevoegde_massa_opzij"]))
	var i_roll := hydro.inertia_local.x
	var i_yaw := hydro.inertia_local.y
	var i_pitch := hydro.inertia_local.z

	var du := (fx_tot + m_y * v * r) / m_x
	var dv := (fy_tot - m_x * u * r) / m_y
	var dr := n_tot / i_yaw
	var dp := k_tot / i_roll
	var dq := (m_pitch - 850.0 * q_pitch) / i_pitch
	var ay := (hydro.buoy_force_world.y + hydro.damp_force_world.y - mass * G) / (mass * 1.45)

	u += du * dt
	v += dv * dt
	r += dr * dt
	p_roll += dp * dt
	q_pitch += dq * dt
	vy = (vy + ay * dt) * (1.0 - 0.35 * dt)

	phi = clampf(phi + p_roll * dt, -1.25, 1.25)
	pitch = clampf(pitch + q_pitch * dt, -0.35, 0.35)
	yaw += r * dt
	pos.y = clampf(pos.y + vy * dt, -1.5, 2.5)

	var fwd_new := get_forward_xz()
	var port_new := -get_right_xz()
	pos.x += (u * fwd_new.x + v * port_new.x) * dt
	pos.z += (u * fwd_new.z + v * port_new.z) * dt

	# ---- 11. Sync visual outputs & rich naval telemetry ----
	boom = main_cloth.boom_angle
	jib = jib_cloth.jib_clew_angle
	side = lee_main
	jside = lee_jib
	heel = -phi
	aoa = deg_to_rad(vlm.main_aoa_avg)
	jaoa = deg_to_rad(vlm.jib_aoa_avg)
	flap = vlm.main_luff_front
	jflap = vlm.jib_luff_avg
	main_f = vlm.main_force.length()
	jib_f = vlm.jib_force.length()
	sail_force = main_f + jib_f
	drive = vlm.total_force.x
	stall_main = vlm.main_stall_avg > 0.5
	stall_jib = vlm.jib_stall_avg > 0.5 and jib_mode == "normal"

	leeway = atan2(-v, maxf(0.05, absf(u)))
	var a_stall_z := float(zw_cfg["clmax"]) / (TAU * ar_z / (ar_z + 2.0)) + deg_to_rad(3.0)
	board_load = absf(a_z) / maxf(a_stall_z, 0.05)

	ce = vlm.ce_local.x
	var lp_vs := (x_cg_vs + water_n / water_fy) if absf(water_fy) > 1.0 else x_cg_vs
	clr = lp_vs - 2.85
	lat_force = -water_fy
	flooded = hydro.flooded
	if hydro.crew_positions.size() > 0:
		crew_side = 1.0 if hydro.crew_positions[0].z >= 0.0 else -1.0

	# Keuning & Sonnenberg (1998) / ORC VPP Effective Draft (Te) & hydrodynamic induced drag diagnostic
	effective_draft_m = (hydro.draft_live + float(zw_cfg["diepte_m"]) * (0.25 + 0.75 * board)) * (0.86 + 0.14 * cphi) * (1.0 - 0.18 * clampf(fn_num, 0.0, 0.5))
	var spd_w2 := maxf(u_water * u_water + v_water * v_water, 0.15)
	var r_induced_n := (water_fy * water_fy) / maxf(0.5 * RHO_W * spd_w2 * PI * effective_draft_m * effective_draft_m, 1.0)
	var spd_now := sqrt(u * u + v * v)
	var vmg_kn := spd_now * cos(wr) * 1.94384

	telemetry = {
		"twa_deg": twa_deg,
		"vmg_kn": vmg_kn,
		"schijnbare_wind_hoek": rad_to_deg(gamma0),
		"schijnbare_wind": a_spd,
		"awa_leeway_shift_deg": awa_leeway_shift_deg,
		"vlm_main_dp_front": vlm.main_dp_front,
		"vlm_main_dp_back": vlm.main_dp_back,
		"vlm_main_luff_front": vlm.main_luff_front,
		"vlm_main_luff_back": vlm.main_luff_back,
		"vlm_main_backwind": vlm.main_backwind_front,
		"vlm_main_wrong_side_frac": vlm.main_wrong_side_frac,
		"vlm_main_f_sep": vlm.main_f_sep_avg,
		"vlm_jib_f_sep": vlm.jib_f_sep_avg,
		"vlm_mast_bubble": vlm.mast_bubble_deficit,
		"vlm_main_chord_dp": vlm.main_chord_dp.duplicate(),
		"vlm_main_chord_luff": vlm.main_chord_luff.duplicate(),
		"vlm_jib_chord_dp": vlm.jib_chord_dp.duplicate(),
		"vlm_slot_downwash_span": vlm.slot_downwash_span.duplicate(),
		"vlm_slot_upwash_jib_deg": vlm.slot_upwash_jib_deg,
		"vlm_slot_downwash_main_deg": vlm.slot_downwash_main_deg,
		"main_drive_N": vlm.main_force.x,
		"jib_drive_N": vlm.jib_force.x,
		"main_sheet_tension_N": main_cloth.main_sheet_tension_N,
		"jib_sheet_tension_N": jib_cloth.jib_sheet_tension_N,
		"gaff_twist_deg": rad_to_deg(absf(main_cloth.gaff_twist_rad)),
		"gybe_jolt_Nm": absf(main_cloth.gybe_roll_Nm),
		"boom_in_water": boom_in_water,
		"R_wrijving_N": r_wrijving,
		"R_golf_N": r_golf,
		"R_bow_N": r_bow,
		"R_transom_N": r_transom,
		"R_induced_N": r_induced_n,
		"R_totaal_N": r_tot,
		"effective_draft_m": effective_draft_m,
		"orb_surge_ms": u_orb,
		"froude": fn_num,
		"S_nat_live": s_nat_cur,
		"Lwl_live": lwl_cur,
		"Awp_live": hydro.awp_live,
		"draft_m": hydro.draft_live,
		"bow_area": hydro.bow_proj_area,
		"transom_area": hydro.transom_area,
		"pitch_deg": rad_to_deg(pitch),
		"crew_count": crew_count,
		"total_mass_kg": mass,
		"kb_m": hydro.kb_live,
		"kg_m": hydro.kg_live,
		"bm_t_m": hydro.bm_t_live,
		"gm_t_solid_m": hydro.gm_t_solid,
		"gm_t_fluid_m": hydro.gm_t_fluid,
		"gm_l_m": hydro.gm_l_live,
		"fsc_m": hydro.fsc_live,
		"gz_m": hydro.gz_live,
		"cg_x": hydro.cg_local.x,
		"cg_y": hydro.cg_local.y,
		"cg_z": hydro.cg_local.z,
		"cb_x": hydro.cb_local.x,
		"cb_y": hydro.cb_local.y,
		"cb_z": hydro.cb_local.z,
		"golf_Hs": hs,
		"golf_kracht_x_N": golf_f.x,
		"golf_kracht_y_N": golf_f.y,
		"drifthoek_graden": rad_to_deg(leeway),
		"roer_N": froer,
		"roer_hoek_graden": rad_to_deg(rudder_delta),
		"roer_invalshoek_graden": rudder_aoa_deg,
		"roer_stroming_ms": rudder_flow_ms,
		"roer_moment_Nm": rudder_helm_Nm,
		"roer_nat_m2": rudder_area_wet,
		"roer_neerstroming_graden": rad_to_deg(eps_cb),
		"roer_ventilatie": rudder_ventilation,
		"munk_moment_Nm": munk,
		"helling_graden": rad_to_deg(phi),
		"volgelopen": flooded,
		"water_in_boat_kg": hydro.water_in_boat_kg,
		"freeboard_m": hydro.gunwale_min_freeboard,
	}

	return {
		"apparent": a_spd,
		"awa": atan2(fr, -fa),
		"gust": gust,
		"speed": sqrt(u * u + v * v),
		"vx": u,
	}
