// Gemaakt uit scripts/physics/sail_cloth.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "sail_cloth.h"

namespace zeil {

void SailCloth::init_mainsail(int64_t p_nu, int64_t p_nv, double p_mast_x, double p_boom_y, double p_boom_len, double p_throat_y, double p_gaff_len) {
	nu = p_nu;
	nv = p_nv;
	is_jib = false;
	mast_x = p_mast_x;
	boom_y = p_boom_y;
	boom_len = p_boom_len;
	throat_y = p_throat_y;
	gaff_len = p_gaff_len;
	n_nodes = (nu + 1) * (nv + 1);
	_alloc_buffers();
	_reset_mainsail_geometry(0.25, 0.5, 0.5);
	_capture_rest_lengths(DOEK_GROOT);
}

void SailCloth::init_jib(int64_t p_nu, int64_t p_nv, const Vector3& tack, const Vector3& head, const Vector3& clew_ref) {
	nu = p_nu;
	nv = p_nv;
	is_jib = true;
	jib_tack = tack;
	jib_head = head;
	jib_clew_ref = clew_ref;
	n_nodes = (nu + 1) * (nv + 1);
	_alloc_buffers();
	_reset_jib_geometry(0.25);
	_capture_rest_lengths(1.032);
}

void SailCloth::_alloc_buffers() {
	pos.resize(n_nodes);
	prev_pos.resize(n_nodes);
	node_vel.resize(n_nodes);
	pinned.resize(n_nodes);
	rest_u.resize(nu * (nv + 1));
	rest_v.resize((nu + 1) * nv);
	rest_d1.resize(nu * nv);
	rest_d2.resize(nu * nv);
	_base_u_len.resize(nu * (nv + 1));
	_base_v_len.resize((nu + 1) * nv);
	_base_d1_len.resize(nu * nv);
	_base_d2_len.resize(nu * nv);
}

Lijst<Vector3> SailCloth::_mainsail_corner_points(double boom_ang, double gaff_ang, double piekeval) {
	// Corners in boat-local frame: A (tack), B (clew), C (peak), D (throat)
	// Foot along the top of the boom (boom_len = mast centre to clew), luff luff_off aft of the mast,
	// head along the underside of the gaff (its axis crosses the mast line at boom_y + throat_y).
	double fy = boom_y + foot_dy;
	Vector3 a_pt = Vector3(mast_x - std::cos(boom_ang) * luff_off, fy, std::sin(boom_ang) * luff_off);
	double onder = schoothoek_x();
	Vector3 b_pt = Vector3(mast_x - std::cos(boom_ang) * onder, fy, std::sin(boom_ang) * onder);
	// Peak halyard (piekeval 0..1): higher lifts gaff steeper and cuts twist; lower drops peak & adds twist
	double elev = gaff_base_angle + lerpf(-0.18, 0.14, piekeval);
	double ty = boom_y + throat_y - rif_m + luff_off * std::tan(elev) - head_dy / std::cos(elev);
	Vector3 d_pt = Vector3(mast_x - std::cos(gaff_ang) * luff_off, ty, std::sin(gaff_ang) * luff_off);
	double reach = luff_off + std::cos(elev) * gaff_len;
	Vector3 c_pt = Vector3(mast_x - std::cos(gaff_ang) * reach, ty + std::sin(elev) * gaff_len, std::sin(gaff_ang) * reach);
	return {a_pt, b_pt, c_pt, d_pt};
}

// Hoogte van klauw en piek boven het onderlijk en de afstand van de piek achter de mast, ongereefd.
Vector3 SailCloth::_heel_zeil() {
	double klauw = throat_y + luff_off * std::tan(gaff_base_angle) - head_dy / std::cos(gaff_base_angle) - foot_dy;
	return Vector3(klauw, klauw + std::sin(gaff_base_angle) * gaff_len, luff_off + std::cos(gaff_base_angle) * gaff_len);
}

// Afstand van de mast tot de schoothoek langs de giek. Het achterlijk loopt schuin naar de piek, dus na het rollen
// zit de nieuwe schoothoek iets meer naar voren.
double SailCloth::schoothoek_x() {
	if (rif_m <= 0.0) {
		return boom_len;
	}
	Vector3 h = _heel_zeil();
	return lerpf(boom_len, h.z, rif_m / h.y);
}

// Welk deel van het grootzeil nog staat (1 = ongereefd).
double SailCloth::rif_deel() {
	if (rif_m <= 0.0) {
		return 1.0;
	}
	Vector3 h = _heel_zeil();
	double heel = 0.5 * (h.x * (h.z - luff_off) + h.y * (boom_len - luff_off));
	double weg = rif_m * (0.5 * (boom_len + schoothoek_x()) - luff_off);
	return 1.0 - weg / heel;
}

// Zoveel meter doek om de giek. Het doek houdt zijn plaats en snelheid; alleen de maten veranderen.
void SailCloth::zet_rif(double m) {
	if (is_equal_approx(m, rif_m)) {
		return;
	}
	rif_m = m;
	PackedVector3Array was_pos = pos.duplicate();
	PackedVector3Array was_prev = prev_pos.duplicate();
	PackedVector3Array was_vel = node_vel.duplicate();
	Variant was = Variant::lijst({0, 0, 0, boom_angle, boom_vel, gaff_twist_rad, gaff_twist_vel, main_sheet_tension_N, gybe_roll_Nm, gybe_yaw_Nm});
	_reset_mainsail_geometry(0.25, 0.5, 0.5);
	_capture_rest_lengths(DOEK_GROOT);
	pos = was_pos;
	prev_pos = was_prev;
	node_vel = was_vel;
	boom_angle = getal(was[3]);
	boom_vel = getal(was[4]);
	gaff_twist_rad = getal(was[5]);
	gaff_twist_vel = getal(was[6]);
	main_sheet_tension_N = getal(was[7]);
	gybe_roll_Nm = getal(was[8]);
	gybe_yaw_Nm = getal(was[9]);
}

// Uitwijking (m, haaks op de koorde, omhoog) van een kromme gaffel op deel u van zijn lengte.
double SailCloth::kop_uitwijking(double u) {
	for (int64_t k = 1; k < kop_kromming.size(); k++) {
		if (u <= getal(kop_kromming[k][0]) || k == kop_kromming.size() - 1) {
			Variant a = kop_kromming[k - 1];
			Variant b = kop_kromming[k];
			return lerpf(getal(a[1]), getal(b[1]), clampf((u - getal(a[0])) / (getal(b[0]) - getal(a[0])), 0.0, 1.0));
		}
	}
	return 0.0;
}

// Punt van het bovenlijk: langs de koorde van klauw (d) naar piek (c), plus de kromming van de gaffel.
Vector3 SailCloth::_kop_punt(const Vector3& d, const Vector3& c, double u) {
	Vector3 p = d.lerp(c, u);
	if (kop_kromming.is_empty()) {
		return p;
	}
	Vector3 as_ = (c - d).normalized();
	return p + (Vector3::UP - as_ * as_.y).normalized() * kop_uitwijking(u);
}

void SailCloth::_reset_mainsail_geometry(double ang, double piekeval, double outhaul) {
	boom_angle = ang;
	boom_vel = 0.0;
	gaff_twist_rad = 0.0;
	gaff_twist_vel = 0.0;
	main_sheet_tension_N = 0.0;
	gybe_roll_Nm = 0.0;
	gybe_yaw_Nm = 0.0;
	Lijst<Vector3> corners = _mainsail_corner_points(ang, ang, piekeval);
	Vector3 a_pt = corners[0];
	Vector3 b_pt = corners[1];
	Vector3 c_pt = corners[2];
	Vector3 d_pt = corners[3];
	int64_t stride = nu + 1;
	double camber = lerpf(0.24, 0.08, outhaul);
	double sgn = ang >= 0.0 ? 1.0 : -1.0;
	Vector3 n_dir = Vector3(std::sin(ang), 0.0, std::cos(ang)) * sgn;
	for (int64_t j = 0; j < nv + 1; j++) {
		double v = getal(j) / getal(nv);
		for (int64_t i = 0; i < nu + 1; i++) {
			double u = getal(i) / getal(nu);
			int64_t k = j * stride + i;
			Vector3 bot = a_pt.lerp(b_pt, u);
			Vector3 top = _kop_punt(d_pt, c_pt, u);
			Vector3 base_p = bot.lerp(top, v);
			double prof = std::sin(GD_PI * std::pow(u, 0.82)) * std::sin(GD_PI * clampf(v * 0.85 + 0.12, 0.05, 0.95));
			pos[k] = j == 0 || j == nv ? base_p : base_p + n_dir * (camber * prof);
			bool vast = i == 0 || j == nv || (j == 0 && (!losse_broek || i == nu));
			prev_pos[k] = pos[k];
			node_vel[k] = Vector3::ZERO;
			pinned[k] = static_cast<uint8_t>(vast ? 1 : 0);
		}
	}
	_leg_randen();
}

void SailCloth::_reset_jib_geometry(double ang) {
	jib_clew_angle = ang;
	jib_sheet_tension_N = 0.0;
	int64_t stride = nu + 1;
	Vector3 ja = (jib_head - jib_tack).normalized();
	Vector3 jv = jib_clew_ref - jib_tack;
	double cs = std::cos(ang);
	double sn = std::sin(ang);
	Vector3 jc = jv * cs + ja.cross(jv) * sn + ja * (ja.dot(jv) * (1.0 - cs)) + jib_tack;
	Vector3 n_dir = (jc - jib_tack).cross(jib_head - jib_tack).normalized();
	if (n_dir.z * (ang >= 0.0 ? 1.0 : -1.0) < 0.0) {
		n_dir = -n_dir;
	}
	for (int64_t j = 0; j < nv + 1; j++) {
		double v = minf(getal(j) / getal(nv), ModelData::JIB_TOP);
		for (int64_t i = 0; i < nu + 1; i++) {
			double u = getal(i) / getal(nu);
			int64_t k = j * stride + i;
			Vector3 base_p = jib_tack.lerp(jc, u).lerp(jib_head, v);
			double prof = std::sin(GD_PI * std::pow(u, 0.82)) * (1.0 - v * 0.85);
			pos[k] = base_p + n_dir * (0.14 * prof);
			prev_pos[k] = pos[k];
			node_vel[k] = Vector3::ZERO;
			pinned[k] = static_cast<uint8_t>((i == 0) ? 1 : 0);
		}
	}
	_leg_randen();
}

void SailCloth::_capture_rest_lengths(double fullness) {
	int64_t stride = nu + 1;
	for (int64_t j = 0; j < nv + 1; j++) {
		for (int64_t i = 0; i < nu; i++) {
			double d = pos[j * stride + i].distance_to(pos[j * stride + i + 1]) * fullness;
			_base_u_len[j * nu + i] = maxf(d, 0.02);
			rest_u[j * nu + i] = _base_u_len[j * nu + i];
		}
	}
	for (int64_t j = 0; j < nv; j++) {
		for (int64_t i = 0; i < nu + 1; i++) {
			double d = pos[j * stride + i].distance_to(pos[(j + 1) * stride + i]);
			_base_v_len[j * stride + i] = maxf(d, 0.02);
			rest_v[j * stride + i] = _base_v_len[j * stride + i];
		}
	}
	for (int64_t j = 0; j < nv; j++) {
		for (int64_t i = 0; i < nu; i++) {
			double d1 = pos[j * stride + i].distance_to(pos[(j + 1) * stride + i + 1]) * fullness;
			double d2 = pos[j * stride + i + 1].distance_to(pos[(j + 1) * stride + i]) * fullness;
			_base_d1_len[j * nu + i] = maxf(d1, 0.02);
			_base_d2_len[j * nu + i] = maxf(d2, 0.02);
			rest_d1[j * nu + i] = _base_d1_len[j * nu + i];
			rest_d2[j * nu + i] = _base_d2_len[j * nu + i];
		}
	}
}

void SailCloth::reset_to_side(double lee_side, double piekeval, double outhaul) {
	if (is_jib) {
		_reset_jib_geometry(lee_side * 0.28);
	} else {
		_reset_mainsail_geometry(lee_side * 0.28, piekeval, outhaul);
	}
}

// Advance the FSI cloth solver by dt using per-panel pressures & luffing states from SailVLM.
// Returns live cloth velocities in `node_vel` for two-way FSI aerodynamic damping!
void SailCloth::step_cloth(SailVLM& vlm, int64_t panel_offset, double dt, double sim_t, double sheet_norm, double lee_side, double aw_angle_from_aft, double piekeval, double outhaul, double jib_lead, const std::string& jib_mode) {
	int64_t stride = nu + 1;
	double dt_c = clampf(dt, 0.002, 0.02);
	PackedVector3Array old_pos = pos.duplicate();

	// ---- 1. Physical boom/gaff rotational dynamics + rig boundaries & trim constraints ----
	// Cloth width per row against the as-built (cambered) shape: tight outhaul pulls the cloth taut at ~8%
	// camber, eased it lets ~5% extra cloth into the lower and middle panels (deeper belly).
	double slack_scale = lerpf(1.05, 0.955, outhaul);
	if (!is_jib) {
		// Real rotational dynamics for the mainsail boom (I_boom = 24 kg*m^2) stopped by the grootschoot!
		double max_boom = deg_to_rad(giek_hoek(sheet_norm));
		double tau_aero = vlm.main_boom_torque_y;
		// Weathercock alignment torque keeps unloaded/luffing boom trailing into apparent wind
		double tau_vane = 28.0 * std::sin(aw_angle_from_aft - boom_angle);
		double tau_tot = tau_aero + tau_vane + _gijp_duw(aw_angle_from_aft, tau_aero + tau_vane) - 42.0 * boom_vel;
		boom_vel = clampf(boom_vel + (tau_tot / giek_traagheid) * dt_c, -3.5, 3.5);
		boom_angle += boom_vel * dt_c;

		// Grootschoot rope constraint: stops boom at ±max_boom, computes sheet tension & gybe reaction impulse!
		gybe_roll_Nm = 0.0;
		gybe_yaw_Nm = 0.0;
		bool taut_main = false;
		if (boom_angle >= max_boom) {
			boom_angle = max_boom;
			if (boom_vel > 0.0) {
				if (boom_vel > 0.60) {
					double jolt = clampf(giek_traagheid * boom_vel / maxf(dt_c, 0.008), 0.0, 2600.0);
					gybe_roll_Nm = jolt * 0.55;
					gybe_yaw_Nm = -jolt * 0.35;
				}
				boom_vel = 0.0;
			}
			taut_main = (tau_aero + tau_vane) > 0.0;
		} else if (boom_angle <= -max_boom) {
			boom_angle = -max_boom;
			if (boom_vel < 0.0) {
				if (boom_vel < -0.60) {
					double jolt = clampf(giek_traagheid * boom_vel / maxf(dt_c, 0.008), -2600.0, 0.0);
					gybe_roll_Nm = jolt * 0.55;
					gybe_yaw_Nm = -jolt * 0.35;
				}
				boom_vel = 0.0;
			}
			taut_main = (tau_aero + tau_vane) < 0.0;
		}

		// Lelievlet grootschoot attaches ~2.25 m aft of mast at ~35 deg traveler angle -> effective arm ~1.30 m
		double target_t_main = taut_main ? (absf(tau_aero) / schoot_arm) : 0.0;
		main_sheet_tension_N += (target_t_main - main_sheet_tension_N) * minf(1.0, dt_c * 10.0);

		// Dynamic gaff twist: gust torque (main_gaff_torque_y) twists the gaff open leeward,
		// resisted by piekeval (peak halyard tension) + leech/sheet tension!
		// A close-hauled sheet tensions the leech even before gust loading.
		// As the boom opens, restore the free twist set by the halyard.
		double twist_share = lerpf(0.52, 1.0, EnvState::smooth_step(0.15, 1.0, sheet_norm));
		double rest_twist = twist_share * lee_side * (deg_to_rad(lerpf(12.0, 2.5, piekeval)) + absf(boom_angle) * lerpf(0.20, 0.06, piekeval));
		double k_twist = lerpf(42.0, 230.0, piekeval) + (1.0 - sheet_norm) * 145.0;
		double tau_gaff = vlm.main_gaff_torque_y * 0.28 - k_twist * (gaff_twist_rad - rest_twist) - 22.0 * gaff_twist_vel;
		gaff_twist_vel = clampf(gaff_twist_vel + (tau_gaff / gaffel_traagheid) * dt_c, -3.0, 3.0);
		gaff_twist_rad = clampf(gaff_twist_rad + gaff_twist_vel * dt_c, -deg_to_rad(36.0), deg_to_rad(36.0));

		double gaff_ang = clampf(boom_angle + gaff_twist_rad, -deg_to_rad(88.0), deg_to_rad(88.0));
		// Gaff cannot twist windward beyond apparent wind angle + small margin
		if (lee_side > 0.0) {
			gaff_ang = minf(gaff_ang, maxf(boom_angle, aw_angle_from_aft + 0.10));
		} else {
			gaff_ang = maxf(gaff_ang, minf(boom_angle, aw_angle_from_aft - 0.10));
		}
		gaff_twist_rad = gaff_ang - boom_angle;

		Lijst<Vector3> corners = _mainsail_corner_points(boom_angle, gaff_ang, piekeval);
		Vector3 a_pt = corners[0];
		Vector3 b_pt = corners[1];
		Vector3 c_pt = corners[2];
		Vector3 d_pt = corners[3];
		boom_tip_local = Vector3(mast_x - std::cos(boom_angle) * boom_len, a_pt.y, std::sin(boom_angle) * boom_len);  // de giek zelf wordt niet korter
		// Outhaul (uithaler): pulls the clew aft along the boom. Eased, the clew slides up to 15 cm forward,
		// the foot gets shorter than the cloth above it and that cloth falls into a deeper belly.
		b_pt = b_pt + (a_pt - b_pt).normalized() * lerpf(0.15, 0.0, outhaul);

		// Pin luff (i=0), foot (j=0), head (j=nv)
		for (int64_t j = 0; j < nv + 1; j++) {
			double v = getal(j) / getal(nv);
			Vector3 luff_p = a_pt.lerp(d_pt, v);
			pos[j * stride] = luff_p;
			prev_pos[j * stride] = luff_p;
		}
		for (int64_t i = 0; i < nu + 1; i++) {
			double u = getal(i) / getal(nu);
			// The foot is marled to the boom (lelievlet): it lies on the boom. The outhaul only changes the
			// fullness above it (rest lengths below).
			if (!losse_broek || i == 0 || i == nu) {
				Vector3 foot_p = a_pt.lerp(b_pt, u);
				pos[i] = foot_p;
				prev_pos[i] = foot_p;
			}
			Vector3 head_p = _kop_punt(d_pt, c_pt, u);
			pos[nv * stride + i] = head_p;
			prev_pos[nv * stride + i] = head_p;
		}

		// Scale horizontal rest lengths by outhaul fullness
		for (int64_t j = 0; j < nv + 1; j++) {
			double vf = getal(j) / getal(nv);
			// The foot is fixed on the boom, so the outhaul's slack shows as fullness in the lower and middle
			// panels (strongest just above the foot, fading out toward the gaff).
			double loc_scale = lerpf(slack_scale, 0.975, smoothstep(0.15, 0.95, vf));
			for (int64_t i = 0; i < nu; i++) {
				rest_u[j * nu + i] = _base_u_len[j * nu + i] * loc_scale;
				// The diagonals must give the same slack, or they hold the cloth flat anyway.
				if (j < nv) {
					rest_d1[j * nu + i] = _base_d1_len[j * nu + i] * loc_scale;
					rest_d2[j * nu + i] = _base_d2_len[j * nu + i] * loc_scale;
				}
			}
		}
	} else {
		// Pin jib luff (i=0) along forestay
		for (int64_t j = 0; j < nv + 1; j++) {
			double v = minf(getal(j) / getal(nv), ModelData::JIB_TOP);
			Vector3 luff_p = jib_tack.lerp(jib_head, v);
			pos[j * stride] = luff_p;
			prev_pos[j * stride] = luff_p;
		}
		// Top head vertex (j=nv) stays tightly near forestay head
		for (int64_t i = 1; i < nu + 1; i++) {
			double u = getal(i) / getal(nu);
			Vector3 head_p = jib_tack.lerp(jib_head, ModelData::JIB_TOP) + Vector3(-0.04 * u, -0.02 * u, 0.0);
			pos[nv * stride + i] = head_p;
			prev_pos[nv * stride + i] = head_p;
		}
		// Jib lead car fore/aft (0=forward/full foot, 1=aft/flat foot)
		double jib_foot_scale = lerpf(1.05, 0.99, jib_lead);
		double plat = jib_mode != "los" ? lerpf(FOK_PLAT, 1.0, clampf(sheet_norm / STRAK, 0.0, 1.0)) : 1.0;
		for (int64_t j = 0; j < nv + 1; j++) {
			double vf = getal(j) / getal(nv);
			double loc_s = lerpf(jib_foot_scale, 1.01, vf) * plat;
			for (int64_t i = 0; i < nu; i++) {
				rest_u[j * nu + i] = _base_u_len[j * nu + i] * loc_s;
				// De diagonalen moeten mee, anders houden die het doek bol.
				if (j < nv) {
					rest_d1[j * nu + i] = _base_d1_len[j * nu + i] * plat;
					rest_d2[j * nu + i] = _base_d2_len[j * nu + i] * plat;
				}
			}
		}
	}

	// ---- 2. Accumulate per-node VLM aerodynamic pressure + local luff flutter ----
	PackedVector3Array node_force;
	node_force.resize(n_nodes);
	PackedFloat32Array node_luff;
	node_luff.resize(n_nodes);
	PackedFloat32Array node_w;
	node_w.resize(n_nodes);
	PackedFloat32Array node_qa;  // q * area carried by each node (N per unit pressure coefficient)
	node_qa.resize(n_nodes);

	for (int64_t j = 0; j < nv; j++) {
		for (int64_t i = 0; i < nu; i++) {
			int64_t k = panel_offset + j * nu + i;
			double dp_n = vlm.panel_dp_n[k];
			Vector3 n_vec = vlm.panel_normal[k];
			double area = vlm._area[k] * (is_jib ? vlm.area_scale_jib : vlm.area_scale_main);
			double luff_k = vlm.panel_luff[k];
			// Distribute panel pressure force across its 4 corner nodes
			Vector3 f_q = n_vec * (dp_n * area * 0.25);
			// Luffing cloth streams like a flag: its drag along the local flow is q * A * Cd with
			// Cd ~ 0.1 for a flapping flag (Hoerner, Fluid-Dynamic Drag 3-25), not a fixed push.
			Vector3 v_loc = vlm.panel_v_eff[k];
			f_q += v_loc * (0.5 * 1.225 * v_loc.length() * area * 0.10 * luff_k * 0.25);
			Variant idxs = Variant::lijst({j * stride + i, j * stride + i + 1, (j + 1) * stride + i + 1, (j + 1) * stride + i});
			double qa_k = 0.5 * 1.225 * v_loc.length_squared() * area * 0.25;
			for (Variant ni : idxs) {
				node_force[ni] += f_q;
				node_qa[ni] += qa_k;
				node_luff[ni] += luff_k;
				node_w[ni] += 1.0;
			}
		}
	}

	// Cloth weight: Dacron ~0.30 kg/m2 over the sail area, shared by the nodes (was a fixed 0.40 N per
	// node, so a finer grid made the sail heavier).
	double sail_area = 0.0;
	for (int64_t j = 0; j < nv; j++) {
		for (int64_t i = 0; i < nu; i++) {
			sail_area += vlm._area[panel_offset + j * nu + i] * (is_jib ? vlm.area_scale_jib : vlm.area_scale_main);
		}
	}
	double node_weight = sail_area * 0.30 * 9.81 / getal(n_nodes);

	// ---- 3. Verlet integration of free cloth nodes ----
	double damping = 0.85;
	double inv_mass = 1.0 / 0.26;  // effective cloth+added-air node mass (kg)
	double dt2 = dt_c * dt_c;
	Vector3 wind_dir_local = Vector3(-std::cos(aw_angle_from_aft), 0.0, std::sin(aw_angle_from_aft));
	Vector3 wind_perp = Vector3(-wind_dir_local.z, 0.0, wind_dir_local.x);

	// Reference chord line & broadseaming/batten airfoil camber
	double camber_depth = !is_jib ? lerpf(0.32, 0.14, outhaul) : lerpf(0.21, 0.14, jib_lead);
	Vector3 sail_n_lee = Vector3(std::sin(boom_angle), 0.0, std::cos(boom_angle)) * lee_side;
	if (is_jib) {
		// NOTE: lee_side is ALREADY the sheeted side (for "bak", boat_physics sets lee_jib to windward!).
		// In "bak" mode the wind hits the windward-sheeted jib and bellies it toward the leeward side (-lee_side).
		double jib_fill_side = jib_mode == "bak" ? -lee_side : lee_side;
		sail_n_lee = Vector3(std::sin(jib_clew_angle), 0.0, std::cos(jib_clew_angle)) * jib_fill_side;
	}

	double foot_chord = maxf((pos[nu] - pos[0]).length(), 0.3);
	for (int64_t j = 0; j < nv + 1; j++) {
		double v_frac = getal(j) / getal(nv);
		Vector3 luff_row = pos[j * stride];
		Vector3 leech_row = pos[j * stride + nu];
		// Camber per row: perpendicular to THAT row's chord (a twisted-off upper leech keeps its own
		// section shape) and scaled with that row's chord length (same camber/chord ratio as the foot).
		Vector3 row_chord = leech_row - luff_row;
		double row_len = Vector2(row_chord.x, row_chord.z).length();
		Vector3 row_n = sail_n_lee;
		if (row_len > 0.15) {
			row_n = Vector3(-row_chord.z, 0.0, row_chord.x) / row_len;
			if (row_n.dot(sail_n_lee) < 0.0) {
				row_n = -row_n;
			}
		}
		double row_depth = camber_depth * clampf(row_len / foot_chord, 0.0, 1.2);
		for (int64_t i = 0; i < nu + 1; i++) {
			int64_t idx = j * stride + i;
			if (pinned[idx] == 1) {
				continue;
			}
			double u_frac = getal(i) / getal(nu);
			Vector3 cur = pos[idx];
			Vector3 vel = (cur - prev_pos[idx]) * damping;
			Vector3 f_tot = node_force[idx];

			// Broadseaming + leech batten camber shape force (stronger in battened aft panels u >= 0.38,
			// soft in the unbattened luff u < 0.38 so the front freely inverts/luffs when Δp drops!)
			Vector3 base_chord_pt = luff_row.lerp(leech_row, u_frac);
			double airfoil_prof = std::sin(GD_PI * std::pow(u_frac, 0.72)) * (0.35 + 0.65 * std::sin(GD_PI * clampf(v_frac * 0.85 + 0.12, 0.05, 0.95)));
			Vector3 target_pt = base_chord_pt + row_n * (row_depth * airfoil_prof);

			// Jib lead car aft opens upper jib leech twist (widens upper slot); forward closes upper leech!
			if (is_jib && jib_mode != "los" && i == nu && j >= 1) {
				double twist_off = lerpf(-0.07, 0.18, jib_lead) * v_frac * lee_side;
				target_pt.z += twist_off;
			}

			double lf = node_luff[idx] / maxf(node_w[idx], 1.0);
			double batten_k = ((u_frac >= 0.38 && !is_jib) ? 14.0 : 4.0) * (1.0 - 0.80 * lf);
			f_tot += (target_pt - cur) * batten_k;

			// Local aerodynamic luffing flutter (ONLY where this specific part of the sail has low/unstable pressure!)
			if (lf > 0.15) {
				double phase = sim_t * (17.0 + 3.0 * v_frac) - u_frac * 9.5 + v_frac * 3.8;
				// Flapping cloth sees a pressure swing of about half the dynamic pressure (dCp ~ 0.5), so the
				// shaking force scales with q * area, not a fixed 7.5 N that dwarfed the real sail load.
				double wave_amp = lf * lf * 0.5 * node_qa[idx] * (0.35 + 0.65 * std::sin(GD_PI * clampf(u_frac, 0.05, 0.95)));
				f_tot += wind_perp * lee_side * (std::sin(phase) * wave_amp);
			}

			f_tot.y -= node_weight;

			Vector3 acc = f_tot * inv_mass;
			double acc_l = acc.length();
			if (acc_l > 45.0) {
				acc *= 45.0 / acc_l;
			}

			prev_pos[idx] = cur;
			pos[idx] = cur + vel + acc * dt2;
		}
	}

	// ---- 4. Constraint projection (PBD: tension-only cloth springs + jib sheet rope to lead car) ----
	// Jib fairlead point on side-deck coaming (fok-leioog fore/aft: 0 = forward/steep leech, 1 = aft/open twist)
	// Positioned at z = ±0.56 m (inboard rail) with min_rope = 0.24 m so sheet=0 trims jib cleanly to ~19°!
	double jib_lead_side = lee_side;
	Vector3 lead_pt = lead_punt(jib_lead, jib_lead_side);
	jib_lead_pt = lead_pt;
	// Sheet length from the lead on the gunwale (measured with the lead in its base position, the shroud eye):
	// sheet 0..1 gives the same jib angles as before (about 21 deg - the gunwale line - to 68 deg).
	double rope_len = sheet_length(sheet_norm);
	bool jib_rope_taut = false;

	// Randen op een rij: horizontaal, verticaal, dan de twee diagonalen per vak (_leg_randen).
	// Tension-only: cloth resists stretching (d > rest_len), allows slack/buckling (d < rest_len)!
	int64_t n_rand = _rand_a.size();
	PackedFloat32Array rust;
	rust.resize(n_rand);
	for (int64_t e = 0; e < n_rand; e++) {
		int64_t b = _rand_bron[e];
		if (_rand_soort[e] == 0) {
			rust[e] = rest_u[b];
		} else if (_rand_soort[e] == 1) {
			rust[e] = rest_v[b];
		} else if (_rand_soort[e] == 2) {
			rust[e] = rest_d1[b];
		} else {
			rust[e] = rest_d2[b];
		}
	}

	for (int64_t _iter = 0; _iter < 6; _iter++) {
		for (int64_t e = 0; e < n_rand; e++) {
			int64_t ia = _rand_a[e];
			int64_t ib = _rand_b[e];
			Vector3 pa = pos[ia];
			Vector3 pb = pos[ib];
			double d = pa.distance_to(pb);
			double rest_len = rust[e];
			if (d <= rest_len || d < 1e-6) {
				continue;
			}
			Vector3 corr = (pb - pa) * ((d - rest_len) / d * (_rand_soort[e] < 2 ? 0.85 : 0.35));
			if (_rand_vast[e] == 0) {
				pos[ia] = pa + corr * 0.5;
				pos[ib] = pb - corr * 0.5;
			} else if (_rand_vast[e] == 1) {
				pos[ib] = pb - corr;
			} else if (_rand_vast[e] == 2) {
				pos[ia] = pa + corr;
			}
		}

		// Jib clew sheet rope constraint to movable gunwale fairlead car!
		if (is_jib) {
			int64_t clew_idx = nu;  // j = 0, i = nu
			// Two jib sheets, one through each shroud lead. "Bak" is no special shape: the crew hauls the
			// OTHER (windward) sheet, so lead_pt is on the windward side (jib_lead_side = the sheeted side)
			// and the same rope of length rope_len holds the clew there. Ease it and the jib can blow back.
			if (jib_mode != "los") {
				Vector3 c_p = pos[clew_idx];
				Vector3 to_c = c_p - lead_pt;
				double d = to_c.length();
				if (d > rope_len && d > 1e-5) {
					pos[clew_idx] = lead_pt + to_c * (rope_len / d);
					jib_rope_taut = true;
				}
			}
			// Keep jib clew above deck & behind forestay
			pos[clew_idx].y = maxf(pos[clew_idx].y, 0.72);
		}

		// Keep mainsail leech nodes cleanly behind mast (no wrapping through mast)
		if (!is_jib) {
			for (int64_t j = 1; j < nv; j++) {
				for (int64_t i = 1; i < nu + 1; i++) {
					int64_t idx = j * stride + i;
					if (pos[idx].x > mast_x + 0.03) {
						pos[idx].x = mast_x + 0.03;
					}
				}
			}
		}
	}

	// ---- 5. Export live cloth node velocities (for two-way FSI in SailVLM) & jib sheet tension ----
	double inv_dt = 1.0 / dt_c;
	for (int64_t k = 0; k < n_nodes; k++) {
		Vector3 v_n = (pos[k] - old_pos[k]) * inv_dt;
		double vl = v_n.length();
		if (vl > 4.0) {
			v_n *= 4.0 / vl;
		}
		node_vel[k] = v_n;
	}

	if (is_jib) {
		Vector3 c_p = pos[nu];
		Vector3 rel = c_p - jib_tack;
		jib_clew_angle = std::atan2(rel.z, maxf(0.1, -rel.x));
		// Physical jib sheet tension (N): ~65% of jib aerodynamic load carried by clew when sheet is taut
		double target_t_jib = 0.0;
		if (jib_mode != "los") {
			double rope_dist = c_p.distance_to(lead_pt);
			double taut_frac = jib_rope_taut ? 1.0 : clampf(1.0 - (rope_len - rope_dist) / 0.12, 0.0, 1.0);
			target_t_jib = vlm.jib_force.length() * 0.65 * taut_frac;
		}
		jib_sheet_tension_N += (target_t_jib - jib_sheet_tension_N) * minf(1.0, dt_c * 10.0);
	}
}

// Hoe ver (graden) de giek uit het midden kan bij deze stand van de grootschoot.
double SailCloth::giek_hoek(double s) {
	double gewoon = lerpf(8.0, 80.0, maxf(s, STRAK));
	return s >= STRAK ? gewoon : lerpf(GIEK_STRAK_GR, gewoon, maxf(s, 0.0) / STRAK);
}

double SailCloth::_gijp_duw(double wind_naar, double wind_nm) {
	double giek = rad_to_deg(boom_angle);
	if (180.0 - absf(rad_to_deg(wind_naar)) > GIJP_KOERS_GR) {  // 180 = de wind waait recht naar de boeg
		_gijp_naar = 0.0;
	} else if (absf(giek) < GIJP_MIDDEN_GR && _gijp_naar == 0.0) {
		_gijp_naar = -_giek_kant;
	} else if (giek * _gijp_naar > GIJP_KLAAR_GR) {
		_gijp_naar = 0.0;
	}
	if (absf(giek) > GIJP_MIDDEN_GR * 2.0) {
		_giek_kant = signf(giek);
	}
	return _gijp_naar * minf(GIJP_DUW_NM + maxf(0.0, -wind_nm * _gijp_naar), GIJP_DUW_MAX_NM);
}

const Variant SailCloth::SCHOOT_LENGTE = Variant::lijst({Variant::lijst({0.0, 0.94}), Variant::lijst({0.2, 0.975}), Variant::lijst({0.3, 1.043}), Variant::lijst({0.4, 1.128}), Variant::lijst({0.5, 1.226}), Variant::lijst({0.6, 1.333}), Variant::lijst({0.8, 1.568}), Variant::lijst({1.0, 1.819})});

const Variant SailCloth::SCHOOT_HOEK = Variant::lijst({Variant::lijst({0.0, 21.4}), Variant::lijst({0.2, 27.4}), Variant::lijst({0.3, 33.0}), Variant::lijst({0.4, 39.2}), Variant::lijst({0.5, 44.2}), Variant::lijst({0.6, 49.1}), Variant::lijst({0.8, 58.7}), Variant::lijst({1.0, 68.3})});

// The clew rotates around the actual inclined luff, just as in _reset_jib_geometry.
// Use the shortest distance on that arc as the limit for SCHOOT_HOEK (the sheet cannot
// pull the clew past its own lead).
void SailCloth::build_sheet_table() {
	sheet_table = Variant::lijst({});
	if (!is_jib) {
		return;
	}
	Vector3 foot = jib_clew_ref - jib_tack;
	Vector3 axis = jib_tack.direction_to(jib_head);
	Vector3 lead = lead_punt(0.45, 1.0);
	double d_min = 1e9;
	for (int64_t k = 0; k < 901; k++) {
		double th = deg_to_rad(getal(k) * 0.1);
		Vector3 c = jib_tack + foot.rotated(axis, th);
		d_min = minf(d_min, c.distance_to(lead));
	}
	for (Variant e : SCHOOT_HOEK) {
		double th = deg_to_rad(getal(e[1]));
		Vector3 c = jib_tack + foot.rotated(axis, th);
		sheet_table.append(Variant::lijst({getal(e[0]), maxf(c.distance_to(lead), d_min + 0.02)}));
	}
	for (int64_t k = 1; k < sheet_table.size(); k++) {
		sheet_table[k][1] = maxf(getal(sheet_table[k][1]), getal(sheet_table[k - 1][1]) + 0.005);
	}
}

double SailCloth::sheet_length(double s) {
	Variant tab = sheet_table.size() >= 2 ? sheet_table : SCHOOT_LENGTE;
	Variant a = tab[0];
	for (int64_t k = 1; k < tab.size(); k++) {
		Variant b = tab[k];
		if (s <= getal(b[0])) {
			return lerpf(getal(a[1]), getal(b[1]), clampf((s - getal(a[0])) / (getal(b[0]) - getal(a[0])), 0.0, 1.0));
		}
		a = b;
	}
	return getal(a[1]);
}

// Jib sheet lead on the gunwale: at jib_lead 0.45 the shroud eye, 0 = 0.54 m forward, 1 = 0.66 m aft,
// always on the line of the gunwale (same height and inset from its outer edge as the eye).
Vector3 SailCloth::lead_punt(double lead, double side) {
	double x = lead_oog.x + (0.45 - lead) * 1.2;
	if (dolboord.size() < 2) {
		return Vector3(x, lead_oog.y, side * lead_oog.z);
	}
	Vector3 g0 = _dolboord_op(lead_oog.x);
	Vector3 g = _dolboord_op(x);
	return Vector3(x, g.y + (lead_oog.y - g0.y), side * (g.z + (lead_oog.z - g0.z)));
}

Vector3 SailCloth::_dolboord_op(double x) {
	Variant a = dolboord[0];
	if (x <= getal(a[0])) {
		return Vector3(x, getal(a[1]), getal(a[2]));
	}
	for (int64_t k = 1; k < dolboord.size(); k++) {
		Variant b = dolboord[k];
		if (x <= getal(b[0])) {
			double f = (x - getal(a[0])) / (getal(b[0]) - getal(a[0]));
			return Vector3(x, lerpf(getal(a[1]), getal(b[1]), f), lerpf(getal(a[2]), getal(b[2]), f));
		}
		a = b;
	}
	return Vector3(x, getal(a[1]), getal(a[2]));
}

// Randen van het doek in de volgorde waarin step_cloth ze oplost. Randen met twee vaste einden bewegen nooit en
// doen niet mee.
void SailCloth::_leg_randen() {
	_rand_a.clear();
	_rand_b.clear();
	_rand_bron.clear();
	_rand_soort.clear();
	_rand_vast.clear();
	int64_t stride = nu + 1;
	for (int64_t j = 0; j < nv + 1; j++) {
		for (int64_t i = 0; i < nu; i++) {
			_nieuwe_rand(j * stride + i, j * stride + i + 1, 0, j * nu + i);
		}
	}
	for (int64_t j = 0; j < nv; j++) {
		for (int64_t i = 0; i < nu + 1; i++) {
			_nieuwe_rand(j * stride + i, (j + 1) * stride + i, 1, j * stride + i);
		}
	}
	for (int64_t j = 0; j < nv; j++) {
		for (int64_t i = 0; i < nu; i++) {
			_nieuwe_rand(j * stride + i, (j + 1) * stride + i + 1, 2, j * nu + i);
			_nieuwe_rand(j * stride + i + 1, (j + 1) * stride + i, 3, j * nu + i);
		}
	}
}

void SailCloth::_nieuwe_rand(int64_t a, int64_t b, int64_t soort, int64_t bron) {
	int64_t vast = pinned[a] + 2 * pinned[b];
	if (vast == 3) {
		return;
	}
	_rand_a.append(a);
	_rand_b.append(b);
	_rand_soort.append(soort);
	_rand_bron.append(bron);
	_rand_vast.append(vast);
}

}  // namespace zeil
