// Gemaakt uit scripts/core/boat_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "boat_physics.h"

namespace zeil {

const Variant BoatPhysics::ROER_MASSA = Variant::lijst({Variant::lijst({8.9, Vector3(-2.633, -0.085, 0.0), 0.00113, 0.72}), Variant::lijst({6.0, Vector3(-2.604, 0.304, 0.0), 0.00077, 0.0}), Variant::lijst({1.3, Vector3(-2.783, 0.741, 0.0), 0.00016, 0.0}), Variant::lijst({0.6, Vector3(-2.493, 0.807, 0.0), 0.00115, 0.0})});

const Vector2 BoatPhysics::ROEI_DOL = Vector2(-0.12, 0.87);

// Neemt de instellingen van data/vlet_physics.json over (Variant::lees_json).
void BoatPhysics::load_config(Variant instellingen) {
	cfg = instellingen;
	_lees_boottype();
	recalculate();
}

// Maten die per boottype anders zijn. De rekenregels zelf zijn voor elke boot gelijk.
void BoatPhysics::_lees_boottype() {
	soort = tekst(cfg.get("soort", "vlet"));
	Variant romp = cfg.get("romp", Variant::boek({}));
	hull_half_len = getal(romp.get("half_len", HULL_HALF_LEN));
	hull_half_beam = getal(romp.get("half_breed", HULL_HALF_BEAM));
	hull_outline = PackedVector2Array();
	if (romp.has("contour")) {
		for (Variant pt : romp["contour"]) {
			if ((pt).size() >= 2) {
				hull_outline.append(Vector2(getal(pt[0]), getal(pt[1])));
			}
		}
	}
	wrik_x = getal(romp.get("wrik_x", -2.38));
	Variant roer = cfg["aanhangsels"]["roer"];
	roer_traagheid = getal(roer.get("traagheid", 2.5));
	roer_massa = ROER_MASSA;
	if (roer.has("delen")) {
		roer_massa = Variant::lijst({});
		for (Variant d : roer["delen"]) {
			roer_massa.append(Variant::lijst({getal(d[0]), Vector3(getal(d[1][0]), getal(d[1][1]), getal(d[1][2])), getal(d[2]), getal(d[3])}));
		}
	}
	zwaard_dwars = naar_PackedFloat64Array(cfg["aanhangsels"]["zwaard"].get("dwars_m", Variant::lijst({0.0})));
	_zet_zwaarden(1.0);
}

// Zijzwaarden: alleen aan lij neer, het loefzwaard gaat op.
double BoatPhysics::_zwaard_doel(int64_t k, double stand) {
	return zwaard_dwars.size() == 1 || zwaard_dwars[k] * -getal(zeilkant_main) > 0.0 ? stand : 0.0;
}

void BoatPhysics::_zet_zwaarden(double stand) {
	board = stand;
	zwaard_standen.resize(zwaard_dwars.size());
	_zwaard_sep.resize(zwaard_dwars.size());
	_zwaard_sep.fill(0.0);
	for (int64_t k = 0; k < zwaard_dwars.size(); k++) {
		zwaard_standen[k] = _zwaard_doel(k, stand);
	}
}

void BoatPhysics::init_geometry(ModelData& model) {
	Variant mm = model.meta;
	Variant hinge = mm.get("hinge", Variant::lijst({Variant::lijst({-2.255, -0.091, 0.0}), Variant::lijst({-2.865, 0.729, 0.0})}));
	Vector3 hinge_a = Vector3(getal(hinge[0][0]), getal(hinge[0][1]), getal(hinge[0][2]));
	Vector3 hinge_b = Vector3(getal(hinge[1][0]), getal(hinge[1][1]), getal(hinge[1][2]));
	rudder_stock_point_model = hinge_a.lerp(hinge_b, 0.5);
	rudder_stock_axis_model = (hinge_b - hinge_a).normalized();
	mast_x_local = getal(mm.get("mastX", 0.895));
	double mast_foot = getal(mm.get("mastFoot", -0.17));
	double mast_len = getal(mm.get("mastLen", 5.388));
	double mast_top = mast_foot + mast_len;
	// Real rig (data/vlet_physics.json "tuig", measured in the new 3D model)
	Variant tuig = cfg.get("tuig", Variant::boek({}));
	double boom_y = getal(tuig.get("giek_y", 0.95));
	double boom_len = getal(tuig.get("giek_lengte_achter_mast", getal(mm.get("boomLen", 2.88)) - 0.12));
	double gaff_len = getal(tuig.get("gaffel_lengte", getal(mm.get("gaffLen", 2.84)) - 0.10));
	double throat_y = getal(tuig.get("gaffel_y", mast_foot + mast_len * 0.71)) - boom_y;
	Variant stem_arr = mm.get("stem", Variant::lijst({2.855, 0.754, 0.0}));
	Vector3 stem = Vector3(getal(stem_arr[0]), getal(stem_arr[1]), getal(stem_arr[2]));

	vlm.configure(5, 4, 6, 5);
	Variant zeilen = cfg.get("zeilen", Variant::boek({}));
	vlm.spec_area_main = getal(zeilen.get("grootzeil", Variant::boek({})).get("oppervlak_m2", 0.0));
	vlm.spec_area_jib = getal(zeilen.get("fok", Variant::boek({})).get("oppervlak_m2", 0.0));
	main_cloth.gaff_base_angle = deg_to_rad(getal(tuig.get("gaffel_hoek_gr", 54.0)));
	main_cloth.luff_off = getal(tuig.get("voorlijk_achter_mast", 0.10));
	main_cloth.foot_dy = getal(tuig.get("onderlijk_boven_giek", 0.028));
	main_cloth.head_dy = getal(tuig.get("bovenlijk_onder_gaffel", 0.027));
	main_cloth.losse_broek = ja(tuig.get("losse_broek", false));
	main_cloth.kop_kromming = tuig.get("bovenlijk_kromming", Variant::lijst({}));
	main_cloth.giek_traagheid = getal(tuig.get("giek_traagheid", 24.0));
	main_cloth.schoot_arm = getal(tuig.get("schoot_arm", 1.30));
	main_cloth.gaffel_traagheid = getal(tuig.get("gaffel_traagheid", 8.0));
	main_cloth.init_mainsail(5, 4, mast_x_local, boom_y, boom_len, throat_y, gaff_len);
	Vector3 jib_t = Vector3(stem.x - 0.04, stem.y + 0.02, 0.0);
	Vector3 jib_h = jib_t.lerp(Vector3(mast_x_local + 0.04, mast_top - 0.10, 0.0), 0.97);
	Vector3 jib_c = Vector3(1.25, 0.95, 0.0);
	// Real jib corners (data/vlet_physics.json zeilen.fok.hoekpunten_xz: hals, top, schoothoek in model
	// metres, x from the transom, z up): game x = x - 2.85, y = z - 0.291. The clew sits almost straight
	// above the sheet lead on the gunwale, so the sheet pulls the leech down instead of only aft.
	Variant fok_cfg = cfg.get("zeilen", Variant::boek({})).get("fok", Variant::boek({}));
	Variant hp = fok_cfg.get("hoekpunten_xz", Variant::lijst({}));
	Lijst<Vector3> corners = ModelData::jib_geometry(hp, ja(fok_cfg.get("langs_voorstag", false)));
	if (!corners.is_empty()) {
		jib_t = corners[0];
		jib_h = corners[1];
		jib_c = corners[2];
	}
	_reven = cfg.get("reven", Variant::boek({}));
	rif_max = geheel(_reven.get("slagen_max", 0));
	_rif_tijd = getal(_reven.get("slag_s", 4.0));
	_fok_tijd = getal(_reven.get("fok_wissel_s", 8.0));
	_zakt_kg = getal(_reven.get("gaffel_en_doek_kg", 0.0));
	_opp_groot = vlm.spec_area_main;
	_fokken = Variant::lijst({Variant::lijst({jib_t, jib_h, jib_c, vlm.spec_area_jib})});
	Variant storm = zeilen.get("stormfok", Variant::boek({}));
	if (!storm.is_empty()) {
		_fokken.append(stormfok_vorm(_fokken[0], storm));
	}
	jib_cloth.init_jib(6, 5, jib_t, jib_h, jib_c);
	Variant oog = tuig.get("fokleioog", Variant::lijst({}));
	if (oog.size() == 3) {
		jib_cloth.lead_oog = Vector3(getal(oog[0]), getal(oog[1]), getal(oog[2]));
	}
	jib_cloth.dolboord = tuig.get("dolboord", Variant::lijst({}));
	jib_cloth.build_sheet_table();

	hydro.build_from_model(model, cfg);
	mass = hydro.total_mass;
}

double BoatPhysics::_interp(double x, Variant xs, Variant ys) {
	int64_t n = xs.size();
	if (n < 2) {
		return ys.size() > 0 ? getal(ys[0]) : 0.0;
	}
	int64_t i = 0;
	if (x <= getal(xs[0])) {
		i = 0;
	} else if (x >= getal(xs[n - 1])) {
		i = n - 2;
	} else {
		for (int64_t j = 0; j < n - 1; j++) {
			if (getal(xs[j]) <= x) {
				i = j;
			}
		}
	}
	double denom = getal(xs[i + 1]) - getal(xs[i]);
	double t = absf(denom) > 1e-12 ? (x - getal(xs[i])) / denom : 0.0;
	return getal(ys[i]) + t * (getal(ys[i + 1]) - getal(ys[i]));
}

// Resultant aerodynamic centre in the sail plane z=0. The yaw moment is about CG.
// F_port = -F_z in the Godot boat frame (+Z = starboard).
Variant BoatPhysics::resultant_lateral_centre_x(double cg_x, double cg_z, const Vector3& force, const Vector3& moment, double fallback_x, double min_lateral_force) {
	double f_port = -force.z;
	if (absf(f_port) < min_lateral_force) {
		return Variant::boek({{"x", fallback_x}, {"defined", false}, {"lateral_force", f_port}});
	}
	// M_y = (z_app - z_G) F_x + (x_app - x_G) F_port; z_app = 0.
	double x_app = cg_x + (moment.y + cg_z * force.x) / f_port;
	return Variant::boek({{"x", x_app}, {"defined", true}, {"lateral_force", f_port}});
}

// Resultant hydrodynamic lateral centre in the horizontal plane.
// yaw_moment = Σ[(x_i-x_G) F_port,i - y_i F_x,i], so add Σ(y_i F_x,i) before dividing.
Variant BoatPhysics::lateral_resistance_centre_x(double cg_x, double lateral_force_port, double yaw_moment, double lateral_fx_moment, double fallback_x, double min_lateral_force) {
	if (absf(lateral_force_port) < min_lateral_force) {
		return Variant::boek({{"x", fallback_x}, {"defined", false}, {"lateral_force", lateral_force_port}});
	}
	return Variant::boek({{"x", cg_x + (yaw_moment + lateral_fx_moment) / lateral_force_port}, {"defined", true}, {"lateral_force", lateral_force_port}});
}

// Instantaneous centre of rotation (ICR) for planar body motion.
// Local convention: +x forward, +y port; x/y are relative to the centre of gravity.
Variant BoatPhysics::instantaneous_centre_of_rotation(double u_forward, double v_port, double yaw_rate, double min_yaw_rate) {
	if (absf(yaw_rate) < min_yaw_rate) {
		return Variant::boek({{"defined", false}, {"x", 0.0}, {"y_port", 0.0}, {"radius", 0.0}});
	}
	double x_icr = -v_port / yaw_rate;
	double y_icr = u_forward / yaw_rate;
	return Variant::boek({{"defined", true}, {"x", x_icr}, {"y_port", y_icr}, {"radius", std::sqrt(u_forward * u_forward + v_port * v_port) / absf(yaw_rate)}});
}

// Port-positive helm. Use the full inflow direction for force projection and
// the nearest blade edge for incidence, including sternway and lateral drift.
double BoatPhysics::rudder_incidence(double forward, double port, double helm, double downwash) {
	if (forward * forward + port * port < 1e-8) {
		return 0.0;
	}
	return wrapf(std::atan2(port, forward) + helm - downwash, -GD_PI * 0.5, GD_PI * 0.5);
}

// Water mass [kg] that moves along with a plate of this chord and immersed depth, broadside on. The surface is a
// mirror plane, so half of a plate of 2 x depth. Rectangular plate, a = short side, b = long side:
// K rho pi/4 a^2 b, with K a fit through b/a = 1: 0.58, 2: 0.76, 4: 0.87
// (DNV-RP-C205 app. D, quoted from memory; the table could not be checked online).
double BoatPhysics::plaat_meewater(double koorde, double diepte) {
	double kort = minf(koorde, 2.0 * diepte);
	double lang = maxf(koorde, 2.0 * diepte);
	if (kort <= 0.0) {
		return 0.0;
	}
	return 0.5 * RHO_W * GD_PI * 0.25 * kort * kort * lang / (1.0 + 0.727 * std::pow(kort / lang, 1.15));
}

Vector2 BoatPhysics::_vleugel_coefficienten(double alpha, double ar, double clmax, double cd0, double eff) {
	double s = alpha >= 0.0 ? 1.0 : -1.0;
	double a = absf(alpha);
	double cl_a = GD_TAU * ar / (ar + 2.0);
	double cl_aan = clmax * std::tanh(cl_a * a / maxf(clmax, 1e-6));
	double cd_aan = cd0 + (cl_aan * cl_aan) / (GD_PI * ar * eff);
	double a_st = clmax / cl_a + deg_to_rad(3.0);
	double w_exp = clampf(-(a - a_st) / deg_to_rad(3.0), -40.0, 40.0);
	double w = 1.0 / (1.0 + std::exp(w_exp));
	double cn = 1.2 * std::sin(minf(a, GD_PI));
	double cl = (1.0 - w) * cl_aan + w * cn * std::cos(a);
	double cd = (1.0 - w) * cd_aan + w * (cn * std::sin(a) + cd0);
	return Vector2(s * cl, cd);
}

// Which jib sheet is hauled now, as jib_mode: "sb" (starboard) or "bb" (port).
std::string BoatPhysics::fok_kant() {
	return zeilkant_jib == -1 ? "sb" : "bb";
}

// Does the jib stand aback with this jib_mode? For "sb"/"bb" that depends on the wind.
bool BoatPhysics::fok_staat_bak(const std::string& jib_mode) {
	return jib_mode == "bak" || ((jib_mode == "sb" || jib_mode == "bb") && fok_over);
}

// The player sails with one sheet of their own choice: pin the side the jib is on now, once there is wind in it.
void BoatPhysics::kies_fok_kant(Variant inp) {
	if (_aw_init && tekst(inp.get("jib_mode", "normal")) == "normal" && getal(inp.get("jib_hoist", 1.0)) > 0.5) {
		inp["jib_mode"] = fok_kant();
	}
}

// Let go of the hauled jib sheet and take the one on the other side.
std::string BoatPhysics::wissel_fok(Variant inp) {
	std::string m = tekst(inp.get("jib_mode", "normal"));
	std::string nu = m == "sb" || m == "bb" ? m : fok_kant();
	inp["jib_mode"] = nu == "sb" ? "bb" : "sb";
	return inp["jib_mode"];
}

// Centreboard geometry for board position b (0 up .. 1 down), interpolated from the config table:
// [area below the keel m2, depth below the keel m, x centre of pressure, x blade centre].
PackedFloat32Array BoatPhysics::zwaard_stand(Variant standen, double b) {
	int64_t k = 0;
	while (k < standen.size() - 2 && b > getal(standen[k + 1][0])) {
		k += 1;
	}
	double f = clampf((b - getal(standen[k][0])) / (getal(standen[k + 1][0]) - getal(standen[k][0])), 0.0, 1.0);
	PackedFloat32Array uit;
	for (int64_t i = 1; i < 5; i++) {
		uit.append(lerpf(getal(standen[k][i]), getal(standen[k + 1][i]), f));
	}
	return uit;
}

// Same coefficients, with the stall weight w (0 attached .. 1 separated) given from outside
// (dynamic stall: a lagged separation instead of the static one).
Vector2 BoatPhysics::_vleugel_coefficienten_w(double alpha, double ar, double clmax, double cd0, double eff, double w) {
	double s = alpha >= 0.0 ? 1.0 : -1.0;
	double a = absf(alpha);
	double cl_a = GD_TAU * ar / (ar + 2.0);
	double cl_aan = clmax * std::tanh(cl_a * a / maxf(clmax, 1e-6));
	double cd_aan = cd0 + (cl_aan * cl_aan) / (GD_PI * ar * eff);
	double cn = 1.2 * std::sin(minf(a, GD_PI));
	double ww = clampf(w, 0.0, 1.0);
	double cl = (1.0 - ww) * cl_aan + ww * cn * std::cos(a);
	double cd = (1.0 - ww) * cd_aan + ww * (cn * std::sin(a) + cd0);
	return Vector2(s * cl, cd);
}

// Stall weight used in _vleugel_coefficienten: 0 = attached flow, 1 = fully separated (flat plate).
double BoatPhysics::_overtrek_fractie(double alpha, double ar, double clmax) {
	double cl_a = GD_TAU * ar / (ar + 2.0);
	double a_st = clmax / cl_a + deg_to_rad(3.0);
	return 1.0 / (1.0 + std::exp(clampf(-(absf(alpha) - a_st) / deg_to_rad(3.0), -40.0, 40.0)));
}

double BoatPhysics::_bessel_i1(double x) {
	if (x < 3.75) {
		double t = std::pow(x / 3.75, 2.0);
		return x * (0.5 + t * (0.87890594 + t * (0.51498869 + t * (0.15084934 + t * (0.02658733 + t * (0.00301532 + t * 0.00032411))))));
	}
	double t = 3.75 / x;
	return std::exp(x) / std::sqrt(x) * (0.39894228 + t * (-0.03988024 + t * (-0.00362018 + t * (0.00163801 + t * (-0.01031555 + t * (0.02282967 + t * (-0.02895312 + t * (0.01787654 - t * 0.00420059))))))));
}

double BoatPhysics::_bessel_k1(double x) {
	double xs = maxf(x, 1e-6);
	if (xs <= 2.0) {
		double t = std::pow(xs / 2.0, 2.0);
		return std::log(xs / 2.0) * _bessel_i1(xs) + (1.0 / xs) * (1.0 + t * (0.15443144 + t * (-0.67278579 + t * (-0.18156897 + t * (-0.01919402 + t * (-0.00110404 - t * 0.00004686))))));
	}
	double t = 2.0 / xs;
	return std::exp(-xs) / std::sqrt(xs) * (1.25331414 + t * (0.23498619 + t * (-0.03655620 + t * (0.01504268 + t * (-0.00780353 + t * (0.00325614 - t * 0.00068245))))));
}

double BoatPhysics::_golfgetal(double omega, double diepte) {
	double k = omega * omega / G;
	for (int64_t _i = 0; _i < 20; _i++) {
		double th = std::tanh(k * diepte);
		double f = G * k * th - omega * omega;
		double df = G * th + G * k * diepte * (1.0 - th * th);
		if (absf(df) < 1e-12) {
			break;
		}
		k -= f / df;
	}
	return maxf(k, 1e-4);
}

Vector2 BoatPhysics::golven_uit_wind(double u_wind, double strijklengte, double ref_hoogte, double exponent) {
	double u10 = maxf(0.3, u_wind * std::pow(10.0 / ref_hoogte, exponent));
	double x_dim = maxf(1.0, G * maxf(strijklengte, 1.0) / (u10 * u10));
	double hs = minf(0.0016 * std::sqrt(x_dim), 0.2433) * u10 * u10 / G;
	double wp = maxf(22.0 * std::pow(x_dim, -0.33), 0.855) * G / u10;
	return Vector2(hs, GD_TAU / wp);
}

void BoatPhysics::recalculate() {
	Variant m_cfg = cfg["massa"];
	mass = getal(m_cfg["casco_kg"]) + getal(m_cfg["tuigage_kg"]);
	for (Variant b : m_cfg["bemanning"]) {
		mass += getal(b["kg"]);
	}
	Variant h_cfg = cfg["hydrostatica"];
	Variant tab = (h_cfg["tabel"]).duplicate();
	_sorteer_op_massa(tab);
	Variant mk = Variant::lijst({});
	Variant wl_a = Variant::lijst({});
	Variant lwl_a = Variant::lijst({});
	Variant bwl_a = Variant::lijst({});
	Variant awp_a = Variant::lijst({});
	for (Variant row : tab) {
		mk.append(getal(row["massa_kg"]));
		wl_a.append(getal(row["waterlijn_z"]));
		lwl_a.append(getal(row["lwl"]));
		bwl_a.append(getal(row["bwl"]));
		awp_a.append(getal(row["waterlijnoppervlak"]));
	}
	z_wl = _interp(mass, mk, wl_a);
	lwl = _interp(mass, mk, lwl_a);
	bwl = _interp(mass, mk, bwl_a);
	s_nat = getal(h_cfg["nat_oppervlak_factor"]) * _interp(mass, mk, awp_a);

	Variant d_cfg = cfg["dynamica"];
	m_x = mass * (1.0 + getal(d_cfg["toegevoegde_massa_vooruit"]));
	m_y = mass * (1.0 + getal(d_cfg["toegevoegde_massa_opzij"]));
	i_z_vs = mass * std::pow(getal(d_cfg["gyratiestraal_gieren_m"]), 2.0) * 1.3;
	i_x_vs = mass * std::pow(getal(d_cfg["gyratiestraal_hellen_m"]), 2.0);
	c_roll = 2.0 * getal(d_cfg["helldemping_ratio"]) * std::sqrt(maxf(1.0, mass * G * 0.72 * i_x_vs));

	golf_segmenten.clear();
	if (cfg.has("golven")) {
		Variant wl_xy = cfg["golven"]["waterlijn_xy"];
		Lijst<Vector2> rand;
		for (Variant pt : wl_xy) {
			rand.append(Vector2(getal(pt[0]), getal(pt[1])));
		}
		for (int64_t idx = wl_xy.size() - 1; idx > -1; idx--) {
			Variant pt = wl_xy[idx];
			rand.append(Vector2(getal(pt[0]), -getal(pt[1])));
		}
		int64_t rlen = rand.size();
		for (int64_t i = 0; i < rlen; i++) {
			Vector2 p0 = rand[i];
			Vector2 p1 = rand[(i + 1) % rlen];
			double dl = p0.distance_to(p1);
			if (dl < 1e-6) {
				continue;
			}
			double tx = (p1.x - p0.x) / dl;
			double ty = (p1.y - p0.y) / dl;
			golf_segmenten.append(Variant::boek({{"xm", 0.5 * (p0.x + p1.x)}, {"ym", 0.5 * (p0.y + p1.y)}, {"tx", tx}, {"ty", ty}, {"nx", ty}, {"ny", -tx}, {"dl", dl}}));
		}
	}
}

double BoatPhysics::_wind_op_hoogte(double v_ref, double h) {
	Variant w_cfg = cfg["wind"];
	return v_ref * std::pow(maxf(0.3, h) / getal(w_cfg["referentiehoogte_m"]), getal(w_cfg["profiel_exponent"]));
}

Vector3 BoatPhysics::_golfkracht(double hs, double tp, double richting_lichaam, double u_speed) {
	if (hs <= 0.005 || tp <= 0.05 || golf_segmenten.is_empty()) {
		return Vector3::ZERO;
	}
	Variant gv = cfg["golven"];
	double kx = -std::cos(richting_lichaam);
	double ky = -std::sin(richting_lichaam);
	Vector3 g1 = Vector3::ZERO;
	Vector3 g2 = Vector3::ZERO;
	for (Variant seg : golf_segmenten) {
		double kn = kx * getal(seg["nx"]) + ky * getal(seg["ny"]);
		if (kn >= 0.0) {
			continue;
		}
		double dl = getal(seg["dl"]);
		double tx = getal(seg["tx"]);
		double ty = getal(seg["ty"]);
		double nx = getal(seg["nx"]);
		double ny = getal(seg["ny"]);
		double xm = getal(seg["xm"]);
		double ym = getal(seg["ym"]);
		double a1 = kn * kn * dl;
		double a2 = (1.0 + tx * (tx * kx + ty * ky)) * dl;
		double mom_arm = (xm - x_cg_vs) * ny - ym * nx;
		g1.x -= a1 * nx;
		g1.y -= a1 * ny;
		g1.z -= a1 * mom_arm;
		g2.x -= a2 * nx;
		g2.y -= a2 * ny;
		g2.z -= a2 * mom_arm;
	}

	double wp = GD_TAU / tp;
	int64_t n_steps = geheel(gv["spectrum_stappen"]);
	double gam = getal(gv["spectrum_gamma"]);
	double ratio = 3.5 / 0.7;
	PackedFloat64Array ws;
	PackedFloat64Array dw;
	PackedFloat64Array vorm;
	ws.resize(n_steps);
	dw.resize(n_steps);
	vorm.resize(n_steps);
	double m0 = 0.0;
	for (int64_t i = 0; i < n_steps; i++) {
		double fi = getal(i);
		double fn = getal(n_steps);
		double w = wp * 0.7 * std::pow(ratio, (fi + 0.5) / fn);
		double d_w = wp * 0.7 * (std::pow(ratio, (fi + 1.0) / fn) - std::pow(ratio, fi / fn));
		double sg = w <= wp ? 0.07 : 0.09;
		double r_exp = std::exp(-std::pow(w - wp, 2.0) / (2.0 * sg * sg * wp * wp));
		double v_s = std::pow(w, -5.0) * std::exp(-1.25 * std::pow(wp / w, 4.0)) * std::pow(gam, r_exp);
		ws[i] = w;
		dw[i] = d_w;
		vorm[i] = v_s;
		m0 += v_s * d_w;
	}
	if (m0 <= 1e-12) {
		return Vector3::ZERO;
	}
	double schaal = hs * hs / 16.0 / m0;
	double uv = maxf(u_speed, 0.0);
	double diepte = getal(gv["waterdiepte_m"]);
	double diepgang = getal(gv["diepgang_m"]);
	Vector3 f_res = Vector3::ZERO;
	for (int64_t i = 0; i < n_steps; i++) {
		double w = ws[i];
		double za2 = 2.0 * vorm[i] * schaal * dw[i];
		double k = _golfgetal(w, diepte);
		double kd = k * diepgang;
		double i1 = _bessel_i1(kd);
		double k1 = _bessel_k1(kd);
		double alfa = (GD_PI * GD_PI * i1 * i1) / maxf(GD_PI * GD_PI * i1 * i1 + k1 * k1, 1e-12);
		double c = 0.5 * RHO_W * G * za2 * alfa;
		double snel = 2.0 * w * uv / G * maxf(0.0, -kx);
		if (kx > 0.0) {
			double fac = maxf(0.0, 1.0 - uv * kx * k / w);
			c *= fac * fac;
		}
		f_res += (g1 + g2 * snel) * c;
	}
	return f_res;
}

void BoatPhysics::reset_state(double start_x, double start_z, double compass_heading) {
	pos = Vector3(start_x, 0.04, start_z);
	roei_x = 0.5;
	roei_diep = false;
	roei_draai = 0.0;
	roei_kracht = 0.0;
	_roei_t = 0.0;
	yaw = GD_PI * 0.5 - compass_heading;
	pitch = 0.0;
	phi = 0.0;
	u = 0.0;
	v = 0.0;
	r = 0.0;
	p_roll = 0.0;
	vy = 0.0;
	q_pitch = 0.0;
	boom = 0.0;
	jib = 0.0;
	rudder = 0.0;
	rudder_rate = 0.0;
	rudder_accel = 0.0;
	free_helm_drive = 0.0;
	Variant ro_reset = cfg["aanhangsels"]["roer"];
	double koorde_reset = getal(ro_reset["oppervlak_m2"]) / maxf(getal(ro_reset["diepte_m"]), 0.05);
	free_helm_added_inertia = plaat_meewater(koorde_reset, getal(ro_reset["diepte_m"])) * 0.25 * koorde_reset * koorde_reset;  // estimate for the first step
	_prev_jib_mode = "normal";
	_prev_roer_vs = 0.0;
	_prev_roer_rate = 0.0;
	board_sep = 0.0;
	_zet_zwaarden(1.0);
	rudder_sep = 0.0;
	rudder_sep_dyn = 0.0;
	rudder_nc_force = 0.0;
	rudder_pitch_deg = 0.0;
	_aw_init = false;
	_vlm_counter = 0;
	_vlm_aic_counter = 0;
	vlm.invalidate_cache();
	_actual_crew_trim_x = crew_trim_x;
	_actual_crew_hike_z = crew_hike_z;
	hydro.water_in_boat_kg = 0.0;
	rudder_ventilation = 0.0;
	awa_leeway_shift_deg = 0.0;
	flooded = false;
	on_land = false;
	heel = 0.0;
	_was_on_land = false;
	in_contact = false;
	contact_force = 0.0;
	afduw_t = 0.0;
	main_hoist = 1.0;
	jib_hoist = 1.0;
	main_cloth.reset_to_side(1.0, piekeval, outhaul);
	jib_cloth.reset_to_side(1.0);
}

// Hoeken van de stormfok aan hetzelfde voorstag: korter voorlijk, korter onderlijk en een hogere schoothoek.
// Het oppervlak schaalt met de echte driehoek.
Variant BoatPhysics::stormfok_vorm(Variant fok, Variant c) {
	Vector3 hals = fok[0];
	Vector3 top = hals.lerp(fok[1], getal(c["voorlijk_deel"]));
	Vector3 schoot = hals + ((Vector3(fok[2])) - hals) * getal(c["onderlijk_deel"]) + Vector3::UP * getal(c["schoothoek_hoger_m"]);
	double deel = (top - hals).cross(schoot - hals).length() / ((Vector3(fok[1])) - hals).cross((Vector3(fok[2])) - hals).length();
	return Variant::lijst({hals, top, schoot, getal(fok[3]) * deel});
}

bool BoatPhysics::kan_reven() {
	return rif_max > 0;
}

bool BoatPhysics::heeft_stormfok() {
	return _fokken.size() > 1;
}

// Zoveel meter doek zit er na dit aantal slagen om de giek. Elke slag is iets langer dan de vorige, want de rol wordt dikker.
double BoatPhysics::rif_lengte(double slagen, Variant reven) {
	return GD_PI * slagen * (getal(reven["giek_dikte_m"]) + slagen * getal(reven["doek_dikte_m"]));
}

// Zoveel slagen zitten er nu in. Zeil, zeilpunt, oppervlak en gewicht gaan mee.
void BoatPhysics::zet_rif(double slagen) {
	slagen = clampf(slagen, 0.0, rif_max);
	if (slagen == rif) {
		return;
	}
	rif = slagen;
	main_cloth.zet_rif(rif > 0.0 ? rif_lengte(rif, _reven) : 0.0);
	vlm.spec_area_main = _opp_groot * main_cloth.rif_deel();
	hydro.tuig_zakt = _zakt_kg * main_cloth.rif_m / maxf(hydro.rig_kg, 1.0);
}

// Meteen de andere fok aan het voorstag.
void BoatPhysics::zet_stormfok(bool aan) {
	aan = aan && heeft_stormfok();
	fok_wissel_t = 0.0;
	if (aan == stormfok || _fokken.is_empty()) {
		return;
	}
	stormfok = aan;
	Variant f = _fokken[geheel(aan)];
	vlm.spec_area_jib = getal(f[3]);
	jib_cloth.init_jib(6, 5, f[0], f[1], f[2]);
	jib_cloth.build_sheet_table();
	if (zeilkant_jib == 1) {
		jib_cloth.reset_to_side(-1.0);
	}
	vlm.invalidate_cache();
	_vlm_counter = 0;
	_vlm_aic_counter = 0;
}

// Reven en fok wisselen gaan stap voor stap. Geeft terug hoe ver de fok nu gehesen mag zijn.
double BoatPhysics::_reef_stap(Variant input, double dt) {
	if (kan_reven()) {
		zet_rif(move_toward(rif, clampf(getal(input.get("rif", 0.0)), 0.0, rif_max), dt / _rif_tijd));
	}
	double fok_op = getal(input.get("jib_hoist", 1.0));
	if (!heeft_stormfok()) {
		return fok_op;
	}
	bool wil = ja(input.get("stormfok", false));
	if (wil == stormfok) {
		fok_wissel_t = 0.0;
		return fok_op;
	}
	if (jib_hoist <= 0.0) {  // beneden: losmaken en de andere aanslaan
		fok_wissel_t = (fok_wissel_t > 0.0 ? fok_wissel_t : _fok_tijd) - dt;
		if (fok_wissel_t <= 0.0) {
			zet_stormfok(wil);
			return fok_op;
		}
	}
	return 0.0;
}

// Zeilen in één keer omlaag: een boot die afgemeerd wordt neergelegd.
void BoatPhysics::strijk_meteen() {
	main_hoist = 0.0;
	jib_hoist = 0.0;
}

double BoatPhysics::_hoist_toward(double cur, double target, double dt) {
	target = clampf(target, 0.0, 1.0);
	if (target < cur) {
		return maxf(target, cur - STRIKE_RATE * dt);
	}
	return minf(target, cur + HOIST_RATE * dt);
}

// Evaluate live 3D apparent wind velocity at any boat-local point (used by 3D slot streamlines & masthead windvane!).
Vector3 BoatPhysics::eval_wind_at_local(const Vector3& lp) {
	double h_above_water = maxf(0.3, (pos + _last_basis * lp).y);
	double v_air_mag = _wind_op_hoogte(_last_ws_eff, h_above_water);
	Vector3 v_air = _last_w_dir_local * v_air_mag;
	Vector3 v_pt = _last_vel_local + _last_omega_local.cross(lp - hydro.cg_local);
	return v_air - v_pt;
}

// WP-3.3 — Dichtstbijzijnde punten tussen segment p1-q1 en p2-q2 (2D): [punt op 1, punt op 2].
Vector2 BoatPhysics::_closest_point_on_segment(const Vector2& p, const Vector2& a, const Vector2& b) {
	Vector2 ab = b - a;
	double l2 = ab.length_squared();
	if (l2 < 1e-9) {
		return a;
	}
	return a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0);
}

// Botsing van de gesloten rompcontour tegen een kleine ronde paal (a == b, straal r).
// Test elke rand (zodat een smalle paal niet tussen twee hoekpunten door glipt) en duwt ook uit de romp als de paal
// er ooit binnenin komt. Geeft {} terug zonder contact, anders {"pt", "n", "pen"} (n van paal naar romp).
Variant BoatPhysics::_paal_hull_hit(const PackedVector2Array& hull_w, const Vector2& c, double r) {
	int64_t n_pts = hull_w.size();
	double best_d2 = GD_INF;
	Vector2 best_q = Vector2::ZERO;
	Vector2 best_e0 = Vector2::ZERO;
	Vector2 best_e1 = Vector2::ZERO;
	double area2 = 0.0;
	for (int64_t i = 0; i < n_pts; i++) {
		Vector2 a = hull_w[i];
		Vector2 b = hull_w[(i + 1) % n_pts];
		area2 += a.x * b.y - b.x * a.y;
		Vector2 q = _closest_point_on_segment(c, a, b);
		double d2 = q.distance_squared_to(c);
		if (d2 < best_d2) {
			best_d2 = d2;
			best_q = q;
			best_e0 = a;
			best_e1 = b;
		}
	}
	bool inside = punt_in_veelhoek(c, hull_w);
	double dist = std::sqrt(best_d2);
	if (!inside && dist >= r) {
		return Variant::boek({});
	}
	Vector2 edge = best_e1 - best_e0;
	double elen = edge.length();
	Vector2 in_n = elen > 1e-6 ? Vector2(-edge.y, edge.x) / elen : Vector2::ZERO;
	if (area2 < 0.0) {
		in_n = -in_n;
	}
	Vector2 n;
	double pen = 0.0;
	if (inside) {
		n = in_n;
		pen = r + dist;
	} else if (dist > 1e-5) {
		n = (best_q - c) / dist;
		pen = r - dist;
	} else {
		n = in_n;
		pen = r;
	}
	if (n == Vector2::ZERO) {
		return Variant::boek({});
	}
	return Variant::boek({{"pt", best_q}, {"n", n}, {"pen", pen}});
}

Variant BoatPhysics::closest_points_segments(const Vector2& p1, const Vector2& q1, const Vector2& p2, const Vector2& q2) {
	Vector2 d1 = q1 - p1;
	Vector2 d2 = q2 - p2;
	Vector2 rr = p1 - p2;
	double a = d1.dot(d1);
	double e = d2.dot(d2);
	double f = d2.dot(rr);
	double s = 0.0;
	double t = 0.0;
	if (a < 1e-9 && e < 1e-9) {
		return Variant::lijst({p1, p2});
	}
	if (a < 1e-9) {
		t = clampf(f / e, 0.0, 1.0);
	} else {
		double c = d1.dot(rr);
		if (e < 1e-9) {
			s = clampf(-c / a, 0.0, 1.0);
		} else {
			double b = d1.dot(d2);
			double denom = a * e - b * b;
			s = denom > 1e-9 ? clampf((b * f - c * e) / denom, 0.0, 1.0) : 0.0;
			t = (b * s + f) / e;
			if (t < 0.0) {
				t = 0.0;
				s = clampf(-c / a, 0.0, 1.0);
			} else if (t > 1.0) {
				t = 1.0;
				s = clampf((b - c) / a, 0.0, 1.0);
			}
		}
	}
	return Variant::lijst({p1 + d1 * s, p2 + d2 * t});
}

void BoatPhysics::_register_impact(double speed, const std::string& kind, const Vector2& point) {
	impact_speed = speed;
	impact_kind = kind;
	impact_point = point;
	impact_count += 1;
}

// Lesson and benchmark pilots were tuned in units of 40 degrees. Manual
// steering bypasses this conversion and always has the full blade travel.
double BoatPhysics::pilot_helm(double command) {
	return clampf(command, -1.0, 1.0) * minf(1.0, deg_to_rad(40.0) / maxf(rudder_max_angle_rad, 1e-6));
}

Vector3 BoatPhysics::get_forward_xz() {
	return Vector3(std::cos(yaw), 0.0, -std::sin(yaw));
}

Vector3 BoatPhysics::get_right_xz() {
	return Vector3(std::sin(yaw), 0.0, std::cos(yaw));
}

double BoatPhysics::get_compass_heading() {
	Vector3 f = get_forward_xz();
	return std::atan2(f.x, -f.z);
}

Basis BoatPhysics::get_boat_basis() {
	return Basis(Vector3::UP, yaw) * Basis(Vector3::BACK, pitch) * Basis(Vector3::RIGHT, phi);
}

Vector3 BoatPhysics::get_world_velocity() {
	Vector3 fwd = get_forward_xz();
	Vector3 port = -get_right_xz();
	return fwd * u + port * v + Vector3(0.0, vy, 0.0);
}

Variant BoatPhysics::step(Variant input, EnvState& env, LakeData* lake, double dt) {
	if (lake == nullptr || !lake->op_route(pos.x)) {
		return _stap(input, env, lake, dt);
	}
	// voorbij de sluis staat het water hoger: hieronder rekent alles met het water op 0
	pos.y -= lake->peil(pos.x, pos.z, env.sim_time);
	Variant uit = _stap(input, env, lake, dt);
	pos.y += lake->peil(pos.x, pos.z, env.sim_time + dt);
	return uit;
}

Variant BoatPhysics::_stap(Variant input, EnvState& env, LakeData* lake, double dt) {
	double t = env.sim_time;
	Vector3 fwd = get_forward_xz();
	Vector3 stbd = get_right_xz();
	Vector3 port = -stbd;
	Basis basis = get_boat_basis();
	Basis basis_inv = basis.transposed();

	// ---- Read controls ----
	bool brug_bij = lake != nullptr && lake->op_route(pos.x);  // bruggen en sluizen naar de Coolhaven
	sheet = clampf(getal(input.get("sheet", 0.45)), 0.0, 1.0);
	jib_sheet = clampf(getal(input.get("jib_sheet", 0.45)), 0.0, 1.0);
	std::string jib_mode = tekst(input.get("jib_mode", "normal"));
	piekeval = clampf(getal(input.get("piekeval", 0.55)), 0.0, 1.0);
	// onder een lage brug ligt de mast plat: hijsen kan daar niet
	bool mast_plat = brug_bij && lake->onder_brug(Vector2(pos.x + fwd.x * mast_x_local, pos.z + fwd.z * mast_x_local));
	main_hoist = _hoist_toward(main_hoist, mast_plat ? 0.0 : getal(input.get("main_hoist", 1.0)), dt);
	double fok_op = _reef_stap(input, dt);
	jib_hoist = _hoist_toward(jib_hoist, mast_plat ? 0.0 : fok_op, dt);
	// Gestreken fok geeft geen lift meer en hangt los (vrije schoothoorn).
	if (jib_hoist < 0.35) {
		jib_mode = "los";
	}
	outhaul = clampf(getal(input.get("outhaul", 0.50)), 0.0, 1.0);
	jib_lead = clampf(getal(input.get("jib_lead", 0.45)), 0.0, 1.0);
	crew_trim_x = clampf(getal(input.get("crew_trim_x", 0.0)), -1.0, 1.0);
	crew_hike_z = clampf(getal(input.get("crew_hike_z", 0.0)), -1.0, 1.0);
	crew_count = clampi(geheel(input.get("crew_count", 2)), 2, 4);
	auto_hike = ja(input.get("auto_hike", true));
	bool bailing = ja(input.get("bailing", false));
	// Human crew scramble inertia (~2.0/s: realistic 1s weight shift across cockpit/foredeck)
	double max_shift = dt * 2.0;
	_actual_crew_trim_x += clampf(crew_trim_x - _actual_crew_trim_x, -max_shift, max_shift);
	_actual_crew_hike_z += clampf(crew_hike_z - _actual_crew_hike_z, -max_shift, max_shift);

	double target_board = clampf(getal(input.get("board", 1.0)), 0.0, 1.0);
	board += (target_board - board) * minf(1.0, dt * 0.6);
	if (zwaard_dwars.size() == 1) {
		zwaard_standen[0] = board;
	} else {  // lijzwaard laten vallen, loefzwaard ophalen
		for (int64_t k = 0; k < zwaard_dwars.size(); k++) {
			zwaard_standen[k] += (_zwaard_doel(k, target_board) - zwaard_standen[k]) * minf(1.0, dt * 0.9);
		}
	}

	double target_rudder = clampf(getal(input.get("rudder", 0.0)), -1.0, 1.0);
	Variant ro_cfg = cfg["aanhangsels"]["roer"];
	double max_roer_rad = deg_to_rad(getal(ro_cfg.get("max_hoek_graden", 85.0)));
	rudder_max_angle_rad = max_roer_rad;
	double target_roer_vs = -target_rudder * max_roer_rad;
	double max_rate = deg_to_rad(getal(ro_cfg.get("max_draaisnelheid_graden_s", 150.0)));
	// Blade and tiller inertia (kg m^2). Integrate the water's acceleration reaction as added inertia.
	double inertia = roer_traagheid + free_helm_added_inertia;
	double roer_vs = -rudder * max_roer_rad;
	if (ja(input.get("free_helm", false))) {
		// Viscous hinge damping (Nm s/rad).
		double rate = (inertia * rudder_rate + dt * free_helm_drive) / (inertia + dt * 3.0);
		roer_vs = clampf(_prev_roer_vs + dt * clampf(rate, -max_rate, max_rate), -max_roer_rad, max_roer_rad);
	} else if (dt > 0.0) {
		// The hand moves the tiller to the chosen angle with limited strength: against heavy water load the
		// blade goes slower. The faster the arm already moves, the less it can push (Hill: linear to zero at
		// max_rate), so peak power is hand_max x max_rate / 4 = ~80 W. 120 Nm = ~11 kg pull on a 1.1 m tiller
		// (estimate for a scout, not measured). Braking is possible at full strength.
		// Brake in time (sqrt) so the hand can also stop it at the target.
		double hand_max = getal(ro_cfg.get("helmstok_koppel_nm", 120.0));
		double rest = target_roer_vs - roer_vs;
		double snel = minf(max_rate, std::sqrt(hand_max / inertia * absf(rest)));
		// An arm follows smoothly (critically damped, ~0.2 s), not at full strength for every tenth of a degree.
		double gewenst = clampf((rudder_rate + dt * HAND_W * HAND_W * rest) / (1.0 + 2.0 * HAND_W * dt + HAND_W * HAND_W * dt * dt), -snel, snel);
		double vaart = clampf(rudder_rate / max_rate, -1.0, 1.0);
		double hand = clampf(inertia * (gewenst - rudder_rate) / dt - free_helm_drive, -hand_max * minf(1.0, 1.0 + vaart), hand_max * minf(1.0, 1.0 - vaart));
		double rate = clampf(rudder_rate + dt * (hand + free_helm_drive) / inertia, -max_rate, max_rate);
		roer_vs = clampf(roer_vs + dt * rate, -max_roer_rad, max_roer_rad);
	}
	rudder = max_roer_rad > 1e-8 ? -roer_vs / max_roer_rad : 0.0;
	rudder_rate = (roer_vs - _prev_roer_vs) / maxf(dt, 1e-4);
	// Not clipped: starting and stopping the blade must give equal and opposite impulses.
	rudder_accel = (rudder_rate - _prev_roer_rate) / maxf(dt, 1e-4);
	_prev_roer_vs = roer_vs;
	_prev_roer_rate = rudder_rate;

	// ---- 1. Dynamic 3D crew weight CG (2..4 scouts) + Gerstner 3D wave orbitals + 102-tri exact waterline hydrostatics ----
	hydro.step_bilge(basis, dt);
	hydro.update_crew_mass(_actual_crew_trim_x, _actual_crew_hike_z, auto_hike, phi, pitch, crew_count, ja(input.get("wrikstand", false)), ja(input.get("roeistand", false)));
	mass = hydro.total_mass;
	x_cg_vs = hydro.cg_local.x + 2.85;
	Vector3 vel_w = get_world_velocity();
	Vector3 omega_local = Vector3(p_roll, r, q_pitch);
	Vector3 omega_w = basis * omega_local;
	Vector3 v_orb = env.wave_orbital_vel(pos.x, pos.z, -0.15, t);
	double u_orb = v_orb.x * fwd.x + v_orb.z * fwd.z;
	double v_orb_port = v_orb.x * port.x + v_orb.z * port.z;
	last_orb_surge = u_orb;
	hydro.integrate_hydrostatics(pos, basis, vel_w, omega_w, env, v_orb.y);
	hydro.step_flooding(dt, bailing);
	double in_water = hydro.wet_count > 3 ? 1.0 : 0.0;
	Vector3 hydro_torque_local = basis_inv * (hydro.buoy_torque_world + hydro.damp_torque_world);

	// ---- 2. Local spatial wind field (gusts, shifts, shore shelter) ----
	Vector2 wv_world = env.wind_vec_at(pos.x, pos.z, t);
	double gust = env.gust_at(pos.x, pos.z, t);
	double ws_local = env.wind_speed * gust;
	double target_wx = wv_world.x * ws_local;
	double target_wz = wv_world.y * ws_local;
	fleet_zone = "";
	fleet_speed = 1.0;
	fleet_shift_deg = 0.0;
	if (static_cast<bool>(vuile_wind_cb)) {  // boten/vuile_wind.cpp
		Vector2 vw = vuile_wind_cb(target_wx, target_wz);
		target_wx = vw.x;
		target_wz = vw.y;
	}
	bool first_wind = !_aw_init;
	if (first_wind) {
		awx_world = target_wx;
		awz_world = target_wz;
		_aw_init = true;
	} else {
		double kf = minf(1.0, dt / 0.35);
		awx_world += (target_wx - awx_world) * kf;
		awz_world += (target_wz - awz_world) * kf;
	}

	double ws_eff = std::sqrt(awx_world * awx_world + awz_world * awz_world);
	Vector3 w_dir_w = Vector3(awx_world, 0.0, awz_world) / maxf(ws_eff, 1e-6);
	Vector3 w_dir_local = basis_inv * w_dir_w;

	// Boat-frame true wind direction (for VletSim windage & JONSWAP)
	double twx = w_dir_w.x * fwd.x + w_dir_w.z * fwd.z;
	double twy = w_dir_w.x * port.x + w_dir_w.z * port.z;
	double wr = std::atan2(-twy, -twx);
	twa_deg = rad_to_deg(absf(wr));
	wind_van = std::atan2(-w_dir_w.x, w_dir_w.z);
	// Zelfde hoogte als de zeilen (2,5 m). Zonder het zwiepen van de mast in de golven: daar reageert het zeil wel op
	// (fa, fr), maar een wijzer op het scherm zou ervan trillen.
	double ws_mast = _wind_op_hoogte(ws_eff, 2.5);
	schijn_hoek = std::atan2(twy * ws_mast - v, -(twx * ws_mast - u));

	// 3D apparent wind velocity function at any boat-local point (includes altitude wind shear + 6-DOF velocity!)
	Vector3 vel_local = basis_inv * vel_w;
	Vector3 cg_l = hydro.cg_local;
	_last_ws_eff = ws_eff;
	_last_w_dir_local = w_dir_local;
	_last_vel_local = vel_local;
	_last_omega_local = omega_local;
	_last_basis = basis;
	const auto wind_at_local = [&](const Vector3& lp) -> Vector3 {
		double h_above_water = maxf(0.3, (pos + basis * lp).y);
		double v_air_mag = _wind_op_hoogte(ws_eff, h_above_water);
		Vector3 v_air = w_dir_local * v_air_mag;
		Vector3 v_pt = vel_local + omega_local.cross(lp - cg_l);
		return v_air - v_pt;
	};

	// Reference apparent wind at mid-mast (for sail side, HUD, compass, cloth wind vector & explicit leeway AWA shift!)
	Vector3 mid_pt = Vector3(mast_x_local, 2.5, 0.0);
	Vector3 aw_mid = wind_at_local(mid_pt);
	double a_spd = std::sqrt(aw_mid.x * aw_mid.x + aw_mid.z * aw_mid.z);
	fa = aw_mid.x;
	fr = aw_mid.z;
	double aw_angle_from_aft = std::atan2(fr, -fa);  // + = blows to starboard (+Z)
	double gamma0 = std::atan2(fr, -fa);  // >0 = wind from port (blows to starboard)
	// Explicit leeway ("verlijeren") AWA shift: compare full 3D apparent wind vs zero-leeway (v=0) apparent wind!
	Vector3 v_air_mid = w_dir_local * _wind_op_hoogte(ws_eff, maxf(0.3, (pos + basis * mid_pt).y));
	Vector3 aw_no_lee = v_air_mid - Vector3(vel_local.x, vel_local.y, 0.0) - omega_local.cross(mid_pt - cg_l);
	double gamma_no_lee = std::atan2(aw_no_lee.z, -aw_no_lee.x);
	awa_leeway_shift_deg = rad_to_deg(absf(gamma0) - absf(gamma_no_lee));

	// Sail side hysteresis (3 deg)
	if ((gamma0 < -deg_to_rad(3.0) && zeilkant_main == -1) || (gamma0 > deg_to_rad(3.0) && zeilkant_main == 1)) {
		zeilkant_main = -zeilkant_main;
	}
	// "Bak" = haul the jib sheet on the OTHER side: the crew lets the lee sheet go and pulls the
	// windward one. The sheeted side is windward from that moment and stays there (the bow may pass
	// through the wind: then that sheet is the lee sheet again and the jib simply draws, mode normal).
	// The jib sheet length (jib_sheet) now trims that windward sheet; the cloth does the rest.
	// "sb" / "bb" (the player): the starboard or port sheet is hauled and stays hauled, whatever the wind
	// does. After a tack that sheet is the windward one and the jib stands aback until the crew takes the
	// other one. "normal" (scripted crew, AI) always takes the lee sheet.
	if (jib_mode == "sb" || jib_mode == "bb") {
		zeilkant_jib = jib_mode == "sb" ? -1 : 1;
		jib_mode = "bak";
		_prev_jib_mode = "bak";
	}
	if (jib_mode == "bak" && _prev_jib_mode != "bak") {
		zeilkant_jib = gamma0 >= 0.0 ? 1 : -1;
	}
	_prev_jib_mode = jib_mode;
	if (jib_mode != "bak") {
		if ((gamma0 < -deg_to_rad(3.0) && zeilkant_jib == -1) || (gamma0 > deg_to_rad(3.0) && zeilkant_jib == 1)) {
			zeilkant_jib = -zeilkant_jib;
		}
	} else if ((gamma0 >= 0.0) != (zeilkant_jib == 1)) {
		jib_mode = "normal";
	}
	fok_over = jib_mode == "bak";

	double lee_main = -getal(zeilkant_main);  // +1 = starboard, -1 = port
	double lee_jib = -getal(zeilkant_jib);

	// Start on the actual leeward side, without a spurious opening gybe.
	if (first_wind) {
		if (lee_main < 0.0) {
			main_cloth.reset_to_side(lee_main, piekeval, outhaul);
		}
		if (lee_jib < 0.0) {
			jib_cloth.reset_to_side(lee_jib);
		}
	}

	// ---- 3. Coupled 3D VLM Aerodynamics (Kirchhoff stall, Wagner lag, Viola LE suction) + two-way FSI Cloth ----
	if (_vlm_counter <= 0) {
		bool rebuild_aic = (_vlm_aic_counter <= 0);
		double dt_vlm = dt * getal(vlm_rhs_stride);
		vlm.solve(main_cloth.pos, jib_cloth.pos, wind_at_local, cg_l, mast_x_local, lee_main, lee_jib, true, jib_mode, rebuild_aic, main_cloth.node_vel, jib_cloth.node_vel, dt_vlm, main_hoist > 0.001);
		_vlm_counter = vlm_rhs_stride;
		if (rebuild_aic) {
			_vlm_aic_counter = vlm_aic_stride;
		}
	}
	_vlm_counter -= 1;
	_vlm_aic_counter -= 1;

	main_cloth.step_cloth(vlm, 0, dt, t, sheet, lee_main, aw_angle_from_aft, piekeval, outhaul, jib_lead, "normal");
	jib_cloth.step_cloth(vlm, vlm.n_main, dt, t, jib_sheet, lee_jib, aw_angle_from_aft, piekeval, outhaul, jib_lead, jib_mode);

	// ---- 4. Accumulate 6-DOF Forces & Torques (boat-local: +X bow, +Y up, +Z stbd) ----
	// VLM total aerodynamic force & torque (already about dynamic cg_l!)
	// Gestreken (deel van het) zeil vangt geen wind meer: haal dat deel van de kracht eraf.
	Vector3 f_local = vlm.total_force - vlm.main_force * (1.0 - main_hoist) - vlm.jib_force * (1.0 - jib_hoist);
	Vector3 t_local = vlm.total_torque - vlm.main_torque * (1.0 - main_hoist) - vlm.jib_torque * (1.0 - jib_hoist);
	sail_force_vec = f_local;

	// Convert into VletSim surge/sway/roll/yaw + Godot pitch/heave
	// Fossati §7.2, figs 7.5–7.6. Heading rotates about world up.
	// Project r × F once. This includes the drive acting to leeward at heel.
	Vector3 sail_world = basis * f_local;
	double sail_yaw = (basis * t_local).y;
	double sail_port = sail_world.dot(port);
	double fx_tot = sail_world.dot(fwd);
	double fy_tot = sail_port;  // VletSim +y = port = -Z_godot
	double k_tot = t_local.x;  // Roll about +X (+ = heel to starboard)
	double n_tot = sail_yaw;  // Yaw about +Y (+ = turn to port)
	double m_pitch = t_local.z;  // Pitch about +Z (+ = bow up, - = bow down!)
	yaw_parts = Variant::boek({{"main", (basis * (vlm.main_torque * main_hoist)).y}, {"jib", (basis * (vlm.jib_torque * jib_hoist)).y}});

	// Add exact 3D submerged hull hydrostatic & damping torques + Analytical Free-Surface Effect + Gybe Impulse + Boom-in-Water!
	// (shipped water is in the mass and CG: its free surface moves the CG to the low side, so the
	//  free-surface loss of stability comes out of the hydrostatic moment itself, no extra term)
	k_tot += hydro_torque_local.x;
	m_pitch += hydro_torque_local.z;
	n_tot += (hydro.buoy_torque_world.y + hydro.damp_torque_world.y) * 0.25;
	yaw_parts["hydrostat"] = (hydro.buoy_torque_world.y + hydro.damp_torque_world.y) * 0.25;

	// Accidental gybe ("klapgijp") angular-momentum jolt when boom slams the grootschoot stop
	k_tot += main_cloth.gybe_roll_Nm;
	n_tot += main_cloth.gybe_yaw_Nm;

	// Boom-in-water drag ("giek in het water"): when heeled with eased sheet, boom tip drags in the waves!
	Vector3 bt_w = pos + basis * main_cloth.boom_tip_local;
	double boom_sub = env.water_height(bt_w.x, bt_w.z, t) - bt_w.y;
	boom_in_water = (boom_sub > 0.0 && in_water > 0.5);
	if (boom_in_water) {
		double u_bt = u - u_orb;
		double f_bm_x = clampf(-0.5 * RHO_W * 1.15 * (0.16 * minf(boom_sub, 0.55)) * u_bt * absf(u_bt), -450.0, 450.0);
		Vector3 r_bm = main_cloth.boom_tip_local - cg_l;
		Vector3 t_bm = r_bm.cross(Vector3(f_bm_x, 0.0, 0.0));
		fx_tot += f_bm_x;
		k_tot += t_bm.x;
		n_tot += t_bm.y;
		m_pitch += t_bm.z;
	}

	// ---- 5. Windage of hull, crew & rig ----
	Variant w_cfg = cfg["weerstand"];
	double cphi = std::cos(phi);
	double sphi = std::sin(phi);
	Vector3 aw_hull = wind_at_local(Vector3(0.0, 0.5, 0.0));
	double vang = getal(w_cfg["windvang_romp_bemanning_m2"]) + (ja(input.get("wrikstand", false)) ? WRIKKER_WIND : 0.0);
	double qah = 0.5 * RHO_A * getal(w_cfg["windvang_cd"]) * vang * aw_hull.length();
	Vector3 f_hull_wind = qah * aw_hull;
	Vector3 r_hull_wind = Vector3(0.0, 0.5, 0.0) - cg_l;
	Vector3 m_hull_wind = r_hull_wind.cross(f_hull_wind);
	fx_tot += f_hull_wind.x;
	fy_tot += -f_hull_wind.z;
	k_tot += m_hull_wind.x;
	n_tot += (basis * m_hull_wind).y;
	yaw_parts["wind_romp"] = (basis * m_hull_wind).y;
	m_pitch += m_hull_wind.z;

	Vector3 aw_rig = wind_at_local(Vector3(mast_x_local, 2.8, 0.0));
	double qar = 0.5 * RHO_A * 1.1 * getal(w_cfg.get("windvang_tuig_m2", 0.6)) * aw_rig.length();
	Vector3 f_rig = aw_rig * qar;
	Vector3 r_rig = Vector3(mast_x_local, 2.8, 0.0) - cg_l;
	Vector3 t_rig = r_rig.cross(f_rig);
	fx_tot += f_rig.x;
	fy_tot += -f_rig.z;
	k_tot += t_rig.x;
	n_tot += (basis * t_rig).y;
	m_pitch += t_rig.z;
	yaw_parts["wind_tuig"] = (basis * t_rig).y;

	// ---- 6. Trim-Coupled Hull Resistance (ITTC-1957 + Delft Froude + Bow Blockage + Transom + Wave Orbital Surfing) ----
	double u_water = u - u_orb;
	double v_water = v - v_orb_port;
	double v_abs = absf(u_water);
	double lwl_cur = hydro.lwl_live;
	double s_nat_cur = hydro.s_nat_live;
	// Skin friction (ITTC-1957) works on the total speed through the water, also while drifting,
	// and acts along the flow: when the boat slips sideways part of it also brakes the drift.
	double v_tw = std::sqrt(u_water * u_water + v_water * v_water);
	double re = maxf(1e4, v_tw * lwl_cur / NU_W);
	double log_re = std::log(re) / std::log(10.0);
	double cf = 0.075 / std::pow(log_re - 2.0, 2.0);
	double r_wrijving = 0.5 * RHO_W * v_tw * v_tw * s_nat_cur * cf * (1.0 + getal(w_cfg["vormfactor"]));
	double fn_num = v_abs / std::sqrt(G * lwl_cur);
	Variant trim_drag = hydro.compute_trim_drag(u_water, pitch, fn_num);
	double shallow_fac = 1.0;
	if (lake != nullptr) {
		double sdf_sh = lake->land_sdf(pos.x, pos.z);
		if (sdf_sh > -12.0) {
			double sh_t = clampf((sdf_sh + 12.0) / 9.8, 0.0, 1.0);
			shallow_fac = 1.0 + 0.45 * sh_t * sh_t;
		}
	}
	double r_golf = mass * G * _interp(fn_num, w_cfg["golf_froude"], w_cfg["golf_per_gewicht"]) * shallow_fac;
	r_golf *= (1.0 + getal(w_cfg["hellingtoeslag_per_rad2"]) * phi * phi) * getal(trim_drag["wave_trim_factor"]);
	double r_bow = getal(trim_drag["bow_block_N"]);
	double r_transom = getal(trim_drag["transom_drag_N"]);
	double r_tot = (r_wrijving + r_golf + r_bow + r_transom) * in_water;
	double r_vorm = (r_golf + r_bow + r_transom) * in_water;
	if (v_abs > 1e-6) {
		fx_tot += (u_water > 0.0 ? -r_vorm : r_vorm);
	}
	if (v_tw > 1e-6) {
		fx_tot += -r_wrijving * in_water * u_water / v_tw;
		fy_tot += -r_wrijving * in_water * v_water / v_tw;
	}

	// ---- 7. JONSWAP + Faltinsen-Fujii-Takahashi added wave resistance ----
	// Hs en Tp van de golven waar de boot ligt: hetzelfde golfveld als het water (GolfVeld: Young & Verhagen
	// met de echte strijklengte en diepte); zonder plas (tests) de oude schatting uit wind en fetch.
	Vector2 jonswap;
	if (env.spec_on && static_cast<bool>(env.golf_at_cb)) {
		jonswap = env.golf_at_cb(pos.x, pos.z);
	} else {
		jonswap = golven_uit_wind(ws_eff, env.fetch_at(pos.x, pos.z));
	}
	double hs = jonswap.x;
	double tp = jonswap.y;
	Vector3 golf_f = Vector3::ZERO;
	if (in_water > 0.5 && hs > 0.01) {
		golf_f = _golfkracht(hs, tp, wr, u);
		fx_tot += golf_f.x;
		fy_tot += golf_f.y;
		n_tot += golf_f.z;
	}

	// ---- 8. 3D Hydrodynamic Foils (centreboard, lateral hull, 6-strip cross-flow, rudder + downwash) ----
	Variant ah = cfg["aanhangsels"];
	// Live draft: the keel at midships, measured to the actual (wavy) water surface, along the boat's
	// own vertical axis. More weight (crew, shipped water) or a wave crest = deeper = more lateral plane.
	Vector3 keel_w = pos + basis * Vector3(0.0, hydro.keel_y_local, 0.0);
	double keel_depth = env.water_height(keel_w.x, keel_w.z, t) - keel_w.y;
	draft_body = clampf(keel_depth / maxf(cphi * std::cos(pitch), 0.3), 0.0, 1.2);
	// the configured lateral areas hold at the design float; they scale with the change from it
	double draft_fac = clampf(draft_body / maxf(hydro.rest_keel_depth, 0.05), 0.0, 2.5);
	double draft_ref = z_wl - getal(cfg["hydrostatica"]["kiel_z"]);  // design draft (config table)
	double diep = -draft_ref * draft_fac * 0.5;
	double water_fy = 0.0;
	double water_n = 0.0;
	double water_yfx = 0.0;
	double zwaard_fx = 0.0;
	double zwaard_fy = 0.0;
	double zwaard_qbar = 0.0;
	double romp_lateraal_fx = 0.0;
	double romp_lateraal_fy = 0.0;
	double roer_fx = 0.0;
	double roer_fy = 0.0;
	double roer_qbar = 0.0;

	// Centreboard
	Variant zw_cfg = ah["zwaard"];
	// The pivoting blade per position (config "standen"): area and depth below the keel, centre of pressure
	// with attached flow (Fossati §7.3: 25% chord at 43% of the depth) and blade centre (separated flow).
	double waterline_y = hydro.keel_y_local + draft_body;
	double hull_y = hydro.lateral_centre.y;
	board_side_force = 0.0;
	rudder_side_force = 0.0;
	double opp_z = 0.0;
	double diep_z = 0.0;
	double ar_z = 0.0;
	double vl_z = 0.0;
	double fz_val = 0.0;
	double a_z = 0.0;
	double cl_z = 0.0;
	double board_y = waterline_y;
	double dn_zwaard = 0.0;
	double x_zwaard = 0.0;
	double meest = -1.0;
	// The vlet has one centreboard on the centreline, the schouw a leeboard on each side (only the lee one down).
	// Every board is the same foil, evaluated at its own place in the boat.
	for (int64_t zi = 0; zi < zwaard_dwars.size(); zi++) {
		PackedFloat32Array zw_st = zwaard_stand(zw_cfg["standen"], zwaard_standen[zi]);
		double opp_i = zw_st[0];
		double diep_i = zw_st[1];
		double x_z = lerpf(zw_st[2], zw_st[3], _zwaard_sep[zi]);
		double z_z = diep - diep_i * 0.5;
		double y_i = waterline_y + z_z;
		double y_z = (basis * (Vector3(x_z - 2.85, y_i, zwaard_dwars[zi]) - cg_l)).dot(port);
		double uxz = u_water - r * y_z;
		double uyz = (v_water + r * (x_z - x_cg_vs) - p_roll * z_z) * cphi;
		double vl_i = std::sqrt(uxz * uxz + uyz * uyz);
		// Fossati eq. 2.37: the hull is a mirror plane at the root, so AR_eff = 2 x span^2 / area.
		// Under heel the water sees the vertical projection: span d*cos(phi), lateral area A*cos(phi),
		// so AR_eff = 2 (d cos phi)^2 / (A cos phi) = 2 d^2 cos(phi) / A. Lower AR = flatter lift curve.
		double ar_i = 2.0 * diep_i * diep_i * absf(cphi) / maxf(opp_i, 1e-4);
		bool grootst = opp_i > meest;  // uitlezing: het zwaard dat het diepst staat
		if (grootst) {
			meest = opp_i;
			opp_z = opp_i;
			diep_z = diep_i;
			ar_z = ar_i;
			vl_z = vl_i;
			board_y = y_i;
			x_zwaard = x_z;
			fz_val = 0.0;
			a_z = 0.0;
			cl_z = 0.0;
			board_sep = _zwaard_sep[zi];
		}
		if (vl_i < 1e-4 || opp_i <= 0.0 || in_water <= 0.5) {
			continue;
		}
		double a_i = std::atan2(uyz, absf(uxz));
		Vector2 cdcl = _vleugel_coefficienten(a_i, ar_i, getal(zw_cfg["clmax"]), getal(zw_cfg["cd0"]), getal(zw_cfg["rendement_e"]));
		double cd_z = cdcl.y;
		_zwaard_sep[zi] = _overtrek_fractie(a_i, ar_i, getal(zw_cfg["clmax"]));
		double qbar_i = 0.5 * RHO_W * vl_i * vl_i;
		double q_z = qbar_i * opp_i;
		double ex = uxz / vl_i;
		double ey = uyz / vl_i;
		double sg_z = uxz >= 0.0 ? 1.0 : -1.0;
		double fx_z = q_z * (-cd_z * ex + sg_z * cdcl.x * ey);
		double fh_z = q_z * (-cd_z * ey - sg_z * cdcl.x * ex);
		double fy_z = fh_z * cphi;
		if (grootst) {
			a_z = a_i;
			cl_z = cdcl.x;
			fz_val = fh_z;
			zwaard_qbar = qbar_i;
			board_sep = _zwaard_sep[zi];
		}
		zwaard_fx += fx_z;
		zwaard_fy += fy_z;
		board_side_force += fy_z;
		fx_tot += fx_z;
		fy_tot += fy_z;
		k_tot += y_z * (fh_z * sphi) - z_z * fy_z;
		double dn_z = (x_z - x_cg_vs) * fy_z - y_z * fx_z;
		n_tot += dn_z;
		water_fy += fy_z;
		water_n += dn_z;
		water_yfx += y_z * fx_z;
		dn_zwaard += dn_z;
		yaw_parts["zwaard"] = dn_zwaard;
		yaw_parts["zwaard_fy"] = zwaard_fy;
		yaw_parts["zwaard_x"] = x_zwaard - x_cg_vs;
	}

	// Hull lateral foil (CLR shifts forward when bow is pushed down -> realistic trim-helm coupling!)
	Variant rl_cfg = ah["romp_lateraal"];
	// Hard-chine hull (knikspant): the side profile the water sees is the live projection of the
	// immersed 3D mesh on the world-vertical plane (hydro.lateral_area_live). Heeled, the flat bottom
	// and the dipping lee chine add to it, the rising weather chine takes away. The configured area
	// holds upright at the design float and scales with that live projection; the span is the live
	// deepest point below the water (the lee chine when heeled), not the keel depth x cos(heel).
	double lat_fac = clampf(hydro.lateral_area_live / maxf(hydro.lateral_area_rest, 1e-3), 0.0, 3.0);
	double span_fac = clampf(hydro.draft_live / maxf(hydro.draft_rest, 0.05), 0.0, 3.0);
	double opp_rl = getal(rl_cfg["oppervlak_m2"]) * lat_fac;
	double span_rl = getal(rl_cfg["diepte_m"]) * span_fac;
	// Both area and span are already vertical projections, so no extra cos(heel): AR = 2 s^2 / A
	// (Fossati eq. 2.37, the water surface as mirror plane).
	double ar_rl = opp_rl > 1e-4 ? (2.0 * span_rl * span_rl / opp_rl) : 0.0;
	double x_rl = getal(rl_cfg["x"]) + hydro.lateral_centre.x - hydro.lateral_rest_x;
	double y_rl = (basis * (Vector3(x_rl - 2.85, hull_y, hydro.lateral_centre.z) - cg_l)).dot(port);
	double uxrl = u_water - r * y_rl;
	// The profile lies in the world-vertical plane, so the cross-flow is the horizontal sway
	// velocity itself (the centreboard, a tilted plate, sees v x cos(heel) instead).
	double uyrl = v_water + r * (x_rl - x_cg_vs) - p_roll * diep;
	double vl_rl = std::sqrt(uxrl * uxrl + uyrl * uyrl);
	double fr_val = 0.0;
	if (vl_rl >= 1e-4 && ar_rl > 0.0 && in_water > 0.5) {
		double a_rl = std::atan2(uyrl, absf(uxrl));
		Vector2 cdcl_rl = _vleugel_coefficienten(a_rl, ar_rl, getal(rl_cfg["clmax"]), getal(rl_cfg["cd0"]), getal(rl_cfg["rendement_e"]));
		double q_rl = 0.5 * RHO_W * vl_rl * vl_rl * opp_rl;
		double ex = uxrl / vl_rl;
		double ey = uyrl / vl_rl;
		double sg_rl = uxrl >= 0.0 ? 1.0 : -1.0;
		double fx_rl = q_rl * (-cdcl_rl.y * ex + sg_rl * cdcl_rl.x * ey);
		double fh_rl = q_rl * (-cdcl_rl.y * ey - sg_rl * cdcl_rl.x * ex);
		fr_val = fh_rl;
		double fy_rl = fh_rl;
		romp_lateraal_fx = fx_rl;
		romp_lateraal_fy = fy_rl;
		fx_tot += fx_rl;
		fy_tot += fy_rl;
		k_tot += -diep * fy_rl;
		double dn_rl = (x_rl - x_cg_vs) * fy_rl - y_rl * fx_rl;
		n_tot += dn_rl;
		water_fy += fy_rl;
		water_n += dn_rl;
		water_yfx += y_rl * fx_rl;
		yaw_parts["romp_lat"] = dn_rl;
		yaw_parts["romp_lat_fy"] = fy_rl;
		yaw_parts["romp_lat_x"] = x_rl - x_cg_vs;
	}

	// 6-strip hull cross-flow drag
	double som_dw = 0.0;
	double strip_load = 0.0;
	if (ah.has("romp_dwarsstroming") && in_water > 0.5) {
		Variant dw_cfg = ah["romp_dwarsstroming"];
		double cd_dw = getal(dw_cfg["cd"]);
		double y_dw = -diep * sphi;
		// Strips = the live wet side profile of the real hull mesh, binned along the length
		// (HullHydrostatics.lat_bin_*): the shallow cut-away bow and stern only carry their own small
		// area. A uniform draft over the whole waterline put far too much area at the ends, where
		// the yaw-damping arm is largest (moment ~ x^3), and made the boat hard to turn.
		for (int64_t i = 0; i < hydro.LAT_BINS; i++) {
			double a_strook = hydro.lat_bin_area[i] * getal(dw_cfg.get("oppervlak_factor", 1.0));
			if (a_strook < 1e-5) {
				continue;
			}
			double xi = hydro.lat_bin_xsum[i] / hydro.lat_bin_area[i] + 2.85;
			double uy_i = (v_water + r * (xi - x_cg_vs) - p_roll * diep) * cphi;
			double f_i = -0.5 * RHO_W * cd_dw * a_strook * absf(uy_i) * uy_i;
			double fy_i = f_i * cphi;
			fy_tot += fy_i;
			k_tot += y_dw * (f_i * sphi) - diep * fy_i;
			double dn_i = (xi - x_cg_vs) * fy_i;
			n_tot += dn_i;
			water_fy += fy_i;
			water_n += dn_i;
			som_dw += f_i;
			strip_load += absf(fy_i);
			yaw_parts["dwarsstroom"] = getal(yaw_parts.get("dwarsstroom", 0.0)) + dn_i;
		}
	}

	// Local through-water velocity at the stern includes yaw, leeway, waves and roll.
	rudder_ventilation = clampf((absf(phi) - deg_to_rad(24.0)) / deg_to_rad(26.0), 0.0, 0.65);
	double x_ro = getal(ro_cfg["x"]);
	double opp_ro = getal(ro_cfg["oppervlak_m2"]);
	double diep_ro = getal(ro_cfg["diepte_m"]);
	// Fossati eq. 2.37: the blade hangs under the hull/transom near the free surface, which act as a
	// mirror plane at its root (at these Froude numbers), so AR_eff = 2 x span^2 / area, like the board.
	double ar_ro = 2.0 * diep_ro * diep_ro * absf(cphi) / maxf(opp_ro, 1e-4);
	// Fossati §§7.2–7.4: evaluate relative velocity at the appendage, not at CG.
	// Centre of pressure: on the blade at half the immersed span, 25% chord behind the leading edge
	// (hinge axis) with attached flow, moving to 50% chord when the blade is stalled (flat plate).
	// The blade turns about the raked hinge axis, so at large helm the CP swings out to the side:
	// the braking force then also gives a yaw moment.
	double cp_y = hydro.keel_y_local + hydro.rest_keel_depth - 0.5 * diep_ro;
	Vector3 ax_ro = rudder_stock_axis_model;
	Vector3 axis_pt = rudder_stock_point_model + ax_ro * ((cp_y - rudder_stock_point_model.y) / (absf(ax_ro.y) > 0.2 ? ax_ro.y : 0.2));
	Vector3 aft_perp = (Vector3(-1.0, 0.0, 0.0) - ax_ro * ax_ro.dot(Vector3(-1.0, 0.0, 0.0))).normalized();
	// Same blade geometry as the weight (ROER_MASSA, from the 3D model): the blade's area centre lies
	// ~0.30 m from the raked hinge axis, so its leading edge sits a few cm behind the axis (pintle straps).
	// Mean immersed chord = area / depth. CP = leading edge + 25% chord (attached) .. 50% (stalled).
	double koorde_ro = getal(ro_cfg["oppervlak_m2"]) / maxf(getal(ro_cfg["diepte_m"]), 0.05);
	Vector3 blad_r = (Vector3(roer_massa[0][1])) - rudder_stock_point_model;
	double blad_d = (blad_r - ax_ro * blad_r.dot(ax_ro)).length();
	double voorlijk = maxf(0.0, blad_d - 0.5 * koorde_ro);
	Vector3 cp_lever = aft_perp * (voorlijk + koorde_ro * (0.25 + 0.25 * rudder_sep));
	Vector3 rudder_cp_model = axis_pt + Basis(ax_ro, ROER_CP_DRAAI * roer_vs) * cp_lever;
	Vector3 rudder_cp_world = pos + basis * rudder_cp_model;
	Vector3 rudder_arm = rudder_cp_model - cg_l;
	Vector3 wave_ro = env.wave_orbital_vel(rudder_cp_world.x, rudder_cp_world.z, rudder_cp_world.y, t);
	Vector3 flow_ro = basis_inv * (vel_w - wave_ro) + omega_local.cross(rudder_arm);
	// Eq. 7.9 is an upright, forward-flow estimate. Fade the wake out of line,
	// with the board raised and in reverse. Preserve the local cross-flow.
	double wake_share = board * std::pow(maxf(0.0, flow_ro.x) / maxf(1e-4, Vector2(flow_ro.x, flow_ro.z).length()), 2.0);
	double wake_speed = clampf(getal(ro_cfg.get("zog_snelheidsfactor", 0.9)), 0.0, 1.0);
	double ux_ro = flow_ro.x * lerpf(1.0, wake_speed, wake_share);
	double uy_ro = -flow_ro.z;
	double vl_ro = std::sqrt(ux_ro * ux_ro + uy_ro * uy_ro);
	// Prandtl lifting-line downwash: alpha_i = CL / (pi * e * AR), scaled by the configured transfer factor.
	double neer = (board > 0.05 && ar_z > 0.0 && ux_ro > 0.0) ? (getal(ro_cfg.get("neerstroming_factor", 0.8)) * wake_share * cl_z / (GD_PI * maxf(0.1, getal(zw_cfg["rendement_e"])) * ar_z)) : 0.0;
	double froer = 0.0;
	double a_roer = 0.0;
	free_helm_drive = 0.0;
	free_helm_added_inertia = 0.0;
	rudder_stock_moment_Nm = 0.0;
	// Gewicht van roer en helmstok om de schuine roeras (ROER_MASSA). Bij een losgelaten helmstok hangt het
	// zware stalen blad het laagst als het roer midden staat; bij helling trekt het naar lij.
	Vector3 g_boot = basis.inverse() * Vector3(0.0, -G, 0.0);
	Basis roer_rot = Basis(ax_ro, ROER_CP_DRAAI * roer_vs);
	roer_gewicht_moment = 0.0;
	for (Variant rm : roer_massa) {
		double m_eff = getal(rm[0]) - RHO_W * getal(rm[2]) * getal(rm[3]);  // min opwaartse kracht van wat onder water zit
		roer_gewicht_moment += (roer_rot * ((Vector3(rm[1])) - rudder_stock_point_model)).cross(g_boot * m_eff).dot(ax_ro);
	}
	free_helm_drive = ROER_CP_DRAAI * roer_gewicht_moment;
	Vector3 rudder_moment = Vector3::ZERO;
	double rudder_vertical = 0.0;
	bool rudder_loaded = vl_ro >= 1e-4 && opp_ro > 0.0 && ar_ro > 0.0 && in_water > 0.5;
	rudder_nc_force = 0.0;
	rudder_pitch_deg = 0.0;
	roer_water_m3s = in_water > 0.5 ? absf(rudder_rate) * opp_ro * (voorlijk + 0.5 * koorde_ro) : 0.0;
	roer_pompkracht = Vector2::ZERO;
	if (rudder_loaded) {
		a_roer = rudder_incidence(ux_ro, uy_ro, roer_vs, neer);
		// rudder_incidence() measures from the nearest blade edge. With the water coming from behind the blade
		// the normal used below points the other way, so the blade's own motion must change sign with it.
		double kant = std::cos(std::atan2(uy_ro, ux_ro) + roer_vs - neer) >= 0.0 ? 1.0 : -1.0;
		// Unsteady blade (Theodorsen, pivot at the leading edge = the hinge, a = -1):
		// 1) the swinging blade moves water: at 3/4 chord the blade surface moves at
		//    rate * 0.75 c normal to the chord. Add it to the inflow -> effective incidence and speed.
		//    Stalled, the load follows the mean square over the chord: c / sqrt(3) = 0.577 c.
		double a_stil = a_roer;  // incidence without the blade's own motion
		double w_q = kant * rudder_rate * lerpf(0.75, 0.577, rudder_sep) * koorde_ro;
		double vn = vl_ro * std::sin(a_roer) + w_q;
		double vt = vl_ro * std::cos(a_roer);
		double a_eff = std::atan2(vn, absf(vt));
		double v_eff = std::sqrt(vn * vn + vt * vt);
		double turn = a_eff - a_roer;
		rudder_pitch_deg = rad_to_deg(turn);
		a_roer = a_eff;
		// 2) dynamic stall: separation needs time to develop, about T_f = 3 chord lengths
		//    of travel (Leishman-Beddoes). A fast pump keeps the flow attached past static stall.
		double sep_static = _overtrek_fractie(a_roer, ar_ro, getal(ro_cfg["clmax"]));
		double tau_sep = 3.0 * koorde_ro / maxf(v_eff, 0.2);
		rudder_sep_dyn += (sep_static - rudder_sep_dyn) * minf(1.0, dt / tau_sep);
		// The delay only stretches so far: beyond ~10-25 deg past static stall a plate is stalled however fast it
		// swings, and the force is normal to it. Otherwise a blade swept broadside would pull itself along its chord.
		double a_stall = getal(ro_cfg["clmax"]) / (GD_TAU * ar_ro / (ar_ro + 2.0)) + deg_to_rad(3.0);
		rudder_sep = maxf(rudder_sep_dyn, smoothstep(a_stall + deg_to_rad(10.0), a_stall + deg_to_rad(25.0), absf(a_roer)));
		Vector2 cdcl_ro = _vleugel_coefficienten_w(a_roer, ar_ro, getal(ro_cfg["clmax"]), getal(ro_cfg["cd0"]), getal(ro_cfg["rendement_e"]), rudder_sep);
		double cl_ro = cdcl_ro.x * (1.0 - rudder_ventilation);
		roer_qbar = 0.5 * RHO_W * v_eff * v_eff;
		double q_ro = roer_qbar * opp_ro;
		double ex0 = ux_ro / vl_ro;
		double ey0 = uy_ro / vl_ro;
		double ct = std::cos(turn);
		double st = std::sin(turn);
		double ex = ex0 * ct - ey0 * st;
		double ey = ex0 * st + ey0 * ct;
		double fx_ro = q_ro * (-cdcl_ro.y * ex + cl_ro * ey);
		double fh_ro = q_ro * (-cdcl_ro.y * ey - cl_ro * ex);
		// 3) non-circulatory (added-mass) force normal to the blade:
		//    L_nc = m (V a_dot + b a_ddot), b = c/2, V = flow along the chord. The 2D mass rho pi b^2 S only holds
		//    for a tall narrow blade: water also escapes under a shallow one (plaat_meewater).
		double b_half = 0.5 * koorde_ro;
		double meewater = plaat_meewater(koorde_ro, diep_ro) * (1.0 - rudder_ventilation);
		rudder_nc_force = meewater * (vt * rudder_rate + kant * b_half * rudder_accel);
		// normal of the plate = cos(a) * lift direction + sin(a) * drag direction
		double n_x = std::cos(a_roer) * ey + std::sin(a_roer) * -ex;
		double n_h = std::cos(a_roer) * -ex + std::sin(a_roer) * -ey;
		fx_ro += rudder_nc_force * n_x;
		fh_ro += rudder_nc_force * n_h;
		// Split off the pump force: what is left of the load when the blade would not turn (same flow, same
		// separation) is ordinary flow past the rudder. A blade held still sweeps no water: exactly zero.
		if (rudder_rate != 0.0 || rudder_accel != 0.0) {
			Vector2 stil = _vleugel_coefficienten_w(a_stil, ar_ro, getal(ro_cfg["clmax"]), getal(ro_cfg["cd0"]), getal(ro_cfg["rendement_e"]), rudder_sep);
			double q_stil = 0.5 * RHO_W * vl_ro * vl_ro * opp_ro;
			double cl_stil = stil.x * (1.0 - rudder_ventilation);
			Vector3 pomp = basis * Vector3(fx_ro - q_stil * (-stil.y * ex0 + cl_stil * ey0), 0.0, -(fh_ro - q_stil * (-stil.y * ey0 - cl_stil * ex0)));
			roer_pompkracht = Vector2(pomp.dot(fwd), pomp.dot(port));
		}
		froer = fh_ro;
		// Use the same point for velocity, stock load and torque about CG.
		Vector3 rudder_force_model = Vector3(fx_ro, 0.0, -fh_ro);
		Vector3 rudder_world = basis * rudder_force_model;
		rudder_stock_moment_Nm = (rudder_cp_model - rudder_stock_point_model).cross(rudder_force_model).dot(rudder_stock_axis_model);
		Vector3 normal = Vector3(n_x, 0.0, -n_h) * kant;
		double lever = (rudder_cp_model - axis_pt).cross(normal).dot(ax_ro) * ROER_CP_DRAAI;
		double added = meewater * b_half;
		free_helm_added_inertia = maxf(0.0, -lever * added);
		free_helm_drive += ROER_CP_DRAAI * rudder_stock_moment_Nm - lever * added * rudder_accel;
		rudder_moment = rudder_arm.cross(rudder_force_model);
		roer_fx = rudder_world.dot(fwd);
		roer_fy = rudder_world.dot(port);
		rudder_vertical = rudder_world.y;
		rudder_side_force = roer_fy;
		fx_tot += roer_fx;
		fy_tot += roer_fy;
		k_tot += rudder_moment.x;
		n_tot += (basis * rudder_moment).y;
		yaw_parts["roer"] = (basis * rudder_moment).y;
		yaw_parts["roer_fy"] = roer_fy;
		m_pitch += rudder_moment.z;
	}

	// No independent helm impulse: at zero local flow all rudder loads vanish.

	// Damping, Munk moment & real asymmetric submerged hull weather helm
	Variant d_cfg = cfg["dynamica"];
	// Recompute the roll damping scale from the live hydrostatic GM and live roll inertia.
	// 0.55 below remains a calibrated residual factor because the hull already has radiation damping.
	double roll_stiffness_live = maxf(0.0, mass * G * hydro.gm_t_fluid);
	c_roll = 2.0 * getal(d_cfg["helldemping_ratio"]) * std::sqrt(maxf(1.0, roll_stiffness_live * hydro.inertia_local.x));
	k_tot += -c_roll * 0.55 * p_roll;
	n_tot += -getal(d_cfg["gierdemping"]) * r;
	double munk = -getal(d_cfg.get("munk_factor", 0.5)) * (m_y - m_x) * u_water * v_water * in_water;
	n_tot += munk;
	yaw_parts["gierdemping"] = -getal(d_cfg["gierdemping"]) * r;
	yaw_parts["munk"] = munk;
	// First estimate of resistance line through the submerged hull.
	// Use the actual horizontal components, including sideways skin friction.
	Vector3 resistance_arm = basis * (hydro.cb_local - cg_l);
	double friction_scale = v_tw > 1e-6 ? r_wrijving * in_water / v_tw : 0.0;
	double drag_x = -friction_scale * u_water - (v_abs > 1e-6 ? signf(u_water) * r_vorm : 0.0);
	double drag_yaw = resistance_arm.dot(fwd) * (-friction_scale * v_water) - resistance_arm.dot(port) * drag_x;
	// No separate empirical "asymmetric hull" yaw couple any more (was 480 * asymmetry * u|u|).
	// Fossati §7.2: the heel-yaw link from hull shape is "quite negligible compared with the
	// enormous influence exercised by the sail plan": heel moves the drive force outboard while
	// the resistance stays on the submerged hull, which makes the boat luff. That moment is
	// already in the VLM sail torque (r x F about the CG) and in drag_yaw, and the shift of the
	// lateral centre with heel is in the hull lateral foil. The old term flipped sign with
	// windward heel and gave lee helm when the crew hiked a near-upright boat.
	double asym_yaw = 0.0;
	n_tot += drag_yaw + asym_yaw;
	yaw_parts["weerstand_arm"] = drag_yaw;

	// ---- 9. Shore beaching collision (landSDF) ----
	on_land = false;
	if (lake != nullptr) {
		double sdf_val = lake->land_sdf(pos.x, pos.z);
		if (sdf_val > -2.2 && !((static_cast<bool>(water_override) && water_override(pos.x, pos.z)))) {
			on_land = true;
			Vector2 grad = lake->land_grad(pos.x, pos.z);
			double push = 2600.0 * (sdf_val + 2.2);
			Vector2 push_w = Vector2(-grad.x * push - 900.0 * vel_w.x, -grad.y * push - 900.0 * vel_w.z);
			fx_tot += push_w.x * fwd.x + push_w.y * fwd.z;
			fy_tot += push_w.x * port.x + push_w.y * port.z;
		}
	}

	if (on_land && !_was_on_land) {
		Vector2 g_in = lake->land_grad(pos.x, pos.z);
		_register_impact(maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), "wal", Vector2(pos.x, pos.z));
		if (static_cast<bool>(wal_cb)) {
			wal_cb(u >= 0.0, vel_w.dot(-port), maxf(0.0, vel_w.x * g_in.x + vel_w.z * g_in.y), mass);
		}
	}
	_was_on_land = on_land;

	// ---- 9a. Ondiep water: eerst loopt het zwaard over de bodem, dan de romp. Alleen waar de diepte bekend is (LakeData.diepte);
	// op de plas houdt de oever hierboven je tegen. Zand en slib: wrijving tegen de vaart in, meer naarmate hij dieper zit.
	grond_zwaard = 0.0;
	grond_romp = 0.0;
	if (lake != nullptr && lake->heeft_diepte()) {
		double water = -lake->bodem_op(pos.x, pos.z, lake->land_sdf(pos.x, pos.z));
		double diepst = getal(zw_cfg["diepte_m"]) * board;
		grond_romp = maxf(0.0, draft_body + SCHEG - water);
		grond_zwaard = clampf(draft_body + diepst - water, 0.0, diepst);
		Vector2 v_w = Vector2(vel_w.x, vel_w.z);
		if (grond_zwaard + grond_romp > 0.0 && v_w.length_squared() > 1e-8) {
			// het zwaard draait omhoog als het de bodem raakt, dus de kracht blijft klein; de romp ligt met zijn gewicht op het zand
			double rem = 420.0 * minf(grond_zwaard / 0.25, 1.0) + 0.2 * mass * 9.81 * minf(grond_romp / 0.25, 1.0);
			Vector2 f_grond = -v_w.normalized() * rem * minf(v_w.length() / 0.12, 1.0);
			fx_tot += f_grond.x * fwd.x + f_grond.y * fwd.z;
			fy_tot += f_grond.x * port.x + f_grond.y * port.z;
		}
	}

	// ---- 9aa. Een staande mast (er staat nog een zeil) komt niet onder een lage brug door ----
	if (brug_bij && maxf(main_hoist, jib_hoist) > 0.05) {
		Vector2 arm = Vector2(fwd.x, fwd.z) * mast_x_local;
		Vector2 f_mast = lake->mast_kracht(Vector2(pos.x, pos.z) + arm, Vector2(vel_w.x + r * arm.y, vel_w.z - r * arm.x));
		if (f_mast != Vector2::ZERO) {
			fx_tot += f_mast.x * fwd.x + f_mast.y * fwd.z;
			fy_tot += f_mast.x * port.x + f_mast.y * port.z;
			n_tot += arm.y * f_mast.x - arm.x * f_mast.y;
		}
	}

	// ---- 9b. WP-3.3 Steigers (capsule-obstakels): veerkracht + demping op het rompcontactpunt ----
	contact_force = 0.0;
	bool touching = false;
	Variant obs = Variant::lijst({});
	for (Variant ob : obstacles) {
		obs.append(ob);
	}
	for (Variant ob : static_obstacles) {
		obs.append(ob);
	}
	Vector2 stbd_xz = Vector2(-fwd.z, fwd.x);
	PackedVector2Array hull_w;
	double hull_reach = hull_half_len + hull_half_beam;
	for (Variant ob : obs) {
		Vector2 ob_a = ob["a"];
		Vector2 ob_b = ob["b"];
		double ob_r = getal(ob["r"]);
		Vector2 ob_v = ob.get("v", Vector2::ZERO);
		if (hull_outline.size() >= 3) {
			if (ob_a.distance_squared_to(ob_b) < 1e-6) {
				double max_r = hull_reach + ob_r;
				if (ob_a.distance_squared_to(Vector2(pos.x, pos.z)) > max_r * max_r) {
					continue;
				}
				if (hull_w.is_empty()) {
					hull_w.resize(hull_outline.size());
					for (int64_t i = 0; i < hull_outline.size(); i++) {
						Vector2 lp = hull_outline[i];
						hull_w[i] = Vector2(pos.x + fwd.x * lp.x + stbd_xz.x * lp.y, pos.z + fwd.z * lp.x + stbd_xz.y * lp.y);
					}
				}
				Variant phit = _paal_hull_hit(hull_w, ob_a, ob_r);
				if (phit.is_empty()) {
					continue;
				}
				Vector2 hn = phit["n"];
				Vector2 hp = phit["pt"];
				Vector2 hrel = Vector2(hp.x - pos.x, hp.y - pos.z);
				Vector2 hv = Vector2(vel_w.x + r * hrel.y, vel_w.z - r * hrel.x) - ob_v;
				double vn = hv.dot(hn);
				if (!touching && !in_contact) {
					_register_impact(maxf(0.0, -vn), "steiger", ob_a);
				}
				touching = true;
				double f_n = maxf(0.0, DOCK_K * getal(phit["pen"]) - DOCK_C * vn);
				Vector2 tang = Vector2(-hn.y, hn.x);
				double f_t = clampf(-DOCK_FRICTION_C * hv.dot(tang), -0.4 * f_n, 0.4 * f_n);
				Vector2 f_w = hn * f_n + tang * f_t;
				contact_force += f_n;
				fx_tot += f_w.x * fwd.x + f_w.y * fwd.z;
				fy_tot += f_w.x * port.x + f_w.y * port.z;
				n_tot += hrel.y * f_w.x - hrel.x * f_w.y;
				if (static_cast<bool>(raak_cb)) {
					Vector2 lp_hit = Vector2(hrel.x * fwd.x + hrel.y * fwd.z, hrel.dot(stbd_xz));
					Vector2 tl = Vector2(tang.x * fwd.x + tang.y * fwd.z, tang.dot(stbd_xz));
					raak_cb(ob, lp_hit, Vector2(hn.x * fwd.x + hn.y * fwd.z, hn.dot(stbd_xz)), vn, hv.dot(tang) * (tl.x < 0.0 ? -1.0 : 1.0), f_n, 1.0, dt);
				}
				continue;
			}
			Variant hits = Variant::lijst({});
			double best_vn = 0.0;
			Vector2 best_pt = ob_a;
			for (const Vector2& lp : hull_outline) {
				Vector2 hp = Vector2(pos.x + fwd.x * lp.x + stbd_xz.x * lp.y, pos.z + fwd.z * lp.x + stbd_xz.y * lp.y);
				Vector2 q = _closest_point_on_segment(hp, ob_a, ob_b);
				Vector2 d_vec = hp - q;
				double dist = d_vec.length();
				if (dist >= ob_r || dist < 1e-5) {
					continue;
				}
				Vector2 n = d_vec / dist;
				Vector2 rel = Vector2(hp.x - pos.x, hp.y - pos.z);
				Vector2 v_pt = Vector2(vel_w.x + r * rel.y, vel_w.z - r * rel.x) - ob_v;
				double vn = v_pt.dot(n);
				if (vn < best_vn || hits.is_empty()) {
					best_vn = vn;
					best_pt = q;
				}
				hits.append(Variant::boek({{"n", n}, {"lp", lp}, {"rel", rel}, {"v_pt", v_pt}, {"vn", vn}, {"pen", ob_r - dist}}));
			}
			if (hits.is_empty()) {
				continue;
			}
			if (!touching && !in_contact) {
				_register_impact(maxf(0.0, -best_vn), "steiger", best_pt);
			}
			touching = true;
			double w_inv = 1.0 / getal(hits.size());
			for (Variant h : hits) {
				Vector2 hn = h["n"];
				Vector2 hrel = h["rel"];
				Vector2 hv = h["v_pt"];
				double f_n = maxf(0.0, DOCK_K * getal(h["pen"]) - DOCK_C * getal(h["vn"])) * w_inv;
				Vector2 tang = Vector2(-hn.y, hn.x);
				double f_t = clampf(-DOCK_FRICTION_C * hv.dot(tang) * w_inv, -0.4 * f_n, 0.4 * f_n);
				Vector2 f_w = hn * f_n + tang * f_t;
				contact_force += f_n;
				fx_tot += f_w.x * fwd.x + f_w.y * fwd.z;
				fy_tot += f_w.x * port.x + f_w.y * port.z;
				n_tot += hrel.y * f_w.x - hrel.x * f_w.y;
				if (static_cast<bool>(raak_cb)) {
					Vector2 tl = Vector2(tang.x * fwd.x + tang.y * fwd.z, tang.dot(stbd_xz));
					raak_cb(ob, (Vector2(h["lp"])), Vector2(hn.x * fwd.x + hn.y * fwd.z, hn.dot(stbd_xz)), getal(h["vn"]), hv.dot(tang) * (tl.x < 0.0 ? -1.0 : 1.0), f_n, w_inv, dt);
				}
			}
			continue;
		}
		Vector2 hull_a = Vector2(pos.x - fwd.x * hull_half_len, pos.z - fwd.z * hull_half_len);
		Vector2 hull_b = Vector2(pos.x + fwd.x * hull_half_len, pos.z + fwd.z * hull_half_len);
		Variant cp = closest_points_segments(hull_a, hull_b, ob_a, ob_b);
		Vector2 d_vec = (Vector2(cp[0])) - (Vector2(cp[1]));
		double dist = d_vec.length();
		double reach = ob_r + hull_half_beam;
		if (dist >= reach || dist < 1e-5) {
			continue;
		}
		Vector2 n = d_vec / dist;  // van steiger naar boot
		// Contact on the hull side, not on the centreline: the friction along the other hull then has its lever.
		Vector2 rel = Vector2((Vector2(cp[0])).x - pos.x, (Vector2(cp[0])).y - pos.z) - n * hull_half_beam;
		// Snelheid van het contactpunt: omega x rel met omega = (0, r, 0) → (r*rel_z, 0, -r*rel_x)
		Vector2 v_pt = Vector2(vel_w.x + r * rel.y, vel_w.z - r * rel.x) - ob_v;  // t.o.v. de ander (steiger: 0)
		double vn = v_pt.dot(n);  // < 0 = nadert de steiger
		if (!touching && !in_contact) {
			_register_impact(maxf(0.0, -vn), "steiger", cp[1]);
		}
		touching = true;
		double f_n = maxf(0.0, DOCK_K * (reach - dist) - DOCK_C * vn);
		Vector2 tang = Vector2(-n.y, n.x);
		double f_t = clampf(-DOCK_FRICTION_C * v_pt.dot(tang), -0.4 * f_n, 0.4 * f_n);
		Vector2 f_w = n * f_n + tang * f_t;
		contact_force += f_n;
		double f_fwd = f_w.x * fwd.x + f_w.y * fwd.z;
		double f_port = f_w.x * port.x + f_w.y * port.z;
		fx_tot += f_fwd;
		fy_tot += f_port;
		n_tot += rel.y * f_w.x - rel.x * f_w.y;
	}
	in_contact = touching;

	// ---- 9c. Sleeplijn en anker: kracht op het punt waar de lijn vastzit ----
	for (Variant l : trek) {
		Vector3 f_lijn = l[1];
		Vector3 m_lijn = (basis * ((Vector3(l[0])) - cg_l)).cross(f_lijn);
		Vector3 m_boot = basis_inv * m_lijn;
		fx_tot += f_lijn.dot(fwd);
		fy_tot += f_lijn.dot(port);
		k_tot += m_boot.x;
		n_tot += m_lijn.y;
		m_pitch += m_boot.z;
		rudder_vertical += f_lijn.y;
	}

	// ---- 10. Integrate 6-DOF Equations of Motion ----
	m_x = mass * (1.0 + getal(d_cfg["toegevoegde_massa_vooruit"]));
	m_y = mass * (1.0 + getal(d_cfg["toegevoegde_massa_opzij"]));
	// ---- Wrikken: één riem door het wrikgat in de spiegel (x = -2.38 m). Het blad zwaait als een vleugel heen en
	// weer; de stuwkracht valt weg als de boot zo snel gaat als het blad kan zwaaien (~1,5 m/s:
	// een slag van ~0,9 Hz, zo snel zwaait het blad dwars door het water). Eén volwassene haalt aan zo'n riem ~110 N in stilstand. Met het roer stuur je de riem
	// mee: zijwaartse component op de spiegel.
	// Achteruit (wrik < 0): het blad staat andersom schuin en duwt het water naar voren, met dezelfde kracht als vooruit
	// (vereenvoudiging: in het echt gaat het wat stroever). Schuin trekt de riem de spiegel de andere kant op dan
	// vooruit: de boot stuurt achteruit zoals met het roer. Lig je ergens tegenaan, dan duwt de bemanning af op de
	// steiger, de paal, de wal of de andere boot: twee man samen ~280 N, tot je er goed los van bent.
	double wrik = clampf(getal(input.get("wrik", 0.0)), -1.0, 1.0);
	double roei = clampf(getal(input.get("roei", 0.0)), -1.0, 1.0);
	afduw_t = in_contact || on_land || grond_romp > 0.0 ? AFDUW_NA : maxf(0.0, afduw_t - dt);
	if (roei < 0.0 && afduw_t > 0.0) {  // wie roeit duwt met zijn riem af
		wrik = roei;
		roei = 0.0;
	}
	wrik_kracht = 0.0;
	if (wrik != 0.0 && in_water > 0.0) {
		double t_wrik = (wrik < 0.0 && afduw_t > 0.0 ? AFDUW_N : 110.0) * wrik * clampf(1.0 - signf(wrik) * u / 1.5, 0.0, 1.2);
		double stuur = clampf(getal(input.get("rudder", 0.0)), -1.0, 1.0) * 0.8;  // riem tot ~45 graden schuin
		double f_fwd_w = t_wrik * std::cos(stuur);
		double f_lat_w = t_wrik * std::sin(stuur);  // zelfde draairichting als het roer (tests/test_wrikken.gd)
		fx_tot += f_fwd_w;
		fy_tot += f_lat_w;
		n_tot += wrik_x * f_lat_w;
		wrik_kracht = t_wrik;
	}
	_roei_slag(in_water > 0.0 ? roei : 0.0, dt);
	if (roei_diep) {
		double hoek = lerpf(-ROEI_UITSLAG, ROEI_UITSLAG, roei_x);
		for (double kant : Variant::lijst({-1.0, 1.0})) {
			double f_blad = _roei_blad(hoek, roei_draai, kant);
			double f_voor = f_blad * std::cos(hoek);
			double f_bak = -kant * f_blad * std::sin(hoek);
			fx_tot += f_voor;
			fy_tot += f_bak;
			n_tot += (ROEI_DOL.x - ROEI_BUITEN * std::sin(hoek)) * f_bak + kant * (ROEI_DOL.y + ROEI_BUITEN * std::cos(hoek)) * f_voor;
			roei_kracht += f_voor;
		}
	}
	double i_roll = hydro.inertia_local.x;
	double i_yaw = hydro.inertia_local.y;
	double i_pitch = hydro.inertia_local.z;
	// Rebuild the symmetric live inertia tensor. The diagonal scale factors match the existing
	// added-inertia approximations; products of inertia come from the actual live mass distribution.
	Vector3 ip = hydro.inertia_products_local;
	double ixy = ip.x * std::sqrt(1.25);
	double ixz = ip.y * std::sqrt(1.20);
	double iyz = ip.z * std::sqrt(1.25 * 1.20);
	Basis inertia_tensor = Basis(Vector3(i_roll, ixy, ixz), Vector3(ixy, i_yaw, iyz), Vector3(ixz, iyz, i_pitch));
	Vector3 omega_body = Vector3(p_roll, r, q_pitch);
	Vector3 moment_body = Vector3(k_tot, n_tot, m_pitch - 850.0 * q_pitch);
	// Euler's rigid-body equation: M = I*omega_dot + omega x (I*omega).
	// Fall back to the former diagonal solve only if invalid mass data makes I singular.
	Vector3 angular_accel = Vector3(k_tot / i_roll, n_tot / i_yaw, (m_pitch - 850.0 * q_pitch) / i_pitch);
	if (inertia_tensor.determinant() > 1e-6) {
		Vector3 angular_momentum = inertia_tensor * omega_body;
		angular_accel = inertia_tensor.inverse() * (moment_body - omega_body.cross(angular_momentum));
	}
	double dr = angular_accel.y;
	double dp = angular_accel.x;
	double dq = angular_accel.z;

	// Surge/sway coupling in a turn. The rigid-body part (mass * v * r) is pure kinematics. The added-mass
	// part is the ideal-fluid Munk/Kirchhoff term; flow separation along a drifting hull cuts it the same
	// way it cuts the Munk yaw moment above (MMG, Inoue/Kijima: X_vr = c_m * m_y_added, c_m ~ 0.5).
	double m_vr = mass + getal(d_cfg.get("munk_factor", 0.5)) * (m_y - mass);
	double du = (fx_tot + m_vr * v * r) / m_x;
	double dv = (fy_tot - m_x * u * r) / m_y;
	double heave_added_mass_ratio = maxf(0.0, getal(d_cfg.get("toegevoegde_massa_verticaal", 0.45)));
	double heave_residual_damping = maxf(0.0, getal(d_cfg.get("heave_residuele_demping_per_s", 0.35)));
	double ay = (hydro.buoy_force_world.y + hydro.damp_force_world.y + rudder_vertical - mass * G) / (mass * (1.0 + heave_added_mass_ratio));

	u += du * dt;
	v += dv * dt;
	r += dr * dt;
	p_roll += dp * dt;
	q_pitch += dq * dt;
	vy = (vy + ay * dt) * std::exp(-heave_residual_damping * maxf(dt, 0.0));

	phi = clampf(phi + p_roll * dt, -1.25, 1.25);
	pitch = clampf(pitch + q_pitch * dt, -0.35, 0.35);
	yaw += r * dt;
	pos.y = clampf(pos.y + vy * dt, -1.5, 2.5);

	Vector3 fwd_new = get_forward_xz();
	Vector3 port_new = -get_right_xz();
	pos.x += (u * fwd_new.x + v * port_new.x) * dt;
	pos.z += (u * fwd_new.z + v * port_new.z) * dt;

	// ---- 11. Sync visual outputs & rich naval telemetry ----
	boom = main_cloth.boom_angle;
	jib = jib_cloth.jib_clew_angle;
	side = lee_main;
	jside = lee_jib;
	heel = -phi;
	aoa = deg_to_rad(vlm.main_aoa_avg);
	jaoa = deg_to_rad(vlm.jib_aoa_avg);
	flap = vlm.main_luff_front;
	jflap = vlm.jib_luff_avg;
	main_f = vlm.main_force.length() * main_hoist;
	jib_f = vlm.jib_force.length() * jib_hoist;
	sail_force = main_f + jib_f;
	drive = sail_world.dot(fwd);
	stall_main = vlm.main_stall_avg > 0.5;
	stall_jib = vlm.jib_stall_avg > 0.5 && jib_mode == "normal";

	leeway = std::atan2(-v, maxf(0.05, absf(u)));
	double a_stall_z = getal(zw_cfg["clmax"]) / (GD_TAU * ar_z / (ar_z + 2.0)) + deg_to_rad(3.0);
	board_load = absf(a_z) / maxf(a_stall_z, 0.05);

	// Signed first moments of the lateral forces, separate from the yaw
	// produced by fore/aft forces. A cancelling force couple has no centre.
	Vector3 ce_sum = Vector3::ZERO;
	double ce_load = 0.0;
	Vector3 port_local = basis_inv * port;
	for (int64_t k = 0; k < vlm.panel_force.size(); k++) {
		double side_load = vlm.panel_force[k].dot(port_local) * (k < vlm.n_main ? main_hoist : jib_hoist);
		ce_sum += vlm.panel_point[k] * side_load;
		ce_load += absf(side_load);
	}
	bool ce_valid = absf(sail_port) >= maxf(1.0, 0.10 * ce_load);
	Vector3 ce_point = ce_valid ? ce_sum / sail_port : vlm.ce_local;
	ce = ce_point.x;
	double clr_load = absf(zwaard_fy) + absf(romp_lateraal_fy) + strip_load;
	Variant clr_result = lateral_resistance_centre_x(x_cg_vs, water_fy, water_n, water_yfx, x_cg_vs, maxf(1.0, 0.10 * clr_load));
	clr = getal(clr_result["x"]) - 2.85;
	double clr_y = ja(clr_result["defined"]) ? hull_y + (board_y - hull_y) * zwaard_fy / water_fy : hull_y;
	double clr_z = ja(clr_result["defined"]) ? hydro.lateral_centre.z * (romp_lateraal_fy + som_dw * cphi) / water_fy : 0.0;
	Vector3 clr_point = Vector3(clr, clr_y, clr_z);
	Vector3 separation = basis * (ce_point - clr_point);
	double side_yaw = (basis * (ce_sum - cg_l * sail_port)).dot(fwd);
	double drive_yaw = sail_yaw - side_yaw;
	// Per sail: the point on its line of action and its resultant force (boat-local frame).
	// Point = panel points weighted by each panel force projected on the sail's own resultant.
	// Yaw = ((point - CG) x F) . up, so direction and lever of each arrow give its moment.
	PackedVector3Array sail_pts = PackedVector3Array{Vector3::ZERO, Vector3::ZERO};
	PackedFloat64Array sail_w = PackedFloat64Array{0.0, 0.0};
	PackedVector3Array sail_f = PackedVector3Array{vlm.main_force * main_hoist, vlm.jib_force * jib_hoist};
	for (int64_t k = 0; k < vlm.panel_force.size(); k++) {
		int64_t si = k < vlm.n_main ? 0 : 1;
		Vector3 fk = sail_f[si];
		if (fk.length_squared() < 1e-6) {
			continue;
		}
		double wk = vlm.panel_force[k].dot(fk.normalized()) * (si == 0 ? main_hoist : jib_hoist);
		sail_pts[si] += vlm.panel_point[k] * wk;
		sail_w[si] += wk;
	}
	PackedFloat64Array sail_yaws = PackedFloat64Array{0.0, 0.0};
	for (int64_t si = 0; si < 2; si++) {
		if (absf(sail_w[si]) > 1.0) {
			sail_pts[si] = sail_pts[si] / sail_w[si];
		} else {
			sail_pts[si] = vlm.ce_local;
		}
		Vector3 fv = sail_f[si];
		sail_yaws[si] = (basis * ((sail_pts[si] - cg_l).cross(fv))).dot(Vector3::UP);
	}
	lat_force = -water_fy;
	flooded = hydro.flooded;
	if (hydro.crew_positions.size() > 0) {
		crew_side = hydro.crew_positions[0].z >= 0.0 ? 1.0 : -1.0;
	}

	// Keuning & Sonnenberg (1998) / ORC VPP Effective Draft (Te) & hydrodynamic induced drag diagnostic
	effective_draft_m = (hydro.draft_live + diep_z) * (0.86 + 0.14 * cphi) * (1.0 - 0.18 * clampf(fn_num, 0.0, 0.5));
	double spd_w2 = maxf(u_water * u_water + v_water * v_water, 0.15);
	double r_induced_n = (water_fy * water_fy) / maxf(0.5 * RHO_W * spd_w2 * GD_PI * effective_draft_m * effective_draft_m, 1.0);
	double spd_now = std::sqrt(u * u + v * v);
	double vmg_kn = spd_now * std::cos(wr) * 1.94384;

	Variant icr = instantaneous_centre_of_rotation(u, v, r);
	telemetry = Variant::boek({{"twa_deg", twa_deg}, {"vmg_kn", vmg_kn}, {"schijnbare_wind_hoek", rad_to_deg(gamma0)}, {"schijnbare_wind", a_spd}, {"awa_leeway_shift_deg", awa_leeway_shift_deg}, {"vlm_main_dp_front", vlm.main_dp_front}, {"vlm_main_dp_back", vlm.main_dp_back}, {"vlm_main_luff_front", vlm.main_luff_front}, {"vlm_main_luff_back", vlm.main_luff_back}, {"vlm_main_backwind", vlm.main_backwind_front}, {"vlm_main_wrong_side_frac", vlm.main_wrong_side_frac}, {"vlm_main_f_sep", vlm.main_f_sep_avg}, {"vlm_aic_valid", vlm._lu_valid}, {"vlm_aic_failure_count", vlm.aic_failure_count}, {"vlm_aic_failure_reason", vlm.aic_failure_reason}, {"vlm_aic_pivot_ratio", vlm.aic_pivot_ratio}, {"vlm_aic_min_pivot", vlm.aic_min_pivot}, {"vlm_aic_max_pivot", vlm.aic_max_pivot}, {"vlm_jib_f_sep", vlm.jib_f_sep_avg}, {"vlm_mast_bubble", vlm.mast_bubble_deficit}, {"vlm_main_chord_dp", vlm.main_chord_dp.duplicate()}, {"vlm_main_chord_luff", vlm.main_chord_luff.duplicate()}, {"vlm_jib_chord_dp", vlm.jib_chord_dp.duplicate()}, {"vlm_slot_downwash_span", vlm.slot_downwash_span.duplicate()}, {"vlm_slot_upwash_jib_deg", vlm.slot_upwash_jib_deg}, {"vlm_slot_downwash_main_deg", vlm.slot_downwash_main_deg}, {"main_drive_N", (basis * vlm.main_force).dot(fwd) * main_hoist}, {"jib_drive_N", (basis * vlm.jib_force).dot(fwd) * jib_hoist}, {"main_sheet_tension_N", main_cloth.main_sheet_tension_N}, {"jib_sheet_tension_N", jib_cloth.jib_sheet_tension_N}, {"gaff_twist_deg", rad_to_deg(absf(main_cloth.gaff_twist_rad))}, {"gybe_jolt_Nm", absf(main_cloth.gybe_roll_Nm)}, {"boom_in_water", boom_in_water}, {"R_wrijving_N", r_wrijving}, {"R_golf_N", r_golf}, {"R_bow_N", r_bow}, {"R_transom_N", r_transom}, {"R_induced_N", r_induced_n}, {"R_totaal_N", r_tot}, {"effective_draft_m", effective_draft_m}, {"orb_surge_ms", u_orb}, {"froude", fn_num}, {"S_nat_live", s_nat_cur}, {"Lwl_live", lwl_cur}, {"Awp_live", hydro.awp_live}, {"draft_m", hydro.draft_live}, {"bow_area", hydro.bow_proj_area}, {"transom_area", hydro.transom_area}, {"pitch_deg", rad_to_deg(pitch)}, {"heave_added_mass_ratio", heave_added_mass_ratio}, {"heave_residual_damping_per_s", heave_residual_damping}, {"crew_count", crew_count}, {"total_mass_kg", mass}, {"kb_m", hydro.kb_live}, {"kg_m", hydro.kg_live}, {"bm_t_m", hydro.bm_t_live}, {"gm_t_solid_m", hydro.gm_t_solid}, {"gm_t_fluid_m", hydro.gm_t_fluid}, {"gm_l_m", hydro.gm_l_live}, {"fsc_m", hydro.fsc_live}, {"gz_m", hydro.gz_live}, {"cg_x", hydro.cg_local.x}, {"cg_y", hydro.cg_local.y}, {"cg_z", hydro.cg_local.z}, {"cb_x", hydro.cb_local.x}, {"cb_y", hydro.cb_local.y}, {"cb_z", hydro.cb_local.z}, {"golf_Hs", hs}, {"golf_kracht_x_N", golf_f.x}, {"golf_kracht_y_N", golf_f.y}, {"drifthoek_graden", rad_to_deg(leeway)}, {"roer_N", froer}, {"ce_x_m", ce}, {"ce_resultant_defined", ce_valid}, {"ce_local_m", ce_point}, {"grootzeil_punt_local", sail_pts[0]}, {"fok_punt_local", sail_pts[1]}, {"grootzeil_kracht_local", sail_f[0]}, {"fok_kracht_local", sail_f[1]}, {"grootzeil_gier_Nm", sail_yaws[0]}, {"fok_gier_Nm", sail_yaws[1]}, {"clr_local_m", clr_point}, {"ce_clr_cross_m", separation.dot(stbd)}, {"heel_drive_yaw_Nm", drive_yaw}, {"hull_asym_yaw_Nm", asym_yaw}, {"hull_drag_yaw_Nm", drag_yaw}, {"luff_rate_deg_s", ws_eff > 0.1 ? rad_to_deg(r) * signf(std::sin(wr)) : 0.0}, {"zeil_zij_gier_Nm", side_yaw}, {"main_yaw_Nm", (basis * vlm.main_torque).y * main_hoist}, {"jib_yaw_Nm", (basis * vlm.jib_torque).y * jib_hoist}, {"clr_x_m", clr}, {"clr_resultant_defined", ja(clr_result["defined"])}, {"ce_clr_lead_m", separation.dot(fwd)}, {"sail_Fx_N", sail_world.dot(fwd)}, {"sail_Fport_N", sail_port}, {"sail_Fup_N", sail_world.y}, {"grootzeil_Fx_N", (basis * vlm.main_force).dot(fwd) * main_hoist}, {"grootzeil_Fport_N", (basis * vlm.main_force).dot(port) * main_hoist}, {"fok_Fx_N", (basis * vlm.jib_force).dot(fwd) * jib_hoist}, {"fok_Fport_N", (basis * vlm.jib_force).dot(port) * jib_hoist}, {"sail_lateral_force_N", sail_port}, {"sail_yaw_moment_Nm", sail_yaw}, {"water_lateral_force_N", water_fy}, {"water_yaw_moment_Nm", water_n}, {"water_lateral_fx_moment_Nm", water_yfx}, {"zwaard_Fx_N", zwaard_fx}, {"zwaard_Fport_N", zwaard_fy}, {"romp_lateraal_Fx_N", romp_lateraal_fx}, {"romp_lateraal_Fport_N", romp_lateraal_fy}, {"roer_Fx_N", roer_fx}, {"roer_Fport_N", roer_fy}, {"zwaard_inflow_speed_ms", vl_z}, {"zwaard_alpha_deg", rad_to_deg(a_z)}, {"zwaard_dynamic_pressure_Pa", zwaard_qbar}, {"zwaard_aspect_ratio", ar_z}, {"zwaard_ondergedompeld_oppervlak_m2", opp_z}, {"zwaard_blootstellingsfractie", (opp_z / maxf(getal(zw_cfg["oppervlak_m2"]), 1e-4))}, {"roer_inflow_speed_ms", vl_ro}, {"roer_zog_factor", lerpf(1.0, wake_speed, wake_share)}, {"roer_gier_Nm", (basis * rudder_moment).y}, {"zeilen_gier_Nm", sail_yaw}, {"romp_zwaard_gier_Nm", water_n}, {"roer_cp_local", rudder_cp_model}, {"roer_local_forward_flow_ms", ux_ro}, {"roer_local_lateral_flow_ms", uy_ro}, {"roer_angle_deg", rad_to_deg(roer_vs)}, {"roer_alpha_deg", rad_to_deg(a_roer)}, {"roer_pomp_graden", rudder_pitch_deg}, {"roer_massa_kracht_N", rudder_nc_force}, {"roer_water_m3s", roer_water_m3s}, {"roer_pompkracht_N", roer_pompkracht.length()}, {"roer_loslating", rudder_sep}, {"roer_dynamic_pressure_Pa", roer_qbar}, {"roer_aspect_ratio", ar_ro}, {"romp_lateraal_aspect_ratio", ar_rl}, {"zwaard_lateral_force_N", board_side_force}, {"roer_lateral_force_N", rudder_side_force}, {"roer_roerkoningmoment_Nm", rudder_stock_moment_Nm}, {"sum_force_surge_N", fx_tot}, {"sum_force_sway_N", fy_tot}, {"sum_moment_roll_Nm", k_tot}, {"sum_moment_yaw_Nm", n_tot}, {"sum_moment_pitch_Nm", m_pitch}, {"inertia_roll_kgm2", i_roll}, {"inertia_yaw_kgm2", i_yaw}, {"inertia_pitch_kgm2", i_pitch}, {"inertia_Ixy_kgm2", ip.x}, {"inertia_Ixz_kgm2", ip.y}, {"inertia_Iyz_kgm2", ip.z}, {"angular_accel_roll_rad_s2", dp}, {"angular_accel_yaw_rad_s2", dr}, {"angular_accel_pitch_rad_s2", dq}, {"icr_defined", ja(icr["defined"])}, {"icr_x_m", getal(icr["x"])}, {"icr_y_port_m", getal(icr["y_port"])}, {"turn_radius_m", getal(icr["radius"])}, {"yaw_rate_rad_s", r}, {"yaw_acceleration_rad_s2", dr}, {"roer_neerstroming_graden", rad_to_deg(neer)}, {"roer_kick_N", 0.0}, {"roer_alpha_defined", rudder_loaded}, {"roer_ventilatie", rudder_ventilation}, {"munk_moment_Nm", munk}, {"helling_graden", rad_to_deg(phi)}, {"volgelopen", flooded}, {"water_in_boat_kg", hydro.water_in_boat_kg}, {"freeboard_m", hydro.gunwale_min_freeboard}});  // Legacy telemetry key.

	return Variant::boek({{"apparent", a_spd}, {"awa", std::atan2(fr, -fa)}, {"gust", gust}, {"speed", std::sqrt(u * u + v * v)}, {"vx", u}});
}

// Een riem (kant 1 stuurboord, -1 bakboord) die met draai rad/s om de dol gaat: de kracht van het water op het blad, haaks op de riem.
// Het blad slipt door het water: die kracht gaat met het kwadraat van het verschil tussen hoe snel het blad gaat en hoe snel de boot
// daar vaart. Vaart de boot harder, dan moet de roeier dus sneller trekken voor dezelfde kracht.
double BoatPhysics::_roei_blad(double hoek, double draai, double kant) {
	double bx = ROEI_DOL.x - ROEI_BUITEN * std::sin(hoek);
	double bz = ROEI_DOL.y + ROEI_BUITEN * std::cos(hoek);
	double slip = draai * ROEI_BUITEN - (u + r * kant * bz) * std::cos(hoek) + kant * std::sin(hoek) * (v + r * bx);
	return 0.5 * RHO_W * ROEI_BLAD * slip * absf(slip);
}

// Een stap van de roeislag: het blad gaat door het water van inpik naar uitpik (strijken: andersom) en door de lucht terug. Hoe snel de
// haal gaat volgt uit de kracht van de roeiers tegen die van het water; dat evenwicht wordt gezocht door steeds te halveren.
void BoatPhysics::_roei_slag(double roei, double dt) {
	roei_kracht = 0.0;
	roei_draai = 0.0;
	if (roei == 0.0) {  // rust: de bladen uit het water, de riemen dwars
		roei_diep = false;
		_roei_t = 0.0;
		roei_x = move_toward(roei_x, 0.5, dt * 0.6);
		return;
	}
	double heen = signf(roei);
	double eind = heen > 0.0 ? 1.0 : 0.0;
	if (!roei_diep) {
		if (_roei_t <= 0.0) {
			_roei_van = roei_x;
		}
		_roei_t += dt;
		roei_x = lerpf(_roei_van, 1.0 - eind, smoothstep(0.0, 1.0, _roei_t / ROEI_TERUG));
		if (_roei_t < ROEI_TERUG) {
			return;
		}
		roei_diep = true;
		_roei_t = 0.0;
	}
	double hoek = lerpf(-ROEI_UITSLAG, ROEI_UITSLAG, roei_x);
	double deel = absf(roei_x - (1.0 - eind));  // zo ver is de haal
	double kracht = ROEI_N * (0.35 + 0.65 * absf(roei)) * (heen > 0.0 ? 1.0 : ROEI_STRIJK) * clampf(minf(0.45 + 3.5 * deel, 0.45 + 3.5 * (1.0 - deel)), 0.0, 1.0);
	double laag = 0.0;
	double hoog = ROEI_VLUG / ROEI_BINNEN;
	for (int64_t i = 0; i < 14; i++) {
		double om = 0.5 * (laag + hoog);
		double water = heen * (_roei_blad(hoek, heen * om, -1.0) + _roei_blad(hoek, heen * om, 1.0)) * ROEI_BUITEN;
		double trek = 2.0 * kracht * (1.0 - om * ROEI_BINNEN / ROEI_VLUG) * ROEI_BINNEN;
		if (water < trek) {
			laag = om;
		} else {
			hoog = om;
		}
	}
	roei_draai = heen * 0.5 * (laag + hoog);
	roei_x = clampf(roei_x + roei_draai * dt / (2.0 * ROEI_UITSLAG), 0.0, 1.0);
	if (absf(roei_x - eind) < 0.001) {  // uitpik
		roei_diep = false;
		_roei_t = 0.0;
	}
}

void BoatPhysics::_sorteer_op_massa(Variant tab) {
	for (int64_t i = 1; i < tab.size(); i++) {
		int64_t j = i;
		while (j > 0 && getal(tab[j]["massa_kg"]) < getal(tab[j - 1]["massa_kg"])) {
			Variant ruil = tab[j];
			tab[j] = tab[j - 1];
			tab[j - 1] = ruil;
			j -= 1;
		}
	}
}

}  // namespace zeil
