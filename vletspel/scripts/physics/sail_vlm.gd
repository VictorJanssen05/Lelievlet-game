class_name SailVLM
extends RefCounted
## Research-Grade Coupled 3D Vortex Lattice Method (VLM) for Scouting Lelievlet Mainsail + Jib.
## Implements peer-reviewed maritime aerodynamics directly from literature:
##  1. Katz & Plotkin (Low-Speed Aerodynamics): 32 coupled 3D vortex rings with per-strip trailing wakes,
##     Vatistas cores, cached single-pass Biot-Savart tensors, Doolittle LU, and unsteady Wagner indicial lag.
##  2. Arvel Gentry & Wilkinson (1984): Mutual jib-mainsail circulation induction (jib upwash + main downwash)
##     and slot-suppressed round wooden mast separation bubble behind the 95 mm Lelievlet mast.
##  3. Kirchhoff–Leishman–Beddoes & Goman–Khrabrov: Strip chordwise angle of attack + state-space dynamic
##     trailing-edge separation point f_sep(j) in [0, 1], Kirchhoff lift factor ((1 + sqrt(f))/2)^2, and
##     progressive separation from trailing edge forward (eliminates false stall on cambered aft panels!).
##  4. Viola & Flay (2011) & Arredondo-Galeana & Viola (2018): Viscous-bounded leading-edge suction thrust
##     for authentic upwind VMG + high-camber downwind Leading-Edge Vortex (LEV) lift.
##  5. True two-way FSI cloth velocity damping, explicit leeway ("verlijeren") wrong-side inflow detection,
##     dual-side telltale ("wolletjes") diagnostics, and exact 3D Biot-Savart velocity query eval_velocity_at().
##
## Boat local coordinates: +X = bow, +Y = up, +Z = starboard (-Z = port).

const RHO_A := 1.225
const INV_4PI := 1.0 / (4.0 * PI)
const CORE_R2 := 0.065 * 0.065
const WAKE_LEN := 18.0
const AIC_PIVOT_REL_TOL := 1e-8
const AIC_PIVOT_ABS_TOL := 1e-12
const AIC_MAX_ABS_VALUE := 1e30

var n_main_u: int = 5
var n_main_v: int = 4
var n_jib_u: int = 4
## Sail areas from the sail plan (data/vlet_physics.json zeilen.*.oppervlak_m2). The cloth carries a
## few percent extra for its draft; the q*area force terms are scaled back to these. 0 = use the cloth.
var spec_area_main: float = 0.0
var spec_area_jib: float = 0.0
var area_scale_main: float = 1.0
var area_scale_jib: float = 1.0
var n_jib_v: int = 3
var n_main: int = 20
var n_jib: int = 12
var n_total: int = 32
var n_strips: int = 7  # n_main_v + n_jib_v

# Precomputed vortex ring filament geometry (4 segments per ring * n_total): start point and core
var _seg_ax: PackedFloat32Array = PackedFloat32Array()
var _seg_ay: PackedFloat32Array = PackedFloat32Array()
var _seg_az: PackedFloat32Array = PackedFloat32Array()
var _seg_cr0: PackedFloat32Array = PackedFloat32Array()

var _col_xyz: PackedFloat32Array = PackedFloat32Array()
var _bnd_xyz: PackedFloat32Array = PackedFloat32Array()
var _bnd_dl: PackedFloat32Array = PackedFloat32Array()
var _norm_xyz: PackedFloat32Array = PackedFloat32Array()
var _chord_xyz: PackedFloat32Array = PackedFloat32Array()
var _area: PackedFloat32Array = PackedFloat32Array()
var _chord_len: PackedFloat32Array = PackedFloat32Array()
var _panel_sail: PackedInt32Array = PackedInt32Array()    # 0 = main, 1 = jib
var _panel_i: PackedInt32Array = PackedInt32Array()
var _panel_j: PackedInt32Array = PackedInt32Array()
var _panel_active: PackedByteArray = PackedByteArray()

# Strip-level geometry & state-space dynamic stall (Goman-Khrabrov / Kirchhoff)
var _strip_chord_hat: PackedVector3Array = PackedVector3Array()
var _strip_norm: PackedVector3Array = PackedVector3Array()
var _strip_chord_len: PackedFloat32Array = PackedFloat32Array()
var _strip_camber: PackedFloat32Array = PackedFloat32Array()
## Bolling van het doek MET richting: + = de buik ligt aan de kant van _strip_norm. Vermenigvuldigd met
## lee_side is hij + als het zeil goed vol staat en - als het doek is omgeslagen (killend, naar loef gebold).
var _strip_camber_n: PackedFloat32Array = PackedFloat32Array()
## Stroming legt pas weer aan onder (overtrekhoek - REATTACH_DEG) en doet daar REATTACH_TRAAG keer zo lang over.
const REATTACH_DEG := 4.0
const REATTACH_TRAAG := 2.0
var strip_camber_lee: PackedFloat32Array = PackedFloat32Array()   # bolling naar lij (+ = goed vol), per strook
var strip_fill: PackedFloat32Array = PackedFloat32Array()         # 0 = doek slap, 1 = doek vol
var strip_f_sep: PackedFloat32Array = PackedFloat32Array()     # 1.0 = fully attached, 0.0 = deep stall
var strip_alpha_deg: PackedFloat32Array = PackedFloat32Array()

# Cached single-pass Biot-Savart induced velocity tensors (N x N) & LU factors
var _v_mat: PackedVector3Array = PackedVector3Array()
# Elke rand tussen twee ringen is van allebei: we rekenen hem per paneel een keer uit (_leg_randen).
var _punt_bron: PackedInt32Array = PackedInt32Array()   # per hoekpunt: segment in _seg_* waarvan dit het beginpunt is
var _rand_a: PackedInt32Array = PackedInt32Array()      # per rand: hoekpunt a en b, en een segment met dezelfde lengte
var _rand_b: PackedInt32Array = PackedInt32Array()
var _rand_bron: PackedInt32Array = PackedInt32Array()
var _ring_rand: PackedInt32Array = PackedInt32Array()   # per ring 4 randen: de eerste twee tellen +, de laatste twee -
var _rand_grens: int = 0                                # randen van het grootzeil, daarna die van de fok
var _punt_grens: int = 0
var _punt := PackedVector3Array()      # hoekpunten, randen en kernen van de laatste keer dat de tabel gebouwd is
var _rand_r0 := PackedVector3Array()
var _rand_kern := PackedFloat32Array()
var _lu: PackedFloat32Array = PackedFloat32Array()
var _piv: PackedInt32Array = PackedInt32Array()
var _rhs: PackedFloat32Array = PackedFloat32Array()
var _gamma: PackedFloat32Array = PackedFloat32Array()
var _gamma_eff: PackedFloat32Array = PackedFloat32Array()      # Wagner unsteady lagged circulation!
var _lu_valid: bool = false
var _wagner_init: bool = false
var aic_failure_count: int = 0
var aic_failure_reason: String = ""
var aic_min_pivot: float = 0.0
var aic_max_pivot: float = 0.0
var aic_pivot_ratio: float = 0.0

# Per-panel aerodynamic outputs
var panel_dp_n: PackedFloat32Array = PackedFloat32Array()
var panel_dp_lee: PackedFloat32Array = PackedFloat32Array()
var panel_luff: PackedFloat32Array = PackedFloat32Array()
var panel_backwind: PackedFloat32Array = PackedFloat32Array()
var panel_stall: PackedFloat32Array = PackedFloat32Array()
var panel_alpha_deg: PackedFloat32Array = PackedFloat32Array()
var panel_wrong_side: PackedByteArray = PackedByteArray()
var panel_point := PackedVector3Array()
var panel_force: PackedVector3Array = PackedVector3Array()
# Orthogonal decomposition of each resultant panel load in its local flow/span basis.
var panel_lift_force: PackedVector3Array = PackedVector3Array()
var panel_drag_force: PackedVector3Array = PackedVector3Array()
var panel_span_force: PackedVector3Array = PackedVector3Array()
var panel_decomposition_valid: PackedByteArray = PackedByteArray()
var total_lift_force: Vector3 = Vector3.ZERO
var total_drag_force: Vector3 = Vector3.ZERO
var total_span_force: Vector3 = Vector3.ZERO
var panel_center: PackedVector3Array = PackedVector3Array()
var panel_normal: PackedVector3Array = PackedVector3Array()
var panel_chord_dir: PackedVector3Array = PackedVector3Array()
var panel_v_eff: PackedVector3Array = PackedVector3Array()

# Dual-side telltale ("wolletjes") stability diagnostics per panel: 0.0 = smooth attached, 1.0 = chaotic/lifting!
var panel_tt_windward: PackedFloat32Array = PackedFloat32Array()
var panel_tt_leeward: PackedFloat32Array = PackedFloat32Array()

# Chordwise & spanwise distributions (read by HUD graphs & tests)
var main_chord_dp: PackedFloat32Array = PackedFloat32Array()
var main_chord_luff: PackedFloat32Array = PackedFloat32Array()
var main_span_dp: PackedFloat32Array = PackedFloat32Array()
var jib_chord_dp: PackedFloat32Array = PackedFloat32Array()
var slot_downwash_span: PackedFloat32Array = PackedFloat32Array()

# Aggregated forces, moments & naval telemetry
var total_force: Vector3 = Vector3.ZERO
var total_torque: Vector3 = Vector3.ZERO
var main_force: Vector3 = Vector3.ZERO
var jib_force: Vector3 = Vector3.ZERO
var main_torque: Vector3 = Vector3.ZERO
var jib_torque: Vector3 = Vector3.ZERO
var main_luff_front: float = 0.0
var main_luff_back: float = 0.0
var main_dp_front: float = 0.0
var main_dp_back: float = 0.0
var main_backwind_front: float = 0.0
var main_wrong_side_frac: float = 0.0
var main_stall_avg: float = 0.0
var main_f_sep_avg: float = 1.0          # Live Kirchhoff separation point (1.0=attached, 0.0=stalled)
var jib_stall_avg: float = 0.0
var jib_f_sep_avg: float = 1.0
var jib_luff_avg: float = 0.0
var main_aoa_avg: float = 0.0
var jib_aoa_avg: float = 0.0
var slot_upwash_jib_deg: float = 0.0
var slot_downwash_main_deg: float = 0.0
var mast_bubble_deficit: float = 0.06    # Wilkinson (1984) round mast separation bubble strength
var main_boom_torque_y: float = 0.0
var main_gaff_torque_y: float = 0.0
var ce_local: Vector3 = Vector3(0.3, 2.5, 0.0)


func configure(main_nu: int = 5, main_nv: int = 4, jib_nu: int = 4, jib_nv: int = 3) -> void:
	n_main_u = main_nu; n_main_v = main_nv
	n_jib_u = jib_nu; n_jib_v = jib_nv
	n_main = main_nu * main_nv
	n_jib = jib_nu * jib_nv
	n_total = n_main + n_jib
	n_strips = n_main_v + n_jib_v

	var n_seg := n_total * 4
	_seg_ax.resize(n_seg); _seg_ay.resize(n_seg); _seg_az.resize(n_seg)
	_seg_cr0.resize(n_seg)

	_col_xyz.resize(n_total * 3); _bnd_xyz.resize(n_total * 3); _bnd_dl.resize(n_total * 3)
	_norm_xyz.resize(n_total * 3); _chord_xyz.resize(n_total * 3)
	_area.resize(n_total); _chord_len.resize(n_total)
	_panel_sail.resize(n_total); _panel_i.resize(n_total); _panel_j.resize(n_total); _panel_active.resize(n_total)

	_strip_chord_hat.resize(n_strips); _strip_norm.resize(n_strips)
	_strip_chord_len.resize(n_strips); _strip_camber.resize(n_strips); _strip_camber_n.resize(n_strips)
	strip_camber_lee.resize(n_strips); strip_fill.resize(n_strips)
	strip_f_sep.resize(n_strips); strip_alpha_deg.resize(n_strips)
	for s in range(n_strips):
		strip_f_sep[s] = 1.0
		strip_alpha_deg[s] = 0.0

	var nn := n_total * n_total
	_v_mat.resize(nn)
	_leg_randen()
	_lu.resize(nn); _piv.resize(n_total); _rhs.resize(n_total)
	_gamma.resize(n_total); _gamma_eff.resize(n_total)
	_lu_valid = false
	_wagner_init = false

	panel_dp_n.resize(n_total); panel_dp_lee.resize(n_total)
	panel_luff.resize(n_total); panel_backwind.resize(n_total); panel_stall.resize(n_total)
	panel_alpha_deg.resize(n_total); panel_wrong_side.resize(n_total)
	panel_point.resize(n_total)
	panel_force.resize(n_total); panel_lift_force.resize(n_total); panel_drag_force.resize(n_total); panel_span_force.resize(n_total); panel_decomposition_valid.resize(n_total)
	panel_center.resize(n_total); panel_normal.resize(n_total)
	panel_chord_dir.resize(n_total); panel_v_eff.resize(n_total)
	panel_tt_windward.resize(n_total); panel_tt_leeward.resize(n_total)

	main_chord_dp.resize(n_main_u); main_chord_luff.resize(n_main_u)
	main_span_dp.resize(n_main_v); slot_downwash_span.resize(n_main_v)
	jib_chord_dp.resize(n_jib_u)

	var idx := 0
	for j in range(n_main_v):
		for i in range(n_main_u):
			_panel_sail[idx] = 0; _panel_i[idx] = i; _panel_j[idx] = j; idx += 1
	for j in range(n_jib_v):
		for i in range(n_jib_u):
			_panel_sail[idx] = 1; _panel_i[idx] = i; _panel_j[idx] = j; idx += 1


## Welke randen de wervelringen delen. Ring (i, j) loopt v0 -> v1 -> v2 -> v3; v0 -> v1 is ook de achterkant van de
## ring ervoor en v1 -> v2 de onderkant van de ring erboven, met de andere draairichting. Alleen het zog achter het
## achterlijk is per strook eigen.
func _leg_randen() -> void:
	_punt_bron.clear(); _rand_a.clear(); _rand_b.clear(); _rand_bron.clear()
	_ring_rand.resize(n_total * 4)
	for zeil in 2:
		var nu := n_main_u if zeil == 0 else n_jib_u
		var nv := n_main_v if zeil == 0 else n_jib_v
		var begin := 0 if zeil == 0 else n_main
		if zeil == 1:
			_punt_grens = _punt_bron.size(); _rand_grens = _rand_a.size()
		var p0 := _punt_bron.size()
		for j in nv + 1:
			for i in nu:      # v0 van de ring erboven, op de bovenrand v1 van de ring eronder
				_punt_bron.append((begin + j * nu + i) * 4 if j < nv else (begin + (nv - 1) * nu + i) * 4 + 1)
		var staand := _rand_a.size()
		for j in nv:
			for i in nu:
				_nieuwe_rand(p0 + j * nu + i, p0 + (j + 1) * nu + i, (begin + j * nu + i) * 4)
		var liggend := _rand_a.size()
		for j in nv + 1:
			for i in nu - 1:
				_nieuwe_rand(p0 + j * nu + i, p0 + j * nu + i + 1, (begin + j * nu + i) * 4 + 3 if j < nv else (begin + (nv - 1) * nu + i) * 4 + 1)
		for j in nv:
			for i in nu:
				var k := begin + j * nu + i
				var r := k * 4
				_ring_rand[r] = staand + j * nu + i
				if i < nu - 1:
					_ring_rand[r + 1] = liggend + (j + 1) * (nu - 1) + i
					_ring_rand[r + 2] = staand + j * nu + i + 1
					_ring_rand[r + 3] = liggend + j * (nu - 1) + i
				else:
					var zog := _punt_bron.size()      # v2 en v3, ver achter het zeil
					_punt_bron.append(r + 2); _punt_bron.append(r + 3)
					_ring_rand[r + 1] = _nieuwe_rand(p0 + (j + 1) * nu + i, zog, r + 1)
					_ring_rand[r + 2] = _nieuwe_rand(zog + 1, zog, r + 2)
					_ring_rand[r + 3] = _nieuwe_rand(p0 + j * nu + i, zog + 1, r + 3)


func _nieuwe_rand(a: int, b: int, bron: int) -> int:
	_rand_a.append(a); _rand_b.append(b); _rand_bron.append(bron)
	return _rand_a.size() - 1


func invalidate_cache() -> void:
	_lu_valid = false
	_wagner_init = false
	for s in range(n_strips):
		strip_f_sep[s] = 1.0


func _build_sail_panels(nodes: PackedVector3Array, nu: int, nv: int, offset: int, strip_offset: int, wind_fn: Callable, active: bool) -> void:
	var stride := nu + 1

	for j in range(nv):
		# Compute true strip chord line, strip normal, and live FSI mesh camber ratio!
		var luff_mid := (nodes[j * stride] + nodes[(j + 1) * stride]) * 0.5
		var leech_mid := (nodes[j * stride + nu] + nodes[(j + 1) * stride + nu]) * 0.5
		var chord_tot := leech_mid - luff_mid
		var c_tot_len := maxf(chord_tot.length(), 0.15)
		var c_strip_hat := chord_tot / c_tot_len
		var span_mid := ((nodes[(j + 1) * stride] - nodes[j * stride]) + (nodes[(j + 1) * stride + nu] - nodes[j * stride + nu])) * 0.5
		var sn_raw := span_mid.cross(chord_tot)
		var sn_hat := sn_raw.normalized() if sn_raw.length_squared() > 1e-8 else Vector3(0.0, 0.0, 1.0)
		var mid_i := nu / 2
		var belly_pt := (nodes[j * stride + mid_i] + nodes[(j + 1) * stride + mid_i]) * 0.5
		var chord_proj := luff_mid + c_strip_hat * ((belly_pt - luff_mid).dot(c_strip_hat))
		var camber_r := clampf(belly_pt.distance_to(chord_proj) / c_tot_len, 0.02, 0.24)
		var s_idx := strip_offset + j
		_strip_chord_hat[s_idx] = c_strip_hat
		_strip_norm[s_idx] = sn_hat
		_strip_chord_len[s_idx] = c_tot_len
		_strip_camber[s_idx] = camber_r
		_strip_camber_n[s_idx] = clampf((belly_pt - chord_proj).dot(sn_hat) / c_tot_len, -0.24, 0.24)

		# Per-strip local wake direction: blend local free-stream wind & strip leech exit tangent!
		var w_loc: Vector3 = wind_fn.call(leech_mid)
		var w_spd := w_loc.length()
		var w_hat := (w_loc / w_spd) if w_spd > 0.1 else c_strip_hat
		var wake_dir := (w_hat * 0.65 + c_strip_hat * 0.35).normalized()
		var wx := wake_dir.x * WAKE_LEN
		var wy := wake_dir.y * WAKE_LEN
		var wz := wake_dir.z * WAKE_LEN

		for i in range(nu):
			var k := offset + j * nu + i
			_panel_active[k] = 1 if active else 0
			var p00 := nodes[j * stride + i]
			var p10 := nodes[j * stride + i + 1]
			var p11 := nodes[(j + 1) * stride + i + 1]
			var p01 := nodes[(j + 1) * stride + i]

			var c_bot := p10 - p00
			var c_top := p11 - p01
			var chord := (c_bot + c_top) * 0.5
			var span := ((p01 - p00) + (p11 - p10)) * 0.5
			var c_len := maxf(chord.length(), 0.02)

			var a1 := (p10 - p00).cross(p11 - p00).length() * 0.5
			var a2 := (p11 - p00).cross(p01 - p00).length() * 0.5
			var area := maxf(a1 + a2, 1e-4)

			var n_raw := span.cross(chord)
			var n_len := n_raw.length()
			var n_vec := (n_raw / n_len) if n_len > 1e-7 else Vector3(0.0, 0.0, 1.0)
			var c_hat := chord / c_len

			var v0 := p00 + c_bot * 0.25
			var v1 := p01 + c_top * 0.25
			var v2: Vector3
			var v3: Vector3
			if i < nu - 1:
				var p20 := nodes[j * stride + i + 2]
				var p21 := nodes[(j + 1) * stride + i + 2]
				v2 = p11 + (p21 - p11) * 0.25
				v3 = p10 + (p20 - p10) * 0.25
			else:
				v2 = Vector3(p11.x + wx, p11.y + wy, p11.z + wz)
				v3 = Vector3(p10.x + wx, p10.y + wy, p10.z + wz)

			var ring := [v0, v1, v2, v3]
			var s_base := k * 4
			for seg in range(4):
				var sa: Vector3 = ring[seg]
				var sb: Vector3 = ring[(seg + 1) & 3]
				var r0 := sb - sa
				var si := s_base + seg
				_seg_ax[si] = sa.x; _seg_ay[si] = sa.y; _seg_az[si] = sa.z
				_seg_cr0[si] = CORE_R2 * (r0.x * r0.x + r0.y * r0.y + r0.z * r0.z)

			var col := (p00 + c_bot * 0.75 + p01 + c_top * 0.75) * 0.5
			var bnd := (v0 + v1) * 0.5
			var dl := v1 - v0

			var k3 := k * 3
			_col_xyz[k3] = col.x; _col_xyz[k3 + 1] = col.y; _col_xyz[k3 + 2] = col.z
			_bnd_xyz[k3] = bnd.x; _bnd_xyz[k3 + 1] = bnd.y; _bnd_xyz[k3 + 2] = bnd.z
			_bnd_dl[k3] = dl.x; _bnd_dl[k3 + 1] = dl.y; _bnd_dl[k3 + 2] = dl.z
			_norm_xyz[k3] = n_vec.x; _norm_xyz[k3 + 1] = n_vec.y; _norm_xyz[k3 + 2] = n_vec.z
			_chord_xyz[k3] = c_hat.x; _chord_xyz[k3 + 1] = c_hat.y; _chord_xyz[k3 + 2] = c_hat.z

			_area[k] = area
			_chord_len[k] = c_len
			panel_center[k] = bnd
			panel_normal[k] = n_vec
			panel_chord_dir[k] = c_hat


## Decompose a panel resultant into orthogonal lift, drag and spanwise components.
## relative_air_velocity uses the solver's force convention: viscous drag is parallel to it.
## Returns valid=false when the flow/span basis is degenerate; the original force is never altered.
static func decompose_panel_force(force: Vector3, relative_air_velocity: Vector3, span_direction: Vector3, panel_normal_dir: Vector3) -> Dictionary:
	var speed_sq := relative_air_velocity.length_squared()
	if speed_sq < 1e-10:
		return {"valid": false, "lift": Vector3.ZERO, "drag": Vector3.ZERO, "span": Vector3.ZERO}
	var drag_dir := relative_air_velocity / sqrt(speed_sq)
	var span_perp := span_direction - drag_dir * span_direction.dot(drag_dir)
	if span_perp.length_squared() < 1e-10:
		span_perp = panel_normal_dir - drag_dir * panel_normal_dir.dot(drag_dir)
	if span_perp.length_squared() < 1e-10:
		return {"valid": false, "lift": Vector3.ZERO, "drag": Vector3.ZERO, "span": Vector3.ZERO}
	var span_dir := span_perp.normalized()
	var lift_dir := drag_dir.cross(span_dir).normalized()
	var drag_force := drag_dir * force.dot(drag_dir)
	var lift_force := lift_dir * force.dot(lift_dir)
	var span_force := span_dir * force.dot(span_dir)
	return {"valid": true, "lift": lift_force, "drag": drag_force, "span": span_force}


static func pivot_is_usable(pivot: float, matrix_scale: float) -> bool:
	if pivot != pivot or absf(pivot) > AIC_MAX_ABS_VALUE:
		return false
	return absf(pivot) > maxf(AIC_PIVOT_ABS_TOL, matrix_scale * AIC_PIVOT_REL_TOL)


func _rebuild_aic_and_lu() -> void:
	_lu_valid = false
	aic_failure_reason = ""
	aic_min_pivot = INF
	aic_max_pivot = 0.0
	aic_pivot_ratio = 0.0
	var matrix_scale := 0.0
	var n := n_total
	_v_mat.fill(Vector3.ZERO)
	_lu.fill(0.0)
	# Alleen de punten en randen van zeilen die staan
	var groot := _panel_active[0] != 0
	var fok := _panel_active[n_main] != 0 if n_jib > 0 else false
	var r_van := 0 if groot else _rand_grens
	var r_tot := _rand_a.size() if fok else _rand_grens
	var p_van := 0 if groot else _punt_grens
	var p_tot := _punt_bron.size() if fok else _punt_grens
	var m_van := 0 if groot else n_main
	var m_tot := n if fok else n_main
	var n_punt := _punt_bron.size()
	var n_rand := _rand_a.size()
	_punt.resize(n_punt); _rand_r0.resize(n_rand); _rand_kern.resize(n_rand)
	for q in range(p_van, p_tot):
		var si := _punt_bron[q]
		_punt[q] = Vector3(_seg_ax[si], _seg_ay[si], _seg_az[si])
	for e in range(r_van, r_tot):
		_rand_r0[e] = _punt[_rand_b[e]] - _punt[_rand_a[e]]
		_rand_kern[e] = _seg_cr0[_rand_bron[e]]
	# Per paneel: vector en richting naar elk hoekpunt, en naar zijn spiegelbeeld onder water (s...)
	var arm := PackedVector3Array(); arm.resize(n_punt)
	var naar := PackedVector3Array(); naar.resize(n_punt)
	var s_arm := PackedVector3Array(); s_arm.resize(n_punt)
	var s_naar := PackedVector3Array(); s_naar.resize(n_punt)
	var snelheid := PackedVector3Array(); snelheid.resize(n_rand)
	for k in range(n):
		var row_k := k * n
		if _panel_active[k] == 0:
			_lu[row_k + k] = 1.0
			continue
		var k3 := k * 3
		var p := Vector3(_col_xyz[k3], _col_xyz[k3 + 1], _col_xyz[k3 + 2])
		var normaal := Vector3(_norm_xyz[k3], _norm_xyz[k3 + 1], _norm_xyz[k3 + 2])
		for q in range(p_van, p_tot):
			var d := p - _punt[q]
			arm[q] = d
			naar[q] = d.normalized()
			d.y = p.y + _punt[q].y
			s_arm[q] = d
			s_naar[q] = d.normalized()
		for e in range(r_van, r_tot):
			var ia := _rand_a[e]
			var ib := _rand_b[e]
			var kr := _rand_kern[e]
			var v := Vector3.ZERO
			var c := arm[ia].cross(arm[ib])
			var noemer := c.length_squared() + kr
			if noemer > 1e-10:
				v = c * (INV_4PI * _rand_r0[e].dot(naar[ia] - naar[ib]) / noemer)
			# Katz & Plotkin Ch. 12: Water-surface mirror image plane (y = 0) seals deck/boom endplate!
			c = s_arm[ia].cross(s_arm[ib])
			noemer = c.length_squared() + kr
			if noemer > 1e-10:
				var s_r0 := _rand_r0[e]
				s_r0.y = -s_r0.y
				v -= c * (INV_4PI * s_r0.dot(s_naar[ia] - s_naar[ib]) / noemer)
			snelheid[e] = v

		for m in range(m_van, m_tot):
			var idx := row_k + m
			var r := m * 4
			var v := snelheid[_ring_rand[r]] + snelheid[_ring_rand[r + 1]] - snelheid[_ring_rand[r + 2]] - snelheid[_ring_rand[r + 3]]
			_v_mat[idx] = v
			var aic_value := v.dot(normaal)
			if aic_value != aic_value or absf(aic_value) > AIC_MAX_ABS_VALUE:
				aic_failure_count += 1
				aic_failure_reason = "Niet-eindige AIC-coëfficiënt in rij %d, kolom %d" % [k, m]
				return
			_lu[idx] = aic_value
			matrix_scale = maxf(matrix_scale, absf(aic_value))

	for i in range(n):
		_piv[i] = i
	for k in range(n):
		var max_row := k
		var max_val := absf(_lu[k * n + k])
		for i in range(k + 1, n):
			var v := absf(_lu[i * n + k])
			if v > max_val:
				max_val = v; max_row = i
		var pivot_tol := maxf(AIC_PIVOT_ABS_TOL, matrix_scale * AIC_PIVOT_REL_TOL)
		if max_val != max_val or max_val > AIC_MAX_ABS_VALUE or max_val <= pivot_tol:
			aic_failure_count += 1
			aic_failure_reason = "Singuliere/ongunstige AIC-pivot %d (%.3e; grens %.3e)" % [k, max_val, pivot_tol]
			aic_pivot_ratio = 0.0
			return
		aic_min_pivot = minf(aic_min_pivot, max_val)
		aic_max_pivot = maxf(aic_max_pivot, max_val)
		if max_row != k:
			var tp := _piv[k]; _piv[k] = _piv[max_row]; _piv[max_row] = tp
			var rk := k * n; var rm := max_row * n
			for j in range(n):
				var tmp := _lu[rk + j]; _lu[rk + j] = _lu[rm + j]; _lu[rm + j] = tmp
		var rk := k * n
		var inv_p := 1.0 / _lu[rk + k]
		for i in range(k + 1, n):
			var ri := i * n
			var f := _lu[ri + k] * inv_p
			_lu[ri + k] = f
			if absf(f) < 1e-12:
				continue
			for j in range(k + 1, n):
				_lu[ri + j] -= f * _lu[rk + j]
	aic_pivot_ratio = aic_min_pivot / maxf(aic_max_pivot, AIC_PIVOT_ABS_TOL)
	_lu_valid = true


func _solve_lu() -> bool:
	var n := n_total
	for i in range(n):
		var sum := _rhs[_piv[i]]
		var ri := i * n
		for j in range(i):
			sum -= _lu[ri + j] * _gamma[j]
		_gamma[i] = sum
	for i in range(n - 1, -1, -1):
		var sum := _gamma[i]
		var ri := i * n
		for j in range(i + 1, n):
			sum -= _lu[ri + j] * _gamma[j]
		var diag := _lu[ri + i]
		if not pivot_is_usable(absf(diag), aic_max_pivot):
			_lu_valid = false
			aic_failure_count += 1
			aic_failure_reason = "Ongeldige diagonaal tijdens terugsubstitutie (rij %d)" % i
			return false
		_gamma[i] = sum / diag
		if _gamma[i] != _gamma[i] or absf(_gamma[i]) > AIC_MAX_ABS_VALUE:
			_lu_valid = false
			aic_failure_count += 1
			aic_failure_reason = "Niet-eindige circulatie in paneel %d" % i
			return false
	return true


## Exact 3D Biot-Savart total velocity at ANY point in boat-local space (used for 3D slot streamlines & windvane upwash!).
func eval_velocity_at(pt: Vector3, v_free: Vector3) -> Vector3:
	if not _lu_valid:
		return v_free
	# Sterkte per rand: de ringen aan weerskanten draaien er tegen elkaar in
	var sterkte := PackedFloat32Array()
	sterkte.resize(_rand_a.size())
	for m in range(n_total):
		if _panel_active[m] == 0:
			continue
		var gm := _gamma_eff[m]
		var r := m * 4
		sterkte[_ring_rand[r]] += gm
		sterkte[_ring_rand[r + 1]] += gm
		sterkte[_ring_rand[r + 2]] -= gm
		sterkte[_ring_rand[r + 3]] -= gm
	var v := v_free
	for e in sterkte.size():
		var gm := sterkte[e]
		if absf(gm) < 1e-6:
			continue
		var r1 := pt - _punt[_rand_a[e]]
		var r2 := pt - _punt[_rand_b[e]]
		var c := r1.cross(r2)
		var noemer := c.length_squared() + _rand_kern[e] * 1.6
		if noemer < 1e-10:
			continue
		v += c * (gm * INV_4PI * _rand_r0[e].dot(r1.normalized() - r2.normalized()) / noemer)
	return v


## Solve coupled 3D VLM with Kirchhoff–Leishman–Beddoes trailing-edge separation, Goman–Khrabrov
## state-space stall lag, Wagner indicial circulation lag, Wilkinson mast bubble, and Viola LE suction.
func solve(
	main_nodes: PackedVector3Array,
	jib_nodes: PackedVector3Array,
	wind_fn: Callable,
	cg_local: Vector3,
	mast_x: float,
	lee_side_main: float,
	lee_side_jib: float,
	jib_active: bool,
	jib_mode: String,
	rebuild_aic: bool = true,
	main_node_vel: PackedVector3Array = PackedVector3Array(),
	jib_node_vel: PackedVector3Array = PackedVector3Array(),
	dt_vlm: float = 0.0333,
	main_active: bool = true
) -> void:
	var n := n_total
	var use_jib := jib_active and jib_mode != "los"
	var need_lu := rebuild_aic or not _lu_valid or (_panel_active[0] != 0) != main_active or (_panel_active[n_main] != 0) != use_jib
	if need_lu:
		_build_sail_panels(main_nodes, n_main_u, n_main_v, 0, 0, wind_fn, main_active)
		_build_sail_panels(jib_nodes, n_jib_u, n_jib_v, n_main, n_main_v, wind_fn, jib_active and jib_mode != "los")
		_rebuild_aic_and_lu()
		if not _lu_valid:
			return

	var has_m_vel := main_node_vel.size() == (n_main_u + 1) * (n_main_v + 1)
	var has_j_vel := jib_node_vel.size() == (n_jib_u + 1) * (n_jib_v + 1)

	# Wilkinson (1984): Jib slot downwash shrinks the round 95 mm wooden mast separation bubble!
	var slot_active := jib_active and jib_mode == "normal"
	mast_bubble_deficit = lerpf(0.11, 0.03, clampf(slot_downwash_main_deg / 3.2, 0.0, 1.0)) if slot_active else 0.11

	# Wind shadow of a separated mainsail (the potential-flow VLM cannot see a separated wake).
	# Behind a sail with separated flow (a run, the main square to the wind) the air is slowed: the
	# near wake of a flat plate normal to the flow keeps ~0.4 U (Hoerner, Fluid-Dynamic Drag 3-14), so
	# the deficit is ~0.6 U, spreading ~0.15 x distance. A jib in that wake gets little wind; held out
	# on the other side ("fok over", goosewinged) it is out of the shadow. Attached flow (close-hauled)
	# has no such wake: the slot effect is already in the coupled VLM, so the deficit scales with the
	# separated share of the main from the last step.
	var main_sep := 0.0
	for s in n_main_v:
		main_sep += 1.0 - clampf(strip_f_sep[s], 0.0, 1.0)
	main_sep /= maxf(float(n_main_v), 1.0)
	var shadow_on := main_sep > 0.05 and jib_active and n_main > 0
	var w_m := Vector3.ZERO
	var cell_m := 0.0
	if shadow_on:
		var c_m := Vector3.ZERO
		for km in range(n_main):
			c_m += Vector3(_col_xyz[km * 3], _col_xyz[km * 3 + 1], _col_xyz[km * 3 + 2])
		c_m /= float(n_main)
		var wv: Vector3 = wind_fn.call(c_m)
		w_m = wv.normalized() if wv.length() > 0.3 else Vector3.ZERO
		cell_m = sqrt(8.15 / float(n_main))   # main panel size (m)
		shadow_on = w_m != Vector3.ZERO

	# Pass 1: Evaluate true 3D apparent wind MINUS live FSI cloth velocity & mast bubble wake
	var v_inf := PackedVector3Array()
	v_inf.resize(n)
	for k in range(n):
		var k3 := k * 3
		var vi: Vector3 = wind_fn.call(Vector3(_col_xyz[k3], _col_xyz[k3 + 1], _col_xyz[k3 + 2]))
		var is_main := (_panel_sail[k] == 0)
		var pi := _panel_i[k]; var pj := _panel_j[k]
		if is_main and has_m_vel:
			var st := n_main_u + 1
			var vp := (main_node_vel[pj * st + pi] + main_node_vel[pj * st + pi + 1] + main_node_vel[(pj + 1) * st + pi] + main_node_vel[(pj + 1) * st + pi + 1]) * 0.25
			vi -= vp * 0.60
		elif (not is_main) and has_j_vel:
			var st := n_jib_u + 1
			var vp := (jib_node_vel[pj * st + pi] + jib_node_vel[pj * st + pi + 1] + jib_node_vel[(pj + 1) * st + pi] + jib_node_vel[(pj + 1) * st + pi + 1]) * 0.25
			vi -= vp * 0.60
		if is_main and pi == 0:
			vi *= (1.0 - mast_bubble_deficit)
		if shadow_on and not is_main:
			var p_k := Vector3(_col_xyz[k3], _col_xyz[k3 + 1], _col_xyz[k3 + 2])
			var s_max := 0.0
			for km in range(n_main):
				var d := p_k - Vector3(_col_xyz[km * 3], _col_xyz[km * 3 + 1], _col_xyz[km * 3 + 2])
				var along := d.dot(w_m)
				if along <= 0.05 or along > 8.0:
					continue
				var lat := (d - w_m * along).length()
				var hw := cell_m * 0.5 + 0.15 * along
				s_max = maxf(s_max, exp(-(lat * lat) / (hw * hw)))
			vi *= 1.0 - 0.6 * main_sep * s_max
		v_inf[k] = vi
		if _panel_active[k] == 0:
			_rhs[k] = 0.0
		else:
			_rhs[k] = -(vi.x * _norm_xyz[k3] + vi.y * _norm_xyz[k3 + 1] + vi.z * _norm_xyz[k3 + 2])

	if not _solve_lu():
		return

	# Unsteady Wagner indicial circulation lag (Katz & Plotkin): Γ_eff relaxes over convective time τ_w = 0.26 * c / U
	if not _wagner_init:
		for k in range(n):
			_gamma_eff[k] = _gamma[k]
		_wagner_init = true
	else:
		for k in range(n):
			if _panel_active[k] == 0:
				_gamma_eff[k] = 0.0
				continue
			var s_idx := _panel_j[k] if (_panel_sail[k] == 0) else (n_main_v + _panel_j[k])
			var spd_k := maxf(v_inf[k].length(), 0.8)
			var tau_w := 0.24 * _strip_chord_len[s_idx] / spd_k
			var alpha_w := minf(1.0, dt_vlm / maxf(tau_w, 0.025))
			_gamma_eff[k] += (_gamma[k] - _gamma_eff[k]) * alpha_w

	var circulation := _gamma_eff.duplicate()
	for s in n_strips:
		var is_m := s < n_main_v
		# Limit opposing circulation spikes on folded cloth. Integrate |dGamma|
		# over the chord so refinement alone does not raise the load budget.
		var count := n_main_u if is_m else n_jib_u
		var start := s * count if is_m else n_main + (s - n_main_v) * count
		var variation := 0.0
		var last := 0.0
		for i in count:
			var g := _gamma_eff[start + i]
			variation += absf(g - last)
			last = g
		var spd_st := v_inf[start].length()
		# Empirical envelope on the sum of absolute section loads. At
		# greater incidence allow more circulation before separation.
		var cross_flow := absf(v_inf[start].dot(_strip_norm[s])) / maxf(spd_st, 0.1)
		var budget := lerpf(1.12, 2.0, EnvState.smooth_step(0.10, 0.38, cross_flow))
		var limit := 0.5 * budget * spd_st * _strip_chord_len[s]
		var recovery := minf(1.0, limit / maxf(variation, 1e-5))
		for i in count:
			circulation[start + i] *= recovery

	# Circulation the OTHER sail feels. A stalled sail keeps only part of the bound circulation of the attached
	# solution: Kirchhoff, CN / CN_attached = ((1 + sqrt(f)) / 2)^2 (Leishman 2006, eq. 8.66), a quarter when the
	# flow has fully let go. Counted from the stall point (f = 0.7, see f_st below): up to there the circulation
	# still grows with the angle. A jib that draws normally keeps its full slot effect on the main: the polar
	# speeds are tuned with it. A backed jib has no slot. The sail's own load already
	# used this factor, the induced speed on the other sail did not: a stalled main (broad reach) blew 35-50%
	# extra dynamic pressure into a backed jib and lost its own, and the jib held the bow off the wind.
	var gamma_far := circulation.duplicate()
	for s in n_strips:
		var is_m := s < n_main_v
		var count := n_main_u if is_m else n_jib_u
		var start := s * count if is_m else n_main + (s - n_main_v) * count
		if not is_m and slot_active:
			continue
		var bound := pow(0.5 * (1.0 + sqrt(clampf(strip_f_sep[s] / 0.7, 0.0, 1.0))), 2.0)
		for i in count:
			gamma_far[start + i] *= bound

	# Pass 2: Compute cross-sail Biot-Savart induced velocities & update Kirchhoff–Goman–Khrabrov strip separation f_sep(j)!
	var v_cross_arr := PackedVector3Array(); v_cross_arr.resize(n)
	var v_self_arr := PackedVector3Array(); v_self_arr.resize(n)
	var strip_v_sum := PackedVector3Array(); strip_v_sum.resize(n_strips)
	var strip_dn_sum := PackedFloat32Array(); strip_dn_sum.resize(n_strips)
	var strip_load := PackedFloat32Array(); strip_load.resize(n_strips)
	var strip_cnt := PackedInt32Array(); strip_cnt.resize(n_strips)

	for k in range(n):
		if _panel_active[k] == 0:
			v_cross_arr[k] = Vector3.ZERO; v_self_arr[k] = Vector3.ZERO
			continue
		var vc := Vector3.ZERO      # van het andere zeil
		var vw := Vector3.ZERO      # van de andere panelen van dit zeil
		var row_k := k * n
		var k_sail := _panel_sail[k]
		for m in range(n):
			var gm := circulation[m]
			if absf(gm) < 1e-7:
				continue
			if _panel_sail[m] != k_sail:
				vc += _v_mat[row_k + m] * gamma_far[m]
			elif m != k:
				vw += _v_mat[row_k + m] * gm
		v_cross_arr[k] = vc
		v_self_arr[k] = vw

		var is_main := (k_sail == 0)
		var pi := _panel_i[k]; var pj := _panel_j[k]
		if pi <= 1:
			var s_idx := pj if is_main else (n_main_v + pj)
			var v_eff_k := v_inf[k] + vc
			strip_v_sum[s_idx] += v_eff_k
			strip_cnt[s_idx] += 1
			if is_main:
				var lee_s := lee_side_main
				var k3 := k * 3
				var n_v := Vector3(_norm_xyz[k3], _norm_xyz[k3 + 1], _norm_xyz[k3 + 2])
				var c_v := Vector3(_chord_xyz[k3], _chord_xyz[k3 + 1], _chord_xyz[k3 + 2])
				var vn_c := vc.dot(n_v) * lee_s
				var vc_b := maxf(0.2, absf(v_inf[k].dot(c_v)))
				strip_dn_sum[s_idx] += rad_to_deg(atan2(-vn_c, vc_b))

	# Update Kirchhoff–Leishman–Beddoes trailing-edge separation point f_sep(s) per horizontal strip!
	for s in range(n_strips):
		var is_m := s < n_main_v
		if strip_cnt[s] == 0:
			strip_f_sep[s] = 1.0; strip_alpha_deg[s] = 0.0
			continue
		var v_st := strip_v_sum[s] / float(strip_cnt[s])
		var spd_st := maxf(v_st.length(), 0.4)
		var c_hat_s := _strip_chord_hat[s]
		var n_hat_s := _strip_norm[s]
		var lee_s := lee_side_main if is_m else lee_side_jib
		var vn_s := v_st.dot(n_hat_s)
		var vc_s := v_st.dot(c_hat_s)
		# True strip chordwise angle of attack (measures the whole cambered airfoil, NOT aft panel tangent!)
		var a_chord_deg := rad_to_deg(absf(atan2(vn_s, maxf(0.05, absf(vc_s)))))
		strip_alpha_deg[s] = a_chord_deg
		# A flexible sail cannot hold its designed camber against reversed
		# pressure. Use signed incidence including slot flow and a camber
		# allowance. A deliberately backed jib remains supported.
		# The allowance is the cloth's OWN camber, with its direction: a filled sail (belly to lee) keeps
		# its shape a little past zero incidence, but a luffing sail whose cloth has blown flat or inside
		# out (belly to windward) first has to be pushed back through: it only refills at a higher
		# incidence than where it collapsed. That hysteresis comes from the cloth shape itself (SailCloth
		# integrates it with its own mass), so it lags and remembers like real cloth.
		var incidence := atan2(vn_s * lee_s, maxf(0.05, absf(vc_s)))
		var camber_lee := clampf(_strip_camber_n[s] * lee_s, -0.12, 0.12)
		var fill := EnvState.smooth_step(-0.20, 0.04, incidence + camber_lee)
		strip_camber_lee[s] = camber_lee
		strip_fill[s] = fill
		strip_load[s] = (1.0 if (not is_m and jib_mode == "bak") else fill)
		# Stall onset: ~23 deg on clean cambered sail; Gentry/Wilkinson slot downwash delays main stall by up to +6 deg!
		var a_stall := 23.0 + (_strip_camber[s] - 0.08) * 28.0
		if is_m and slot_active:
			var dn_s := strip_dn_sum[s] / float(strip_cnt[s])
			a_stall += clampf(dn_s * 0.85, 0.0, 6.5)
		# Static separation point, Leishman-Beddoes form (Leishman 2006, eq. 8.67): the flow stays
		# attached (f near 1) until close to stall, f = 0.7 at the stall angle alpha_1, then drops
		# fast: f = 1 - 0.3 exp((a - a1)/S1) below, 0.04 + 0.66 exp((a1 - a)/S2) above;
		# S1 = 3.0 deg, S2 = 2.3 deg. (Was a logistic of width 5.5 deg: already 26% separated
		# at 17 deg, which robbed the main of a third of its lift.)
		# Stromingszeil of drukzeil: once the flow has separated (f below 0.7, the value at stall),
		# it does not come back at the same angle. Dynamic-stall measurements show reattachment only
		# well below the static stall angle and more slowly than separation (McCroskey 1981; Sheng,
		# Galbraith & Coton 2008: reattachment angle a few degrees under static stall). A stalled sail
		# ("drukzeil") must be eased below about a_stall - 4 deg, or the boat must pick up speed
		# so the apparent wind comes forward, and then the flow needs ~2x the convective time to
		# attach again. Sheeting in smoothly keeps it a "stromingszeil".
		var gestald := strip_f_sep[s] < 0.7
		var a_crit := a_stall - (REATTACH_DEG if gestald else 0.0)
		var f_st := 1.0 - 0.3 * exp(minf(0.0, a_chord_deg - a_crit) / 3.0) if a_chord_deg <= a_crit else 0.04 + 0.66 * exp((a_crit - a_chord_deg) / 2.3)
		# Wind from leech to luff (by the lee, a late gybe): the lattice sheds its wake from the leech, so
		# its attached solution does not hold there; v x Gamma even pushed the sail TOWARDS the wind and
		# kept the boom on the windward side. The sharp leech is then the leading edge and the flow
		# separates: only the flat-plate force is left, and that one always pushes away from the wind.
		f_st *= 1.0 - EnvState.smooth_step(0.0, 0.20, -vc_s / spd_st)
		# Goman-Khrabrov state-space convective dynamic stall lag: τ_sep = 1.6 * c / U;
		# reattachment (f rising) takes about twice as long.
		var tau_sep := 1.6 * _strip_chord_len[s] / spd_st * (REATTACH_TRAAG if f_st > strip_f_sep[s] else 1.0)
		strip_f_sep[s] = clampf(strip_f_sep[s] + (f_st - strip_f_sep[s]) * minf(1.0, dt_vlm / maxf(tau_sep, 0.04)), 0.0, 1.0)

	# Pass 3: Per-panel Kutta-Joukowski + Kirchhoff Lift + Viola LE Suction + Arredondo-Galeana LEV
	total_force = Vector3.ZERO; total_torque = Vector3.ZERO
	total_lift_force = Vector3.ZERO; total_drag_force = Vector3.ZERO; total_span_force = Vector3.ZERO
	main_force = Vector3.ZERO; jib_force = Vector3.ZERO
	main_torque = Vector3.ZERO; jib_torque = Vector3.ZERO
	main_boom_torque_y = 0.0; main_gaff_torque_y = 0.0
	for i in range(n_main_u):
		main_chord_dp[i] = 0.0; main_chord_luff[i] = 0.0
	for j in range(n_main_v):
		main_span_dp[j] = 0.0; slot_downwash_span[j] = 0.0
	for i in range(n_jib_u):
		jib_chord_dp[i] = 0.0

	var sum_front_luff := 0.0; var cnt_front := 0
	var sum_back_luff := 0.0; var cnt_back := 0
	var sum_front_dp := 0.0; var sum_back_dp := 0.0
	var sum_front_bw := 0.0; var cnt_wrong_side := 0
	var sum_m_stall := 0.0; var sum_m_fsep := 0.0; var sum_m_aoa := 0.0; var sum_m_area := 0.0
	var sum_j_stall := 0.0; var sum_j_fsep := 0.0; var sum_j_aoa := 0.0; var sum_j_luff := 0.0; var sum_j_area := 0.0
	var sum_jib_upwash := 0.0; var cnt_jib_up := 0
	var sum_main_downwash := 0.0; var cnt_main_dn := 0
	var ce_weight := 0.0; var ce_accum := Vector3.ZERO

	var cloth_area_main := 0.0; var cloth_area_jib := 0.0
	for k in range(n):
		if _panel_sail[k] == 0: cloth_area_main += _area[k]
		else: cloth_area_jib += _area[k]
	area_scale_main = spec_area_main / cloth_area_main if (spec_area_main > 0.0 and cloth_area_main > 0.1) else 1.0
	area_scale_jib = spec_area_jib / cloth_area_jib if (spec_area_jib > 0.0 and cloth_area_jib > 0.1) else 1.0

	for k in range(n):
		var k3 := k * 3
		var is_main := (_panel_sail[k] == 0)
		var i_idx := _panel_i[k]; var j_idx := _panel_j[k]
		var nu_s := n_main_u if is_main else n_jib_u
		var s_idx := j_idx if is_main else (n_main_v + j_idx)
		var area := _area[k] * (area_scale_main if is_main else area_scale_jib)
		var b_pt := Vector3(_bnd_xyz[k3], _bnd_xyz[k3 + 1], _bnd_xyz[k3 + 2])
		panel_point[k] = b_pt
		var n_vec := Vector3(_norm_xyz[k3], _norm_xyz[k3 + 1], _norm_xyz[k3 + 2])
		var c_hat := Vector3(_chord_xyz[k3], _chord_xyz[k3 + 1], _chord_xyz[k3 + 2])
		var dl := Vector3(_bnd_dl[k3], _bnd_dl[k3 + 1], _bnd_dl[k3 + 2])
		var lee_s := lee_side_main if is_main else lee_side_jib
		var v_base := v_inf[k]

		if _panel_active[k] == 0:
			var spd0 := v_base.length()
			var f_drag := Vector3.ZERO if is_main else v_base * (0.5 * RHO_A * spd0 * 0.055 * area)
			panel_dp_n[k] = 0.0; panel_dp_lee[k] = 0.0
			panel_luff[k] = 1.0; panel_backwind[k] = 0.0; panel_stall[k] = 0.0; panel_alpha_deg[k] = 0.0
			panel_wrong_side[k] = 0; panel_v_eff[k] = v_base
			panel_tt_windward[k] = 1.0; panel_tt_leeward[k] = 1.0
			panel_force[k] = f_drag
			var inactive_parts := decompose_panel_force(f_drag, v_base, dl, n_vec)
			panel_decomposition_valid[k] = 1 if inactive_parts.valid else 0
			panel_lift_force[k] = inactive_parts.lift; panel_drag_force[k] = inactive_parts.drag; panel_span_force[k] = inactive_parts.span
			if inactive_parts.valid:
				total_lift_force += inactive_parts.lift; total_drag_force += inactive_parts.drag; total_span_force += inactive_parts.span
			jib_force += f_drag
			var r_cg0 := b_pt - cg_local
			jib_torque += r_cg0.cross(f_drag)
			total_force += f_drag; total_torque += r_cg0.cross(f_drag)
			if not is_main:
				sum_j_luff += area; sum_j_area += area
			continue

		var v_cross := v_cross_arr[k]
		# When the sails pass through each other (boom over the centreline in a gybe) a panel can sit
		# inside the other sail's vortex lattice and Biot-Savart gives 50-170 m/s. Real potential flow
		# round a sail never exceeds ~2x the free stream (Cp_min ~ -3), so cap the cross-sail induced
		# speed there; this only acts on the singular geometry, normal slot flow stays far below it.
		var vb_spd := v_base.length()
		if v_cross.length() > 2.0 * vb_spd:
			v_cross = v_cross.normalized() * (2.0 * vb_spd)
		var v_eff := v_base + v_cross
		var v_eff_spd := v_eff.length()
		var q_dyn := 0.5 * RHO_A * v_eff_spd * v_eff_spd
		panel_v_eff[k] = v_eff

		# Measure Arvel Gentry slot upwash on jib & downwash on mainsail luff (per vertical strip!)
		var vn_cross := v_cross.dot(n_vec) * lee_s
		var vc_base := maxf(0.2, absf(v_base.dot(c_hat)))
		if not is_main and i_idx <= 1:
			sum_jib_upwash += rad_to_deg(atan2(vn_cross, vc_base))
			cnt_jib_up += 1
		elif is_main and i_idx <= 1:
			var dn_deg := rad_to_deg(atan2(-vn_cross, vc_base))
			sum_main_downwash += dn_deg
			cnt_main_dn += 1
			slot_downwash_span[j_idx] += dn_deg * 0.5

		# Bound circulation jump ΔΓ (using Wagner-lagged _gamma_eff, unclamped at leading-edge suction peak!)
		var d_gamma := circulation[k] if i_idx == 0 else (circulation[k] - circulation[k - 1])
		var max_dg := maxf(1.5, minf(v_eff_spd, 3.0 * vb_spd) * _chord_len[k] * 3.2)
		d_gamma = clampf(d_gamma, -max_dg, max_dg)
		var fill := strip_load[s_idx]
		var f_kj := v_eff.cross(dl * d_gamma) * RHO_A * fill
		var dp_pot_n := f_kj.dot(n_vec) / area

		var alpha_strip := strip_alpha_deg[s_idx]
		var alpha_strip_rad := deg_to_rad(alpha_strip)

		# Kirchhoff–Leishman–Beddoes progressive trailing-edge separation:
		# Panel at chord coordinate u_mid separates ONLY when separation point f_sep moves ahead of u_mid!
		var f_sep := strip_f_sep[s_idx]
		var eta_kirchhoff := pow(0.5 * (1.0 + sqrt(f_sep)), 2.0)
		var u_mid := (float(i_idx) + 0.5) / float(nu_s)
		var w_sep_raw := EnvState.smooth_step(f_sep - 0.14, f_sep + 0.14, u_mid)
		var w_sep := clampf(w_sep_raw * (1.0 - f_sep * 0.85), 0.0, 1.0)
		if f_sep < 0.25:
			w_sep = maxf(w_sep, 1.0 - f_sep * 4.0)

		# Arredondo-Galeana & Viola (2018): High-camber downwind Leading-Edge Vortex (LEV) enhances separated Cn!
		# CRITICAL: Separated flat-plate wake force acts along STRIP CHORD NORMAL (n_strip), NOT curved panel normal,
		# so a deeply stalled sail cannot generate fake forward thrust from its curved front panels!
		var n_strip := _strip_norm[s_idx]
		if n_strip.dot(n_vec) < 0.0:
			n_strip = -n_strip
		var cn_lev := 1.08 * (1.0 + 0.85 * _strip_camber[s_idx])
		var vn_strip := v_eff.dot(n_strip)
		var dp_sep_n := q_dyn * cn_lev * sin(alpha_strip_rad) * (1.0 if vn_strip >= 0.0 else -1.0)
		var dp_att_n := dp_pot_n * eta_kirchhoff
		var dp_n := (1.0 - w_sep) * dp_att_n + w_sep * dp_sep_n * n_strip.dot(n_vec)
		var dp_lee := dp_n * lee_s

		# Fossati 5.7: use the coupled pressure solution. Local flow from the
		# other panels diagnoses reverse inflow but must not flip pressure again.
		var vn_lee := (v_eff + v_self_arr[k]).dot(n_vec) * lee_s
		var backed := jib_mode == "bak" and not is_main
		var is_wrong := vn_lee < -0.02 and not backed
		panel_wrong_side[k] = 1 if is_wrong else 0
		if is_main and is_wrong:
			cnt_wrong_side += 1
		# Slack cloth near zero pressure; a filled, backed sail is loaded.
		var cp := dp_lee / maxf(q_dyn, 0.5)
		var bw := EnvState.smooth_step(0.0, 0.40, -cp)
		var luff := 1.0 - EnvState.smooth_step(0.0, 0.18, absf(cp))
		if not backed:
			var reversed_flow := EnvState.smooth_step(0.0, 0.08, -vn_lee / maxf(v_eff_spd, 0.5))
			luff = maxf(luff, bw * reversed_flow * (1.0 - w_sep))

		# Dual-side telltales ("wolletjes"): windward lifts on luff/backwind, leeward shakes on trailing-edge separation!
		panel_tt_windward[k] = clampf(maxf(luff, bw), 0.0, 1.0)
		panel_tt_leeward[k] = clampf(w_sep, 0.0, 1.0)

		# Viscous skin friction + Wilkinson (1984) round wooden mast drag + separated wake base drag
		# Empirical two-sided profile drag for filled cloth. Blend toward
		# Cd 0.10 for slack cloth, as in SailCloth. Stall drag is separate.
		var cd_visc := ((0.088 + 0.30 * mast_bubble_deficit) if (is_main and i_idx == 0) else 0.025) + 0.075 * luff + 0.10 * w_sep
		var v_hat := (v_eff / v_eff_spd) if v_eff_spd > 1e-4 else Vector3.ZERO
		var f_visc := v_hat * (q_dyn * area * cd_visc)

		# Attached Kutta-Joukowski force (ALREADY contains theoretical leading-edge suction perpendicular to v_tot!).
		# Viola & Flay (2011): Real viscous sail recovers ~78% (jib) / ~68% (blunt round mast) of inviscid LE suction.
		var f_kj_n := n_vec * f_kj.dot(n_vec)
		var f_kj_t := f_kj - f_kj_n
		var suc_eff := (0.72 if is_main else 0.80) * (1.0 - 0.5 * mast_bubble_deficit if (is_main and i_idx == 0) else 1.0)
		var f_kj_visc := f_kj_n + f_kj_t * suc_eff

		# Clean Kirchhoff blend (full 1 - w_sep -> zero attached suction leak when completely stalled!)
		var cloth_eff := 1.0 - 0.65 * luff * (1.0 - w_sep)
		var f_att := f_kj_visc * cloth_eff * eta_kirchhoff
		# Exact Prandtl 3D trailing-vortex induced drag from STRIP circulation CL(j) = 2*|Γ_te(j)| / (U * c_strip)!
		# (Avoids Jensen's inequality blowup from squaring leading-edge Cp peaks!)
		var te_k := (j_idx * n_main_u + (n_main_u - 1)) if is_main else (n_main + j_idx * n_jib_u + (n_jib_u - 1))
		var cl_strip := clampf(2.0 * fill * absf(circulation[te_k]) / maxf(v_eff_spd * _strip_chord_len[s_idx], 0.25), 0.0, 2.0) * eta_kirchhoff
		var ar_eff := 3.6 if is_main else 4.4  # Includes Katz & Plotkin water-surface mirror endplate!
		var cd_ind := (cl_strip * cl_strip) / (PI * ar_eff * 0.85)
		var f_ind := v_hat * (q_dyn * area * cd_ind * (1.0 - w_sep))
		var f_sep_vec := n_strip * (dp_sep_n * area)
		var pressure_force := f_att * (1.0 - w_sep) + f_sep_vec * w_sep
		dp_n = pressure_force.dot(n_vec) / area
		dp_lee = dp_n * lee_s
		var f_panel := pressure_force + f_ind + f_visc

		var force_parts := decompose_panel_force(f_panel, v_eff, dl, n_vec)
		panel_decomposition_valid[k] = 1 if force_parts.valid else 0
		panel_lift_force[k] = force_parts.lift; panel_drag_force[k] = force_parts.drag; panel_span_force[k] = force_parts.span
		if force_parts.valid:
			total_lift_force += force_parts.lift; total_drag_force += force_parts.drag; total_span_force += force_parts.span

		panel_dp_n[k] = dp_n; panel_dp_lee[k] = dp_lee
		panel_luff[k] = luff; panel_backwind[k] = bw; panel_stall[k] = w_sep; panel_alpha_deg[k] = alpha_strip
		panel_force[k] = f_panel

		var r_cg := b_pt - cg_local
		var t_panel := r_cg.cross(f_panel)
		total_force += f_panel; total_torque += t_panel
		var f_mag := f_panel.length()
		ce_weight += f_mag; ce_accum += b_pt * f_mag

		if is_main:
			main_force += f_panel; main_torque += t_panel
			var ty_m := b_pt.z * f_panel.x - (b_pt.x - mast_x) * f_panel.z
			main_boom_torque_y += ty_m
			if j_idx >= n_main_v - 2:
				main_gaff_torque_y += ty_m
			main_chord_dp[i_idx] += dp_lee / float(n_main_v)
			main_chord_luff[i_idx] += luff / float(n_main_v)
			main_span_dp[j_idx] += dp_lee / float(n_main_u)
			sum_m_stall += w_sep * area; sum_m_fsep += f_sep * area; sum_m_aoa += alpha_strip * area; sum_m_area += area
			if i_idx == 0:
				sum_front_luff += luff; sum_front_dp += dp_lee; sum_front_bw += bw; cnt_front += 1
			elif i_idx >= n_main_u - 2:
				sum_back_luff += luff; sum_back_dp += dp_lee; cnt_back += 1
		else:
			jib_force += f_panel; jib_torque += t_panel
			jib_chord_dp[i_idx] += dp_lee / float(n_jib_v)
			sum_j_stall += w_sep * area; sum_j_fsep += f_sep * area; sum_j_aoa += alpha_strip * area; sum_j_luff += luff * area; sum_j_area += area

	main_luff_front = sum_front_luff / float(maxi(1, cnt_front))
	main_luff_back = sum_back_luff / float(maxi(1, cnt_back))
	main_dp_front = sum_front_dp / float(maxi(1, cnt_front))
	main_dp_back = sum_back_dp / float(maxi(1, cnt_back))
	main_backwind_front = sum_front_bw / float(maxi(1, cnt_front))
	main_wrong_side_frac = float(cnt_wrong_side) / float(maxi(1, n_main))
	main_stall_avg = sum_m_stall / maxf(sum_m_area, 1e-5)
	main_f_sep_avg = sum_m_fsep / maxf(sum_m_area, 1e-5)
	main_aoa_avg = sum_m_aoa / maxf(sum_m_area, 1e-5)
	jib_stall_avg = sum_j_stall / maxf(sum_j_area, 1e-5)
	jib_f_sep_avg = sum_j_fsep / maxf(sum_j_area, 1e-5)
	jib_aoa_avg = sum_j_aoa / maxf(sum_j_area, 1e-5)
	jib_luff_avg = sum_j_luff / maxf(sum_j_area, 1e-5)
	slot_upwash_jib_deg = sum_jib_upwash / float(maxi(1, cnt_jib_up))
	slot_downwash_main_deg = sum_main_downwash / float(maxi(1, cnt_main_dn))
	if ce_weight > 1.0:
		ce_local = ce_accum / ce_weight
