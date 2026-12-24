class_name SailCloth
extends RefCounted
## Deformable 3D Fluid-Structure Interaction (FSI) mass-spring cloth sail mesh for Mainsail & Jib.
## Driven by per-panel VLM aerodynamic pressures Δp(i, j):
##  - Structural tensile springs (no compression resistance -> authentic buckling/billowing)
##  - Shear & batten/broadseaming airfoil curvature constraints
##  - True two-way FSI: exports live cloth node velocities (node_vel) back into SailVLM!
##  - Real rotational boom & gaff dynamics (I * α = τ_VLM - c * ω) stopped physically by the
##    grootschoot rope constraint -> computes real main_sheet_tension_N & dynamic gust gaff twist!
##  - Physical jib clew sheet rope to movable gunwale fairlead car (fok-leioog fore/aft),
##    supporting normal / bak / los and computing real jib_sheet_tension_N!
##  - Emergent local luffing & backwinding: front panels (i=0) flap/indent inward when Δp <= 0
##    while battened aft panels simultaneously remain taut and bellied!

var nu: int
var nv: int
var is_jib: bool = false
var n_nodes: int = 0

var pos: PackedVector3Array = PackedVector3Array()
var prev_pos: PackedVector3Array = PackedVector3Array()
var node_vel: PackedVector3Array = PackedVector3Array()
var pinned: PackedByteArray = PackedByteArray()
var rest_u: PackedFloat32Array = PackedFloat32Array()   # Horizontal rest lengths (tension-only)
var rest_v: PackedFloat32Array = PackedFloat32Array()   # Vertical rest lengths
var rest_d1: PackedFloat32Array = PackedFloat32Array()  # Diagonal shear rest lengths
var rest_d2: PackedFloat32Array = PackedFloat32Array()
var _rand_a: PackedInt32Array = PackedInt32Array()
var _rand_b: PackedInt32Array = PackedInt32Array()
var _rand_bron: PackedInt32Array = PackedInt32Array()   # plek in rest_u, rest_v, rest_d1 of rest_d2
var _rand_soort: PackedByteArray = PackedByteArray()    # 0 = rest_u, 1 = rest_v, 2 = rest_d1, 3 = rest_d2
var _rand_vast: PackedByteArray = PackedByteArray()     # 0 = beide einden vrij, 1 = a zit vast, 2 = b zit vast

# Reference planar sail shape for rest lengths & trim modulation
var _base_u_len: PackedFloat32Array = PackedFloat32Array()
var _base_v_len: PackedFloat32Array = PackedFloat32Array()
var _base_d1_len: PackedFloat32Array = PackedFloat32Array()
var _base_d2_len: PackedFloat32Array = PackedFloat32Array()

# Mainsail rig anchors (boat-local coords)
var mast_x: float = 0.895
var boom_y: float = 0.95
var boom_len: float = 2.88
var throat_y: float = 3.65
var gaff_len: float = 2.84
var gaff_base_angle: float = deg_to_rad(54.0)
# Where the cloth sits relative to the spars (data/vlet_physics.json "tuig"): luff this far aft of the
# mast centre (room for the lacing line), foot this far above the boom axis, head below the gaff axis.
var luff_off: float = 0.10
var foot_dy: float = 0.04
var head_dy: float = 0.045
## Per tuig (config "tuig"): los onderlijk (alleen hals en schoothoorn vast), kromme gaffel [[deel, uitwijking m], ...],
## traagheid van giek en gaffel (kg m2) en de arm van de grootschoot (m).
var losse_broek := false
var kop_kromming: Array = []
var giek_traagheid := 24.0
var gaffel_traagheid := 8.0
var schoot_arm := 1.30

## Rolrif: zoveel meter doek zit er om de giek (gemeten langs het voorlijk). De gaffel zakt evenveel, en het doek dat
## overblijft is het echte zeil zonder die onderste strook: korter voorlijk en achterlijk, iets korter onderlijk.
var rif_m := 0.0

# Jib rig anchors (boat-local coords)
var jib_tack: Vector3 = Vector3(2.815, 0.774, 0.0)
var jib_head: Vector3 = Vector3(0.99, 5.02, 0.0)
var jib_clew_ref: Vector3 = Vector3(1.22, 0.96, 0.0)

# Live physical boom, gaff & sheet dynamics
var boom_angle: float = 0.25         # rad (+ = starboard)
var boom_vel: float = 0.0            # rad/s
var gaff_twist_rad: float = 0.14     # extra leeward twist of gaff relative to boom
var gaff_twist_vel: float = 0.0      # rad/s
var jib_clew_angle: float = 0.25     # effective jib sheet angle (for compass/telemetry)
var main_sheet_tension_N: float = 0.0
var jib_sheet_tension_N: float = 0.0
var loef_schoot := false        # de loefschoot trekt de fok verder naar binnen dan het leioog
var jib_lead_pt: Vector3 = Vector3(0.563, 0.525, 0.881)
## Jib sheet lead (leioog) on the gunwale: base point (jib_lead 0.45, starboard) and the gunwale line
## [x, top y, outer z] it slides along (data/vlet_physics.json "tuig").
var lead_oog: Vector3 = Vector3(0.563, 0.525, 0.881)
var dolboord: Array = []
var boom_tip_local: Vector3 = Vector3(-1.85, 1.01, 0.0)
var gybe_roll_Nm: float = 0.0       # Reaction roll impulse when boom slams sheet stop during a gybe!
var gybe_yaw_Nm: float = 0.0        # Reaction yaw kick during accidental gybe ("klapgijp")!


const DOEK_GROOT := 1.035            # 3.5% built-in broadseaming camber fullness


func init_mainsail(p_nu: int, p_nv: int, p_mast_x: float, p_boom_y: float, p_boom_len: float, p_throat_y: float, p_gaff_len: float) -> void:
	nu = p_nu
	nv = p_nv
	is_jib = false
	mast_x = p_mast_x
	boom_y = p_boom_y
	boom_len = p_boom_len
	throat_y = p_throat_y
	gaff_len = p_gaff_len
	n_nodes = (nu + 1) * (nv + 1)
	_alloc_buffers()
	_reset_mainsail_geometry(0.25, 0.5, 0.5)
	_capture_rest_lengths(DOEK_GROOT)


func init_jib(p_nu: int, p_nv: int, tack: Vector3, head: Vector3, clew_ref: Vector3) -> void:
	nu = p_nu
	nv = p_nv
	is_jib = true
	jib_tack = tack
	jib_head = head
	jib_clew_ref = clew_ref
	n_nodes = (nu + 1) * (nv + 1)
	_alloc_buffers()
	_reset_jib_geometry(0.25)
	_capture_rest_lengths(1.032)


func _alloc_buffers() -> void:
	pos.resize(n_nodes)
	prev_pos.resize(n_nodes)
	node_vel.resize(n_nodes)
	pinned.resize(n_nodes)
	rest_u.resize(nu * (nv + 1))
	rest_v.resize((nu + 1) * nv)
	rest_d1.resize(nu * nv)
	rest_d2.resize(nu * nv)
	_base_u_len.resize(nu * (nv + 1))
	_base_v_len.resize((nu + 1) * nv)
	_base_d1_len.resize(nu * nv)
	_base_d2_len.resize(nu * nv)


func _mainsail_corner_points(boom_ang: float, gaff_ang: float, piekeval: float) -> Array[Vector3]:
	# Corners in boat-local frame: A (tack), B (clew), C (peak), D (throat)
	# Foot along the top of the boom (boom_len = mast centre to clew), luff luff_off aft of the mast,
	# head along the underside of the gaff (its axis crosses the mast line at boom_y + throat_y).
	var fy := boom_y + foot_dy
	var a_pt := Vector3(mast_x - cos(boom_ang) * luff_off, fy, sin(boom_ang) * luff_off)
	var onder := schoothoek_x()
	var b_pt := Vector3(mast_x - cos(boom_ang) * onder, fy, sin(boom_ang) * onder)
	# Peak halyard (piekeval 0..1): higher lifts gaff steeper and cuts twist; lower drops peak & adds twist
	var elev := gaff_base_angle + lerpf(-0.18, 0.14, piekeval)
	var ty := boom_y + throat_y - rif_m + luff_off * tan(elev) - head_dy / cos(elev)
	var d_pt := Vector3(mast_x - cos(gaff_ang) * luff_off, ty, sin(gaff_ang) * luff_off)
	var reach := luff_off + cos(elev) * gaff_len
	var c_pt := Vector3(mast_x - cos(gaff_ang) * reach, ty + sin(elev) * gaff_len, sin(gaff_ang) * reach)
	return [a_pt, b_pt, c_pt, d_pt]


## Hoogte van klauw en piek boven het onderlijk en de afstand van de piek achter de mast, ongereefd.
func _heel_zeil() -> Vector3:
	var klauw := throat_y + luff_off * tan(gaff_base_angle) - head_dy / cos(gaff_base_angle) - foot_dy
	return Vector3(klauw, klauw + sin(gaff_base_angle) * gaff_len, luff_off + cos(gaff_base_angle) * gaff_len)


## Afstand van de mast tot de schoothoek langs de giek. Het achterlijk loopt schuin naar de piek, dus na het rollen
## zit de nieuwe schoothoek iets meer naar voren.
func schoothoek_x() -> float:
	if rif_m <= 0.0:
		return boom_len
	var h := _heel_zeil()
	return lerpf(boom_len, h.z, rif_m / h.y)


## Welk deel van het grootzeil nog staat (1 = ongereefd).
func rif_deel() -> float:
	if rif_m <= 0.0:
		return 1.0
	var h := _heel_zeil()
	var heel := 0.5 * (h.x * (h.z - luff_off) + h.y * (boom_len - luff_off))
	var weg := rif_m * (0.5 * (boom_len + schoothoek_x()) - luff_off)
	return 1.0 - weg / heel


## Zoveel meter doek om de giek. Het doek houdt zijn plaats en snelheid; alleen de maten veranderen.
func zet_rif(m: float) -> void:
	if is_equal_approx(m, rif_m):
		return
	rif_m = m
	var was := [pos.duplicate(), prev_pos.duplicate(), node_vel.duplicate(), boom_angle, boom_vel, gaff_twist_rad, gaff_twist_vel,
		main_sheet_tension_N, gybe_roll_Nm, gybe_yaw_Nm]
	_reset_mainsail_geometry(0.25, 0.5, 0.5)
	_capture_rest_lengths(DOEK_GROOT)
	pos = was[0]; prev_pos = was[1]; node_vel = was[2]
	boom_angle = was[3]; boom_vel = was[4]; gaff_twist_rad = was[5]; gaff_twist_vel = was[6]
	main_sheet_tension_N = was[7]; gybe_roll_Nm = was[8]; gybe_yaw_Nm = was[9]


## Uitwijking (m, haaks op de koorde, omhoog) van een kromme gaffel op deel u van zijn lengte.
func kop_uitwijking(u: float) -> float:
	for k in range(1, kop_kromming.size()):
		if u <= float(kop_kromming[k][0]) or k == kop_kromming.size() - 1:
			var a: Array = kop_kromming[k - 1]
			var b: Array = kop_kromming[k]
			return lerpf(float(a[1]), float(b[1]), clampf((u - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
	return 0.0


## Punt van het bovenlijk: langs de koorde van klauw (d) naar piek (c), plus de kromming van de gaffel.
func _kop_punt(d: Vector3, c: Vector3, u: float) -> Vector3:
	var p := d.lerp(c, u)
	if kop_kromming.is_empty():
		return p
	var as_ := (c - d).normalized()
	return p + (Vector3.UP - as_ * as_.y).normalized() * kop_uitwijking(u)


func _reset_mainsail_geometry(ang: float, piekeval: float, outhaul: float) -> void:
	boom_angle = ang
	boom_vel = 0.0
	gaff_twist_rad = 0.0
	gaff_twist_vel = 0.0
	main_sheet_tension_N = 0.0
	gybe_roll_Nm = 0.0
	gybe_yaw_Nm = 0.0
	var corners := _mainsail_corner_points(ang, ang, piekeval)
	var a_pt := corners[0]; var b_pt := corners[1]; var c_pt := corners[2]; var d_pt := corners[3]
	var stride := nu + 1
	var camber := lerpf(0.24, 0.08, outhaul)
	var sgn := 1.0 if ang >= 0.0 else -1.0
	var n_dir := Vector3(sin(ang), 0.0, cos(ang)) * sgn
	for j in range(nv + 1):
		var v := float(j) / float(nv)
		for i in range(nu + 1):
			var u := float(i) / float(nu)
			var k := j * stride + i
			var bot := a_pt.lerp(b_pt, u)
			var top := _kop_punt(d_pt, c_pt, u)
			var base_p := bot.lerp(top, v)
			var prof := sin(PI * pow(u, 0.82)) * sin(PI * clampf(v * 0.85 + 0.12, 0.05, 0.95))
			pos[k] = base_p if j == 0 or j == nv else base_p + n_dir * (camber * prof)
			var vast := i == 0 or j == nv or (j == 0 and (not losse_broek or i == nu))
			prev_pos[k] = pos[k]
			node_vel[k] = Vector3.ZERO
			pinned[k] = 1 if vast else 0
	_leg_randen()


func _reset_jib_geometry(ang: float) -> void:
	jib_clew_angle = ang
	jib_sheet_tension_N = 0.0
	var stride := nu + 1
	var ja := (jib_head - jib_tack).normalized()
	var jv := jib_clew_ref - jib_tack
	var cs := cos(ang); var sn := sin(ang)
	var jc := jv * cs + ja.cross(jv) * sn + ja * (ja.dot(jv) * (1.0 - cs)) + jib_tack
	var n_dir := (jc - jib_tack).cross(jib_head - jib_tack).normalized()
	if n_dir.z * (1.0 if ang >= 0.0 else -1.0) < 0.0:
		n_dir = -n_dir
	for j in range(nv + 1):
		var v := minf(float(j) / float(nv), ModelData.JIB_TOP)
		for i in range(nu + 1):
			var u := float(i) / float(nu)
			var k := j * stride + i
			var base_p := jib_tack.lerp(jc, u).lerp(jib_head, v)
			var prof := sin(PI * pow(u, 0.82)) * (1.0 - v * 0.85)
			pos[k] = base_p + n_dir * (0.14 * prof)
			prev_pos[k] = pos[k]
			node_vel[k] = Vector3.ZERO
			pinned[k] = 1 if (i == 0) else 0
	_leg_randen()


func _capture_rest_lengths(fullness: float) -> void:
	var stride := nu + 1
	for j in range(nv + 1):
		for i in range(nu):
			var d := pos[j * stride + i].distance_to(pos[j * stride + i + 1]) * fullness
			_base_u_len[j * nu + i] = maxf(d, 0.02)
			rest_u[j * nu + i] = _base_u_len[j * nu + i]
	for j in range(nv):
		for i in range(nu + 1):
			var d := pos[j * stride + i].distance_to(pos[(j + 1) * stride + i])
			_base_v_len[j * stride + i] = maxf(d, 0.02)
			rest_v[j * stride + i] = _base_v_len[j * stride + i]
	for j in range(nv):
		for i in range(nu):
			var d1 := pos[j * stride + i].distance_to(pos[(j + 1) * stride + i + 1]) * fullness
			var d2 := pos[j * stride + i + 1].distance_to(pos[(j + 1) * stride + i]) * fullness
			_base_d1_len[j * nu + i] = maxf(d1, 0.02)
			_base_d2_len[j * nu + i] = maxf(d2, 0.02)
			rest_d1[j * nu + i] = _base_d1_len[j * nu + i]
			rest_d2[j * nu + i] = _base_d2_len[j * nu + i]


func reset_to_side(lee_side: float, piekeval: float = 0.5, outhaul: float = 0.5) -> void:
	if is_jib:
		_reset_jib_geometry(lee_side * 0.28)
	else:
		_reset_mainsail_geometry(lee_side * 0.28, piekeval, outhaul)


## Advance the FSI cloth solver by dt using per-panel pressures & luffing states from SailVLM.
## Returns live cloth velocities in `node_vel` for two-way FSI aerodynamic damping!
func step_cloth(
	vlm: SailVLM,
	panel_offset: int,
	dt: float,
	sim_t: float,
	sheet_norm: float,
	lee_side: float,
	aw_angle_from_aft: float,
	piekeval: float,
	outhaul: float,
	jib_lead: float,
	jib_mode: String
) -> void:
	var stride := nu + 1
	var dt_c := clampf(dt, 0.002, 0.02)
	var old_pos := pos.duplicate()

	# ---- 1. Physical boom/gaff rotational dynamics + rig boundaries & trim constraints ----
	# Cloth width per row against the as-built (cambered) shape: tight outhaul pulls the cloth taut at ~8%
	# camber, eased it lets ~5% extra cloth into the lower and middle panels (deeper belly).
	var slack_scale := lerpf(1.05, 0.955, outhaul)
	if not is_jib:
		# Real rotational dynamics for the mainsail boom (I_boom = 24 kg*m^2) stopped by the grootschoot!
		var max_boom := deg_to_rad(giek_hoek(sheet_norm))
		var tau_aero := vlm.main_boom_torque_y
		# Weathercock alignment torque keeps unloaded/luffing boom trailing into apparent wind
		var tau_vane := 28.0 * sin(aw_angle_from_aft - boom_angle)
		var tau_tot := tau_aero + tau_vane + _gijp_duw(aw_angle_from_aft, tau_aero + tau_vane) - 42.0 * boom_vel
		boom_vel = clampf(boom_vel + (tau_tot / giek_traagheid) * dt_c, -3.5, 3.5)
		boom_angle += boom_vel * dt_c

		# Grootschoot rope constraint: stops boom at ±max_boom, computes sheet tension & gybe reaction impulse!
		gybe_roll_Nm = 0.0
		gybe_yaw_Nm = 0.0
		var taut_main := false
		if boom_angle >= max_boom:
			boom_angle = max_boom
			if boom_vel > 0.0:
				if boom_vel > 0.60:
					var jolt := clampf(giek_traagheid * boom_vel / maxf(dt_c, 0.008), 0.0, 2600.0)
					gybe_roll_Nm = jolt * 0.55
					gybe_yaw_Nm = -jolt * 0.35
				boom_vel = 0.0
			taut_main = (tau_aero + tau_vane) > 0.0
		elif boom_angle <= -max_boom:
			boom_angle = -max_boom
			if boom_vel < 0.0:
				if boom_vel < -0.60:
					var jolt := clampf(giek_traagheid * boom_vel / maxf(dt_c, 0.008), -2600.0, 0.0)
					gybe_roll_Nm = jolt * 0.55
					gybe_yaw_Nm = -jolt * 0.35
				boom_vel = 0.0
			taut_main = (tau_aero + tau_vane) < 0.0

		# Lelievlet grootschoot attaches ~2.25 m aft of mast at ~35 deg traveler angle -> effective arm ~1.30 m
		var target_t_main := (absf(tau_aero) / schoot_arm) if taut_main else 0.0
		main_sheet_tension_N += (target_t_main - main_sheet_tension_N) * minf(1.0, dt_c * 10.0)

		# Dynamic gaff twist: gust torque (main_gaff_torque_y) twists the gaff open leeward,
		# resisted by piekeval (peak halyard tension) + leech/sheet tension!
		# A close-hauled sheet tensions the leech even before gust loading.
		# As the boom opens, restore the free twist set by the halyard.
		var twist_share := lerpf(0.52, 1.0, EnvState.smooth_step(0.15, 1.0, sheet_norm))
		var rest_twist := twist_share * lee_side * (deg_to_rad(lerpf(12.0, 2.5, piekeval)) + absf(boom_angle) * lerpf(0.20, 0.06, piekeval))
		var k_twist := lerpf(42.0, 230.0, piekeval) + (1.0 - sheet_norm) * 145.0
		var tau_gaff := vlm.main_gaff_torque_y * 0.28 - k_twist * (gaff_twist_rad - rest_twist) - 22.0 * gaff_twist_vel
		gaff_twist_vel = clampf(gaff_twist_vel + (tau_gaff / gaffel_traagheid) * dt_c, -3.0, 3.0)
		gaff_twist_rad = clampf(gaff_twist_rad + gaff_twist_vel * dt_c, -deg_to_rad(36.0), deg_to_rad(36.0))

		var gaff_ang := clampf(boom_angle + gaff_twist_rad, -deg_to_rad(88.0), deg_to_rad(88.0))
		# Gaff cannot twist windward beyond apparent wind angle + small margin
		if lee_side > 0.0:
			gaff_ang = minf(gaff_ang, maxf(boom_angle, aw_angle_from_aft + 0.10))
		else:
			gaff_ang = maxf(gaff_ang, minf(boom_angle, aw_angle_from_aft - 0.10))
		gaff_twist_rad = gaff_ang - boom_angle

		var corners := _mainsail_corner_points(boom_angle, gaff_ang, piekeval)
		var a_pt := corners[0]; var b_pt := corners[1]; var c_pt := corners[2]; var d_pt := corners[3]
		boom_tip_local = Vector3(mast_x - cos(boom_angle) * boom_len, a_pt.y, sin(boom_angle) * boom_len)   # de giek zelf wordt niet korter
		# Outhaul (uithaler): pulls the clew aft along the boom. Eased, the clew slides up to 15 cm forward,
		# the foot gets shorter than the cloth above it and that cloth falls into a deeper belly.
		b_pt = b_pt + (a_pt - b_pt).normalized() * lerpf(0.15, 0.0, outhaul)

		# Pin luff (i=0), foot (j=0), head (j=nv)
		for j in range(nv + 1):
			var v := float(j) / float(nv)
			var luff_p := a_pt.lerp(d_pt, v)
			pos[j * stride] = luff_p
			prev_pos[j * stride] = luff_p
		for i in range(nu + 1):
			var u := float(i) / float(nu)
			# The foot is marled to the boom (lelievlet): it lies on the boom. The outhaul only changes the
			# fullness above it (rest lengths below).
			if not losse_broek or i == 0 or i == nu:
				var foot_p := a_pt.lerp(b_pt, u)
				pos[i] = foot_p
				prev_pos[i] = foot_p
			var head_p := _kop_punt(d_pt, c_pt, u)
			pos[nv * stride + i] = head_p
			prev_pos[nv * stride + i] = head_p

		# Scale horizontal rest lengths by outhaul fullness
		for j in range(nv + 1):
			var vf := float(j) / float(nv)
			# The foot is fixed on the boom, so the outhaul's slack shows as fullness in the lower and middle
			# panels (strongest just above the foot, fading out toward the gaff).
			var loc_scale := lerpf(slack_scale, 0.975, smoothstep(0.15, 0.95, vf))
			for i in range(nu):
				rest_u[j * nu + i] = _base_u_len[j * nu + i] * loc_scale
				# The diagonals must give the same slack, or they hold the cloth flat anyway.
				if j < nv:
					rest_d1[j * nu + i] = _base_d1_len[j * nu + i] * loc_scale
					rest_d2[j * nu + i] = _base_d2_len[j * nu + i] * loc_scale
	else:
		# Pin jib luff (i=0) along forestay
		for j in range(nv + 1):
			var v := minf(float(j) / float(nv), ModelData.JIB_TOP)
			var luff_p := jib_tack.lerp(jib_head, v)
			pos[j * stride] = luff_p
			prev_pos[j * stride] = luff_p
		# Top head vertex (j=nv) stays tightly near forestay head
		for i in range(1, nu + 1):
			var u := float(i) / float(nu)
			var head_p := jib_tack.lerp(jib_head, ModelData.JIB_TOP) + Vector3(-0.04 * u, -0.02 * u, 0.0)
			pos[nv * stride + i] = head_p
			prev_pos[nv * stride + i] = head_p
		# Jib lead car fore/aft (0=forward/full foot, 1=aft/flat foot)
		var jib_foot_scale := lerpf(1.05, 0.99, jib_lead)
		for j in range(nv + 1):
			var vf := float(j) / float(nv)
			var loc_s := lerpf(jib_foot_scale, 1.01, vf)
			for i in range(nu):
				rest_u[j * nu + i] = _base_u_len[j * nu + i] * loc_s

	# ---- 2. Accumulate per-node VLM aerodynamic pressure + local luff flutter ----
	var node_force := PackedVector3Array()
	node_force.resize(n_nodes)
	var node_luff := PackedFloat32Array()
	node_luff.resize(n_nodes)
	var node_w := PackedFloat32Array()
	node_w.resize(n_nodes)
	var node_qa := PackedFloat32Array()   # q * area carried by each node (N per unit pressure coefficient)
	node_qa.resize(n_nodes)

	for j in range(nv):
		for i in range(nu):
			var k := panel_offset + j * nu + i
			var dp_n := vlm.panel_dp_n[k]
			var n_vec := vlm.panel_normal[k]
			var area := vlm._area[k] * (vlm.area_scale_jib if is_jib else vlm.area_scale_main)
			var luff_k := vlm.panel_luff[k]
			# Distribute panel pressure force across its 4 corner nodes
			var f_q := n_vec * (dp_n * area * 0.25)
			# Luffing cloth streams like a flag: its drag along the local flow is q * A * Cd with
			# Cd ~ 0.1 for a flapping flag (Hoerner, Fluid-Dynamic Drag 3-25), not a fixed push.
			var v_loc := vlm.panel_v_eff[k]
			f_q += v_loc * (0.5 * 1.225 * v_loc.length() * area * 0.10 * luff_k * 0.25)
			var idxs := [j * stride + i, j * stride + i + 1, (j + 1) * stride + i + 1, (j + 1) * stride + i]
			var qa_k := 0.5 * 1.225 * v_loc.length_squared() * area * 0.25
			for ni in idxs:
				node_force[ni] += f_q
				node_qa[ni] += qa_k
				node_luff[ni] += luff_k
				node_w[ni] += 1.0

	# Cloth weight: Dacron ~0.30 kg/m2 over the sail area, shared by the nodes (was a fixed 0.40 N per
	# node, so a finer grid made the sail heavier).
	var sail_area := 0.0
	for j in range(nv):
		for i in range(nu):
			sail_area += vlm._area[panel_offset + j * nu + i] * (vlm.area_scale_jib if is_jib else vlm.area_scale_main)
	var node_weight := sail_area * 0.30 * 9.81 / float(n_nodes)

	# ---- 3. Verlet integration of free cloth nodes ----
	var damping := 0.85
	var inv_mass := 1.0 / 0.26  # effective cloth+added-air node mass (kg)
	var dt2 := dt_c * dt_c
	var wind_dir_local := Vector3(-cos(aw_angle_from_aft), 0.0, sin(aw_angle_from_aft))
	var wind_perp := Vector3(-wind_dir_local.z, 0.0, wind_dir_local.x)

	# Reference chord line & broadseaming/batten airfoil camber
	var camber_depth := lerpf(0.32, 0.14, outhaul) if not is_jib else lerpf(0.21, 0.14, jib_lead)
	var sail_n_lee := Vector3(sin(boom_angle), 0.0, cos(boom_angle)) * lee_side
	if is_jib:
		# NOTE: lee_side is ALREADY the sheeted side (for "bak", boat_physics sets lee_jib to windward!).
		# In "bak" mode the wind hits the windward-sheeted jib and bellies it toward the leeward side (-lee_side).
		var jib_fill_side := -lee_side if jib_mode == "bak" else lee_side
		sail_n_lee = Vector3(sin(jib_clew_angle), 0.0, cos(jib_clew_angle)) * jib_fill_side

	var foot_chord := maxf((pos[nu] - pos[0]).length(), 0.3)
	for j in range(nv + 1):
		var v_frac := float(j) / float(nv)
		var luff_row := pos[j * stride]
		var leech_row := pos[j * stride + nu]
		# Camber per row: perpendicular to THAT row's chord (a twisted-off upper leech keeps its own
		# section shape) and scaled with that row's chord length (same camber/chord ratio as the foot).
		var row_chord := leech_row - luff_row
		var row_len := Vector2(row_chord.x, row_chord.z).length()
		var row_n := sail_n_lee
		if row_len > 0.15:
			row_n = Vector3(-row_chord.z, 0.0, row_chord.x) / row_len
			if row_n.dot(sail_n_lee) < 0.0:
				row_n = -row_n
		var row_depth := camber_depth * clampf(row_len / foot_chord, 0.0, 1.2)
		for i in range(nu + 1):
			var idx := j * stride + i
			if pinned[idx] == 1:
				continue
			var u_frac := float(i) / float(nu)
			var cur := pos[idx]
			var vel := (cur - prev_pos[idx]) * damping
			var f_tot := node_force[idx]

			# Broadseaming + leech batten camber shape force (stronger in battened aft panels u >= 0.38,
			# soft in the unbattened luff u < 0.38 so the front freely inverts/luffs when Δp drops!)
			var base_chord_pt := luff_row.lerp(leech_row, u_frac)
			var airfoil_prof := sin(PI * pow(u_frac, 0.72)) * (0.35 + 0.65 * sin(PI * clampf(v_frac * 0.85 + 0.12, 0.05, 0.95)))
			var target_pt := base_chord_pt + row_n * (row_depth * airfoil_prof)

			# Jib lead car aft opens upper jib leech twist (widens upper slot); forward closes upper leech!
			if is_jib and jib_mode != "los" and i == nu and j >= 1:
				var twist_off := lerpf(-0.07, 0.18, jib_lead) * v_frac * lee_side
				target_pt.z += twist_off

			var lf := node_luff[idx] / maxf(node_w[idx], 1.0)
			var batten_k := (14.0 if (u_frac >= 0.38 and not is_jib) else 4.0) * (1.0 - 0.80 * lf)
			f_tot += (target_pt - cur) * batten_k

			# Local aerodynamic luffing flutter (ONLY where this specific part of the sail has low/unstable pressure!)
			if lf > 0.15:
				var phase := sim_t * (17.0 + 3.0 * v_frac) - u_frac * 9.5 + v_frac * 3.8
				# Flapping cloth sees a pressure swing of about half the dynamic pressure (dCp ~ 0.5), so the
				# shaking force scales with q * area, not a fixed 7.5 N that dwarfed the real sail load.
				var wave_amp := lf * lf * 0.5 * node_qa[idx] * (0.35 + 0.65 * sin(PI * clampf(u_frac, 0.05, 0.95)))
				f_tot += wind_perp * lee_side * (sin(phase) * wave_amp)

			f_tot.y -= node_weight

			var acc := f_tot * inv_mass
			var acc_l := acc.length()
			if acc_l > 45.0:
				acc *= 45.0 / acc_l

			prev_pos[idx] = cur
			pos[idx] = cur + vel + acc * dt2

	# ---- 4. Constraint projection (PBD: tension-only cloth springs + jib sheet rope to lead car) ----
	# Jib fairlead point on side-deck coaming (fok-leioog fore/aft: 0 = forward/steep leech, 1 = aft/open twist)
	# Positioned at z = ±0.56 m (inboard rail) with min_rope = 0.24 m so sheet=0 trims jib cleanly to ~19°!
	var jib_lead_side := lee_side
	var lead_pt := lead_punt(jib_lead, jib_lead_side)
	jib_lead_pt = lead_pt
	# Sheet length from the lead on the gunwale (measured with the lead in its base position, the shroud eye):
	# sheet 0..1 gives the same jib angles as before (about 21 deg - the gunwale line - to 68 deg).
	var rope_len := sheet_length(sheet_norm)
	var jib_rope_taut := false
	# Strakker dan STRAK: de bemanning haalt de loefschoot erbij, die de schoothoek naar binnen trekt. De lijschoot
	# geeft net genoeg mee.
	loef_schoot = is_jib and jib_mode == "normal" and sheet_norm < STRAK
	var loef_pt := lead_punt(jib_lead, -jib_lead_side)
	var loef_len := 0.0
	if loef_schoot:
		var hoek := deg_to_rad(lerpf(FOK_STRAK_GR, FOK_GEWOON_GR, sheet_norm / STRAK))
		var doel := jib_tack + (jib_clew_ref - jib_tack).rotated(jib_tack.direction_to(jib_head), hoek * jib_lead_side)
		loef_len = doel.distance_to(loef_pt)
		rope_len = maxf(rope_len, doel.distance_to(lead_pt))

	# Randen op een rij: horizontaal, verticaal, dan de twee diagonalen per vak (_leg_randen).
	# Tension-only: cloth resists stretching (d > rest_len), allows slack/buckling (d < rest_len)!
	var n_rand := _rand_a.size()
	var rust := PackedFloat32Array(); rust.resize(n_rand)
	for e in n_rand:
		var b := _rand_bron[e]
		match _rand_soort[e]:
			0: rust[e] = rest_u[b]
			1: rust[e] = rest_v[b]
			2: rust[e] = rest_d1[b]
			_: rust[e] = rest_d2[b]

	for _iter in range(6):
		for e in n_rand:
			var ia := _rand_a[e]
			var ib := _rand_b[e]
			var pa := pos[ia]
			var pb := pos[ib]
			var d := pa.distance_to(pb)
			var rest_len := rust[e]
			if d <= rest_len or d < 1e-6:
				continue
			var corr := (pb - pa) * ((d - rest_len) / d * (0.85 if _rand_soort[e] < 2 else 0.35))
			match _rand_vast[e]:
				0:
					pos[ia] = pa + corr * 0.5
					pos[ib] = pb - corr * 0.5
				1: pos[ib] = pb - corr
				2: pos[ia] = pa + corr

		# Jib clew sheet rope constraint to movable gunwale fairlead car!
		if is_jib:
			var clew_idx := nu  # j = 0, i = nu
			# Two jib sheets, one through each shroud lead. "Bak" is no special shape: the crew hauls the
			# OTHER (windward) sheet, so lead_pt is on the windward side (jib_lead_side = the sheeted side)
			# and the same rope of length rope_len holds the clew there. Ease it and the jib can blow back.
			if jib_mode != "los":
				var c_p := pos[clew_idx]
				var to_c := c_p - lead_pt
				var d := to_c.length()
				if d > rope_len and d > 1e-5:
					pos[clew_idx] = lead_pt + to_c * (rope_len / d)
					jib_rope_taut = true
				if loef_schoot:
					to_c = pos[clew_idx] - loef_pt
					d = to_c.length()
					if d > loef_len:
						pos[clew_idx] = loef_pt + to_c * (loef_len / d)
						jib_rope_taut = true
			# Keep jib clew above deck & behind forestay
			pos[clew_idx].y = maxf(pos[clew_idx].y, 0.72)

		# Keep mainsail leech nodes cleanly behind mast (no wrapping through mast)
		if not is_jib:
			for j in range(1, nv):
				for i in range(1, nu + 1):
					var idx := j * stride + i
					if pos[idx].x > mast_x + 0.03:
						pos[idx].x = mast_x + 0.03

	# ---- 5. Export live cloth node velocities (for two-way FSI in SailVLM) & jib sheet tension ----
	var inv_dt := 1.0 / dt_c
	for k in range(n_nodes):
		var v_n := (pos[k] - old_pos[k]) * inv_dt
		var vl := v_n.length()
		if vl > 4.0:
			v_n *= 4.0 / vl
		node_vel[k] = v_n

	if is_jib:
		var c_p := pos[nu]
		var rel := c_p - jib_tack
		jib_clew_angle = atan2(rel.z, maxf(0.1, -rel.x))
		# Physical jib sheet tension (N): ~65% of jib aerodynamic load carried by clew when sheet is taut
		var target_t_jib := 0.0
		if jib_mode != "los":
			var rope_dist := c_p.distance_to(lead_pt)
			var taut_frac := 1.0 if jib_rope_taut else clampf(1.0 - (rope_len - rope_dist) / 0.12, 0.0, 1.0)
			target_t_jib = vlm.jib_force.length() * 0.65 * taut_frac
		jib_sheet_tension_N += (target_t_jib - jib_sheet_tension_N) * minf(1.0, dt_c * 10.0)


## Onder deze stand is een schoot "superstrak": strakker dan je aan de wind wilt varen (Victor, 2026-12-24). Het laatste
## stukje haalt het grootzeil tot in het midden en de fok tot vlak naast de mast. Vanaf STRAK staat alles zoals het altijd stond.
const STRAK := 0.12
const GIEK_STRAK_GR := 1.0      # niet precies 0, dan houdt de giek een kant
const FOK_STRAK_GR := 8.0       # verder kan niet: het onderlijk komt dan tegen de mast
const FOK_GEWOON_GR := 26.0     # waar de lijschoot alleen de schoothoek houdt


## Hoe ver (graden) de giek uit het midden kan bij deze stand van de grootschoot.
static func giek_hoek(s: float) -> float:
	var gewoon := lerpf(8.0, 80.0, maxf(s, STRAK))
	return gewoon if s >= STRAK else lerpf(GIEK_STRAK_GR, gewoon, maxf(s, 0.0) / STRAK)


# Gijpen recht voor de wind: met de schoot helemaal binnen hangt de giek in het midden en kan hij naar beide kanten uit.
# De bemanning duwt hem bij het vieren naar de andere kant. Op een andere koers beslist alleen de wind.
const GIJP_MIDDEN_GR := 4.0     # zo dicht bij het midden pakt de bemanning de giek
const GIJP_KOERS_GR := 10.0     # zo ver mag de schijnbare wind van recht achter af zijn
const GIJP_KLAAR_GR := 18.0     # zo ver aan de nieuwe kant laat de bemanning hem los
const GIJP_DUW_NM := 60.0       # zo veel meer dan de wind terugduwt
const GIJP_DUW_MAX_NM := 350.0  # ongeveer 18 kg duwen op 2 m van de mast
var _giek_kant := 0.0           # kant waar de giek voor het laatst echt stond
var _gijp_naar := 0.0           # kant waar de bemanning hem heen duwt (0 = niet)


func _gijp_duw(wind_naar: float, wind_nm: float) -> float:
	var giek := rad_to_deg(boom_angle)
	if 180.0 - absf(rad_to_deg(wind_naar)) > GIJP_KOERS_GR:      # 180 = de wind waait recht naar de boeg
		_gijp_naar = 0.0
	elif absf(giek) < GIJP_MIDDEN_GR and _gijp_naar == 0.0:
		_gijp_naar = -_giek_kant
	elif giek * _gijp_naar > GIJP_KLAAR_GR:
		_gijp_naar = 0.0
	if absf(giek) > GIJP_MIDDEN_GR * 2.0:
		_giek_kant = signf(giek)
	return _gijp_naar * minf(GIJP_DUW_NM + maxf(0.0, -wind_nm * _gijp_naar), GIJP_DUW_MAX_NM)


const SCHOOT_LENGTE := [[0.0, 0.94], [0.2, 0.975], [0.3, 1.043], [0.4, 1.128], [0.5, 1.226], [0.6, 1.333], [0.8, 1.568], [1.0, 1.819]]


## Jib angle (deg from the centreline, at the clew) per sheet setting, kept from the old tuned table.
const SCHOOT_HOEK := [[0.0, 21.4], [0.2, 27.4], [0.3, 33.0], [0.4, 39.2], [0.5, 44.2], [0.6, 49.1], [0.8, 58.7], [1.0, 68.3]]
var sheet_table: Array = []


## The clew rotates around the actual inclined luff, just as in _reset_jib_geometry.
## Use the shortest distance on that arc as the limit for SCHOOT_HOEK (the sheet cannot
## pull the clew past its own lead).
func build_sheet_table() -> void:
	sheet_table = []
	if not is_jib:
		return
	var foot := jib_clew_ref - jib_tack
	var axis := jib_tack.direction_to(jib_head)
	var lead := lead_punt(0.45, 1.0)
	var d_min := 1e9
	for k in range(0, 901):
		var th := deg_to_rad(float(k) * 0.1)
		var c := jib_tack + foot.rotated(axis, th)
		d_min = minf(d_min, c.distance_to(lead))
	for e in SCHOOT_HOEK:
		var th := deg_to_rad(float(e[1]))
		var c := jib_tack + foot.rotated(axis, th)
		sheet_table.append([float(e[0]), maxf(c.distance_to(lead), d_min + 0.02)])
	for k in range(1, sheet_table.size()):
		sheet_table[k][1] = maxf(float(sheet_table[k][1]), float(sheet_table[k - 1][1]) + 0.005)


func sheet_length(s: float) -> float:
	var tab: Array = sheet_table if sheet_table.size() >= 2 else SCHOOT_LENGTE
	var a: Array = tab[0]
	for k in range(1, tab.size()):
		var b: Array = tab[k]
		if s <= float(b[0]):
			return lerpf(float(a[1]), float(b[1]), clampf((s - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0))
		a = b
	return float(a[1])


## Jib sheet lead on the gunwale: at jib_lead 0.45 the shroud eye, 0 = 0.54 m forward, 1 = 0.66 m aft,
## always on the line of the gunwale (same height and inset from its outer edge as the eye).
func lead_punt(lead: float, side: float) -> Vector3:
	var x := lead_oog.x + (0.45 - lead) * 1.2
	if dolboord.size() < 2:
		return Vector3(x, lead_oog.y, side * lead_oog.z)
	var g0 := _dolboord_op(lead_oog.x)
	var g := _dolboord_op(x)
	return Vector3(x, g.y + (lead_oog.y - g0.y), side * (g.z + (lead_oog.z - g0.z)))


func _dolboord_op(x: float) -> Vector3:
	var a: Array = dolboord[0]
	if x <= float(a[0]):
		return Vector3(x, float(a[1]), float(a[2]))
	for k in range(1, dolboord.size()):
		var b: Array = dolboord[k]
		if x <= float(b[0]):
			var f := (x - float(a[0])) / (float(b[0]) - float(a[0]))
			return Vector3(x, lerpf(float(a[1]), float(b[1]), f), lerpf(float(a[2]), float(b[2]), f))
		a = b
	return Vector3(x, float(a[1]), float(a[2]))


## Randen van het doek in de volgorde waarin step_cloth ze oplost. Randen met twee vaste einden bewegen nooit en
## doen niet mee.
func _leg_randen() -> void:
	_rand_a.clear(); _rand_b.clear(); _rand_bron.clear(); _rand_soort.clear(); _rand_vast.clear()
	var stride := nu + 1
	for j in range(nv + 1):
		for i in range(nu):
			_nieuwe_rand(j * stride + i, j * stride + i + 1, 0, j * nu + i)
	for j in range(nv):
		for i in range(nu + 1):
			_nieuwe_rand(j * stride + i, (j + 1) * stride + i, 1, j * stride + i)
	for j in range(nv):
		for i in range(nu):
			_nieuwe_rand(j * stride + i, (j + 1) * stride + i + 1, 2, j * nu + i)
			_nieuwe_rand(j * stride + i + 1, (j + 1) * stride + i, 3, j * nu + i)


func _nieuwe_rand(a: int, b: int, soort: int, bron: int) -> void:
	var vast := pinned[a] + 2 * pinned[b]
	if vast == 3:
		return
	_rand_a.append(a); _rand_b.append(b); _rand_soort.append(soort); _rand_bron.append(bron); _rand_vast.append(vast)
