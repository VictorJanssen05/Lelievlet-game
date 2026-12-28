// Gemaakt uit scripts/physics/hull_hydrostatics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "hull_hydrostatics.h"

namespace zeil {

void HullHydrostatics::build_from_model(ModelData& model, Variant cfg) {
	// ---- 1. Load mass & crew positions from vlet_physics.json ----
	Variant m_cfg = cfg["massa"];
	double x_off = 2.85;
	double y_off = 0.291;
	casco_kg = getal(m_cfg["casco_kg"]);
	casco_local = Vector3(getal(m_cfg["casco_zwaartepunt"]["x"]) - x_off, getal(m_cfg["casco_zwaartepunt"]["z"]) - y_off, 0.0);
	rig_kg = getal(m_cfg["tuigage_kg"]);
	rig_local = Vector3(getal(m_cfg["tuigage_zwaartepunt"]["x"]) - x_off, getal(m_cfg["tuigage_zwaartepunt"]["z"]) - y_off, 0.0);

	crew_specs.clear();
	extra_crew_specs.clear();
	total_mass = casco_kg + rig_kg;
	Variant bem_list = m_cfg["bemanning"];
	for (int64_t idx = 0; idx < bem_list.size(); idx++) {
		Variant bm = bem_list[idx];
		double kg_b = getal(bm["kg"]);
		total_mass += kg_b;
		double bx = getal(bm["x"]) - x_off;
		double by = getal(bm["z"]) - y_off;
		double max_z = getal(bm.get("max_uitzit_y", m_cfg["bemanning_max_uitzit_y"]));
		double fwd_r = idx == 0 ? 1.15 : 1.65;
		double aft_r = idx == 0 ? 0.75 : 1.05;
		crew_specs.append(Variant::boek({{"naam", tekst(bm.get("naam", "bemanning"))}, {"kg", kg_b}, {"base_x", bx}, {"base_y", by}, {"max_z", max_z}, {"fwd_range", fwd_r}, {"aft_range", aft_r}}));
	}
	// Optional 3rd & 4th scouting crew members (when user selects 3 or 4 scouts in Trim panel!)
	extra_crew_specs = Variant::lijst({Variant::boek({{"naam", "midship_3"}, {"kg", 75.0}, {"base_x", -0.75}, {"base_y", 0.44}, {"max_z", 0.66}, {"fwd_range", 1.40}, {"aft_range", 0.90}}), Variant::boek({{"naam", "voor_4"}, {"kg", 75.0}, {"base_x", 0.35}, {"base_y", 0.44}, {"max_z", 0.68}, {"fwd_range", 1.35}, {"aft_range", 1.15}})});
	if (m_cfg.has("extra_bemanning")) {
		extra_crew_specs.clear();
		for (Variant bm : m_cfg["extra_bemanning"]) {
			extra_crew_specs.append(Variant::boek({{"naam", tekst(bm["naam"])}, {"kg", getal(bm["kg"])}, {"base_x", getal(bm["x"]) - x_off}, {"base_y", getal(bm["z"]) - y_off}, {"max_z", getal(bm["max_uitzit_y"])}, {"fwd_range", 1.35}, {"aft_range", 1.0}}));
		}
	}
	_lees_maten(cfg);
	keel_y_local = getal(cfg["hydrostatica"].get("kiel_z", 0.02)) - y_off;
	vol.build(model);
	crew_count = 2;

	// ---- 2. Build indexed 3D hull surface mesh (64 unique vertices -> 102 exact triangles) ----
	_v_local.clear();
	_tri_ia.clear();
	_tri_ib.clear();
	_tri_ic.clear();
	_tri_n.clear();
	_tri_zone.clear();
	_gunwale_vi.clear();

	if (model.meta.has("spanten")) {
		_romp_uit_spanten(model.meta["spanten"]);
	} else {
		_romp_uit_stations(model);
	}

	n_verts = _v_local.size();
	n_tris = _tri_ia.size();
	_v_world.resize(n_verts);
	_v_depth.resize(n_verts);
	_wh_patch.resize(15);
	water_in_boat_kg = 0.0;

	// Calibrate exact upright rest equilibrium (pitch = 0.000 deg, F_y = m*g)
	update_crew_mass(0.0, 0.0, true, 0.0, 0.0);
	_calibrate_upright_reference();
}

// Maten die per boottype verschillen: config "romp" en "massa". Ontbreken ze, dan gelden die van de lelievlet.
void HullHydrostatics::_lees_maten(Variant cfg) {
	Variant r = cfg.get("romp", Variant::boek({}));
	Variant m = cfg["massa"];
	max_water_kg = getal(r.get("max_water_kg", MAX_WATER_KG));
	lwl_max = getal(r.get("lwl_max", 5.5));
	bwl_max = getal(r.get("bwl_max", 1.9));
	Variant gx = r.get("golf_x", Variant::lijst({-2.85, 1.425}));
	golf_x0 = getal(gx[0]);
	golf_dx = getal(gx[1]);
	Variant g = m.get("bemanning_x_grens", Variant::lijst({-2.35, 1.85}));
	crew_x_min = getal(g[0]);
	crew_x_max = getal(g[1]);
	Variant w = r.get("wrikker", Variant::lijst({WRIKKER_POS.x, WRIKKER_POS.y, WRIKKER_POS.z}));
	wrikker_pos = Vector3(getal(w[0]), getal(w[1]), getal(w[2]));
	Variant kc = m.get("casco_k2", Variant::lijst({0.32, 2.15, 2.05}));
	casco_k2 = Vector3(getal(kc[0]), getal(kc[1]), getal(kc[2]));
	Variant kr = m.get("tuigage_k2", Variant::lijst({1.4, 0.5, 1.6}));
	rig_k2 = Vector3(getal(kr[0]), getal(kr[1]), getal(kr[2]));
}

// Romp uit de echte doorsneden van het 3D-model (lelieschouw): per spant [x, boord, knik, kim, kiel] met elk
// [halve breedte, hoogte]. Vlak, kimmen en de schuine spiegels voor en achter komen er precies zo in.
void HullHydrostatics::_romp_uit_spanten(Variant spanten) {
	for (int64_t s_i = 0; s_i < spanten.size(); s_i++) {
		Variant q = spanten[s_i];
		double x = getal(q[0]);
		int64_t base_vi = _v_local.size();
		for (Variant k : Variant::lijst({1, 2, 3, 4, 3, 2, 1})) {
			double kant = _v_local.size() - base_vi < 3 ? -1.0 : 1.0;
			_v_local.append(Vector3(x, getal(q[k][1]), kant * getal(q[k][0])));
		}
		if (s_i % 2 == 0 || s_i == spanten.size() - 1) {
			_gunwale_vi.append(base_vi);
			_gunwale_vi.append(base_vi + 6);
		}
	}
	int64_t n = spanten.size() - 1;
	for (int64_t s_i = 0; s_i < n; s_i++) {
		int64_t r0 = s_i * 7;
		int64_t r1 = r0 + 7;
		double x_mid = 0.5 * (_v_local[r0].x + _v_local[r1].x);
		int64_t zone = x_mid > 1.6 ? 2 : (x_mid < -1.7 ? 1 : 0);
		for (int64_t g_i = 0; g_i < 6; g_i++) {
			_add_tri_idx(r0 + g_i, r1 + g_i, r1 + g_i + 1, Vector3(clampf(x_mid, -2.0, 2.0), 0.48, 0.0), zone);
			_add_tri_idx(r0 + g_i, r1 + g_i + 1, r0 + g_i + 1, Vector3(clampf(x_mid, -2.0, 2.0), 0.48, 0.0), zone);
		}
	}
	for (Variant eind : Variant::lijst({Variant::lijst({0, 1, 0.5}), Variant::lijst({n, 2, -0.5})})) {  // achter- en voorspiegel dicht
		int64_t r = geheel(eind[0]) * 7;
		int64_t dek = _v_local.size();
		_v_local.append(Vector3(_v_local[r].x, _v_local[r].y, 0.0));
		for (int64_t g_i = 0; g_i < 6; g_i++) {
			_add_tri_idx(dek, r + g_i, r + g_i + 1, Vector3(_v_local[r].x + getal(eind[2]), 0.48, 0.0), geheel(eind[1]));
		}
	}
}

// Romp uit de stations van de lelievlet (data/lelievlet.json), met vaste verhoudingen voor knik en kim.
void HullHydrostatics::_romp_uit_stations(ModelData& model) {
	int64_t n_lon = 8;
	double x_start = -2.76;
	double x_end = 2.82;

	for (int64_t s_i = 0; s_i < n_lon + 1; s_i++) {
		double frac = getal(s_i) / getal(n_lon);
		double x = lerpf(x_start, x_end, frac);
		double hb = maxf(model.st_at(x, 1), 0.02);
		double ys = model.st_at(x, 2);
		double yb = model.st_at(x, 3);
		double yc = model.st_at(x, 4);
		double y_mid = lerpf(yc, ys, 0.45);

		int64_t base_vi = _v_local.size();
		_v_local.append(Vector3(x, ys, -hb));
		_v_local.append(Vector3(x, y_mid, -hb * 0.90));
		_v_local.append(Vector3(x, yc, -hb * 0.64));
		_v_local.append(Vector3(x, yb, 0.0));
		_v_local.append(Vector3(x, yc, hb * 0.64));
		_v_local.append(Vector3(x, y_mid, hb * 0.90));
		_v_local.append(Vector3(x, ys, hb));
		if (s_i % 2 == 0) {
			_gunwale_vi.append(base_vi);
			_gunwale_vi.append(base_vi + 6);
		}
	}

	// Extra transom deck center vertex
	int64_t deck_vi = _v_local.size();
	_v_local.append(Vector3(x_start, _v_local[0].y, 0.0));

	// Hull skin quads split into 2 exact oriented triangles each (8 * 6 * 2 = 96 triangles)
	for (int64_t s_i = 0; s_i < n_lon; s_i++) {
		int64_t r0 = s_i * 7;
		int64_t r1 = (s_i + 1) * 7;
		double x_mid = 0.5 * (_v_local[r0 + 3].x + _v_local[r1 + 3].x);
		int64_t zone = x_mid > 1.25 ? 2 : (x_mid < -1.55 ? 1 : 0);
		Vector3 inside_ref = Vector3(x_mid, 0.48, 0.0);
		for (int64_t g_i = 0; g_i < 6; g_i++) {
			_add_tri_idx(r0 + g_i, r1 + g_i, r1 + g_i + 1, inside_ref, zone);
			_add_tri_idx(r0 + g_i, r1 + g_i + 1, r0 + g_i + 1, inside_ref, zone);
		}
	}

	// Flat transom stern triangles (6 triangles -> 102 total)
	for (int64_t g_i = 0; g_i < 6; g_i++) {
		_add_tri_idx(deck_vi, g_i, g_i + 1, Vector3(x_start + 0.5, 0.48, 0.0), 1);
	}
}

void HullHydrostatics::_add_tri_idx(int64_t ia, int64_t ib, int64_t ic, const Vector3& inside_ref, int64_t zone) {
	Vector3 a = _v_local[ia];
	Vector3 b = _v_local[ib];
	Vector3 c = _v_local[ic];
	Vector3 cr = (b - a).cross(c - a);
	if (cr.length_squared() < 1e-10) {
		return;
	}
	Vector3 n_unit = cr.normalized();
	Vector3 ctr = (a + b + c) * 0.33333334;
	if (n_unit.dot(ctr - inside_ref) < 0.0) {
		n_unit = -n_unit;
	}
	_tri_ia.append(ia);
	_tri_ib.append(ib);
	_tri_ic.append(ic);
	_tri_n.append(n_unit);
	_tri_zone.append(zone);
}

// Zero-allocation exact submerged sub-triangle accumulator (exact area + exact 2/3-depth center of pressure!).
void HullHydrostatics::_bin_lateral(const Vector3& cp_l, double projected) {
	// Both hull sides project onto the centre plane: half of it is the side profile.
	if (lat_bin_area.size() != LAT_BINS) {
		lat_bin_area.resize(LAT_BINS);
		lat_bin_xsum.resize(LAT_BINS);
		lat_bin_zsum.resize(LAT_BINS);
	}
	int64_t bi = clampi(geheel(std::floor((cp_l.x - LAT_BIN_X0) / LAT_BIN_DX)), 0, LAT_BINS - 1);
	double a = 0.5 * projected;
	lat_bin_area[bi] += a;
	lat_bin_xsum[bi] += a * cp_l.x;
	lat_bin_zsum[bi] += a * cp_l.y;
}

void HullHydrostatics::_accum_sub_tri(const Vector3& p0, const Vector3& p1, const Vector3& p2, const Vector3& l0, const Vector3& l1, const Vector3& l2, double d0, double d1, double d2, const Vector3& ln, const Vector3& wn, int64_t zone, bool do_damp) {
	double area = (p1 - p0).cross(p2 - p0).length() * 0.5;
	if (area < 1e-7) {
		return;
	}
	double d_sum = d0 + d1 + d2;
	if (d_sum <= 1e-7) {
		return;
	}
	double d_mean = minf(d_sum * 0.33333334, 1.4);
	double f_mag = RHO_W * G * d_mean * area;
	double inv_4s = 0.25 / d_sum;
	double w0 = (2.0 * d0 + d1 + d2) * inv_4s;
	double w1 = (d0 + 2.0 * d1 + d2) * inv_4s;
	double w2 = (d0 + d1 + 2.0 * d2) * inv_4s;
	Vector3 cp_w = p0 * w0 + p1 * w1 + p2 * w2;
	Vector3 cp_l = l0 * w0 + l1 * w1 + l2 * w2;

	Vector3 f_p = wn * (-f_mag);
	buoy_force_world += f_p;
	Vector3 r_cg = cp_w - _cur_cg_w;
	buoy_torque_world += r_cg.cross(f_p);

	if (do_damp) {
		Vector3 v_rad = Vector3(0.0, _cur_vel_y - _cur_orb_y, 0.0) + Vector3(_cur_omega_w.x, 0.0, _cur_omega_w.z).cross(r_cg);
		double vn = v_rad.dot(wn);
		Vector3 f_damp = wn * (-1800.0 * area * vn);
		f_damp.y += -420.0 * area * v_rad.y * absf(wn.y);
		damp_force_world += f_damp;
		damp_torque_world += r_cg.cross(f_damp);
	}

	_acc_s_wet += area;
	double projected = area * absf(wn.dot(_transverse));
	_lateral_area += projected;
	_lateral_sum += (l0 + l1 + l2) * (projected / 3.0);
	_bin_lateral(cp_l, projected);
	if (wn.y < -0.05) {
		double a_wp_i = area * (-wn.y);
		_acc_awp += a_wp_i;
		_acc_ixx += a_wp_i * (cp_l.z * cp_l.z + area * 0.08);
		_acc_iyy += a_wp_i * (cp_l.x * cp_l.x + area * 0.12);
		_acc_xf_sum += a_wp_i * cp_l.x;
	}
	if (cp_l.x < _acc_x_min) {
		_acc_x_min = cp_l.x;
	}
	if (cp_l.x > _acc_x_max) {
		_acc_x_max = cp_l.x;
	}
	if (cp_l.z < _acc_z_min) {
		_acc_z_min = cp_l.z;
	}
	if (cp_l.z > _acc_z_max) {
		_acc_z_max = cp_l.z;
	}
	if (zone == 1) {
		_acc_tr_a += area * maxf(0.0, -ln.x + 0.15);
	} else if (zone == 2) {
		_acc_bow_a += area * maxf(0.0, ln.x);
	}
	if (cp_l.z < -0.05) {
		_acc_a_port += area;
	} else if (cp_l.z > 0.05) {
		_acc_a_stbd += area;
	}
	if (f_p.y > 0.0) {
		_acc_cb_sum += cp_l * f_p.y;
		_acc_cb_w += f_p.y;
	}
}

void HullHydrostatics::_clip_and_accum_tri(const Vector3& wa, const Vector3& wb, const Vector3& wc, const Vector3& la, const Vector3& lb, const Vector3& lc, double da, double db, double dc, const Vector3& ln, const Vector3& wn, int64_t zone, bool do_damp) {
	bool sa = da > 0.0;
	bool sb = db > 0.0;
	bool sc = dc > 0.0;
	if (sa && sb && sc) {
		_accum_sub_tri(wa, wb, wc, la, lb, lc, da, db, dc, ln, wn, zone, do_damp);
		return;
	}
	int64_t mask = (sa ? 1 : 0) + (sb ? 2 : 0) + (sc ? 4 : 0);
	if (mask == 1) {
		double tab = da / maxf(da - db, 1e-7);
		double tac = da / maxf(da - dc, 1e-7);
		_accum_sub_tri(wa, wa.lerp(wb, tab), wa.lerp(wc, tac), la, la.lerp(lb, tab), la.lerp(lc, tac), da, 0.0, 0.0, ln, wn, zone, do_damp);
	} else if (mask == 2) {
		double tba = db / maxf(db - da, 1e-7);
		double tbc = db / maxf(db - dc, 1e-7);
		_accum_sub_tri(wb, wb.lerp(wc, tbc), wb.lerp(wa, tba), lb, lb.lerp(lc, tbc), lb.lerp(la, tba), db, 0.0, 0.0, ln, wn, zone, do_damp);
	} else if (mask == 4) {
		double tca = dc / maxf(dc - da, 1e-7);
		double tcb = dc / maxf(dc - db, 1e-7);
		_accum_sub_tri(wc, wc.lerp(wa, tca), wc.lerp(wb, tcb), lc, lc.lerp(la, tca), lc.lerp(lb, tcb), dc, 0.0, 0.0, ln, wn, zone, do_damp);
	} else if (mask == 3) {
		double tac = da / maxf(da - dc, 1e-7);
		double tbc = db / maxf(db - dc, 1e-7);
		Vector3 wac = wa.lerp(wc, tac);
		Vector3 wbc = wb.lerp(wc, tbc);
		Vector3 lac = la.lerp(lc, tac);
		Vector3 lbc = lb.lerp(lc, tbc);
		_accum_sub_tri(wa, wb, wbc, la, lb, lbc, da, db, 0.0, ln, wn, zone, do_damp);
		_accum_sub_tri(wa, wbc, wac, la, lbc, lac, da, 0.0, 0.0, ln, wn, zone, do_damp);
	} else if (mask == 5) {
		double tab = da / maxf(da - db, 1e-7);
		double tcb = dc / maxf(dc - db, 1e-7);
		Vector3 wab = wa.lerp(wb, tab);
		Vector3 wcb = wc.lerp(wb, tcb);
		Vector3 lab = la.lerp(lb, tab);
		Vector3 lcb = lc.lerp(lb, tcb);
		_accum_sub_tri(wc, wa, wab, lc, la, lab, dc, da, 0.0, ln, wn, zone, do_damp);
		_accum_sub_tri(wc, wab, wcb, lc, lab, lcb, dc, 0.0, 0.0, ln, wn, zone, do_damp);
	} else if (mask == 6) {
		double tba = db / maxf(db - da, 1e-7);
		double tca = dc / maxf(dc - da, 1e-7);
		Vector3 wba = wb.lerp(wa, tba);
		Vector3 wca = wc.lerp(wa, tca);
		Vector3 lba = lb.lerp(la, tba);
		Vector3 lca = lc.lerp(la, tca);
		_accum_sub_tri(wb, wc, wca, lb, lc, lca, db, dc, 0.0, ln, wn, zone, do_damp);
		_accum_sub_tri(wb, wca, wba, lb, lca, lba, db, 0.0, 0.0, ln, wn, zone, do_damp);
	}
}

void HullHydrostatics::_calibrate_upright_reference() {
	double y_test = 0.0;
	_transverse = Vector3::BACK;
	for (int64_t _it = 0; _it < 30; _it++) {
		_lateral_area = 0.0;
		_lateral_sum = Vector3::ZERO;
		buoy_force_world = Vector3::ZERO;
		buoy_torque_world = Vector3::ZERO;
		_acc_s_wet = 0.0;
		_acc_bow_a = 0.0;
		_acc_tr_a = 0.0;
		_acc_x_min = GD_INF;
		_acc_x_max = -GD_INF;
		_acc_z_min = GD_INF;
		_acc_z_max = -GD_INF;
		_acc_cb_sum = Vector3::ZERO;
		_acc_cb_w = 0.0;
		_acc_a_port = 0.0;
		_acc_a_stbd = 0.0;
		_cur_cg_w = Vector3(cg_local.x, cg_local.y + y_test, cg_local.z);
		for (int64_t vi = 0; vi < n_verts; vi++) {
			Vector3 lp = _v_local[vi];
			_v_world[vi] = Vector3(lp.x, lp.y + y_test, lp.z);
			_v_depth[vi] = -(lp.y + y_test);
		}
		for (int64_t i = 0; i < n_tris; i++) {
			int64_t ia = _tri_ia[i];
			int64_t ib = _tri_ib[i];
			int64_t ic = _tri_ic[i];
			double da = _v_depth[ia];
			double db = _v_depth[ib];
			double dc = _v_depth[ic];
			if (da <= 0.0 && db <= 0.0 && dc <= 0.0) {
				continue;
			}
			Vector3 ln = _tri_n[i];
			_clip_and_accum_tri(_v_world[ia], _v_world[ib], _v_world[ic], _v_local[ia], _v_local[ib], _v_local[ic], da, db, dc, ln, ln, _tri_zone[i], false);
		}
		lateral_rest_x = _lateral_sum.x / maxf(_lateral_area, 1e-6);
		lateral_area_rest = 0.5 * _lateral_area;
		double d_max = 0.0;
		for (int64_t vi = 0; vi < n_verts; vi++) {
			d_max = maxf(d_max, _v_depth[vi]);
		}
		draft_rest = clampf(d_max, 0.05, 0.85);
		ref_bow_proj_area = maxf(_acc_bow_a, 0.03);
		ref_stern_area = maxf(_acc_tr_a, 0.05);
		ref_s_nat = maxf(_acc_s_wet, 4.0);
		double err_y = (total_mass * G - buoy_force_world.y) / (RHO_W * G * 4.9);
		y_test -= err_y * 0.55;
		rest_keel_depth = -(keel_y_local + y_test);
		double d_cg_x = buoy_torque_world.z / maxf(total_mass * G, 1000.0);
		casco_local.x += d_cg_x * (total_mass / maxf(casco_kg, 100.0)) * 0.55;
		update_crew_mass(0.0, 0.0, true, 0.0, 0.0);
	}
}

void HullHydrostatics::_sample_wave_patch(const Vector3& pos_w, const Basis& basis_w, EnvState& env) {
	double t = env.sim_time;
	bool extra = extra_wh.size() >= 15;
	for (int64_t i = 0; i < 15; i++) {
		Vector3 wp = patch_point(i, pos_w, basis_w, golf_x0, golf_dx);
		_wh_patch[i] = env.water_height(wp.x, wp.z, t) + (extra ? extra_wh[i] : 0.0);
	}
}

// World position of water sample i (0..14) of the patch under the hull: 5 along x, 3 across.
Vector3 HullHydrostatics::patch_point(int64_t i, const Vector3& pos_w, const Basis& basis_w, double x0, double dx) {
	return pos_w + basis_w * Vector3(x0 + getal(i % 5) * dx, 0.0, -0.95 + getal(i / 5) * 0.95);
}

// Update continuous open-boat flooding (broad-crested weir inflow) and bailing ("hozen", -24 kg/s).
void HullHydrostatics::step_flooding(double dt, bool bailing) {
	if (gunwale_min_freeboard < 0.0) {
		double h = -gunwale_min_freeboard;
		double q_in = 0.50 * 2.4 * std::sqrt(2.0 * G) * std::pow(h, 1.5) * RHO_W;
		water_in_boat_kg = minf(max_water_kg, water_in_boat_kg + q_in * dt);
	}
	if (bailing && water_in_boat_kg > 0.0) {
		water_in_boat_kg = maxf(0.0, water_in_boat_kg - 24.0 * dt);
	}
	flooded = (gunwale_min_freeboard < -0.02) || (water_in_boat_kg > 40.0);
}

// Shipped water: solve the free surface in the real hull volume for this attitude (10x per second, or at
// once when the amount changes by > 2 %), then move the water's CG towards it as a damped sloshing mode.
void HullHydrostatics::step_bilge(const Basis& basis_w, double dt) {
	if (water_in_boat_kg < 0.5 || !vol.built) {
		water_cg_vel = Vector3::ZERO;
		_bilge_kg_solved = -1.0;
		vol.solve_free_surface(Vector3::UP, 0.0);
		return;
	}
	_bilge_t -= dt;
	bool first = _bilge_kg_solved < 0.0;
	if (_bilge_t <= 0.0 || absf(water_in_boat_kg - _bilge_kg_solved) > 0.02 * maxf(_bilge_kg_solved, 5.0)) {
		_bilge_t = 0.1;
		vol.solve_free_surface(basis_w.inverse() * Vector3::UP, water_in_boat_kg);
		_bilge_kg_solved = water_in_boat_kg;
		water_cg_eq = vol.water_cg;
		// first sloshing mode of the free surface: B from the surface's own 2nd moment (I = A B^2 / 12)
		if (vol.free_surface_area > 0.01) {
			double b_fs = std::sqrt(maxf(12.0 * vol.i_free_surface / vol.free_surface_area, 0.04));
			double h_fs = maxf(water_in_boat_kg / RHO_W / vol.free_surface_area, 0.005);
			double k = GD_PI / b_fs;
			slosh_omega = std::sqrt(G * k * std::tanh(k * h_fs));
		}
	}
	if (first) {
		water_cg_local = water_cg_eq;
		water_cg_vel = Vector3::ZERO;
		return;
	}
	double w2 = slosh_omega * slosh_omega;
	Vector3 acc = (water_cg_eq - water_cg_local) * w2 - water_cg_vel * (2.0 * SLOSH_ZETA * slosh_omega);
	water_cg_vel += acc * dt;
	water_cg_local += water_cg_vel * dt;
}

const Vector3 HullHydrostatics::ROEIER_POS = Vector3(0.40, 0.62, 0.36);

const Vector3 HullHydrostatics::WRIKKER_POS = Vector3(-1.62, 0.473 + 0.80, 0.34);

void HullHydrostatics::update_crew_mass(double crew_trim_x, double crew_hike_z, bool auto_hike, double phi_rad, double pitch_rad, int64_t p_crew_count, bool staand, bool roeien) {
	crew_count = clampi(p_crew_count, 2, 4);
	double trim_c = clampf(crew_trim_x, -1.0, 1.0);
	double hike_c = clampf(crew_hike_z, -1.0, 1.0);

	double m_sum = casco_kg + rig_kg;
	Vector3 tuig = rig_local - Vector3(0.0, tuig_zakt, 0.0);
	Vector3 mr_sum = casco_local * casco_kg + tuig * rig_kg;
	crew_positions.clear();

	Variant active_specs = Variant::lijst({});
	for (Variant s : crew_specs) {
		active_specs.append(s);
	}
	for (int64_t ex_i = 0; ex_i < mini(crew_count - crew_specs.size(), extra_crew_specs.size()); ex_i++) {
		if (ex_i >= 0) {
			active_specs.append(extra_crew_specs[ex_i]);
		}
	}

	for (Variant spec : active_specs) {
		double kg_b = getal(spec["kg"]);
		double dx = trim_c >= 0.0 ? (trim_c * getal(spec["fwd_range"])) : (trim_c * getal(spec["aft_range"]));
		double cx = clampf(getal(spec["base_x"]) + dx, crew_x_min, crew_x_max);
		double cy = getal(spec["base_y"]);
		double max_z = getal(spec["max_z"]);
		double cz = 0.0;
		if (auto_hike) {
			cz = -max_z * std::tanh(phi_rad / deg_to_rad(10.0));
		} else {
			cz = hike_c * max_z;
		}
		Vector3 p_crew = Vector3(cx, cy, cz);
		if (staand && crew_positions.is_empty()) {
			p_crew = wrikker_pos;
		}
		if (roeien && (crew_positions.size() == 1 || crew_positions.size() == 2)) {
			p_crew = Vector3(ROEIER_POS.x, ROEIER_POS.y, crew_positions.size() == 1 ? ROEIER_POS.z : -ROEIER_POS.z);
		} else if (roeien && crew_positions.size() == 3) {
			p_crew = Vector3(-1.45, cy, -0.42);
		}
		crew_positions.append(p_crew);
		m_sum += kg_b;
		mr_sum += p_crew * kg_b;
	}

	if (water_in_boat_kg > 0.1) {
		m_sum += water_in_boat_kg;
		mr_sum += water_cg_local * water_in_boat_kg;
	}

	total_mass = m_sum;
	cg_local = mr_sum / total_mass;

	// Free-surface correction, diagnostic only (Rawson & Tupper: FSC = rho * i / displacement mass).
	// The effect itself is in the forces: the water's CG really moves to the low side (step_bilge).
	fsc_live = water_in_boat_kg > 0.5 ? RHO_W * vol.i_free_surface / maxf(total_mass, 1.0) : 0.0;

	double ix = casco_kg * casco_k2.x + rig_kg * rig_k2.x;
	double iy = casco_kg * casco_k2.y + rig_kg * rig_k2.y;
	double iz = casco_kg * casco_k2.z + rig_kg * rig_k2.z;
	double ixy = 0.0;
	double ixz = 0.0;
	double iyz = 0.0;
	Vector3 dc = casco_local - cg_local;
	ix += casco_kg * (dc.y * dc.y + dc.z * dc.z);
	iy += casco_kg * (dc.x * dc.x + dc.z * dc.z);
	iz += casco_kg * (dc.x * dc.x + dc.y * dc.y);
	ixy -= casco_kg * dc.x * dc.y;
	ixz -= casco_kg * dc.x * dc.z;
	iyz -= casco_kg * dc.y * dc.z;
	Vector3 dr = tuig - cg_local;
	ix += rig_kg * (dr.y * dr.y + dr.z * dr.z);
	iy += rig_kg * (dr.x * dr.x + dr.z * dr.z);
	iz += rig_kg * (dr.x * dr.x + dr.y * dr.y);
	ixy -= rig_kg * dr.x * dr.y;
	ixz -= rig_kg * dr.x * dr.z;
	iyz -= rig_kg * dr.y * dr.z;
	for (int64_t i = 0; i < crew_positions.size(); i++) {
		double m_i = getal(active_specs[i]["kg"]);
		Vector3 d = crew_positions[i] - cg_local;
		ix += m_i * (d.y * d.y + d.z * d.z);
		iy += m_i * (d.x * d.x + d.z * d.z);
		iz += m_i * (d.x * d.x + d.y * d.y);
		ixy -= m_i * d.x * d.y;
		ixz -= m_i * d.x * d.z;
		iyz -= m_i * d.y * d.z;
	}
	if (water_in_boat_kg > 0.1) {
		// Free liquid contributes as a point mass at its current CG; slosh inertia is not modelled here.
		Vector3 dw = water_cg_local - cg_local;
		ix += water_in_boat_kg * (dw.y * dw.y + dw.z * dw.z);
		iy += water_in_boat_kg * (dw.x * dw.x + dw.z * dw.z);
		iz += water_in_boat_kg * (dw.x * dw.x + dw.y * dw.y);
		ixy -= water_in_boat_kg * dw.x * dw.y;
		ixz -= water_in_boat_kg * dw.x * dw.z;
		iyz -= water_in_boat_kg * dw.y * dw.z;
	}
	inertia_products_local = Vector3(ixy, ixz, iyz);
	// Existing diagonal added-inertia/floor approximations are retained pending calibration.
	inertia_local = Vector3(maxf(ix, 200.0), maxf(iy * 1.25, 1400.0), maxf(iz * 1.20, 1400.0));
}

// Integrate exact 3D waterline-clipped hydrostatic pressure & vertical/angular radiation damping.
// Transforms the 64 shared hull vertices ONCE (with inlined wave lookup) -> ultra-fast (< 1 ms/step)!
// Radiation damping below (1800 N s/m3 normal, 420 vertical) is for the vertical-plane motions only:
// heave, roll and pitch. Rotation about world up (yaw) is left out: the hull cross-flow, Munk moment and
// yaw damping in boat_physics already resist it, so including it braked every turn twice.
void HullHydrostatics::integrate_hydrostatics(const Vector3& pos_w, const Basis& basis_w, const Vector3& vel_w, const Vector3& omega_w, EnvState& env, double orb_y) {
	_sample_wave_patch(pos_w, basis_w, env);
	_transverse = basis_w.kolom(0).cross(Vector3::UP).normalized();
	_lateral_area = 0.0;
	_lateral_sum = Vector3::ZERO;
	if (lat_bin_area.size() != LAT_BINS) {
		lat_bin_area.resize(LAT_BINS);
		lat_bin_xsum.resize(LAT_BINS);
		lat_bin_zsum.resize(LAT_BINS);
	}
	lat_bin_area.fill(0.0);
	lat_bin_xsum.fill(0.0);
	lat_bin_zsum.fill(0.0);
	_cur_cg_w = pos_w + basis_w * cg_local;
	_cur_vel_y = vel_w.y;
	_cur_orb_y = orb_y;
	_cur_omega_w = omega_w;

	// Pass 1: Transform all 64 unique vertices ONCE + inlined bilinear Gerstner wave height
	double max_d = 0.0;
	double inv_dx = 1.0 / golf_dx;
	for (int64_t vi = 0; vi < n_verts; vi++) {
		Vector3 lp = _v_local[vi];
		Vector3 wp = pos_w + basis_w * lp;
		_v_world[vi] = wp;
		double fx = clampf((lp.x - golf_x0) * inv_dx, 0.0, 3.999);
		double fz = clampf((lp.z + 0.95) * 1.0526316, 0.0, 1.999);
		int64_t ix = geheel(fx);
		int64_t iz = geheel(fz);
		double ux = fx - getal(ix);
		double uz = fz - getal(iz);
		int64_t k = iz * 5 + ix;
		double a = _wh_patch[k] + (_wh_patch[k + 1] - _wh_patch[k]) * ux;
		double b = _wh_patch[k + 5] + (_wh_patch[k + 6] - _wh_patch[k + 5]) * ux;
		double d_v = (a + (b - a) * uz) - wp.y;
		_v_depth[vi] = d_v;
		if (d_v > max_d) {
			max_d = d_v;
		}
	}

	buoy_force_world = Vector3::ZERO;
	buoy_torque_world = Vector3::ZERO;
	damp_force_world = Vector3::ZERO;
	damp_torque_world = Vector3::ZERO;

	_acc_s_wet = 0.0;
	_acc_x_min = GD_INF;
	_acc_x_max = -GD_INF;
	_acc_z_min = GD_INF;
	_acc_z_max = -GD_INF;
	_acc_bow_a = 0.0;
	_acc_tr_a = 0.0;
	_acc_cb_sum = Vector3::ZERO;
	_acc_cb_w = 0.0;
	_acc_a_port = 0.0;
	_acc_a_stbd = 0.0;
	_acc_awp = 0.0;
	_acc_ixx = 0.0;
	_acc_iyy = 0.0;
	_acc_xf_sum = 0.0;
	wet_count = 0;

	// Pass 2: Clip only triangles with at least one submerged vertex (inlined fast-path for fully submerged tris!)
	for (int64_t i = 0; i < n_tris; i++) {
		int64_t ia = _tri_ia[i];
		int64_t ib = _tri_ib[i];
		int64_t ic = _tri_ic[i];
		double da = _v_depth[ia];
		double db = _v_depth[ib];
		double dc = _v_depth[ic];
		if (da <= 0.0 && db <= 0.0 && dc <= 0.0) {
			continue;
		}
		wet_count += 1;
		Vector3 ln = _tri_n[i];
		Vector3 wn = basis_w * ln;
		int64_t zone = _tri_zone[i];
		if (da > 0.0 && db > 0.0 && dc > 0.0) {
			Vector3 p0 = _v_world[ia];
			Vector3 p1 = _v_world[ib];
			Vector3 p2 = _v_world[ic];
			double area = (p1 - p0).cross(p2 - p0).length() * 0.5;
			if (area < 1e-7) {
				continue;
			}
			double d_sum = da + db + dc;
			double d_mean = minf(d_sum * 0.33333334, 1.4);
			double f_mag = RHO_W * G * d_mean * area;
			double inv_4s = 0.25 / d_sum;
			double w0 = (2.0 * da + db + dc) * inv_4s;
			double w1 = (da + 2.0 * db + dc) * inv_4s;
			double w2 = (da + db + 2.0 * dc) * inv_4s;
			Vector3 cp_w = p0 * w0 + p1 * w1 + p2 * w2;
			Vector3 cp_l = _v_local[ia] * w0 + _v_local[ib] * w1 + _v_local[ic] * w2;
			Vector3 f_p = wn * (-f_mag);
			buoy_force_world += f_p;
			Vector3 r_cg = cp_w - _cur_cg_w;
			buoy_torque_world += r_cg.cross(f_p);
			Vector3 v_rad = Vector3(0.0, _cur_vel_y - _cur_orb_y, 0.0) + Vector3(_cur_omega_w.x, 0.0, _cur_omega_w.z).cross(r_cg);
			double vn = v_rad.dot(wn);
			Vector3 f_damp = wn * (-1800.0 * area * vn);
			f_damp.y += -420.0 * area * v_rad.y * absf(wn.y);
			damp_force_world += f_damp;
			damp_torque_world += r_cg.cross(f_damp);
			_acc_s_wet += area;
			double projected = area * absf(wn.dot(_transverse));
			_lateral_area += projected;
			_lateral_sum += (_v_local[ia] + _v_local[ib] + _v_local[ic]) * (projected / 3.0);
			_bin_lateral(cp_l, projected);
			if (wn.y < -0.05) {
				double a_wp_i = area * (-wn.y);
				_acc_awp += a_wp_i;
				_acc_ixx += a_wp_i * (cp_l.z * cp_l.z + area * 0.08);
				_acc_iyy += a_wp_i * (cp_l.x * cp_l.x + area * 0.12);
				_acc_xf_sum += a_wp_i * cp_l.x;
			}
			if (cp_l.x < _acc_x_min) {
				_acc_x_min = cp_l.x;
			}
			if (cp_l.x > _acc_x_max) {
				_acc_x_max = cp_l.x;
			}
			if (cp_l.z < _acc_z_min) {
				_acc_z_min = cp_l.z;
			}
			if (cp_l.z > _acc_z_max) {
				_acc_z_max = cp_l.z;
			}
			if (zone == 1) {
				_acc_tr_a += area * maxf(0.0, -ln.x + 0.15);
			} else if (zone == 2) {
				_acc_bow_a += area * maxf(0.0, ln.x);
			}
			if (cp_l.z < -0.05) {
				_acc_a_port += area;
			} else if (cp_l.z > 0.05) {
				_acc_a_stbd += area;
			}
			if (f_p.y > 0.0) {
				_acc_cb_sum += cp_l * f_p.y;
				_acc_cb_w += f_p.y;
			}
		} else {
			_clip_and_accum_tri(_v_world[ia], _v_world[ib], _v_world[ic], _v_local[ia], _v_local[ib], _v_local[ic], da, db, dc, ln, wn, zone, true);
		}
	}

	// Gunwale freeboard directly from already-computed _v_depth!
	double min_fb = 1.0;
	for (int64_t gvi : _gunwale_vi) {
		double fb = -_v_depth[gvi];
		if (fb < min_fb) {
			min_fb = fb;
		}
	}
	gunwale_min_freeboard = min_fb;

	submerged_volume = maxf(buoy_force_world.y, 0.0) / (RHO_W * G);
	lateral_centre = _lateral_area > 1e-6 ? _lateral_sum / _lateral_area : Vector3(lateral_rest_x, 0.0, 0.0);
	lateral_area_live = 0.5 * _lateral_area;
	s_nat_live = maxf(_acc_s_wet, 0.5);
	awp_live = maxf(_acc_awp, 0.5);
	draft_live = clampf(max_d, 0.05, 0.85);
	lwl_live = wet_count > 6 ? clampf((_acc_x_max - _acc_x_min) + 0.25, 1.5, lwl_max) : 4.05;
	bwl_live = wet_count > 6 ? clampf((_acc_z_max - _acc_z_min) + 0.15, 0.5, bwl_max) : 1.54;
	bow_proj_area = _acc_bow_a;
	transom_area = _acc_tr_a;
	heel_asymmetry = (_acc_a_stbd - _acc_a_port) / maxf(_acc_a_stbd + _acc_a_port, 1.0);
	if (_acc_cb_w > 1.0) {
		cb_local = _acc_cb_sum / _acc_cb_w;
	}

	// Exact Naval Architecture Stability Parameters: KB, KG, BM_T = I_xx/V, BM_L = I_yy/V, GM_T_fluid = GM_solid - FSC!
	double v_ref = maxf(submerged_volume, 0.35);
	double xf = _acc_xf_sum / awp_live;
	double iyy_cf = maxf(0.5, _acc_iyy - awp_live * xf * xf);
	kb_live = maxf(0.05, cb_local.y - keel_y_local);
	kg_live = maxf(0.10, cg_local.y - keel_y_local);
	bm_t_live = clampf(_acc_ixx / v_ref, 0.20, 2.20);
	bm_l_live = clampf(iyy_cf / v_ref, 1.50, 14.0);
	gm_t_solid = kb_live + bm_t_live - kg_live;
	gm_t_fluid = gm_t_solid - fsc_live;
	gm_l_live = kb_live + bm_l_live - kg_live;
	double bt_local_x = (basis_w.transposed() * buoy_torque_world).x;
	gz_live = -bt_local_x / maxf(total_mass * G, 100.0);
}

Variant HullHydrostatics::compute_trim_drag(double u_speed, double pitch_rad, double froude) {
	double v_abs = absf(u_speed);
	double q_w = 0.5 * RHO_W * v_abs * v_abs;

	double bow_excess = maxf(0.0, bow_proj_area - ref_bow_proj_area * 1.10);
	double bow_down = maxf(0.0, -pitch_rad - deg_to_rad(0.6));
	double bow_block_n = q_w * (0.95 * bow_excess + 0.55 * bow_down * bow_down * 18.0);

	double stern_excess = maxf(0.0, transom_area - ref_stern_area * 1.12);
	double stern_down = maxf(0.0, pitch_rad - deg_to_rad(0.7));
	double transom_clear = 1.0 - EnvState::smooth_step(0.38, 0.55, froude);
	double transom_n = q_w * (0.78 * stern_excess + 0.35 * stern_down * stern_down * 14.0) * transom_clear;

	double wave_trim_fac = 1.0 + 4.8 * bow_down + 26.0 * bow_down * bow_down + 2.4 * stern_down + 12.0 * stern_down * stern_down;

	return Variant::boek({{"bow_block_N", bow_block_n}, {"transom_drag_N", transom_n}, {"wave_trim_factor", wave_trim_fac}});
}

}  // namespace zeil
