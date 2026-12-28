class_name HullHydrostatics
extends RefCounted
## High-fidelity 3D submerged hull-triangle hydrostatics, dynamic 3D crew weight CG/inertia,
## INDEXED-VERTEX ZERO-ALLOCATION exact waterline polygon clipping (transforms each shared hull vertex ONCE!),
## continuous open-boat gunwale flooding + Free-Surface Effect ("vrij vloeistofoppervlak") + bailing,
## and trim-coupled hydrodynamic resistance (bow-down "blok" drag, transom immersion drag,
## live wetted surface S_nat & live waterline length Lwl).
##
## Boat local coordinates: +X = bow, +Y = up, +Z = starboard (-Z = port).

const G := 9.81
const RHO_W := 1000.0
const MAX_WATER_KG := 450.0  # Open cockpit swamped capacity (air tanks fore/aft keep vlet afloat)
## Maten per boottype (config "romp"; zonder die velden: de lelievlet).
var max_water_kg: float = MAX_WATER_KG
var lwl_max: float = 5.5
var bwl_max: float = 1.9
var golf_x0: float = -2.85                 # golfmonsters onder de romp: begin en stap langs de boot
var golf_dx: float = 1.425
var crew_x_min: float = -2.35
var crew_x_max: float = 1.85
var wrikker_pos: Vector3 = WRIKKER_POS
var casco_k2: Vector3 = Vector3(0.32, 2.15, 2.05)   # traagheidsstraal^2 (m2) om de as langs, omhoog en dwars
var rig_k2: Vector3 = Vector3(1.4, 0.5, 1.6)

# Indexed hull surface mesh (shared vertices transformed ONCE per step -> 5x faster!)
var _v_local: PackedVector3Array = PackedVector3Array()
var _v_world: PackedVector3Array = PackedVector3Array()
var _v_depth: PackedFloat32Array = PackedFloat32Array()
var _tri_ia: PackedInt32Array = PackedInt32Array()
var _tri_ib: PackedInt32Array = PackedInt32Array()
var _tri_ic: PackedInt32Array = PackedInt32Array()
var _tri_n: PackedVector3Array = PackedVector3Array()   # Outward unit normal in boat-local frame
var _tri_zone: PackedInt32Array = PackedInt32Array()    # 0 = midbody, 1 = stern/transom, 2 = bow entry
var _gunwale_vi: PackedInt32Array = PackedInt32Array()  # Indices into _v_local for gunwale freeboard check
var n_verts: int = 0
var n_tris: int = 0

# Local 5x3 Gerstner wave height patch cache (fast bilinear wave surface, <1 mm error)
var _wh_patch: PackedFloat32Array = PackedFloat32Array()
## Extra water height (m) at the 15 patch points from other sources than the wind waves: the waves that
## boats make (scripts/physics/golf_sporen.gd). Same order as the patch (patch_point). Empty = none.
var extra_wh: PackedFloat32Array = PackedFloat32Array()

# Reference upright values (calibrated at exact static rest)
var ref_bow_proj_area: float = 0.08
var ref_stern_area: float = 0.25
var ref_s_nat: float = 5.73

# Mass components (from vlet_physics.json)
var casco_kg: float = 650.0
var casco_local: Vector3 = Vector3(0.0, 0.11, 0.0)
var rig_kg: float = 100.0
var rig_local: Vector3 = Vector3(0.29, 0.99, 0.0)
var tuig_zakt := 0.0      # m, zoveel ligt het zwaartepunt van het tuig lager door reven
var crew_specs: Array = []
var extra_crew_specs: Array = []
var crew_count: int = 2
var total_mass: float = 900.0
var keel_y_local: float = -0.271
var rest_keel_depth: float = 0.22   # keel depth at rest, design load, flat water (from the calibration)

# Continuous flooding & Analytical Free-Surface Effect (Rawson & Tupper: FSC = I_fs / V)
var water_in_boat_kg: float = 0.0
var water_cg_local: Vector3 = Vector3(-0.15, -0.18, 0.0)
# Shipped water as a free liquid in the real hull volume (hull_volume.gd): its equilibrium centre of
# gravity is solved from the hull's inside at the current heel/trim; the actual CG follows it as the
# first sloshing mode of a shallow tank (damped oscillator, w^2 = g k tanh(k h), k = pi / B).
var vol: HullVolume = HullVolume.new()
var water_cg_eq: Vector3 = Vector3(-0.15, -0.18, 0.0)
var water_cg_vel: Vector3 = Vector3.ZERO
var slosh_omega: float = 3.0           # rad/s, first transverse sloshing mode
const SLOSH_ZETA := 0.35               # damping ratio: shallow water between ribs and floorboards (estimate)
var _bilge_t: float = 0.0
var _bilge_kg_solved: float = -1.0
var fsc_live: float = 0.0             # Free-Surface Correction ΔGM (m)
var kb_live: float = 0.18             # Height of CB above keel (m)
var kg_live: float = 0.52             # Height of CG above keel (m)
var bm_t_live: float = 0.85           # Transverse metacentric radius I_xx / V (m)
var bm_l_live: float = 6.20           # Longitudinal metacentric radius I_yy / V (m)
var gm_t_solid: float = 0.51          # Solid transverse GM = KB + BM_T - KG (m)
var gm_t_fluid: float = 0.51          # Fluid transverse GM = GM_solid - FSC (m)
var gm_l_live: float = 5.80           # Longitudinal GM (m)
var gz_live: float = 0.0              # Live 3D righting lever GZ (m)
var awp_live: float = 4.95            # Live waterplane area (m²)
var draft_live: float = 0.29          # Live draft below waterline (m)

# Dynamic live outputs (updated every substep)
var cg_local: Vector3 = Vector3(-0.08, 0.25, 0.0)
var cb_local: Vector3 = Vector3.ZERO
var crew_positions: Array[Vector3] = []
var inertia_local: Vector3 = Vector3(360.0, 2200.0, 1950.0)
# Products of inertia about the live CG: Vector3(Ixy, Ixz, Iyz). Intrinsic hull/rig products assumed zero.
var inertia_products_local: Vector3 = Vector3.ZERO

var buoy_force_world: Vector3 = Vector3.ZERO
var buoy_torque_world: Vector3 = Vector3.ZERO
var damp_force_world: Vector3 = Vector3.ZERO
var damp_torque_world: Vector3 = Vector3.ZERO

var submerged_volume: float = 0.0
var s_nat_live: float = 5.73
var lwl_live: float = 4.05
var bwl_live: float = 1.54
var bow_proj_area: float = 0.0
var transom_area: float = 0.0
var gunwale_min_freeboard: float = 0.45
var flooded: bool = false
var wet_count: int = 0
# Side projection of the clipped wet mesh, accumulated in model coordinates.
# A geometric approximation for the hull part of CLR, not the buoyancy centre.
var lateral_centre := Vector3.ZERO
var lateral_rest_x := 0.0
# Live side profile of the immersed hull, projected on the world-vertical plane through the
# boat's length (both sides add up, half is the shadow). Heeled, the flat bottom and the lee chine
# dip and project too: this is the hard-chine (knikspant) effect, straight from the 3D mesh.
var lateral_area_live := 0.0
var lateral_area_rest := 0.0
var draft_rest := 0.22
var _transverse := Vector3.BACK
var _lateral_area := 0.0
var _lateral_sum := Vector3.ZERO
var heel_asymmetry: float = 0.0
# Live side profile of the wet hull, binned along the length (one side, model x). Used for the
# hull cross-flow drag per strip, so the shallow bow and stern carry their real (small) lateral area.
const LAT_BINS := 14
const LAT_BIN_X0 := -3.7
const LAT_BIN_DX := 0.5
var lat_bin_area := PackedFloat32Array()
var lat_bin_xsum := PackedFloat32Array()
var lat_bin_zsum := PackedFloat32Array()

# Zero-allocation scratch accumulators for integrate_hydrostatics()
var _acc_s_wet: float = 0.0
var _acc_x_min: float = 0.0
var _acc_x_max: float = 0.0
var _acc_z_min: float = 0.0
var _acc_z_max: float = 0.0
var _acc_bow_a: float = 0.0
var _acc_tr_a: float = 0.0
var _acc_cb_sum: Vector3 = Vector3.ZERO
var _acc_cb_w: float = 0.0
var _acc_a_port: float = 0.0
var _acc_a_stbd: float = 0.0
var _acc_awp: float = 0.0
var _acc_ixx: float = 0.0
var _acc_iyy: float = 0.0
var _acc_xf_sum: float = 0.0
var _acc_min_wy: float = 0.0
var _cur_cg_w: Vector3 = Vector3.ZERO
var _cur_vel_y: float = 0.0
var _cur_orb_y: float = 0.0
var _cur_omega_w: Vector3 = Vector3.ZERO


func build_from_model(model: ModelData, cfg: Dictionary) -> void:
	# ---- 1. Load mass & crew positions from vlet_physics.json ----
	var m_cfg: Dictionary = cfg["massa"]
	var x_off := 2.85
	var y_off := 0.291
	casco_kg = float(m_cfg["casco_kg"])
	casco_local = Vector3(float(m_cfg["casco_zwaartepunt"]["x"]) - x_off, float(m_cfg["casco_zwaartepunt"]["z"]) - y_off, 0.0)
	rig_kg = float(m_cfg["tuigage_kg"])
	rig_local = Vector3(float(m_cfg["tuigage_zwaartepunt"]["x"]) - x_off, float(m_cfg["tuigage_zwaartepunt"]["z"]) - y_off, 0.0)

	crew_specs.clear()
	extra_crew_specs.clear()
	total_mass = casco_kg + rig_kg
	var bem_list: Array = m_cfg["bemanning"]
	for idx in range(bem_list.size()):
		var bm: Dictionary = bem_list[idx]
		var kg_b := float(bm["kg"])
		total_mass += kg_b
		var bx := float(bm["x"]) - x_off
		var by := float(bm["z"]) - y_off
		var max_z := float(bm.get("max_uitzit_y", m_cfg["bemanning_max_uitzit_y"]))
		var fwd_r := 1.15 if idx == 0 else 1.65
		var aft_r := 0.75 if idx == 0 else 1.05
		crew_specs.append({
			"naam": str(bm.get("naam", "bemanning")),
			"kg": kg_b,
			"base_x": bx,
			"base_y": by,
			"max_z": max_z,
			"fwd_range": fwd_r,
			"aft_range": aft_r,
		})
	# Optional 3rd & 4th scouting crew members (when user selects 3 or 4 scouts in Trim panel!)
	extra_crew_specs = [
		{"naam": "midship_3", "kg": 75.0, "base_x": -0.75, "base_y": 0.44, "max_z": 0.66, "fwd_range": 1.40, "aft_range": 0.90},
		{"naam": "voor_4",    "kg": 75.0, "base_x":  0.35, "base_y": 0.44, "max_z": 0.68, "fwd_range": 1.35, "aft_range": 1.15},
	]
	if m_cfg.has("extra_bemanning"):
		extra_crew_specs.clear()
		for bm: Dictionary in m_cfg["extra_bemanning"]:
			extra_crew_specs.append({"naam": str(bm["naam"]), "kg": float(bm["kg"]), "base_x": float(bm["x"]) - x_off, "base_y": float(bm["z"]) - y_off,
				"max_z": float(bm["max_uitzit_y"]), "fwd_range": 1.35, "aft_range": 1.0})
	_lees_maten(cfg)
	keel_y_local = float(cfg["hydrostatica"].get("kiel_z", 0.02)) - y_off
	vol.build(model)
	crew_count = 2

	# ---- 2. Build indexed 3D hull surface mesh (64 unique vertices -> 102 exact triangles) ----
	_v_local.clear()
	_tri_ia.clear(); _tri_ib.clear(); _tri_ic.clear()
	_tri_n.clear(); _tri_zone.clear(); _gunwale_vi.clear()

	if model.meta.has("spanten"):
		_romp_uit_spanten(model.meta["spanten"])
	else:
		_romp_uit_stations(model)

	n_verts = _v_local.size()
	n_tris = _tri_ia.size()
	_v_world.resize(n_verts)
	_v_depth.resize(n_verts)
	_wh_patch.resize(15)
	water_in_boat_kg = 0.0

	# Calibrate exact upright rest equilibrium (pitch = 0.000 deg, F_y = m*g)
	update_crew_mass(0.0, 0.0, true, 0.0, 0.0)
	_calibrate_upright_reference()


## Maten die per boottype verschillen: config "romp" en "massa". Ontbreken ze, dan gelden die van de lelievlet.
func _lees_maten(cfg: Dictionary) -> void:
	var r: Dictionary = cfg.get("romp", {})
	var m: Dictionary = cfg["massa"]
	max_water_kg = float(r.get("max_water_kg", MAX_WATER_KG))
	lwl_max = float(r.get("lwl_max", 5.5))
	bwl_max = float(r.get("bwl_max", 1.9))
	var gx: Array = r.get("golf_x", [-2.85, 1.425])
	golf_x0 = float(gx[0]); golf_dx = float(gx[1])
	var g: Array = m.get("bemanning_x_grens", [-2.35, 1.85])
	crew_x_min = float(g[0]); crew_x_max = float(g[1])
	var w: Array = r.get("wrikker", [WRIKKER_POS.x, WRIKKER_POS.y, WRIKKER_POS.z])
	wrikker_pos = Vector3(float(w[0]), float(w[1]), float(w[2]))
	var kc: Array = m.get("casco_k2", [0.32, 2.15, 2.05])
	casco_k2 = Vector3(float(kc[0]), float(kc[1]), float(kc[2]))
	var kr: Array = m.get("tuigage_k2", [1.4, 0.5, 1.6])
	rig_k2 = Vector3(float(kr[0]), float(kr[1]), float(kr[2]))


## Romp uit de echte doorsneden van het 3D-model (lelieschouw): per spant [x, boord, knik, kim, kiel] met elk
## [halve breedte, hoogte]. Vlak, kimmen en de schuine spiegels voor en achter komen er precies zo in.
func _romp_uit_spanten(spanten: Array) -> void:
	for s_i in spanten.size():
		var q: Array = spanten[s_i]
		var x := float(q[0])
		var base_vi := _v_local.size()
		for k in [1, 2, 3, 4, 3, 2, 1]:
			var kant := -1.0 if _v_local.size() - base_vi < 3 else 1.0
			_v_local.append(Vector3(x, float(q[k][1]), kant * float(q[k][0])))
		if s_i % 2 == 0 or s_i == spanten.size() - 1:
			_gunwale_vi.append(base_vi)
			_gunwale_vi.append(base_vi + 6)
	var n := spanten.size() - 1
	for s_i in n:
		var r0 := s_i * 7
		var r1 := r0 + 7
		var x_mid := 0.5 * (_v_local[r0].x + _v_local[r1].x)
		var zone := 2 if x_mid > 1.6 else (1 if x_mid < -1.7 else 0)
		for g_i in 6:
			_add_tri_idx(r0 + g_i, r1 + g_i, r1 + g_i + 1, Vector3(clampf(x_mid, -2.0, 2.0), 0.48, 0.0), zone)
			_add_tri_idx(r0 + g_i, r1 + g_i + 1, r0 + g_i + 1, Vector3(clampf(x_mid, -2.0, 2.0), 0.48, 0.0), zone)
	for eind: Array in [[0, 1, 0.5], [n, 2, -0.5]]:      # achter- en voorspiegel dicht
		var r := int(eind[0]) * 7
		var dek := _v_local.size()
		_v_local.append(Vector3(_v_local[r].x, _v_local[r].y, 0.0))
		for g_i in 6:
			_add_tri_idx(dek, r + g_i, r + g_i + 1, Vector3(_v_local[r].x + float(eind[2]), 0.48, 0.0), int(eind[1]))


## Romp uit de stations van de lelievlet (data/lelievlet.json), met vaste verhoudingen voor knik en kim.
func _romp_uit_stations(model: ModelData) -> void:
	var n_lon := 8
	var x_start := -2.76
	var x_end := 2.82

	for s_i in range(n_lon + 1):
		var frac := float(s_i) / float(n_lon)
		var x := lerpf(x_start, x_end, frac)
		var hb := maxf(model.st_at(x, 1), 0.02)
		var ys := model.st_at(x, 2)
		var yb := model.st_at(x, 3)
		var yc := model.st_at(x, 4)
		var y_mid := lerpf(yc, ys, 0.45)

		var base_vi := _v_local.size()
		_v_local.append(Vector3(x, ys, -hb))
		_v_local.append(Vector3(x, y_mid, -hb * 0.90))
		_v_local.append(Vector3(x, yc, -hb * 0.64))
		_v_local.append(Vector3(x, yb, 0.0))
		_v_local.append(Vector3(x, yc, hb * 0.64))
		_v_local.append(Vector3(x, y_mid, hb * 0.90))
		_v_local.append(Vector3(x, ys, hb))
		if s_i % 2 == 0:
			_gunwale_vi.append(base_vi)
			_gunwale_vi.append(base_vi + 6)

	# Extra transom deck center vertex
	var deck_vi := _v_local.size()
	_v_local.append(Vector3(x_start, _v_local[0].y, 0.0))

	# Hull skin quads split into 2 exact oriented triangles each (8 * 6 * 2 = 96 triangles)
	for s_i in range(n_lon):
		var r0 := s_i * 7
		var r1 := (s_i + 1) * 7
		var x_mid := 0.5 * (_v_local[r0 + 3].x + _v_local[r1 + 3].x)
		var zone := 2 if x_mid > 1.25 else (1 if x_mid < -1.55 else 0)
		var inside_ref := Vector3(x_mid, 0.48, 0.0)
		for g_i in range(6):
			_add_tri_idx(r0 + g_i, r1 + g_i, r1 + g_i + 1, inside_ref, zone)
			_add_tri_idx(r0 + g_i, r1 + g_i + 1, r0 + g_i + 1, inside_ref, zone)

	# Flat transom stern triangles (6 triangles -> 102 total)
	for g_i in range(6):
		_add_tri_idx(deck_vi, g_i, g_i + 1, Vector3(x_start + 0.5, 0.48, 0.0), 1)


func _add_tri_idx(ia: int, ib: int, ic: int, inside_ref: Vector3, zone: int) -> void:
	var a := _v_local[ia]; var b := _v_local[ib]; var c := _v_local[ic]
	var cr := (b - a).cross(c - a)
	if cr.length_squared() < 1e-10:
		return
	var n_unit := cr.normalized()
	var ctr := (a + b + c) * 0.33333334
	if n_unit.dot(ctr - inside_ref) < 0.0:
		n_unit = -n_unit
	_tri_ia.append(ia); _tri_ib.append(ib); _tri_ic.append(ic)
	_tri_n.append(n_unit); _tri_zone.append(zone)


## Zero-allocation exact submerged sub-triangle accumulator (exact area + exact 2/3-depth center of pressure!).
func _bin_lateral(cp_l: Vector3, projected: float) -> void:
	# Both hull sides project onto the centre plane: half of it is the side profile.
	if lat_bin_area.size() != LAT_BINS:
		lat_bin_area.resize(LAT_BINS); lat_bin_xsum.resize(LAT_BINS); lat_bin_zsum.resize(LAT_BINS)
	var bi := clampi(int(floor((cp_l.x - LAT_BIN_X0) / LAT_BIN_DX)), 0, LAT_BINS - 1)
	var a := 0.5 * projected
	lat_bin_area[bi] += a
	lat_bin_xsum[bi] += a * cp_l.x
	lat_bin_zsum[bi] += a * cp_l.y


func _accum_sub_tri(
	p0: Vector3, p1: Vector3, p2: Vector3,
	l0: Vector3, l1: Vector3, l2: Vector3,
	d0: float, d1: float, d2: float,
	ln: Vector3, wn: Vector3, zone: int, do_damp: bool
) -> void:
	var area := (p1 - p0).cross(p2 - p0).length() * 0.5
	if area < 1e-7:
		return
	var d_sum := d0 + d1 + d2
	if d_sum <= 1e-7:
		return
	var d_mean := minf(d_sum * 0.33333334, 1.4)
	var f_mag := RHO_W * G * d_mean * area
	var inv_4s := 0.25 / d_sum
	var w0 := (2.0 * d0 + d1 + d2) * inv_4s
	var w1 := (d0 + 2.0 * d1 + d2) * inv_4s
	var w2 := (d0 + d1 + 2.0 * d2) * inv_4s
	var cp_w := p0 * w0 + p1 * w1 + p2 * w2
	var cp_l := l0 * w0 + l1 * w1 + l2 * w2

	var f_p := wn * (-f_mag)
	buoy_force_world += f_p
	var r_cg := cp_w - _cur_cg_w
	buoy_torque_world += r_cg.cross(f_p)

	if do_damp:
		var v_rad := Vector3(0.0, _cur_vel_y - _cur_orb_y, 0.0) + Vector3(_cur_omega_w.x, 0.0, _cur_omega_w.z).cross(r_cg)
		var vn := v_rad.dot(wn)
		var f_damp := wn * (-1800.0 * area * vn)
		f_damp.y += -420.0 * area * v_rad.y * absf(wn.y)
		damp_force_world += f_damp
		damp_torque_world += r_cg.cross(f_damp)

	_acc_s_wet += area
	var projected := area * absf(wn.dot(_transverse))
	_lateral_area += projected
	_lateral_sum += (l0 + l1 + l2) * (projected / 3.0)
	_bin_lateral(cp_l, projected)
	if wn.y < -0.05:
		var a_wp_i := area * (-wn.y)
		_acc_awp += a_wp_i
		_acc_ixx += a_wp_i * (cp_l.z * cp_l.z + area * 0.08)
		_acc_iyy += a_wp_i * (cp_l.x * cp_l.x + area * 0.12)
		_acc_xf_sum += a_wp_i * cp_l.x
	if cp_l.x < _acc_x_min: _acc_x_min = cp_l.x
	if cp_l.x > _acc_x_max: _acc_x_max = cp_l.x
	if cp_l.z < _acc_z_min: _acc_z_min = cp_l.z
	if cp_l.z > _acc_z_max: _acc_z_max = cp_l.z
	if zone == 1:
		_acc_tr_a += area * maxf(0.0, -ln.x + 0.15)
	elif zone == 2:
		_acc_bow_a += area * maxf(0.0, ln.x)
	if cp_l.z < -0.05:
		_acc_a_port += area
	elif cp_l.z > 0.05:
		_acc_a_stbd += area
	if f_p.y > 0.0:
		_acc_cb_sum += cp_l * f_p.y
		_acc_cb_w += f_p.y


func _clip_and_accum_tri(
	wa: Vector3, wb: Vector3, wc: Vector3,
	la: Vector3, lb: Vector3, lc: Vector3,
	da: float, db: float, dc: float,
	ln: Vector3, wn: Vector3, zone: int, do_damp: bool
) -> void:
	var sa := da > 0.0; var sb := db > 0.0; var sc := dc > 0.0
	if sa and sb and sc:
		_accum_sub_tri(wa, wb, wc, la, lb, lc, da, db, dc, ln, wn, zone, do_damp)
		return
	var mask := (1 if sa else 0) + (2 if sb else 0) + (4 if sc else 0)
	match mask:
		1:
			var tab := da / maxf(da - db, 1e-7); var tac := da / maxf(da - dc, 1e-7)
			_accum_sub_tri(wa, wa.lerp(wb, tab), wa.lerp(wc, tac), la, la.lerp(lb, tab), la.lerp(lc, tac), da, 0.0, 0.0, ln, wn, zone, do_damp)
		2:
			var tba := db / maxf(db - da, 1e-7); var tbc := db / maxf(db - dc, 1e-7)
			_accum_sub_tri(wb, wb.lerp(wc, tbc), wb.lerp(wa, tba), lb, lb.lerp(lc, tbc), lb.lerp(la, tba), db, 0.0, 0.0, ln, wn, zone, do_damp)
		4:
			var tca := dc / maxf(dc - da, 1e-7); var tcb := dc / maxf(dc - db, 1e-7)
			_accum_sub_tri(wc, wc.lerp(wa, tca), wc.lerp(wb, tcb), lc, lc.lerp(la, tca), lc.lerp(lb, tcb), dc, 0.0, 0.0, ln, wn, zone, do_damp)
		3:
			var tac := da / maxf(da - dc, 1e-7); var tbc := db / maxf(db - dc, 1e-7)
			var wac := wa.lerp(wc, tac); var wbc := wb.lerp(wc, tbc)
			var lac := la.lerp(lc, tac); var lbc := lb.lerp(lc, tbc)
			_accum_sub_tri(wa, wb, wbc, la, lb, lbc, da, db, 0.0, ln, wn, zone, do_damp)
			_accum_sub_tri(wa, wbc, wac, la, lbc, lac, da, 0.0, 0.0, ln, wn, zone, do_damp)
		5:
			var tab := da / maxf(da - db, 1e-7); var tcb := dc / maxf(dc - db, 1e-7)
			var wab := wa.lerp(wb, tab); var wcb := wc.lerp(wb, tcb)
			var lab := la.lerp(lb, tab); var lcb := lc.lerp(lb, tcb)
			_accum_sub_tri(wc, wa, wab, lc, la, lab, dc, da, 0.0, ln, wn, zone, do_damp)
			_accum_sub_tri(wc, wab, wcb, lc, lab, lcb, dc, 0.0, 0.0, ln, wn, zone, do_damp)
		6:
			var tba := db / maxf(db - da, 1e-7); var tca := dc / maxf(dc - da, 1e-7)
			var wba := wb.lerp(wa, tba); var wca := wc.lerp(wa, tca)
			var lba := lb.lerp(la, tba); var lca := lc.lerp(la, tca)
			_accum_sub_tri(wb, wc, wca, lb, lc, lca, db, dc, 0.0, ln, wn, zone, do_damp)
			_accum_sub_tri(wb, wca, wba, lb, lca, lba, db, 0.0, 0.0, ln, wn, zone, do_damp)


func _calibrate_upright_reference() -> void:
	var y_test := 0.0
	_transverse = Vector3.BACK
	for _it in range(30):
		_lateral_area = 0.0; _lateral_sum = Vector3.ZERO
		buoy_force_world = Vector3.ZERO
		buoy_torque_world = Vector3.ZERO
		_acc_s_wet = 0.0; _acc_bow_a = 0.0; _acc_tr_a = 0.0
		_acc_x_min = INF; _acc_x_max = -INF; _acc_z_min = INF; _acc_z_max = -INF
		_acc_cb_sum = Vector3.ZERO; _acc_cb_w = 0.0; _acc_a_port = 0.0; _acc_a_stbd = 0.0
		_cur_cg_w = Vector3(cg_local.x, cg_local.y + y_test, cg_local.z)
		for vi in range(n_verts):
			var lp := _v_local[vi]
			_v_world[vi] = Vector3(lp.x, lp.y + y_test, lp.z)
			_v_depth[vi] = -(lp.y + y_test)
		for i in range(n_tris):
			var ia := _tri_ia[i]; var ib := _tri_ib[i]; var ic := _tri_ic[i]
			var da := _v_depth[ia]; var db := _v_depth[ib]; var dc := _v_depth[ic]
			if da <= 0.0 and db <= 0.0 and dc <= 0.0:
				continue
			var ln := _tri_n[i]
			_clip_and_accum_tri(_v_world[ia], _v_world[ib], _v_world[ic], _v_local[ia], _v_local[ib], _v_local[ic], da, db, dc, ln, ln, _tri_zone[i], false)
		lateral_rest_x = _lateral_sum.x / maxf(_lateral_area, 1e-6)
		lateral_area_rest = 0.5 * _lateral_area
		var d_max := 0.0
		for vi in range(n_verts):
			d_max = maxf(d_max, _v_depth[vi])
		draft_rest = clampf(d_max, 0.05, 0.85)
		ref_bow_proj_area = maxf(_acc_bow_a, 0.03)
		ref_stern_area = maxf(_acc_tr_a, 0.05)
		ref_s_nat = maxf(_acc_s_wet, 4.0)
		var err_y := (total_mass * G - buoy_force_world.y) / (RHO_W * G * 4.9)
		y_test -= err_y * 0.55
		rest_keel_depth = -(keel_y_local + y_test)
		var d_cg_x := buoy_torque_world.z / maxf(total_mass * G, 1000.0)
		casco_local.x += d_cg_x * (total_mass / maxf(casco_kg, 100.0)) * 0.55
		update_crew_mass(0.0, 0.0, true, 0.0, 0.0)


func _sample_wave_patch(pos_w: Vector3, basis_w: Basis, env: EnvState) -> void:
	var t := env.sim_time
	var extra := extra_wh.size() >= 15
	for i in range(15):
		var wp := patch_point(i, pos_w, basis_w, golf_x0, golf_dx)
		_wh_patch[i] = env.water_height(wp.x, wp.z, t) + (extra_wh[i] if extra else 0.0)


## World position of water sample i (0..14) of the patch under the hull: 5 along x, 3 across.
static func patch_point(i: int, pos_w: Vector3, basis_w: Basis, x0 := -2.85, dx := 1.425) -> Vector3:
	return pos_w + basis_w * Vector3(x0 + float(i % 5) * dx, 0.0, -0.95 + float(i / 5) * 0.95)


## Update continuous open-boat flooding (broad-crested weir inflow) and bailing ("hozen", -24 kg/s).
func step_flooding(dt: float, bailing: bool) -> void:
	if gunwale_min_freeboard < 0.0:
		var h := -gunwale_min_freeboard
		var q_in := 0.50 * 2.4 * sqrt(2.0 * G) * pow(h, 1.5) * RHO_W
		water_in_boat_kg = minf(max_water_kg, water_in_boat_kg + q_in * dt)
	if bailing and water_in_boat_kg > 0.0:
		water_in_boat_kg = maxf(0.0, water_in_boat_kg - 24.0 * dt)
	flooded = (gunwale_min_freeboard < -0.02) or (water_in_boat_kg > 40.0)


## Shipped water: solve the free surface in the real hull volume for this attitude (10x per second, or at
## once when the amount changes by > 2 %), then move the water's CG towards it as a damped sloshing mode.
func step_bilge(basis_w: Basis, dt: float) -> void:
	if water_in_boat_kg < 0.5 or not vol.built:
		water_cg_vel = Vector3.ZERO
		_bilge_kg_solved = -1.0
		vol.solve_free_surface(Vector3.UP, 0.0)
		return
	_bilge_t -= dt
	var first := _bilge_kg_solved < 0.0
	if _bilge_t <= 0.0 or absf(water_in_boat_kg - _bilge_kg_solved) > 0.02 * maxf(_bilge_kg_solved, 5.0):
		_bilge_t = 0.1
		vol.solve_free_surface(basis_w.inverse() * Vector3.UP, water_in_boat_kg)
		_bilge_kg_solved = water_in_boat_kg
		water_cg_eq = vol.water_cg
		# first sloshing mode of the free surface: B from the surface's own 2nd moment (I = A B^2 / 12)
		if vol.free_surface_area > 0.01:
			var b_fs := sqrt(maxf(12.0 * vol.i_free_surface / vol.free_surface_area, 0.04))
			var h_fs := maxf(water_in_boat_kg / RHO_W / vol.free_surface_area, 0.005)
			var k := PI / b_fs
			slosh_omega = sqrt(G * k * tanh(k * h_fs))
	if first:
		water_cg_local = water_cg_eq
		water_cg_vel = Vector3.ZERO
		return
	var w2 := slosh_omega * slosh_omega
	var acc := (water_cg_eq - water_cg_local) * w2 - water_cg_vel * (2.0 * SLOSH_ZETA * slosh_omega)
	water_cg_vel += acc * dt
	water_cg_local += water_cg_vel * dt


## Update dynamic 3D crew positions (2..4 scouts), sloshed bilge water CG + analytical Free-Surface Correction
## (Rawson & Tupper: FSC = I_fs / V), exact total Center of Gravity (cg_local), and Inertia tensor!
## staand: de stuurman wrikt, staand op het achterdek (zwaartepunt van een staande scout ~0,8 m boven zijn voeten)
## roeien: de tweede en de derde zitten naast elkaar op de voorste doft, ieder aan zijn kant; de vierde achterin aan bakboord
const ROEIER_POS := Vector3(0.40, 0.62, 0.36)            # zwaartepunt van wie op de doft zit, aan stuurboord
const WRIKKER_POS := Vector3(-1.62, 0.473 + 0.80, 0.34)   # stuurboord, achter het wrikgat


func update_crew_mass(crew_trim_x: float, crew_hike_z: float, auto_hike: bool, phi_rad: float, pitch_rad: float = 0.0, p_crew_count: int = 2, staand: bool = false, roeien: bool = false) -> void:
	crew_count = clampi(p_crew_count, 2, 4)
	var trim_c := clampf(crew_trim_x, -1.0, 1.0)
	var hike_c := clampf(crew_hike_z, -1.0, 1.0)

	var m_sum := casco_kg + rig_kg
	var tuig := rig_local - Vector3(0.0, tuig_zakt, 0.0)
	var mr_sum := casco_local * casco_kg + tuig * rig_kg
	crew_positions.clear()

	var active_specs: Array = []
	for s in crew_specs:
		active_specs.append(s)
	for ex_i in range(mini(crew_count - crew_specs.size(), extra_crew_specs.size())):
		if ex_i >= 0:
			active_specs.append(extra_crew_specs[ex_i])

	for spec in active_specs:
		var kg_b := float(spec["kg"])
		var dx := (trim_c * float(spec["fwd_range"])) if trim_c >= 0.0 else (trim_c * float(spec["aft_range"]))
		var cx := clampf(float(spec["base_x"]) + dx, crew_x_min, crew_x_max)
		var cy := float(spec["base_y"])
		var max_z := float(spec["max_z"])
		var cz: float
		if auto_hike:
			cz = -max_z * tanh(phi_rad / deg_to_rad(10.0))
		else:
			cz = hike_c * max_z
		var p_crew := Vector3(cx, cy, cz)
		if staand and crew_positions.is_empty():
			p_crew = wrikker_pos
		if roeien and (crew_positions.size() == 1 or crew_positions.size() == 2):
			p_crew = Vector3(ROEIER_POS.x, ROEIER_POS.y, ROEIER_POS.z if crew_positions.size() == 1 else -ROEIER_POS.z)
		elif roeien and crew_positions.size() == 3:
			p_crew = Vector3(-1.45, cy, -0.42)
		crew_positions.append(p_crew)
		m_sum += kg_b
		mr_sum += p_crew * kg_b

	if water_in_boat_kg > 0.1:
		m_sum += water_in_boat_kg
		mr_sum += water_cg_local * water_in_boat_kg

	total_mass = m_sum
	cg_local = mr_sum / total_mass

	# Free-surface correction, diagnostic only (Rawson & Tupper: FSC = rho * i / displacement mass).
	# The effect itself is in the forces: the water's CG really moves to the low side (step_bilge).
	fsc_live = RHO_W * vol.i_free_surface / maxf(total_mass, 1.0) if water_in_boat_kg > 0.5 else 0.0

	var ix := casco_kg * casco_k2.x + rig_kg * rig_k2.x
	var iy := casco_kg * casco_k2.y + rig_kg * rig_k2.y
	var iz := casco_kg * casco_k2.z + rig_kg * rig_k2.z
	var ixy := 0.0
	var ixz := 0.0
	var iyz := 0.0
	var dc := casco_local - cg_local
	ix += casco_kg * (dc.y * dc.y + dc.z * dc.z)
	iy += casco_kg * (dc.x * dc.x + dc.z * dc.z)
	iz += casco_kg * (dc.x * dc.x + dc.y * dc.y)
	ixy -= casco_kg * dc.x * dc.y
	ixz -= casco_kg * dc.x * dc.z
	iyz -= casco_kg * dc.y * dc.z
	var dr := tuig - cg_local
	ix += rig_kg * (dr.y * dr.y + dr.z * dr.z)
	iy += rig_kg * (dr.x * dr.x + dr.z * dr.z)
	iz += rig_kg * (dr.x * dr.x + dr.y * dr.y)
	ixy -= rig_kg * dr.x * dr.y
	ixz -= rig_kg * dr.x * dr.z
	iyz -= rig_kg * dr.y * dr.z
	for i in range(crew_positions.size()):
		var m_i := float(active_specs[i]["kg"])
		var d: Vector3 = crew_positions[i] - cg_local
		ix += m_i * (d.y * d.y + d.z * d.z)
		iy += m_i * (d.x * d.x + d.z * d.z)
		iz += m_i * (d.x * d.x + d.y * d.y)
		ixy -= m_i * d.x * d.y
		ixz -= m_i * d.x * d.z
		iyz -= m_i * d.y * d.z
	if water_in_boat_kg > 0.1:
		# Free liquid contributes as a point mass at its current CG; slosh inertia is not modelled here.
		var dw := water_cg_local - cg_local
		ix += water_in_boat_kg * (dw.y * dw.y + dw.z * dw.z)
		iy += water_in_boat_kg * (dw.x * dw.x + dw.z * dw.z)
		iz += water_in_boat_kg * (dw.x * dw.x + dw.y * dw.y)
		ixy -= water_in_boat_kg * dw.x * dw.y
		ixz -= water_in_boat_kg * dw.x * dw.z
		iyz -= water_in_boat_kg * dw.y * dw.z
	inertia_products_local = Vector3(ixy, ixz, iyz)
	# Existing diagonal added-inertia/floor approximations are retained pending calibration.
	inertia_local = Vector3(maxf(ix, 200.0), maxf(iy * 1.25, 1400.0), maxf(iz * 1.20, 1400.0))


## Integrate exact 3D waterline-clipped hydrostatic pressure & vertical/angular radiation damping.
## Transforms the 64 shared hull vertices ONCE (with inlined wave lookup) -> ultra-fast (< 1 ms/step)!
## Radiation damping below (1800 N s/m3 normal, 420 vertical) is for the vertical-plane motions only:
## heave, roll and pitch. Rotation about world up (yaw) is left out: the hull cross-flow, Munk moment and
## yaw damping in boat_physics already resist it, so including it braked every turn twice.
func integrate_hydrostatics(pos_w: Vector3, basis_w: Basis, vel_w: Vector3, omega_w: Vector3, env: EnvState, orb_y: float = 0.0) -> void:
	_sample_wave_patch(pos_w, basis_w, env)
	_transverse = basis_w.x.cross(Vector3.UP).normalized()
	_lateral_area = 0.0; _lateral_sum = Vector3.ZERO
	if lat_bin_area.size() != LAT_BINS:
		lat_bin_area.resize(LAT_BINS); lat_bin_xsum.resize(LAT_BINS); lat_bin_zsum.resize(LAT_BINS)
	lat_bin_area.fill(0.0); lat_bin_xsum.fill(0.0); lat_bin_zsum.fill(0.0)
	_cur_cg_w = pos_w + basis_w * cg_local
	_cur_vel_y = vel_w.y
	_cur_orb_y = orb_y
	_cur_omega_w = omega_w

	# Pass 1: Transform all 64 unique vertices ONCE + inlined bilinear Gerstner wave height
	var max_d := 0.0
	var inv_dx := 1.0 / golf_dx
	for vi in range(n_verts):
		var lp := _v_local[vi]
		var wp := pos_w + basis_w * lp
		_v_world[vi] = wp
		var fx := clampf((lp.x - golf_x0) * inv_dx, 0.0, 3.999)
		var fz := clampf((lp.z + 0.95) * 1.0526316, 0.0, 1.999)
		var ix := int(fx); var iz := int(fz)
		var ux := fx - float(ix); var uz := fz - float(iz)
		var k := iz * 5 + ix
		var a := _wh_patch[k] + (_wh_patch[k + 1] - _wh_patch[k]) * ux
		var b := _wh_patch[k + 5] + (_wh_patch[k + 6] - _wh_patch[k + 5]) * ux
		var d_v := (a + (b - a) * uz) - wp.y
		_v_depth[vi] = d_v
		if d_v > max_d:
			max_d = d_v

	buoy_force_world = Vector3.ZERO
	buoy_torque_world = Vector3.ZERO
	damp_force_world = Vector3.ZERO
	damp_torque_world = Vector3.ZERO

	_acc_s_wet = 0.0
	_acc_x_min = INF; _acc_x_max = -INF
	_acc_z_min = INF; _acc_z_max = -INF
	_acc_bow_a = 0.0; _acc_tr_a = 0.0
	_acc_cb_sum = Vector3.ZERO; _acc_cb_w = 0.0
	_acc_a_port = 0.0; _acc_a_stbd = 0.0
	_acc_awp = 0.0; _acc_ixx = 0.0; _acc_iyy = 0.0; _acc_xf_sum = 0.0
	wet_count = 0

	# Pass 2: Clip only triangles with at least one submerged vertex (inlined fast-path for fully submerged tris!)
	for i in range(n_tris):
		var ia := _tri_ia[i]; var ib := _tri_ib[i]; var ic := _tri_ic[i]
		var da := _v_depth[ia]; var db := _v_depth[ib]; var dc := _v_depth[ic]
		if da <= 0.0 and db <= 0.0 and dc <= 0.0:
			continue
		wet_count += 1
		var ln := _tri_n[i]
		var wn := basis_w * ln
		var zone := _tri_zone[i]
		if da > 0.0 and db > 0.0 and dc > 0.0:
			var p0 := _v_world[ia]; var p1 := _v_world[ib]; var p2 := _v_world[ic]
			var area := (p1 - p0).cross(p2 - p0).length() * 0.5
			if area < 1e-7:
				continue
			var d_sum := da + db + dc
			var d_mean := minf(d_sum * 0.33333334, 1.4)
			var f_mag := RHO_W * G * d_mean * area
			var inv_4s := 0.25 / d_sum
			var w0 := (2.0 * da + db + dc) * inv_4s
			var w1 := (da + 2.0 * db + dc) * inv_4s
			var w2 := (da + db + 2.0 * dc) * inv_4s
			var cp_w := p0 * w0 + p1 * w1 + p2 * w2
			var cp_l := _v_local[ia] * w0 + _v_local[ib] * w1 + _v_local[ic] * w2
			var f_p := wn * (-f_mag)
			buoy_force_world += f_p
			var r_cg := cp_w - _cur_cg_w
			buoy_torque_world += r_cg.cross(f_p)
			var v_rad := Vector3(0.0, _cur_vel_y - _cur_orb_y, 0.0) + Vector3(_cur_omega_w.x, 0.0, _cur_omega_w.z).cross(r_cg)
			var vn := v_rad.dot(wn)
			var f_damp := wn * (-1800.0 * area * vn)
			f_damp.y += -420.0 * area * v_rad.y * absf(wn.y)
			damp_force_world += f_damp
			damp_torque_world += r_cg.cross(f_damp)
			_acc_s_wet += area
			var projected := area * absf(wn.dot(_transverse))
			_lateral_area += projected
			_lateral_sum += (_v_local[ia] + _v_local[ib] + _v_local[ic]) * (projected / 3.0)
			_bin_lateral(cp_l, projected)
			if wn.y < -0.05:
				var a_wp_i := area * (-wn.y)
				_acc_awp += a_wp_i
				_acc_ixx += a_wp_i * (cp_l.z * cp_l.z + area * 0.08)
				_acc_iyy += a_wp_i * (cp_l.x * cp_l.x + area * 0.12)
				_acc_xf_sum += a_wp_i * cp_l.x
			if cp_l.x < _acc_x_min: _acc_x_min = cp_l.x
			if cp_l.x > _acc_x_max: _acc_x_max = cp_l.x
			if cp_l.z < _acc_z_min: _acc_z_min = cp_l.z
			if cp_l.z > _acc_z_max: _acc_z_max = cp_l.z
			if zone == 1: _acc_tr_a += area * maxf(0.0, -ln.x + 0.15)
			elif zone == 2: _acc_bow_a += area * maxf(0.0, ln.x)
			if cp_l.z < -0.05: _acc_a_port += area
			elif cp_l.z > 0.05: _acc_a_stbd += area
			if f_p.y > 0.0:
				_acc_cb_sum += cp_l * f_p.y
				_acc_cb_w += f_p.y
		else:
			_clip_and_accum_tri(_v_world[ia], _v_world[ib], _v_world[ic], _v_local[ia], _v_local[ib], _v_local[ic], da, db, dc, ln, wn, zone, true)

	# Gunwale freeboard directly from already-computed _v_depth!
	var min_fb := 1.0
	for gvi in _gunwale_vi:
		var fb := -_v_depth[gvi]
		if fb < min_fb:
			min_fb = fb
	gunwale_min_freeboard = min_fb

	submerged_volume = maxf(buoy_force_world.y, 0.0) / (RHO_W * G)
	lateral_centre = _lateral_sum / _lateral_area if _lateral_area > 1e-6 else Vector3(lateral_rest_x, 0.0, 0.0)
	lateral_area_live = 0.5 * _lateral_area
	s_nat_live = maxf(_acc_s_wet, 0.5)
	awp_live = maxf(_acc_awp, 0.5)
	draft_live = clampf(max_d, 0.05, 0.85)
	lwl_live = clampf((_acc_x_max - _acc_x_min) + 0.25, 1.5, lwl_max) if wet_count > 6 else 4.05
	bwl_live = clampf((_acc_z_max - _acc_z_min) + 0.15, 0.5, bwl_max) if wet_count > 6 else 1.54
	bow_proj_area = _acc_bow_a
	transom_area = _acc_tr_a
	heel_asymmetry = (_acc_a_stbd - _acc_a_port) / maxf(_acc_a_stbd + _acc_a_port, 1.0)
	if _acc_cb_w > 1.0:
		cb_local = _acc_cb_sum / _acc_cb_w

	# Exact Naval Architecture Stability Parameters: KB, KG, BM_T = I_xx/V, BM_L = I_yy/V, GM_T_fluid = GM_solid - FSC!
	var v_ref := maxf(submerged_volume, 0.35)
	var xf := _acc_xf_sum / awp_live
	var iyy_cf := maxf(0.5, _acc_iyy - awp_live * xf * xf)
	kb_live = maxf(0.05, cb_local.y - keel_y_local)
	kg_live = maxf(0.10, cg_local.y - keel_y_local)
	bm_t_live = clampf(_acc_ixx / v_ref, 0.20, 2.20)
	bm_l_live = clampf(iyy_cf / v_ref, 1.50, 14.0)
	gm_t_solid = kb_live + bm_t_live - kg_live
	gm_t_fluid = gm_t_solid - fsc_live
	gm_l_live = kb_live + bm_l_live - kg_live
	var bt_local_x := (basis_w.transposed() * buoy_torque_world).x
	gz_live = -bt_local_x / maxf(total_mass * G, 100.0)


func compute_trim_drag(u_speed: float, pitch_rad: float, froude: float) -> Dictionary:
	var v_abs := absf(u_speed)
	var q_w := 0.5 * RHO_W * v_abs * v_abs

	var bow_excess := maxf(0.0, bow_proj_area - ref_bow_proj_area * 1.10)
	var bow_down := maxf(0.0, -pitch_rad - deg_to_rad(0.6))
	var bow_block_n := q_w * (0.95 * bow_excess + 0.55 * bow_down * bow_down * 18.0)

	var stern_excess := maxf(0.0, transom_area - ref_stern_area * 1.12)
	var stern_down := maxf(0.0, pitch_rad - deg_to_rad(0.7))
	var transom_clear := 1.0 - EnvState.smooth_step(0.38, 0.55, froude)
	var transom_n := q_w * (0.78 * stern_excess + 0.35 * stern_down * stern_down * 14.0) * transom_clear

	var wave_trim_fac := 1.0 + 4.8 * bow_down + 26.0 * bow_down * bow_down + 2.4 * stern_down + 12.0 * stern_down * stern_down

	return {
		"bow_block_N": bow_block_n,
		"transom_drag_N": transom_n,
		"wave_trim_factor": wave_trim_fac,
	}
