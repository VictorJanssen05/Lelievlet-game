// Gemaakt uit scripts/physics/wachtschip_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "wachtschip_physics.h"

namespace zeil {

const Variant WachtschipPhysics::RPM_TAB = Variant::lijst({400.0, 600.0, 800.0, 1000.0, 1200.0, 1400.0, 1600.0, 1800.0, 2000.0, 2200.0, 2400.0, 2600.0, 2800.0, 3000.0});

const Variant WachtschipPhysics::NET_LBFT = Variant::lijst({200.0, 255.0, 278.0, 295.0, 308.0, 316.0, 320.0, 318.0, 310.0, 298.0, 285.0, 268.0, 250.0, 0.0});

// Zijn deel van motorboten.json.
void WachtschipPhysics::zet(Variant maten) {
	vorm = maten["vorm"];
	omtrek.clear();
	for (Variant p : vorm["hull_pts"]) {
		omtrek.append(Vector2(getal(p[0]), getal(p[1])));
	}
}

void WachtschipPhysics::reset_state(double x, double z, double yaw_) {
	pos = Vector3(x, 0.0, z);
	yaw = yaw_;
	u = 0.0;
	v = 0.0;
	r = 0.0;
	rudder = 0.0;
	heave = 0.0;
	roll = 0.0;
	pitch = 0.0;
	_roll_v = 0.0;
	_pitch_v = 0.0;
}

Vector3 WachtschipPhysics::forward() {
	return Vector3(std::cos(yaw), 0.0, -std::sin(yaw));
}

Vector3 WachtschipPhysics::starboard() {
	return Vector3(std::sin(yaw), 0.0, std::cos(yaw));
}

// Kompaskoers in graden (0 = noord, rechtsom).
double WachtschipPhysics::compass_deg() {
	return fposmod(90.0 - rad_to_deg(yaw), 360.0);
}

double WachtschipPhysics::net_torque_nm(double n_rpm) {
	double n = clampf(n_rpm, RPM_TAB[0], RPM_TAB[RPM_TAB.size() - 1]);
	for (int64_t i = 0; i < RPM_TAB.size() - 1; i++) {
		if (n <= getal(RPM_TAB[i + 1])) {
			double f = (n - getal(RPM_TAB[i])) / (getal(RPM_TAB[i + 1]) - getal(RPM_TAB[i]));
			return lerpf(NET_LBFT[i], NET_LBFT[i + 1], f) * LBFT;
		}
	}
	return 0.0;
}

// Gewenst toerental bij deze handelstand (regulateur): neutraal en net in de koppeling = stationair.
double WachtschipPhysics::rpm_setpoint() {
	double a = absf(lever);
	if (a <= NEUTRAL + 0.05) {
		return RPM_IDLE;
	}
	return lerpf(RPM_IDLE, RPM_MAX, (a - NEUTRAL - 0.05) / (1.0 - NEUTRAL - 0.05));
}

bool WachtschipPhysics::start_engine() {
	if (running) {
		return true;
	}
	if (absf(lever) > NEUTRAL) {
		return false;  // alleen starten in neutraal
	}
	running = true;
	rpm = maxf(rpm, 420.0);
	return true;
}

void WachtschipPhysics::stop_engine() {
	running = false;
}

// ------------------------------------------------------------------ één stap
void WachtschipPhysics::step(EnvState& env, LakeData* lake, double dt) {
	t += dt;
	// Stuurwerk: het roer volgt het stuurwiel met een vaste snelheid
	rudder = move_toward(rudder, rudder_cmd * roer_max, roer_snel * dt);
	gear = absf(lever) < NEUTRAL ? 0 : (lever > 0.0 ? 1 : -1);

	// Schroef (aan de schroefzijde)
	double n_prop = rpm / 60.0 / keerkoppeling * getal(gear);  // omw/s, teken = draairichting
	double va = u * (1.0 - WAKE);
	thrust = 0.0;
	double q_prop = 0.0;
	if (gear != 0 && absf(n_prop) > 0.05) {
		double nn = absf(n_prop);
		double j = va / (nn * schroef_d) * signf(n_prop);  // J > 0: schroef "loopt mee"
		double kt = KT0 * (1.0 - j / J_T);
		double kq = KQ0 * (1.0 - j / J_Q);
		if (j < 0.0) {  // schip vaart tegen de schroef in: meer last
			kt = KT0 * (1.0 - 0.4 * j);
			kq = KQ0 * (1.0 - 0.4 * j);
		}
		thrust = kt * RHO * nn * nn * std::pow(schroef_d, 4.0) * signf(n_prop);
		q_prop = kq * RHO * nn * nn * std::pow(schroef_d, 5.0);
		if (gear < 0) {
			thrust *= ASTERN_EFF;
		}
	}
	prop_q = q_prop / keerkoppeling / GEAR_EFF;

	// Motor: regulateur + vollastkromme
	if (running) {
		double want = rpm_setpoint();
		fuel = clampf((want - rpm) * GOV_GAIN + 0.18, 0.0, 1.0);
	} else {
		fuel = 0.0;
	}
	engine_q = running ? fuel * net_torque_nm(rpm) : 0.0;
	double fr = rpm > 1.0 ? FRICTION_NM * (0.4 + 0.6 * clampf(rpm / 1000.0, 0.0, 2.5)) + (running ? 0.0 : 90.0) : 0.0;  // uit: compressie remt
	double omega = rpm / 60.0 * GD_TAU;
	omega += (engine_q - prop_q - fr) / ENGINE_J * dt;
	rpm = maxf(omega * 60.0 / GD_TAU, 0.0);
	if (running && rpm < RPM_STALL) {
		running = false;  // afgeslagen (overbelast)
	}

	// Romp (alle maten, nat oppervlak, loefbijter, achterscheg en toegevoegde massa uit het 3D-model via AvontuurVorm)
	double lwl = vorm["lwl"];
	double bwl = vorm["bwl"];
	double wet_s = vorm["wet_s"];
	double cb = vorm["cb"];
	double a_lat_uw = vorm["a_lat_uw"];
	double x_clr = vorm["x_clr"];
	double my = getal(vorm["my"]) * ondiep_mee;
	double myr = getal(vorm["myr"]) * ondiep_mee;
	double jz = getal(vorm["jz"]) * ondiep_mee;
	double rud_a = vorm["rudder_a"];
	double rud_x = vorm["rudder_x"];
	double rud_lift = vorm["rudder_lift"];

	double U = std::sqrt(u * u + v * v);
	double re = maxf(absf(u) * lwl / NU, 1e5);
	double cf = 0.075 / std::pow(std::log(re) / std::log(10.0) - 2.0, 2.0);
	double fn = absf(u) / std::sqrt(9.81 * lwl);
	double cr = CR * (1.0 + std::pow(fn / 0.30, 4.0));
	double x_hull = -0.5 * RHO * wet_s * (cf * (1.0 + FORM_K) + ROUGH + cr) * u * absf(u) * tegen_water * tegen_water + zij_water.x;
	// Clarke (1983) lineaire afgeleiden op de gescande 3D-romp + verschuiving naar echt lateraal drukpunt x_clr (loefbijter!)
	double t_eff = a_lat_uw / maxf(lwl, 1.0);
	double tl = t_eff / lwl;
	double pt = GD_PI * tl * tl;
	double yv = -pt * (1.0 + 0.40 * cb * bwl / t_eff);
	double yr = -pt * (-0.5 + 2.2 * bwl / lwl - 0.080 * bwl / t_eff);
	double nv = -pt * (0.5 + 2.4 * tl);
	double nr = -pt * (0.25 + 0.039 * bwl / t_eff - 0.56 * bwl / lwl);
	double q1 = 0.5 * RHO * lwl * lwl;
	double ua = scheef_langs ? absf(u) : U;
	double us = scheef_langs ? u : U;
	double y_lin = q1 * (yv * ondiep_y * v * ua + yr * ondiep_r * r * lwl * us);
	double n_lin = q1 * lwl * (nv * ondiep_n * v * us + nr * draai_deel * ondiep_r * r * lwl * ua) + y_lin * x_clr;
	double y_hull = eigen_zij ? zij_water.y : y_lin;
	double n_hull = eigen_zij ? zij_water.z : n_lin;
	// Dwarsstroom langs de 3D-gescande stroken (ronde romp + diepe loefbijter voor + achterscheg achter)
	Variant strips = vorm["strips"];
	for (Variant st : strips) {
		double sx = getal(st[0]);
		double vl = v + r * sx;
		double f = -0.5 * RHO * getal(st[1]) * (glij_romp * getal(st[2]) + glij_scheg * getal(st[3])) * vl * absf(vl) * ondiep_dwars;
		y_hull += f;
		n_hull += f * sx;
	}

	// Roer in de schroefstroom (oppervlak, positie en Fujii-lift direct uit het gescande 3D-roer)
	double u_r = va;
	if (thrust > 0.0) {
		double slip = 8.0 * thrust / (RHO * GD_PI * schroef_d * schroef_d);
		double z = va * absf(va) + roer_slip * slip;
		u_r = signf(z) * std::sqrt(absf(z));
	}
	double v_r = 0.5 * (v + r * rud_x);  // stroming rechtgetrokken door de romp
	double ur2 = u_r * u_r + v_r * v_r;
	double beta = std::atan2(v_r, maxf(absf(u_r), 1e-3));
	double alpha = u_r >= 0.0 ? rudder + beta : rudder - beta;  // dwarsstroom aan het roer (zwaaien dempt)
	alpha = clampf(alpha, -0.55, 0.55);  // overtrek
	// Roer naar stuurboord (+) bij vooruit: kracht naar bakboord op het achterschip, boeg naar stuurboord.
	// Achteruit (water van achteren) werkt het omgekeerd en slapper.
	double f_n = 0.5 * RHO * rud_a * ur2 * rud_lift * std::sin(alpha) * (u_r >= 0.0 ? 1.0 : -0.5);
	double x_rud = straal_x - 0.3 * f_n * std::sin(rudder);
	double y_rud = roer_opzij * (straal_y - 1.2 * f_n * std::cos(rudder));
	double n_rud = straal_y * rud_x - (rud_x + 0.2 * -0.45 * lwl) * f_n * std::cos(rudder);

	// Schroefeffect: rechtsdraaiend loopt het achterschip achteruit naar bakboord, linksdraaiend naar stuurboord
	double y_pw = 0.0;
	if (gear < 0) {
		y_pw = -PROP_HAND * PROPWALK_ASTERN * absf(thrust);
	} else if (gear > 0) {
		y_pw = PROP_HAND * PROPWALK_AHEAD * absf(thrust) * clampf(1.0 - absf(u) / 1.5, 0.0, 1.0);
	}
	double n_pw = y_pw * rud_x;

	// Wind (relatief, per 3D-gescande windvangstrook; past zich aan als de stuurhut gestreken is)
	Vector2 w2 = Vector2::ZERO;
	if (true) {
		double g = env.gust_at(pos.x, pos.z, env.sim_time);
		w2 = env.wind_vec_at(pos.x, pos.z, env.sim_time) * env.wind_speed * g;
	}
	Vector3 f3 = forward();
	Vector3 s3 = starboard();
	double vw_x = w2.x * f3.x + w2.y * f3.z - u;
	double vw_y0 = w2.x * s3.x + w2.y * s3.z - v;
	double vw = std::sqrt(vw_x * vw_x + vw_y0 * vw_y0);
	double a_front = lerpf(getal(vorm["wind_a_front_up"]), getal(vorm["wind_a_front_dn"]), clampf(hut_f, 0.0, 1.0));
	double x_w = 0.5 * RHO_A * a_front * 0.7 * vw * vw_x * (eigen_zij ? 0.0 : 1.0) + zij_wind.x;
	double y_w = zij_wind.y;
	double n_w = zij_wind.z;
	double hf = clampf(hut_f, 0.0, 1.0);
	Variant w_strips = vorm["wind_strips"];
	for (Variant ws : w_strips) {
		double wx = getal(ws[0]);
		double wa = lerpf(getal(ws[1]), getal(ws[2]), hf);
		double vw_yi = vw_y0 - r * wx;
		double vwi = std::sqrt(vw_x * vw_x + vw_yi * vw_yi);
		double dfy = 0.5 * RHO_A * wa * wind_opzij * vwi * vw_yi;
		y_w += dfy;
		n_w += dfy * wx;
	}

	// Botsen: punten langs de gescande 3D-romprand tegen capsules en de wal
	Variant bots = SchipBotsing::krachten(pos, f3, s3, Vector3(u, v, r), omtrek, obstacles, lake, 6.0e5, 6.0e4);
	double x_c = bots["x"];
	double y_c = bots["y"];
	double n_c = bots["n"];
	bool touching = ja(bots["raak"]);
	if (getal(bots["klap"]) > 0.3 && !_touch) {
		last_impact = getal(bots["klap"]);
	}
	if (touching && !_touch) {
		impact_count += 1;
	}
	_touch = touching;

	// Gekoppelde bewegingsvergelijkingen met 3D-gescande toegevoegde massa (my, myr door loefbijter/scheg, Jz)
	double mx = massa * 0.05;
	double iz = massa * std::pow(traag * lwl, 2.0);
	double m_yy = massa + my;
	double i_zz = iz + jz;
	double det = maxf(m_yy * i_zz - myr * myr, 1.0);
	double fx = x_hull + (1.0 - THRUST_DED) * thrust + x_rud + x_w + x_c + lijn_kracht.x;
	double fy = y_hull + y_rud + y_pw + y_w + y_c + lijn_kracht.y;
	double nz = n_hull + n_rud + n_pw + n_w + n_c + lijn_kracht.z;
	double rhs_v = fy - (massa + mx) * u * r;
	double rhs_r = nz - myr * u * r;
	u += (fx + (massa + my) * v * r + myr * r * r) / (massa + mx) * dt;
	v += (i_zz * rhs_v - myr * rhs_r) / det * dt;
	r += (m_yy * rhs_r - myr * rhs_v) / det * dt;
	if (std::isnan(u) || std::isnan(v) || std::isnan(r)) {
		u = 0.0;
		v = 0.0;
		r = 0.0;
	}
	// Positie en koers (r naar stuurboord = yaw omlaag)
	Vector3 vel = f3 * u + s3 * v;
	pos += vel * dt;
	yaw -= r * dt;
	speed = vel.length();

	_deinen(env, dt, y_rud + y_w, fx);
}

// Hoogte van het water a m voor en b m rechts van het midden.
double WachtschipPhysics::_op_water(EnvState& env, double a, double b) {
	Vector3 p = pos + forward() * a + starboard() * b;
	return env.water_height(p.x, p.z, env.sim_time);
}

// Deinen, rollen en stampen alleen voor het beeld: vier punten op het water, plus wat hellen in de bocht.
void WachtschipPhysics::_deinen(EnvState& env, double dt, double side_f, double fx) {
	Vector3 f3 = forward();
	Vector3 s3 = starboard();
	double hv = _op_water(env, LWL * 0.35, 0.0);
	double ha = _op_water(env, -LWL * 0.35, 0.0);
	double hs = _op_water(env, 0.0, BEAM * 0.4);
	double hp = _op_water(env, 0.0, -BEAM * 0.4);
	heave = lerpf(heave, (hv + ha + hs + hp) * 0.25 - inzakken, minf(1.0, dt * 1.5));
	double roll_t = clampf(std::atan2(hs - hp, BEAM * 0.8) * 0.4 + side_f * rol_kracht - u * r * rol_bocht, -0.08, 0.08);
	double pitch_t = clampf(std::atan2(hv - ha, LWL * 0.7) * 0.3 - fx / 9.0e6 + 0.004 * u, -0.03, 0.03);
	_roll_v += ((roll_t - roll) * rol_veer - _roll_v * rol_demp) * dt;
	roll += _roll_v * dt;
	_pitch_v += ((pitch_t - pitch) * 2.0 - _pitch_v * 1.6) * dt;
	pitch += _pitch_v * dt;
}

// Capsule van de romp (voor botsen van andere boten met de Avontuur).
Variant WachtschipPhysics::capsule() {
	Vector2 f = Vector2(std::cos(yaw), -std::sin(yaw));
	Vector2 c = Vector2(pos.x, pos.z);
	double half = LEN * 0.5 - BEAM * 0.5;
	return Variant::boek({{"a", c - f * half}, {"b", c + f * half}, {"r", BEAM * 0.5}});
}

}  // namespace zeil
