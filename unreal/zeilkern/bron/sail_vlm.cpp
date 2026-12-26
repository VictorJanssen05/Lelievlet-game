// Gemaakt uit scripts/physics/sail_vlm.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "sail_vlm.h"

namespace zeil {

void SailVLM::configure(int64_t main_nu, int64_t main_nv, int64_t jib_nu, int64_t jib_nv) {
	n_main_u = main_nu;
	n_main_v = main_nv;
	n_jib_u = jib_nu;
	n_jib_v = jib_nv;
	n_main = main_nu * main_nv;
	n_jib = jib_nu * jib_nv;
	n_total = n_main + n_jib;
	n_strips = n_main_v + n_jib_v;

	int64_t n_seg = n_total * 4;
	_seg_ax.resize(n_seg);
	_seg_ay.resize(n_seg);
	_seg_az.resize(n_seg);
	_seg_cr0.resize(n_seg);

	_col_xyz.resize(n_total * 3);
	_bnd_xyz.resize(n_total * 3);
	_bnd_dl.resize(n_total * 3);
	_norm_xyz.resize(n_total * 3);
	_chord_xyz.resize(n_total * 3);
	_area.resize(n_total);
	_chord_len.resize(n_total);
	_panel_sail.resize(n_total);
	_panel_i.resize(n_total);
	_panel_j.resize(n_total);
	_panel_active.resize(n_total);

	_strip_chord_hat.resize(n_strips);
	_strip_norm.resize(n_strips);
	_strip_chord_len.resize(n_strips);
	_strip_camber.resize(n_strips);
	_strip_camber_n.resize(n_strips);
	strip_camber_lee.resize(n_strips);
	strip_fill.resize(n_strips);
	strip_f_sep.resize(n_strips);
	strip_alpha_deg.resize(n_strips);
	for (int64_t s = 0; s < n_strips; s++) {
		strip_f_sep[s] = 1.0;
		strip_alpha_deg[s] = 0.0;
	}

	int64_t nn = n_total * n_total;
	_v_mat.resize(nn);
	_leg_randen();
	_lu.resize(nn);
	_piv.resize(n_total);
	_rhs.resize(n_total);
	_gamma.resize(n_total);
	_gamma_eff.resize(n_total);
	_lu_valid = false;
	_wagner_init = false;

	panel_dp_n.resize(n_total);
	panel_dp_lee.resize(n_total);
	panel_luff.resize(n_total);
	panel_backwind.resize(n_total);
	panel_stall.resize(n_total);
	panel_alpha_deg.resize(n_total);
	panel_wrong_side.resize(n_total);
	panel_point.resize(n_total);
	panel_force.resize(n_total);
	panel_lift_force.resize(n_total);
	panel_drag_force.resize(n_total);
	panel_span_force.resize(n_total);
	panel_decomposition_valid.resize(n_total);
	panel_center.resize(n_total);
	panel_normal.resize(n_total);
	panel_chord_dir.resize(n_total);
	panel_v_eff.resize(n_total);
	panel_tt_windward.resize(n_total);
	panel_tt_leeward.resize(n_total);

	main_chord_dp.resize(n_main_u);
	main_chord_luff.resize(n_main_u);
	main_span_dp.resize(n_main_v);
	slot_downwash_span.resize(n_main_v);
	jib_chord_dp.resize(n_jib_u);

	int64_t idx = 0;
	for (int64_t j = 0; j < n_main_v; j++) {
		for (int64_t i = 0; i < n_main_u; i++) {
			_panel_sail[idx] = static_cast<int32_t>(0);
			_panel_i[idx] = static_cast<int32_t>(i);
			_panel_j[idx] = static_cast<int32_t>(j);
			idx += 1;
		}
	}
	for (int64_t j = 0; j < n_jib_v; j++) {
		for (int64_t i = 0; i < n_jib_u; i++) {
			_panel_sail[idx] = static_cast<int32_t>(1);
			_panel_i[idx] = static_cast<int32_t>(i);
			_panel_j[idx] = static_cast<int32_t>(j);
			idx += 1;
		}
	}
}

// Welke randen de wervelringen delen. Ring (i, j) loopt v0 -> v1 -> v2 -> v3; v0 -> v1 is ook de achterkant van de
// ring ervoor en v1 -> v2 de onderkant van de ring erboven, met de andere draairichting. Alleen het zog achter het
// achterlijk is per strook eigen.
void SailVLM::_leg_randen() {
	_punt_bron.clear();
	_rand_a.clear();
	_rand_b.clear();
	_rand_bron.clear();
	_ring_rand.resize(n_total * 4);
	for (int64_t zeil = 0; zeil < 2; zeil++) {
		int64_t nu = zeil == 0 ? n_main_u : n_jib_u;
		int64_t nv = zeil == 0 ? n_main_v : n_jib_v;
		int64_t begin = zeil == 0 ? 0 : n_main;
		if (zeil == 1) {
			_punt_grens = _punt_bron.size();
			_rand_grens = _rand_a.size();
		}
		int64_t p0 = _punt_bron.size();
		for (int64_t j = 0; j < nv + 1; j++) {
			for (int64_t i = 0; i < nu; i++) {  // v0 van de ring erboven, op de bovenrand v1 van de ring eronder
				_punt_bron.append(j < nv ? (begin + j * nu + i) * 4 : (begin + (nv - 1) * nu + i) * 4 + 1);
			}
		}
		int64_t staand = _rand_a.size();
		for (int64_t j = 0; j < nv; j++) {
			for (int64_t i = 0; i < nu; i++) {
				_nieuwe_rand(p0 + j * nu + i, p0 + (j + 1) * nu + i, (begin + j * nu + i) * 4);
			}
		}
		int64_t liggend = _rand_a.size();
		for (int64_t j = 0; j < nv + 1; j++) {
			for (int64_t i = 0; i < nu - 1; i++) {
				_nieuwe_rand(p0 + j * nu + i, p0 + j * nu + i + 1, j < nv ? (begin + j * nu + i) * 4 + 3 : (begin + (nv - 1) * nu + i) * 4 + 1);
			}
		}
		for (int64_t j = 0; j < nv; j++) {
			for (int64_t i = 0; i < nu; i++) {
				int64_t k = begin + j * nu + i;
				int64_t r = k * 4;
				_ring_rand[r] = static_cast<int32_t>(staand + j * nu + i);
				if (i < nu - 1) {
					_ring_rand[r + 1] = static_cast<int32_t>(liggend + (j + 1) * (nu - 1) + i);
					_ring_rand[r + 2] = static_cast<int32_t>(staand + j * nu + i + 1);
					_ring_rand[r + 3] = static_cast<int32_t>(liggend + j * (nu - 1) + i);
				} else {
					int64_t zog = _punt_bron.size();  // v2 en v3, ver achter het zeil
					_punt_bron.append(r + 2);
					_punt_bron.append(r + 3);
					_ring_rand[r + 1] = static_cast<int32_t>(_nieuwe_rand(p0 + (j + 1) * nu + i, zog, r + 1));
					_ring_rand[r + 2] = static_cast<int32_t>(_nieuwe_rand(zog + 1, zog, r + 2));
					_ring_rand[r + 3] = static_cast<int32_t>(_nieuwe_rand(p0 + j * nu + i, zog + 1, r + 3));
				}
			}
		}
	}
}

int64_t SailVLM::_nieuwe_rand(int64_t a, int64_t b, int64_t bron) {
	_rand_a.append(a);
	_rand_b.append(b);
	_rand_bron.append(bron);
	return _rand_a.size() - 1;
}

void SailVLM::invalidate_cache() {
	_lu_valid = false;
	_wagner_init = false;
	for (int64_t s = 0; s < n_strips; s++) {
		strip_f_sep[s] = 1.0;
	}
}

void SailVLM::_build_sail_panels(const PackedVector3Array& nodes, int64_t nu, int64_t nv, int64_t offset, int64_t strip_offset, const std::function<Vector3(const Vector3&)>& wind_fn, bool active) {
	int64_t stride = nu + 1;

	for (int64_t j = 0; j < nv; j++) {
		// Compute true strip chord line, strip normal, and live FSI mesh camber ratio!
		Vector3 luff_mid = (nodes[j * stride] + nodes[(j + 1) * stride]) * 0.5;
		Vector3 leech_mid = (nodes[j * stride + nu] + nodes[(j + 1) * stride + nu]) * 0.5;
		Vector3 chord_tot = leech_mid - luff_mid;
		double c_tot_len = maxf(chord_tot.length(), 0.15);
		Vector3 c_strip_hat = chord_tot / c_tot_len;
		Vector3 span_mid = ((nodes[(j + 1) * stride] - nodes[j * stride]) + (nodes[(j + 1) * stride + nu] - nodes[j * stride + nu])) * 0.5;
		Vector3 sn_raw = span_mid.cross(chord_tot);
		Vector3 sn_hat = sn_raw.length_squared() > 1e-8 ? sn_raw.normalized() : Vector3(0.0, 0.0, 1.0);
		int64_t mid_i = nu / 2;
		Vector3 belly_pt = (nodes[j * stride + mid_i] + nodes[(j + 1) * stride + mid_i]) * 0.5;
		Vector3 chord_proj = luff_mid + c_strip_hat * ((belly_pt - luff_mid).dot(c_strip_hat));
		double camber_r = clampf(belly_pt.distance_to(chord_proj) / c_tot_len, 0.02, 0.24);
		int64_t s_idx = strip_offset + j;
		_strip_chord_hat[s_idx] = c_strip_hat;
		_strip_norm[s_idx] = sn_hat;
		_strip_chord_len[s_idx] = c_tot_len;
		_strip_camber[s_idx] = camber_r;
		_strip_camber_n[s_idx] = clampf((belly_pt - chord_proj).dot(sn_hat) / c_tot_len, -0.24, 0.24);

		// Per-strip local wake direction: blend local free-stream wind & strip leech exit tangent!
		Vector3 w_loc = wind_fn(leech_mid);
		double w_spd = w_loc.length();
		Vector3 w_hat = w_spd > 0.1 ? (w_loc / w_spd) : c_strip_hat;
		Vector3 wake_dir = (w_hat * 0.65 + c_strip_hat * 0.35).normalized();
		double wx = wake_dir.x * WAKE_LEN;
		double wy = wake_dir.y * WAKE_LEN;
		double wz = wake_dir.z * WAKE_LEN;

		for (int64_t i = 0; i < nu; i++) {
			int64_t k = offset + j * nu + i;
			_panel_active[k] = static_cast<uint8_t>(active ? 1 : 0);
			Vector3 p00 = nodes[j * stride + i];
			Vector3 p10 = nodes[j * stride + i + 1];
			Vector3 p11 = nodes[(j + 1) * stride + i + 1];
			Vector3 p01 = nodes[(j + 1) * stride + i];

			Vector3 c_bot = p10 - p00;
			Vector3 c_top = p11 - p01;
			Vector3 chord = (c_bot + c_top) * 0.5;
			Vector3 span = ((p01 - p00) + (p11 - p10)) * 0.5;
			double c_len = maxf(chord.length(), 0.02);

			double a1 = (p10 - p00).cross(p11 - p00).length() * 0.5;
			double a2 = (p11 - p00).cross(p01 - p00).length() * 0.5;
			double area = maxf(a1 + a2, 1e-4);

			Vector3 n_raw = span.cross(chord);
			double n_len = n_raw.length();
			Vector3 n_vec = n_len > 1e-7 ? (n_raw / n_len) : Vector3(0.0, 0.0, 1.0);
			Vector3 c_hat = chord / c_len;

			Vector3 v0 = p00 + c_bot * 0.25;
			Vector3 v1 = p01 + c_top * 0.25;
			Vector3 v2;
			Vector3 v3;
			if (i < nu - 1) {
				Vector3 p20 = nodes[j * stride + i + 2];
				Vector3 p21 = nodes[(j + 1) * stride + i + 2];
				v2 = p11 + (p21 - p11) * 0.25;
				v3 = p10 + (p20 - p10) * 0.25;
			} else {
				v2 = Vector3(p11.x + wx, p11.y + wy, p11.z + wz);
				v3 = Vector3(p10.x + wx, p10.y + wy, p10.z + wz);
			}

			Variant ring = Variant::lijst({v0, v1, v2, v3});
			int64_t s_base = k * 4;
			for (int64_t seg = 0; seg < 4; seg++) {
				Vector3 sa = ring[seg];
				Vector3 sb = ring[(seg + 1) & 3];
				Vector3 r0 = sb - sa;
				int64_t si = s_base + seg;
				_seg_ax[si] = sa.x;
				_seg_ay[si] = sa.y;
				_seg_az[si] = sa.z;
				_seg_cr0[si] = CORE_R2 * (r0.x * r0.x + r0.y * r0.y + r0.z * r0.z);
			}

			Vector3 col = (p00 + c_bot * 0.75 + p01 + c_top * 0.75) * 0.5;
			Vector3 bnd = (v0 + v1) * 0.5;
			Vector3 dl = v1 - v0;

			int64_t k3 = k * 3;
			_col_xyz[k3] = col.x;
			_col_xyz[k3 + 1] = col.y;
			_col_xyz[k3 + 2] = col.z;
			_bnd_xyz[k3] = bnd.x;
			_bnd_xyz[k3 + 1] = bnd.y;
			_bnd_xyz[k3 + 2] = bnd.z;
			_bnd_dl[k3] = dl.x;
			_bnd_dl[k3 + 1] = dl.y;
			_bnd_dl[k3 + 2] = dl.z;
			_norm_xyz[k3] = n_vec.x;
			_norm_xyz[k3 + 1] = n_vec.y;
			_norm_xyz[k3 + 2] = n_vec.z;
			_chord_xyz[k3] = c_hat.x;
			_chord_xyz[k3 + 1] = c_hat.y;
			_chord_xyz[k3 + 2] = c_hat.z;

			_area[k] = area;
			_chord_len[k] = c_len;
			panel_center[k] = bnd;
			panel_normal[k] = n_vec;
			panel_chord_dir[k] = c_hat;
		}
	}
}

// Decompose a panel resultant into orthogonal lift, drag and spanwise components.
// relative_air_velocity uses the solver's force convention: viscous drag is parallel to it.
// Returns valid=false when the flow/span basis is degenerate; the original force is never altered.
Variant SailVLM::decompose_panel_force(const Vector3& force, const Vector3& relative_air_velocity, const Vector3& span_direction, const Vector3& panel_normal_dir) {
	double speed_sq = relative_air_velocity.length_squared();
	if (speed_sq < 1e-10) {
		return Variant::boek({{"valid", false}, {"lift", Vector3::ZERO}, {"drag", Vector3::ZERO}, {"span", Vector3::ZERO}});
	}
	Vector3 drag_dir = relative_air_velocity / std::sqrt(speed_sq);
	Vector3 span_perp = span_direction - drag_dir * span_direction.dot(drag_dir);
	if (span_perp.length_squared() < 1e-10) {
		span_perp = panel_normal_dir - drag_dir * panel_normal_dir.dot(drag_dir);
	}
	if (span_perp.length_squared() < 1e-10) {
		return Variant::boek({{"valid", false}, {"lift", Vector3::ZERO}, {"drag", Vector3::ZERO}, {"span", Vector3::ZERO}});
	}
	Vector3 span_dir = span_perp.normalized();
	Vector3 lift_dir = drag_dir.cross(span_dir).normalized();
	Vector3 drag_force = drag_dir * force.dot(drag_dir);
	Vector3 lift_force = lift_dir * force.dot(lift_dir);
	Vector3 span_force = span_dir * force.dot(span_dir);
	return Variant::boek({{"valid", true}, {"lift", lift_force}, {"drag", drag_force}, {"span", span_force}});
}

bool SailVLM::pivot_is_usable(double pivot, double matrix_scale) {
	if (pivot != pivot || absf(pivot) > AIC_MAX_ABS_VALUE) {
		return false;
	}
	return absf(pivot) > maxf(AIC_PIVOT_ABS_TOL, matrix_scale * AIC_PIVOT_REL_TOL);
}

void SailVLM::_rebuild_aic_and_lu() {
	_lu_valid = false;
	aic_failure_reason = "";
	aic_min_pivot = GD_INF;
	aic_max_pivot = 0.0;
	aic_pivot_ratio = 0.0;
	double matrix_scale = 0.0;
	int64_t n = n_total;
	_v_mat.fill(Vector3::ZERO);
	_lu.fill(0.0);
	// Alleen de punten en randen van zeilen die staan
	bool groot = _panel_active[0] != 0;
	bool fok = n_jib > 0 ? _panel_active[n_main] != 0 : false;
	int64_t r_van = groot ? 0 : _rand_grens;
	int64_t r_tot = fok ? _rand_a.size() : _rand_grens;
	int64_t p_van = groot ? 0 : _punt_grens;
	int64_t p_tot = fok ? _punt_bron.size() : _punt_grens;
	int64_t m_van = groot ? 0 : n_main;
	int64_t m_tot = fok ? n : n_main;
	int64_t n_punt = _punt_bron.size();
	int64_t n_rand = _rand_a.size();
	_punt.resize(n_punt);
	_rand_r0.resize(n_rand);
	_rand_kern.resize(n_rand);
	for (int64_t q = p_van; q < p_tot; q++) {
		int64_t si = _punt_bron[q];
		_punt[q] = Vector3(_seg_ax[si], _seg_ay[si], _seg_az[si]);
	}
	for (int64_t e = r_van; e < r_tot; e++) {
		_rand_r0[e] = _punt[_rand_b[e]] - _punt[_rand_a[e]];
		_rand_kern[e] = _seg_cr0[_rand_bron[e]];
	}
	// Per paneel: vector en richting naar elk hoekpunt, en naar zijn spiegelbeeld onder water (s...)
	PackedVector3Array arm;
	arm.resize(n_punt);
	PackedVector3Array naar;
	naar.resize(n_punt);
	PackedVector3Array s_arm;
	s_arm.resize(n_punt);
	PackedVector3Array s_naar;
	s_naar.resize(n_punt);
	PackedVector3Array snelheid;
	snelheid.resize(n_rand);
	for (int64_t k = 0; k < n; k++) {
		int64_t row_k = k * n;
		if (_panel_active[k] == 0) {
			_lu[row_k + k] = 1.0;
			continue;
		}
		int64_t k3 = k * 3;
		Vector3 p = Vector3(_col_xyz[k3], _col_xyz[k3 + 1], _col_xyz[k3 + 2]);
		Vector3 normaal = Vector3(_norm_xyz[k3], _norm_xyz[k3 + 1], _norm_xyz[k3 + 2]);
		for (int64_t q = p_van; q < p_tot; q++) {
			Vector3 d = p - _punt[q];
			arm[q] = d;
			naar[q] = d.normalized();
			d.y = p.y + _punt[q].y;
			s_arm[q] = d;
			s_naar[q] = d.normalized();
		}
		for (int64_t e = r_van; e < r_tot; e++) {
			int64_t ia = _rand_a[e];
			int64_t ib = _rand_b[e];
			double kr = _rand_kern[e];
			Vector3 v = Vector3::ZERO;
			Vector3 c = arm[ia].cross(arm[ib]);
			double noemer = c.length_squared() + kr;
			if (noemer > 1e-10) {
				v = c * (INV_4PI * _rand_r0[e].dot(naar[ia] - naar[ib]) / noemer);
			}
			// Katz & Plotkin Ch. 12: Water-surface mirror image plane (y = 0) seals deck/boom endplate!
			c = s_arm[ia].cross(s_arm[ib]);
			noemer = c.length_squared() + kr;
			if (noemer > 1e-10) {
				Vector3 s_r0 = _rand_r0[e];
				s_r0.y = -s_r0.y;
				v -= c * (INV_4PI * s_r0.dot(s_naar[ia] - s_naar[ib]) / noemer);
			}
			snelheid[e] = v;
		}

		for (int64_t m = m_van; m < m_tot; m++) {
			int64_t idx = row_k + m;
			int64_t r = m * 4;
			Vector3 v = snelheid[_ring_rand[r]] + snelheid[_ring_rand[r + 1]] - snelheid[_ring_rand[r + 2]] - snelheid[_ring_rand[r + 3]];
			_v_mat[idx] = v;
			double aic_value = v.dot(normaal);
			if (aic_value != aic_value || absf(aic_value) > AIC_MAX_ABS_VALUE) {
				aic_failure_count += 1;
				aic_failure_reason = tekst_met("Niet-eindige AIC-coëfficiënt in rij %d, kolom %d", k, m);
				return;
			}
			_lu[idx] = aic_value;
			matrix_scale = maxf(matrix_scale, absf(aic_value));
		}
	}

	for (int64_t i = 0; i < n; i++) {
		_piv[i] = static_cast<int32_t>(i);
	}
	for (int64_t k = 0; k < n; k++) {
		int64_t max_row = k;
		double max_val = absf(_lu[k * n + k]);
		for (int64_t i = k + 1; i < n; i++) {
			double v = absf(_lu[i * n + k]);
			if (v > max_val) {
				max_val = v;
				max_row = i;
			}
		}
		double pivot_tol = maxf(AIC_PIVOT_ABS_TOL, matrix_scale * AIC_PIVOT_REL_TOL);
		if (max_val != max_val || max_val > AIC_MAX_ABS_VALUE || max_val <= pivot_tol) {
			aic_failure_count += 1;
			aic_failure_reason = tekst_met("Singuliere/ongunstige AIC-pivot %d (%.3e; grens %.3e)", k, max_val, pivot_tol);
			aic_pivot_ratio = 0.0;
			return;
		}
		aic_min_pivot = minf(aic_min_pivot, max_val);
		aic_max_pivot = maxf(aic_max_pivot, max_val);
		if (max_row != k) {
			int64_t tp = _piv[k];
			_piv[k] = static_cast<int32_t>(_piv[max_row]);
			_piv[max_row] = static_cast<int32_t>(tp);
			int64_t rk = k * n;
			int64_t rm = max_row * n;
			for (int64_t j = 0; j < n; j++) {
				double tmp = _lu[rk + j];
				_lu[rk + j] = _lu[rm + j];
				_lu[rm + j] = tmp;
			}
		}
		int64_t rk = k * n;
		double inv_p = 1.0 / _lu[rk + k];
		for (int64_t i = k + 1; i < n; i++) {
			int64_t ri = i * n;
			double f = _lu[ri + k] * inv_p;
			_lu[ri + k] = f;
			if (absf(f) < 1e-12) {
				continue;
			}
			for (int64_t j = k + 1; j < n; j++) {
				_lu[ri + j] -= f * _lu[rk + j];
			}
		}
	}
	aic_pivot_ratio = aic_min_pivot / maxf(aic_max_pivot, AIC_PIVOT_ABS_TOL);
	_lu_valid = true;
}

bool SailVLM::_solve_lu() {
	int64_t n = n_total;
	for (int64_t i = 0; i < n; i++) {
		double sum = _rhs[_piv[i]];
		int64_t ri = i * n;
		for (int64_t j = 0; j < i; j++) {
			sum -= _lu[ri + j] * _gamma[j];
		}
		_gamma[i] = sum;
	}
	for (int64_t i = n - 1; i > -1; i--) {
		double sum = _gamma[i];
		int64_t ri = i * n;
		for (int64_t j = i + 1; j < n; j++) {
			sum -= _lu[ri + j] * _gamma[j];
		}
		double diag = _lu[ri + i];
		if (!(pivot_is_usable(absf(diag), aic_max_pivot))) {
			_lu_valid = false;
			aic_failure_count += 1;
			aic_failure_reason = tekst_met("Ongeldige diagonaal tijdens terugsubstitutie (rij %d)", i);
			return false;
		}
		_gamma[i] = sum / diag;
		if (_gamma[i] != _gamma[i] || absf(_gamma[i]) > AIC_MAX_ABS_VALUE) {
			_lu_valid = false;
			aic_failure_count += 1;
			aic_failure_reason = tekst_met("Niet-eindige circulatie in paneel %d", i);
			return false;
		}
	}
	return true;
}

// Exact 3D Biot-Savart total velocity at ANY point in boat-local space (used for 3D slot streamlines & windvane upwash!).
Vector3 SailVLM::eval_velocity_at(const Vector3& pt, const Vector3& v_free) {
	if (!_lu_valid) {
		return v_free;
	}
	// Sterkte per rand: de ringen aan weerskanten draaien er tegen elkaar in
	PackedFloat32Array sterkte;
	sterkte.resize(_rand_a.size());
	for (int64_t m = 0; m < n_total; m++) {
		if (_panel_active[m] == 0) {
			continue;
		}
		double gm = _gamma_eff[m];
		int64_t r = m * 4;
		sterkte[_ring_rand[r]] += gm;
		sterkte[_ring_rand[r + 1]] += gm;
		sterkte[_ring_rand[r + 2]] -= gm;
		sterkte[_ring_rand[r + 3]] -= gm;
	}
	Vector3 v = v_free;
	for (int64_t e = 0; e < sterkte.size(); e++) {
		double gm = sterkte[e];
		if (absf(gm) < 1e-6) {
			continue;
		}
		Vector3 r1 = pt - _punt[_rand_a[e]];
		Vector3 r2 = pt - _punt[_rand_b[e]];
		Vector3 c = r1.cross(r2);
		double noemer = c.length_squared() + _rand_kern[e] * 1.6;
		if (noemer < 1e-10) {
			continue;
		}
		v += c * (gm * INV_4PI * _rand_r0[e].dot(r1.normalized() - r2.normalized()) / noemer);
	}
	return v;
}

// Solve coupled 3D VLM with Kirchhoff–Leishman–Beddoes trailing-edge separation, Goman–Khrabrov
// state-space stall lag, Wagner indicial circulation lag, Wilkinson mast bubble, and Viola LE suction.
void SailVLM::solve(const PackedVector3Array& main_nodes, const PackedVector3Array& jib_nodes, const std::function<Vector3(const Vector3&)>& wind_fn, const Vector3& cg_local, double mast_x, double lee_side_main, double lee_side_jib, bool jib_active, const std::string& jib_mode, bool rebuild_aic, const PackedVector3Array& main_node_vel, const PackedVector3Array& jib_node_vel, double dt_vlm, bool main_active) {
	int64_t n = n_total;
	bool use_jib = jib_active && jib_mode != "los";
	bool need_lu = rebuild_aic || !_lu_valid || (_panel_active[0] != 0) != main_active || (_panel_active[n_main] != 0) != use_jib;
	if (need_lu) {
		_build_sail_panels(main_nodes, n_main_u, n_main_v, 0, 0, wind_fn, main_active);
		_build_sail_panels(jib_nodes, n_jib_u, n_jib_v, n_main, n_main_v, wind_fn, jib_active && jib_mode != "los");
		_rebuild_aic_and_lu();
		if (!_lu_valid) {
			return;
		}
	}

	bool has_m_vel = main_node_vel.size() == (n_main_u + 1) * (n_main_v + 1);
	bool has_j_vel = jib_node_vel.size() == (n_jib_u + 1) * (n_jib_v + 1);

	// Wilkinson (1984): Jib slot downwash shrinks the round 95 mm wooden mast separation bubble!
	bool slot_active = jib_active && jib_mode == "normal";
	mast_bubble_deficit = slot_active ? lerpf(0.11, 0.03, clampf(slot_downwash_main_deg / 3.2, 0.0, 1.0)) : 0.11;

	// Wind shadow of a separated mainsail (the potential-flow VLM cannot see a separated wake).
	// Behind a sail with separated flow (a run, the main square to the wind) the air is slowed: the
	// near wake of a flat plate normal to the flow keeps ~0.4 U (Hoerner, Fluid-Dynamic Drag 3-14), so
	// the deficit is ~0.6 U, spreading ~0.15 x distance. A jib in that wake gets little wind; held out
	// on the other side ("fok over", goosewinged) it is out of the shadow. Attached flow (close-hauled)
	// has no such wake: the slot effect is already in the coupled VLM, so the deficit scales with the
	// separated share of the main from the last step.
	double main_sep = 0.0;
	for (int64_t s = 0; s < n_main_v; s++) {
		main_sep += 1.0 - clampf(strip_f_sep[s], 0.0, 1.0);
	}
	main_sep /= maxf(getal(n_main_v), 1.0);
	bool shadow_on = main_sep > 0.05 && jib_active && n_main > 0;
	Vector3 w_m = Vector3::ZERO;
	double cell_m = 0.0;
	if (shadow_on) {
		Vector3 c_m = Vector3::ZERO;
		for (int64_t km = 0; km < n_main; km++) {
			c_m += Vector3(_col_xyz[km * 3], _col_xyz[km * 3 + 1], _col_xyz[km * 3 + 2]);
		}
		c_m /= getal(n_main);
		Vector3 wv = wind_fn(c_m);
		w_m = wv.length() > 0.3 ? wv.normalized() : Vector3::ZERO;
		cell_m = std::sqrt(8.15 / getal(n_main));  // main panel size (m)
		shadow_on = w_m != Vector3::ZERO;
	}

	// Pass 1: Evaluate true 3D apparent wind MINUS live FSI cloth velocity & mast bubble wake
	PackedVector3Array v_inf;
	v_inf.resize(n);
	for (int64_t k = 0; k < n; k++) {
		int64_t k3 = k * 3;
		Vector3 vi = wind_fn(Vector3(_col_xyz[k3], _col_xyz[k3 + 1], _col_xyz[k3 + 2]));
		bool is_main = (_panel_sail[k] == 0);
		int64_t pi = _panel_i[k];
		int64_t pj = _panel_j[k];
		if (is_main && has_m_vel) {
			int64_t st = n_main_u + 1;
			Vector3 vp = (main_node_vel[pj * st + pi] + main_node_vel[pj * st + pi + 1] + main_node_vel[(pj + 1) * st + pi] + main_node_vel[(pj + 1) * st + pi + 1]) * 0.25;
			vi -= vp * 0.60;
		} else if ((!is_main) && has_j_vel) {
			int64_t st = n_jib_u + 1;
			Vector3 vp = (jib_node_vel[pj * st + pi] + jib_node_vel[pj * st + pi + 1] + jib_node_vel[(pj + 1) * st + pi] + jib_node_vel[(pj + 1) * st + pi + 1]) * 0.25;
			vi -= vp * 0.60;
		}
		if (is_main && pi == 0) {
			vi *= (1.0 - mast_bubble_deficit);
		}
		if (shadow_on && !is_main) {
			Vector3 p_k = Vector3(_col_xyz[k3], _col_xyz[k3 + 1], _col_xyz[k3 + 2]);
			double s_max = 0.0;
			for (int64_t km = 0; km < n_main; km++) {
				Vector3 d = p_k - Vector3(_col_xyz[km * 3], _col_xyz[km * 3 + 1], _col_xyz[km * 3 + 2]);
				double along = d.dot(w_m);
				if (along <= 0.05 || along > 8.0) {
					continue;
				}
				double lat = (d - w_m * along).length();
				double hw = cell_m * 0.5 + 0.15 * along;
				s_max = maxf(s_max, std::exp(-(lat * lat) / (hw * hw)));
			}
			vi *= 1.0 - 0.6 * main_sep * s_max;
		}
		v_inf[k] = vi;
		if (_panel_active[k] == 0) {
			_rhs[k] = 0.0;
		} else {
			_rhs[k] = -(vi.x * _norm_xyz[k3] + vi.y * _norm_xyz[k3 + 1] + vi.z * _norm_xyz[k3 + 2]);
		}
	}

	if (!_solve_lu()) {
		return;
	}

	// Unsteady Wagner indicial circulation lag (Katz & Plotkin): Γ_eff relaxes over convective time τ_w = 0.26 * c / U
	if (!_wagner_init) {
		for (int64_t k = 0; k < n; k++) {
			_gamma_eff[k] = _gamma[k];
		}
		_wagner_init = true;
	} else {
		for (int64_t k = 0; k < n; k++) {
			if (_panel_active[k] == 0) {
				_gamma_eff[k] = 0.0;
				continue;
			}
			int64_t s_idx = (_panel_sail[k] == 0) ? _panel_j[k] : (n_main_v + _panel_j[k]);
			double spd_k = maxf(v_inf[k].length(), 0.8);
			double tau_w = 0.24 * _strip_chord_len[s_idx] / spd_k;
			double alpha_w = minf(1.0, dt_vlm / maxf(tau_w, 0.025));
			_gamma_eff[k] += (_gamma[k] - _gamma_eff[k]) * alpha_w;
		}
	}

	PackedFloat32Array circulation = _gamma_eff.duplicate();
	for (int64_t s = 0; s < n_strips; s++) {
		bool is_m = s < n_main_v;
		// Limit opposing circulation spikes on folded cloth. Integrate |dGamma|
		// over the chord so refinement alone does not raise the load budget.
		int64_t count = is_m ? n_main_u : n_jib_u;
		int64_t start = is_m ? s * count : n_main + (s - n_main_v) * count;
		double variation = 0.0;
		double last = 0.0;
		for (int64_t i = 0; i < count; i++) {
			double g = _gamma_eff[start + i];
			variation += absf(g - last);
			last = g;
		}
		double spd_st = v_inf[start].length();
		// Empirical envelope on the sum of absolute section loads. At
		// greater incidence allow more circulation before separation.
		double cross_flow = absf(v_inf[start].dot(_strip_norm[s])) / maxf(spd_st, 0.1);
		double budget = lerpf(1.12, 2.0, EnvState::smooth_step(0.10, 0.38, cross_flow));
		double limit = 0.5 * budget * spd_st * _strip_chord_len[s];
		double recovery = minf(1.0, limit / maxf(variation, 1e-5));
		for (int64_t i = 0; i < count; i++) {
			circulation[start + i] *= recovery;
		}
	}

	// Circulation the OTHER sail feels. A stalled sail keeps only part of the bound circulation of the attached
	// solution: Kirchhoff, CN / CN_attached = ((1 + sqrt(f)) / 2)^2 (Leishman 2006, eq. 8.66), a quarter when the
	// flow has fully let go. Counted from the stall point (f = 0.7, see f_st below): up to there the circulation
	// still grows with the angle. A jib that draws normally keeps its full slot effect on the main: the polar
	// speeds are tuned with it. A backed jib has no slot. The sail's own load already
	// used this factor, the induced speed on the other sail did not: a stalled main (broad reach) blew 35-50%
	// extra dynamic pressure into a backed jib and lost its own, and the jib held the bow off the wind.
	PackedFloat32Array gamma_far = circulation.duplicate();
	for (int64_t s = 0; s < n_strips; s++) {
		bool is_m = s < n_main_v;
		int64_t count = is_m ? n_main_u : n_jib_u;
		int64_t start = is_m ? s * count : n_main + (s - n_main_v) * count;
		if (!is_m && slot_active) {
			continue;
		}
		double bound = std::pow(0.5 * (1.0 + std::sqrt(clampf(strip_f_sep[s] / 0.7, 0.0, 1.0))), 2.0);
		for (int64_t i = 0; i < count; i++) {
			gamma_far[start + i] *= bound;
		}
	}

	// Pass 2: Compute cross-sail Biot-Savart induced velocities & update Kirchhoff–Goman–Khrabrov strip separation f_sep(j)!
	PackedVector3Array v_cross_arr;
	v_cross_arr.resize(n);
	PackedVector3Array v_self_arr;
	v_self_arr.resize(n);
	PackedVector3Array strip_v_sum;
	strip_v_sum.resize(n_strips);
	PackedFloat32Array strip_dn_sum;
	strip_dn_sum.resize(n_strips);
	PackedFloat32Array strip_load;
	strip_load.resize(n_strips);
	PackedInt32Array strip_cnt;
	strip_cnt.resize(n_strips);

	for (int64_t k = 0; k < n; k++) {
		if (_panel_active[k] == 0) {
			v_cross_arr[k] = Vector3::ZERO;
			v_self_arr[k] = Vector3::ZERO;
			continue;
		}
		Vector3 vc = Vector3::ZERO;  // van het andere zeil
		Vector3 vw = Vector3::ZERO;  // van de andere panelen van dit zeil
		int64_t row_k = k * n;
		int64_t k_sail = _panel_sail[k];
		for (int64_t m = 0; m < n; m++) {
			double gm = circulation[m];
			if (absf(gm) < 1e-7) {
				continue;
			}
			if (_panel_sail[m] != k_sail) {
				vc += _v_mat[row_k + m] * gamma_far[m];
			} else if (m != k) {
				vw += _v_mat[row_k + m] * gm;
			}
		}
		v_cross_arr[k] = vc;
		v_self_arr[k] = vw;

		bool is_main = (k_sail == 0);
		int64_t pi = _panel_i[k];
		int64_t pj = _panel_j[k];
		if (pi <= 1) {
			int64_t s_idx = is_main ? pj : (n_main_v + pj);
			Vector3 v_eff_k = v_inf[k] + vc;
			strip_v_sum[s_idx] += v_eff_k;
			strip_cnt[s_idx] += static_cast<int32_t>(1);
			if (is_main) {
				double lee_s = lee_side_main;
				int64_t k3 = k * 3;
				Vector3 n_v = Vector3(_norm_xyz[k3], _norm_xyz[k3 + 1], _norm_xyz[k3 + 2]);
				Vector3 c_v = Vector3(_chord_xyz[k3], _chord_xyz[k3 + 1], _chord_xyz[k3 + 2]);
				double vn_c = vc.dot(n_v) * lee_s;
				double vc_b = maxf(0.2, absf(v_inf[k].dot(c_v)));
				strip_dn_sum[s_idx] += rad_to_deg(std::atan2(-vn_c, vc_b));
			}
		}
	}

	// Update Kirchhoff–Leishman–Beddoes trailing-edge separation point f_sep(s) per horizontal strip!
	for (int64_t s = 0; s < n_strips; s++) {
		bool is_m = s < n_main_v;
		if (strip_cnt[s] == 0) {
			strip_f_sep[s] = 1.0;
			strip_alpha_deg[s] = 0.0;
			continue;
		}
		Vector3 v_st = strip_v_sum[s] / getal(strip_cnt[s]);
		double spd_st = maxf(v_st.length(), 0.4);
		Vector3 c_hat_s = _strip_chord_hat[s];
		Vector3 n_hat_s = _strip_norm[s];
		double lee_s = is_m ? lee_side_main : lee_side_jib;
		double vn_s = v_st.dot(n_hat_s);
		double vc_s = v_st.dot(c_hat_s);
		// True strip chordwise angle of attack (measures the whole cambered airfoil, NOT aft panel tangent!)
		double a_chord_deg = rad_to_deg(absf(std::atan2(vn_s, maxf(0.05, absf(vc_s)))));
		strip_alpha_deg[s] = a_chord_deg;
		// A flexible sail cannot hold its designed camber against reversed
		// pressure. Use signed incidence including slot flow and a camber
		// allowance. A deliberately backed jib remains supported.
		// The allowance is the cloth's OWN camber, with its direction: a filled sail (belly to lee) keeps
		// its shape a little past zero incidence, but a luffing sail whose cloth has blown flat or inside
		// out (belly to windward) first has to be pushed back through: it only refills at a higher
		// incidence than where it collapsed. That hysteresis comes from the cloth shape itself (SailCloth
		// integrates it with its own mass), so it lags and remembers like real cloth.
		double incidence = std::atan2(vn_s * lee_s, maxf(0.05, absf(vc_s)));
		double camber_lee = clampf(_strip_camber_n[s] * lee_s, -0.12, 0.12);
		double fill = EnvState::smooth_step(-0.20, 0.04, incidence + camber_lee);
		strip_camber_lee[s] = camber_lee;
		strip_fill[s] = fill;
		strip_load[s] = ((!is_m && jib_mode == "bak") ? 1.0 : fill);
		// Stall onset: ~23 deg on clean cambered sail; Gentry/Wilkinson slot downwash delays main stall by up to +6 deg!
		double a_stall = 23.0 + (_strip_camber[s] - 0.08) * 28.0;
		if (is_m && slot_active) {
			double dn_s = strip_dn_sum[s] / getal(strip_cnt[s]);
			a_stall += clampf(dn_s * 0.85, 0.0, 6.5);
		}
		// Static separation point, Leishman-Beddoes form (Leishman 2006, eq. 8.67): the flow stays
		// attached (f near 1) until close to stall, f = 0.7 at the stall angle alpha_1, then drops
		// fast: f = 1 - 0.3 exp((a - a1)/S1) below, 0.04 + 0.66 exp((a1 - a)/S2) above;
		// S1 = 3.0 deg, S2 = 2.3 deg. (Was a logistic of width 5.5 deg: already 26% separated
		// at 17 deg, which robbed the main of a third of its lift.)
		// Stromingszeil of drukzeil: once the flow has separated (f below 0.7, the value at stall),
		// it does not come back at the same angle. Dynamic-stall measurements show reattachment only
		// well below the static stall angle and more slowly than separation (McCroskey 1981; Sheng,
		// Galbraith & Coton 2008: reattachment angle a few degrees under static stall). A stalled sail
		// ("drukzeil") must be eased below about a_stall - 4 deg, or the boat must pick up speed
		// so the apparent wind comes forward, and then the flow needs ~2x the convective time to
		// attach again. Sheeting in smoothly keeps it a "stromingszeil".
		bool gestald = strip_f_sep[s] < 0.7;
		double a_crit = a_stall - (gestald ? REATTACH_DEG : 0.0);
		double f_st = a_chord_deg <= a_crit ? 1.0 - 0.3 * std::exp(minf(0.0, a_chord_deg - a_crit) / 3.0) : 0.04 + 0.66 * std::exp((a_crit - a_chord_deg) / 2.3);
		// Wind from leech to luff (by the lee, a late gybe): the lattice sheds its wake from the leech, so
		// its attached solution does not hold there; v x Gamma even pushed the sail TOWARDS the wind and
		// kept the boom on the windward side. The sharp leech is then the leading edge and the flow
		// separates: only the flat-plate force is left, and that one always pushes away from the wind.
		f_st *= 1.0 - EnvState::smooth_step(0.0, 0.20, -vc_s / spd_st);
		// Goman-Khrabrov state-space convective dynamic stall lag: τ_sep = 1.6 * c / U;
		// reattachment (f rising) takes about twice as long.
		double tau_sep = 1.6 * _strip_chord_len[s] / spd_st * (f_st > strip_f_sep[s] ? REATTACH_TRAAG : 1.0);
		strip_f_sep[s] = clampf(strip_f_sep[s] + (f_st - strip_f_sep[s]) * minf(1.0, dt_vlm / maxf(tau_sep, 0.04)), 0.0, 1.0);
	}

	// Pass 3: Per-panel Kutta-Joukowski + Kirchhoff Lift + Viola LE Suction + Arredondo-Galeana LEV
	total_force = Vector3::ZERO;
	total_torque = Vector3::ZERO;
	total_lift_force = Vector3::ZERO;
	total_drag_force = Vector3::ZERO;
	total_span_force = Vector3::ZERO;
	main_force = Vector3::ZERO;
	jib_force = Vector3::ZERO;
	main_torque = Vector3::ZERO;
	jib_torque = Vector3::ZERO;
	main_boom_torque_y = 0.0;
	main_gaff_torque_y = 0.0;
	for (int64_t i = 0; i < n_main_u; i++) {
		main_chord_dp[i] = 0.0;
		main_chord_luff[i] = 0.0;
	}
	for (int64_t j = 0; j < n_main_v; j++) {
		main_span_dp[j] = 0.0;
		slot_downwash_span[j] = 0.0;
	}
	for (int64_t i = 0; i < n_jib_u; i++) {
		jib_chord_dp[i] = 0.0;
	}

	double sum_front_luff = 0.0;
	int64_t cnt_front = 0;
	double sum_back_luff = 0.0;
	int64_t cnt_back = 0;
	double sum_front_dp = 0.0;
	double sum_back_dp = 0.0;
	double sum_front_bw = 0.0;
	int64_t cnt_wrong_side = 0;
	double sum_m_stall = 0.0;
	double sum_m_fsep = 0.0;
	double sum_m_aoa = 0.0;
	double sum_m_area = 0.0;
	double sum_j_stall = 0.0;
	double sum_j_fsep = 0.0;
	double sum_j_aoa = 0.0;
	double sum_j_luff = 0.0;
	double sum_j_area = 0.0;
	double sum_jib_upwash = 0.0;
	int64_t cnt_jib_up = 0;
	double sum_main_downwash = 0.0;
	int64_t cnt_main_dn = 0;
	double ce_weight = 0.0;
	Vector3 ce_accum = Vector3::ZERO;

	double cloth_area_main = 0.0;
	double cloth_area_jib = 0.0;
	for (int64_t k = 0; k < n; k++) {
		if (_panel_sail[k] == 0) {
			cloth_area_main += _area[k];
		} else {
			cloth_area_jib += _area[k];
		}
	}
	area_scale_main = (spec_area_main > 0.0 && cloth_area_main > 0.1) ? spec_area_main / cloth_area_main : 1.0;
	area_scale_jib = (spec_area_jib > 0.0 && cloth_area_jib > 0.1) ? spec_area_jib / cloth_area_jib : 1.0;

	for (int64_t k = 0; k < n; k++) {
		int64_t k3 = k * 3;
		bool is_main = (_panel_sail[k] == 0);
		int64_t i_idx = _panel_i[k];
		int64_t j_idx = _panel_j[k];
		int64_t nu_s = is_main ? n_main_u : n_jib_u;
		int64_t s_idx = is_main ? j_idx : (n_main_v + j_idx);
		double area = _area[k] * (is_main ? area_scale_main : area_scale_jib);
		Vector3 b_pt = Vector3(_bnd_xyz[k3], _bnd_xyz[k3 + 1], _bnd_xyz[k3 + 2]);
		panel_point[k] = b_pt;
		Vector3 n_vec = Vector3(_norm_xyz[k3], _norm_xyz[k3 + 1], _norm_xyz[k3 + 2]);
		Vector3 c_hat = Vector3(_chord_xyz[k3], _chord_xyz[k3 + 1], _chord_xyz[k3 + 2]);
		Vector3 dl = Vector3(_bnd_dl[k3], _bnd_dl[k3 + 1], _bnd_dl[k3 + 2]);
		double lee_s = is_main ? lee_side_main : lee_side_jib;
		Vector3 v_base = v_inf[k];

		if (_panel_active[k] == 0) {
			double spd0 = v_base.length();
			Vector3 f_drag = is_main ? Vector3::ZERO : v_base * (0.5 * RHO_A * spd0 * 0.055 * area);
			panel_dp_n[k] = 0.0;
			panel_dp_lee[k] = 0.0;
			panel_luff[k] = 1.0;
			panel_backwind[k] = 0.0;
			panel_stall[k] = 0.0;
			panel_alpha_deg[k] = 0.0;
			panel_wrong_side[k] = static_cast<uint8_t>(0);
			panel_v_eff[k] = v_base;
			panel_tt_windward[k] = 1.0;
			panel_tt_leeward[k] = 1.0;
			panel_force[k] = f_drag;
			Variant inactive_parts = decompose_panel_force(f_drag, v_base, dl, n_vec);
			panel_decomposition_valid[k] = static_cast<uint8_t>(ja(inactive_parts["valid"]) ? 1 : 0);
			panel_lift_force[k] = inactive_parts["lift"];
			panel_drag_force[k] = inactive_parts["drag"];
			panel_span_force[k] = inactive_parts["span"];
			if (ja(inactive_parts["valid"])) {
				total_lift_force += inactive_parts["lift"];
				total_drag_force += inactive_parts["drag"];
				total_span_force += inactive_parts["span"];
			}
			jib_force += f_drag;
			Vector3 r_cg0 = b_pt - cg_local;
			jib_torque += r_cg0.cross(f_drag);
			total_force += f_drag;
			total_torque += r_cg0.cross(f_drag);
			if (!is_main) {
				sum_j_luff += area;
				sum_j_area += area;
			}
			continue;
		}

		Vector3 v_cross = v_cross_arr[k];
		// When the sails pass through each other (boom over the centreline in a gybe) a panel can sit
		// inside the other sail's vortex lattice and Biot-Savart gives 50-170 m/s. Real potential flow
		// round a sail never exceeds ~2x the free stream (Cp_min ~ -3), so cap the cross-sail induced
		// speed there; this only acts on the singular geometry, normal slot flow stays far below it.
		double vb_spd = v_base.length();
		if (v_cross.length() > 2.0 * vb_spd) {
			v_cross = v_cross.normalized() * (2.0 * vb_spd);
		}
		Vector3 v_eff = v_base + v_cross;
		double v_eff_spd = v_eff.length();
		double q_dyn = 0.5 * RHO_A * v_eff_spd * v_eff_spd;
		panel_v_eff[k] = v_eff;

		// Measure Arvel Gentry slot upwash on jib & downwash on mainsail luff (per vertical strip!)
		double vn_cross = v_cross.dot(n_vec) * lee_s;
		double vc_base = maxf(0.2, absf(v_base.dot(c_hat)));
		if (!is_main && i_idx <= 1) {
			sum_jib_upwash += rad_to_deg(std::atan2(vn_cross, vc_base));
			cnt_jib_up += 1;
		} else if (is_main && i_idx <= 1) {
			double dn_deg = rad_to_deg(std::atan2(-vn_cross, vc_base));
			sum_main_downwash += dn_deg;
			cnt_main_dn += 1;
			slot_downwash_span[j_idx] += dn_deg * 0.5;
		}

		// Bound circulation jump ΔΓ (using Wagner-lagged _gamma_eff, unclamped at leading-edge suction peak!)
		double d_gamma = i_idx == 0 ? circulation[k] : (circulation[k] - circulation[k - 1]);
		double max_dg = maxf(1.5, minf(v_eff_spd, 3.0 * vb_spd) * _chord_len[k] * 3.2);
		d_gamma = clampf(d_gamma, -max_dg, max_dg);
		double fill = strip_load[s_idx];
		Vector3 f_kj = v_eff.cross(dl * d_gamma) * RHO_A * fill;
		double dp_pot_n = f_kj.dot(n_vec) / area;

		double alpha_strip = strip_alpha_deg[s_idx];
		double alpha_strip_rad = deg_to_rad(alpha_strip);

		// Kirchhoff–Leishman–Beddoes progressive trailing-edge separation:
		// Panel at chord coordinate u_mid separates ONLY when separation point f_sep moves ahead of u_mid!
		double f_sep = strip_f_sep[s_idx];
		double eta_kirchhoff = std::pow(0.5 * (1.0 + std::sqrt(f_sep)), 2.0);
		double u_mid = (getal(i_idx) + 0.5) / getal(nu_s);
		double w_sep_raw = EnvState::smooth_step(f_sep - 0.14, f_sep + 0.14, u_mid);
		double w_sep = clampf(w_sep_raw * (1.0 - f_sep * 0.85), 0.0, 1.0);
		if (f_sep < 0.25) {
			w_sep = maxf(w_sep, 1.0 - f_sep * 4.0);
		}

		// Arredondo-Galeana & Viola (2018): High-camber downwind Leading-Edge Vortex (LEV) enhances separated Cn!
		// CRITICAL: Separated flat-plate wake force acts along STRIP CHORD NORMAL (n_strip), NOT curved panel normal,
		// so a deeply stalled sail cannot generate fake forward thrust from its curved front panels!
		Vector3 n_strip = _strip_norm[s_idx];
		if (n_strip.dot(n_vec) < 0.0) {
			n_strip = -n_strip;
		}
		double cn_lev = 1.08 * (1.0 + 0.85 * _strip_camber[s_idx]);
		double vn_strip = v_eff.dot(n_strip);
		double dp_sep_n = q_dyn * cn_lev * std::sin(alpha_strip_rad) * (vn_strip >= 0.0 ? 1.0 : -1.0);
		double dp_att_n = dp_pot_n * eta_kirchhoff;
		double dp_n = (1.0 - w_sep) * dp_att_n + w_sep * dp_sep_n * n_strip.dot(n_vec);
		double dp_lee = dp_n * lee_s;

		// Fossati 5.7: use the coupled pressure solution. Local flow from the
		// other panels diagnoses reverse inflow but must not flip pressure again.
		double vn_lee = (v_eff + v_self_arr[k]).dot(n_vec) * lee_s;
		bool backed = jib_mode == "bak" && !is_main;
		bool is_wrong = vn_lee < -0.02 && !backed;
		panel_wrong_side[k] = static_cast<uint8_t>(is_wrong ? 1 : 0);
		if (is_main && is_wrong) {
			cnt_wrong_side += 1;
		}
		// Slack cloth near zero pressure; a filled, backed sail is loaded.
		double cp = dp_lee / maxf(q_dyn, 0.5);
		double bw = EnvState::smooth_step(0.0, 0.40, -cp);
		double luff = 1.0 - EnvState::smooth_step(0.0, 0.18, absf(cp));
		if (!backed) {
			double reversed_flow = EnvState::smooth_step(0.0, 0.08, -vn_lee / maxf(v_eff_spd, 0.5));
			luff = maxf(luff, bw * reversed_flow * (1.0 - w_sep));
		}

		// Dual-side telltales ("wolletjes"): windward lifts on luff/backwind, leeward shakes on trailing-edge separation!
		panel_tt_windward[k] = clampf(maxf(luff, bw), 0.0, 1.0);
		panel_tt_leeward[k] = clampf(w_sep, 0.0, 1.0);

		// Viscous skin friction + Wilkinson (1984) round wooden mast drag + separated wake base drag
		// Empirical two-sided profile drag for filled cloth. Blend toward
		// Cd 0.10 for slack cloth, as in SailCloth. Stall drag is separate.
		double cd_visc = ((is_main && i_idx == 0) ? (0.088 + 0.30 * mast_bubble_deficit) : 0.025) + 0.075 * luff + 0.10 * w_sep;
		Vector3 v_hat = v_eff_spd > 1e-4 ? (v_eff / v_eff_spd) : Vector3::ZERO;
		Vector3 f_visc = v_hat * (q_dyn * area * cd_visc);

		// Attached Kutta-Joukowski force (ALREADY contains theoretical leading-edge suction perpendicular to v_tot!).
		// Viola & Flay (2011): Real viscous sail recovers ~78% (jib) / ~68% (blunt round mast) of inviscid LE suction.
		Vector3 f_kj_n = n_vec * f_kj.dot(n_vec);
		Vector3 f_kj_t = f_kj - f_kj_n;
		double suc_eff = (is_main ? 0.72 : 0.80) * ((is_main && i_idx == 0) ? 1.0 - 0.5 * mast_bubble_deficit : 1.0);
		Vector3 f_kj_visc = f_kj_n + f_kj_t * suc_eff;

		// Clean Kirchhoff blend (full 1 - w_sep -> zero attached suction leak when completely stalled!)
		double cloth_eff = 1.0 - 0.65 * luff * (1.0 - w_sep);
		Vector3 f_att = f_kj_visc * cloth_eff * eta_kirchhoff;
		// Exact Prandtl 3D trailing-vortex induced drag from STRIP circulation CL(j) = 2*|Γ_te(j)| / (U * c_strip)!
		// (Avoids Jensen's inequality blowup from squaring leading-edge Cp peaks!)
		int64_t te_k = is_main ? (j_idx * n_main_u + (n_main_u - 1)) : (n_main + j_idx * n_jib_u + (n_jib_u - 1));
		double cl_strip = clampf(2.0 * fill * absf(circulation[te_k]) / maxf(v_eff_spd * _strip_chord_len[s_idx], 0.25), 0.0, 2.0) * eta_kirchhoff;
		double ar_eff = is_main ? 3.6 : 4.4;  // Includes Katz & Plotkin water-surface mirror endplate!
		double cd_ind = (cl_strip * cl_strip) / (GD_PI * ar_eff * 0.85);
		Vector3 f_ind = v_hat * (q_dyn * area * cd_ind * (1.0 - w_sep));
		Vector3 f_sep_vec = n_strip * (dp_sep_n * area);
		Vector3 pressure_force = f_att * (1.0 - w_sep) + f_sep_vec * w_sep;
		dp_n = pressure_force.dot(n_vec) / area;
		dp_lee = dp_n * lee_s;
		Vector3 f_panel = pressure_force + f_ind + f_visc;

		Variant force_parts = decompose_panel_force(f_panel, v_eff, dl, n_vec);
		panel_decomposition_valid[k] = static_cast<uint8_t>(ja(force_parts["valid"]) ? 1 : 0);
		panel_lift_force[k] = force_parts["lift"];
		panel_drag_force[k] = force_parts["drag"];
		panel_span_force[k] = force_parts["span"];
		if (ja(force_parts["valid"])) {
			total_lift_force += force_parts["lift"];
			total_drag_force += force_parts["drag"];
			total_span_force += force_parts["span"];
		}

		panel_dp_n[k] = dp_n;
		panel_dp_lee[k] = dp_lee;
		panel_luff[k] = luff;
		panel_backwind[k] = bw;
		panel_stall[k] = w_sep;
		panel_alpha_deg[k] = alpha_strip;
		panel_force[k] = f_panel;

		Vector3 r_cg = b_pt - cg_local;
		Vector3 t_panel = r_cg.cross(f_panel);
		total_force += f_panel;
		total_torque += t_panel;
		double f_mag = f_panel.length();
		ce_weight += f_mag;
		ce_accum += b_pt * f_mag;

		if (is_main) {
			main_force += f_panel;
			main_torque += t_panel;
			double ty_m = b_pt.z * f_panel.x - (b_pt.x - mast_x) * f_panel.z;
			main_boom_torque_y += ty_m;
			if (j_idx >= n_main_v - 2) {
				main_gaff_torque_y += ty_m;
			}
			main_chord_dp[i_idx] += dp_lee / getal(n_main_v);
			main_chord_luff[i_idx] += luff / getal(n_main_v);
			main_span_dp[j_idx] += dp_lee / getal(n_main_u);
			sum_m_stall += w_sep * area;
			sum_m_fsep += f_sep * area;
			sum_m_aoa += alpha_strip * area;
			sum_m_area += area;
			if (i_idx == 0) {
				sum_front_luff += luff;
				sum_front_dp += dp_lee;
				sum_front_bw += bw;
				cnt_front += 1;
			} else if (i_idx >= n_main_u - 2) {
				sum_back_luff += luff;
				sum_back_dp += dp_lee;
				cnt_back += 1;
			}
		} else {
			jib_force += f_panel;
			jib_torque += t_panel;
			jib_chord_dp[i_idx] += dp_lee / getal(n_jib_v);
			sum_j_stall += w_sep * area;
			sum_j_fsep += f_sep * area;
			sum_j_aoa += alpha_strip * area;
			sum_j_luff += luff * area;
			sum_j_area += area;
		}
	}

	main_luff_front = sum_front_luff / getal(maxi(1, cnt_front));
	main_luff_back = sum_back_luff / getal(maxi(1, cnt_back));
	main_dp_front = sum_front_dp / getal(maxi(1, cnt_front));
	main_dp_back = sum_back_dp / getal(maxi(1, cnt_back));
	main_backwind_front = sum_front_bw / getal(maxi(1, cnt_front));
	main_wrong_side_frac = getal(cnt_wrong_side) / getal(maxi(1, n_main));
	main_stall_avg = sum_m_stall / maxf(sum_m_area, 1e-5);
	main_f_sep_avg = sum_m_fsep / maxf(sum_m_area, 1e-5);
	main_aoa_avg = sum_m_aoa / maxf(sum_m_area, 1e-5);
	jib_stall_avg = sum_j_stall / maxf(sum_j_area, 1e-5);
	jib_f_sep_avg = sum_j_fsep / maxf(sum_j_area, 1e-5);
	jib_aoa_avg = sum_j_aoa / maxf(sum_j_area, 1e-5);
	jib_luff_avg = sum_j_luff / maxf(sum_j_area, 1e-5);
	slot_upwash_jib_deg = sum_jib_upwash / getal(maxi(1, cnt_jib_up));
	slot_downwash_main_deg = sum_main_downwash / getal(maxi(1, cnt_main_dn));
	if (ce_weight > 1.0) {
		ce_local = ce_accum / ce_weight;
	}
}

}  // namespace zeil
