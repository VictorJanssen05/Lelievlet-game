// Gemaakt uit scripts/physics/thor_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "thor_physics.h"

namespace zeil {

const Variant ThorPhysics::FN_TAB = Variant::lijst({0.0, 0.15, 0.20, 0.25, 0.30, 0.35, 0.40, 0.425, 0.45, 0.475, 0.50, 0.55, 0.60});

const Variant ThorPhysics::RR_TAB = Variant::lijst({0.0, 0.0003, 0.0008, 0.0020, 0.0050, 0.0115, 0.0240, 0.0340, 0.0450, 0.0560, 0.0660, 0.0800, 0.0900});

const Variant ThorPhysics::RPM_TAB = Variant::lijst({500.0, 800.0, 1200.0, 1600.0, 2000.0, 2400.0, 2700.0, 2900.0});

const Variant ThorPhysics::NM_TAB = Variant::lijst({79.0, 106.0, 121.0, 127.0, 124.0, 118.0, 112.0, 0.0});

double ThorPhysics::_tabel(Variant xs, Variant ys, double x) {
	if (x <= getal(xs[0])) {
		return getal(ys[0]);
	}
	for (int64_t i = 0; i < xs.size() - 1; i++) {
		if (x <= getal(xs[i + 1])) {
			return lerpf(getal(ys[i]), getal(ys[i + 1]), (x - getal(xs[i])) / (getal(xs[i + 1]) - getal(xs[i])));
		}
	}
	return getal(ys[ys.size() - 1]);
}

// De spanten uit motorboten.json (thor).
void ThorPhysics::zet(Variant maten) {
	spanten = maten["spanten"];
	double dx = 0.25;
	double i_wl = 0.0;
	double kb = 0.0;
	double vol = 0.0;
	for (Variant s : spanten) {
		double d = _diep(s);
		_dwars_m += RHO * GD_PI * 0.5 * d * d * 0.85 * dx;
		_dwars_i += RHO * GD_PI * 0.5 * d * d * 0.85 * dx * getal(s[0]) * getal(s[0]);
		_ma.append(Variant::lijst({getal(s[0]), RHO * GD_PI * 0.5 * d * d * dx}));
		i_wl += std::pow(getal(s[2]), 3.0) / 12.0 * dx;
		vol += getal(s[1]) * dx;
		kb += getal(s[1]) * getal(s[4]) * dx;
	}
	_gm = kb / vol + i_wl / vol - KG;  // metacenterhoogte uit de spanten
	_ma_hiel = RHO * GD_PI * 0.5 * std::pow(_diepte_bij(X_HIEL), 2.0);
	_ma_boeg = RHO * GD_PI * 0.5 * std::pow(_diepte_bij(X_BOEG), 2.0);
	_maak_vakken(dx);
}

double ThorPhysics::_diepte_bij(double x) {
	double beste = 9.0;
	double uit = 0.0;
	for (Variant s : spanten) {
		if (absf(getal(s[0]) - x) < beste) {
			beste = absf(getal(s[0]) - x);
			uit = _diep(s);
		}
	}
	return uit;
}

// De spanten samengenomen tot VAKKEN stukken. Links en rechts op 0,29 x de breedte: dan klopt ook het traagheidsmoment.
void ThorPhysics::_maak_vakken(double dx) {
	int64_t n = spanten.size();
	for (int64_t i = 0; i < VAKKEN; i++) {
		double opp = 0.0;
		double mx = 0.0;
		double inh = 0.0;
		double z2 = 0.0;
		double kb = 0.0;
		for (int64_t j = n * i / VAKKEN; j < n * (i + 1) / VAKKEN; j++) {
			Variant s = spanten[j];
			double b = getal(s[2]);
			opp += b * dx;
			mx += b * dx * getal(s[0]);
			inh += getal(s[1]) * dx;
			z2 += b * dx * b * b / 12.0;
			kb += getal(s[1]) * dx * getal(s[4]);
		}
		_vak.append(Variant::lijst({mx / opp, opp, std::sqrt(z2 / opp), inh, -kb / maxf(inh, 1e-4)}));
		_awp += opp;
		_x_lcf += mx;
	}
	_x_lcf /= _awp;
	for (Variant k : _vak) {
		_k_stamp += RHO * G * getal(k[1]) * std::pow(getal(k[0]) - _x_lcf, 2.0);
	}
	_nat0.resize(VAKKEN * 2);
}

// Diepte die bij dwars schuiven meedoet: romp plus scheg, het smalle roerstuk telt half.
double ThorPhysics::_diep(Variant s) {
	return getal(s[3]) * (getal(s[2]) > 1.0 ? 1.0 : 0.5);
}

double ThorPhysics::gm() {
	return _gm;
}

void ThorPhysics::reset_state(double x, double z, double yaw_) {
	pos = Vector3(x, 0.0, z);
	yaw = yaw_;
	u = 0.0;
	v = 0.0;
	r = 0.0;
	rudder = 0.0;
	roll = 0.0;
	pitch = 0.0;
	heave = 0.0;
	_roll_v = 0.0;
	_pitch_v = 0.0;
	_heave_v = 0.0;
	_nat_t = -1.0;
	schroef_nat = 1.0;
	_golf_x = 0.0;
	_golf_y = 0.0;
	_golf_n = 0.0;
}

Vector3 ThorPhysics::forward() {
	return Vector3(std::cos(yaw), 0.0, -std::sin(yaw));
}

Vector3 ThorPhysics::starboard() {
	return Vector3(std::sin(yaw), 0.0, std::cos(yaw));
}

double ThorPhysics::compass_deg() {
	return fposmod(90.0 - rad_to_deg(yaw), 360.0);
}

Variant ThorPhysics::capsule() {
	Vector2 f = Vector2(std::cos(yaw), -std::sin(yaw));
	Vector2 c = Vector2(pos.x, pos.z) + f * X_MID;
	double half = LOA * 0.5 - BEAM * 0.5;
	Vector3 w = forward() * u + starboard() * v;
	return Variant::boek({{"a", c - f * half}, {"b", c + f * half}, {"r", BEAM * 0.5}, {"v", Vector2(w.x, w.z)}});
}

// Vollastkoppel van de motor (N·m).
double ThorPhysics::net_torque_nm(double n) {
	return _tabel(RPM_TAB, NM_TAB, n);
}

// Langsweerstand van de romp (N) bij vaart `vx`.
double ThorPhysics::resistance(double vx) {
	double a = absf(vx);
	if (a < 1e-4) {
		return 0.0;
	}
	double re = maxf(a * LWL / NU, 1e5);
	double cf = 0.075 / std::pow(std::log(re) / std::log(10.0) - 2.0, 2.0);
	double fn = a / std::sqrt(G * LWL);
	return 0.5 * RHO * WET_S * (cf * (1.0 + FORM_K) + ROUGH) * a * a + _tabel(FN_TAB, RR_TAB, fn) * MASS * G;
}

double ThorPhysics::rpm_setpoint() {
	double a = absf(lever);
	if (a <= NEUTRAL + 0.05) {
		return RPM_IDLE;
	}
	return lerpf(RPM_IDLE, RPM_MAX, (a - NEUTRAL - 0.05) / (1.0 - NEUTRAL - 0.05));
}

bool ThorPhysics::start_engine() {
	if (running) {
		return true;
	}
	if (absf(lever) > NEUTRAL) {
		return false;
	}
	running = true;
	rpm = maxf(rpm, 500.0);
	return true;
}

void ThorPhysics::stop_engine() {
	running = false;
}

void ThorPhysics::_motor_en_schroef(double dt) {
	gear = absf(lever) < NEUTRAL ? 0 : (lever > 0.0 ? 1 : -1);
	prop_n = rpm / 60.0 / GEAR * getal(gear);
	double va = u * (1.0 - WAKE);
	thrust = 0.0;
	prop_q = 0.0;
	if (gear != 0 && absf(prop_n) > 0.05) {
		double nn = absf(prop_n);
		double j = va / (nn * PROP_D) * signf(prop_n);
		double kt = KT0 * (1.0 - j / J_T);
		double kq = KQ0 * (1.0 - j / J_Q);
		if (j < 0.0) {  // de boot vaart nog de andere kant op: meer last
			kt = KT0 * (1.0 - 0.4 * j);
			kq = KQ0 * (1.0 - 0.4 * j);
		}
		thrust = kt * RHO * nn * nn * std::pow(PROP_D, 4.0) * signf(prop_n);
		prop_q = kq * RHO * nn * nn * std::pow(PROP_D, 5.0);
		if (gear < 0) {
			thrust *= ASTERN_EFF;
		}
		// komt de schroef in een golfdal boven water, dan pakt hij lucht: minder stuw en minder last
		thrust *= schroef_nat;
		prop_q *= schroef_nat;
	} else if (gear == 0 || rpm < 30.0) {
		thrust = -0.5 * RHO * PROP_STIL_A * va * absf(va);  // stilstaande schroef: een rem
	}
	fuel = running ? clampf((rpm_setpoint() - rpm) * 0.015 + 0.18, 0.0, 1.0) : 0.0;
	double fr = rpm > 1.0 ? (FRICTION_NM * (0.4 + 0.6 * rpm / 1000.0) + (running ? 0.0 : 25.0)) : 0.0;
	double omega = rpm / 60.0 * GD_TAU + (fuel * net_torque_nm(rpm) - prop_q / GEAR / GEAR_EFF - fr) / ENGINE_J * dt;
	rpm = maxf(omega * 60.0 / GD_TAU, 0.0);
	if (running && rpm < RPM_STALL) {
		running = false;
	}
}

// Normaalkracht op het roer (N, + = kracht naar bakboord bij roer naar stuurboord): een deel van het blad staat in
// de schroefstraal, de rest in het volgwater van de romp.
double ThorPhysics::_roer() {
	double va = u * (1.0 - WAKE);
	double vr = RECHT * (v + r * RUDDER_X);  // de romp en de scheg richten de stroom
	double uit = 0.0;
	for (double deel : PackedFloat64Array{RUDDER_IN_PROP, 1.0 - RUDDER_IN_PROP}) {
		double ur = va;
		if (deel == RUDDER_IN_PROP && thrust > 0.0) {
			// impulstheorie: ver achter de schroef is de straal sqrt(va² + 8T/(ρπD²)); vlak erachter, bij het roer, is
			// er 60% van die versnelling (MMG, κ = 0,6)
			double ver = std::sqrt(maxf(va * absf(va) + 8.0 * thrust / (RHO * GD_PI * PROP_D * PROP_D), 0.0));
			ur = va + SLIP_KAPPA * (ver - va);
		}
		double alfa = rudder + std::atan2(vr, absf(ur) + 1e-3) * signf(ur != 0.0 ? ur : 1.0);
		double cn = clampf(RUDDER_SLOPE * std::sin(alfa), -RUDDER_CN_MAX, RUDDER_CN_MAX);
		// achteruit staat het blad met de scherpe achterkant in de stroom en is de scheg ervoor: slapper
		uit += 0.5 * RHO * RUDDER_A * deel * (ur * ur + vr * vr) * cn * (ur >= 0.0 ? 1.0 : -0.6);
	}
	return uit;
}

void ThorPhysics::step(EnvState& env, LakeData* lake, double dt) {
	pos.y = 0.0;
	_stap(env, lake, dt);
}

void ThorPhysics::_stap(EnvState& env, LakeData* lake, double dt) {
	rudder = move_toward(rudder, rudder_cmd * RUDDER_MAX, RUDDER_RATE * dt);
	_motor_en_schroef(dt);

	// Romp
	r_hull = resistance(u) * signf(u);
	// Slanke romp: het meebewegende water laat los waar de romp ophoudt (de scheg, achteruit de boeg). De rest is het
	// Munk-moment, dat hem juist dwars wil zetten.
	double x_los = u >= 0.0 ? X_HIEL : X_BOEG;
	double y_hull = -absf(u) * (u >= 0.0 ? _ma_hiel : _ma_boeg) * (v + r * x_los);
	double n_hull = y_hull * x_los;
	for (Variant m : _ma) {
		n_hull -= u * getal(m[1]) * (v + r * getal(m[0]));
	}
	for (Variant s : spanten) {
		double x = getal(s[0]);
		double vl = v + r * x;
		double f = -0.5 * RHO * _diep(s) * 0.25 * CD_CROSS * vl * absf(vl);
		y_hull += f;
		n_hull += f * x;
	}

	if (eigen_zij) {
		y_hull = zij_water.y;
		n_hull = zij_water.z;
	}

	f_rudder = _roer();
	double x_rud = -absf(f_rudder * std::sin(rudder)) * 0.7 * (u >= 0.0 ? 1.0 : -1.0);
	double y_rud = -1.15 * f_rudder * std::cos(rudder);
	double n_rud = y_rud * RUDDER_X;

	// Schroefeffect: linksdraaiend loopt het achterschip achteruit naar stuurboord
	y_walk = 0.0;
	if (gear < 0) {
		y_walk = -PROP_HAND * PROPWALK_ASTERN * absf(thrust);
	} else if (gear > 0) {
		y_walk = PROP_HAND * PROPWALK_AHEAD * absf(thrust) * clampf(1.0 - absf(u) / 2.0, 0.0, 1.0);
	}

	// Wind
	Vector3 f3 = forward();
	Vector3 s3 = starboard();
	Vector2 w2 = Vector2::ZERO;
	if (true) {
		w2 = env.wind_vec_at(pos.x, pos.z, env.sim_time) * env.wind_speed * env.gust_at(pos.x, pos.z, env.sim_time);
	}
	double vwx = w2.x * f3.x + w2.y * f3.z - u;
	double vwy = w2.x * s3.x + w2.y * s3.z - v;
	double vw = std::sqrt(vwx * vwx + vwy * vwy);
	double y_w = 0.5 * RHO_A * WIND_A_LAT * 0.9 * vw * vwy;
	// wind van voren grijpt voorlijk aan, van achteren achterlijk (Blendermann)
	double x_w = WIND_X_CE - 0.18 * (absf(std::atan2(vwy, -vwx)) - GD_PI * 0.5) * LOA;

	double n_w = y_w * x_w;
	double x_wind = 0.5 * RHO_A * WIND_A_FRONT * 0.8 * vw * vwx;
	if (eigen_zij) {
		y_w = zij_wind.y;
		n_w = zij_wind.z;
		x_wind = zij_wind.x + zij_water.x;
	}

	Variant bots = SchipBotsing::krachten(pos, f3, s3, Vector3(u, v, r), _omtrek, obstacles, lake, 8.0e4, 9.0e3);
	if (ja(bots["raak"]) && !_touch) {
		impact_count += 1;
		last_impact = getal(bots["klap"]);
	}
	_touch = ja(bots["raak"]);

	// Sleeplijn en anker. De beting staat achter het zwaartepunt en hoog: een lijn die dwars trekt, helt de boot, en
	// hij laat het achterschip vrij zwaaien (daarom staat een sleephaak niet helemaal achterop).
	double x_t = 0.0;
	double y_t = 0.0;
	double n_t = 0.0;
	_m_rol_lijn = 0.0;
	_m_stamp_lijn = 0.0;
	for (Variant l : trek) {
		Vector3 p = l[0];
		Vector3 k = l[1];
		double kx = k.dot(f3);
		double ky = k.dot(s3);
		x_t += kx;
		y_t += ky;
		n_t += p.x * ky - p.z * kx;
		_m_rol_lijn -= ky * (p.y - KG);
		_m_stamp_lijn += -kx * (p.y - KG) + k.y * p.x;
	}

	double fx = x_t + (1.0 - THRUST_DED) * thrust - r_hull + x_rud + x_wind + getal(bots["x"]) + _golf_x;
	double fy = y_t + y_hull + y_rud + y_walk + y_w + getal(bots["y"]) + _golf_y;
	double nz = n_t + n_hull + n_rud + y_walk * PROP_X + n_w + getal(bots["n"]) + _golf_n;
	double mx = MASS * 1.06;
	double my = MASS + _dwars_m;
	double iz = MASS * std::pow(0.25 * LOA, 2.0) + _dwars_i;
	double du = (fx + (MASS + X_VR * _dwars_m) * v * r) / mx;
	double dv = (fy - mx * u * r) / my;
	u += du * dt;
	v += dv * dt;
	r += nz / iz * dt;
	if (std::isnan(u) || std::isnan(v) || std::isnan(r)) {
		u = 0.0;
		v = 0.0;
		r = 0.0;
	}
	Vector3 vel = f3 * u + s3 * v;
	pos += vel * dt;
	yaw -= r * dt;
	speed = vel.length();
	_deinen(env, dt, y_hull, y_rud + y_walk, y_w);
}

// Rollen, stampen en deinen. Per vak links en rechts: hoeveel hoger het water daar staat dan de romp gewend is, maal
// het waterlijnvlak = opwaartse kracht. Traagheid is de massa van het schip plus het water dat meebeweegt.
void ThorPhysics::_deinen(EnvState& env, double dt, double y_hull, double y_achter, double y_wind) {
	Vector3 f3 = forward();
	Vector3 s3 = starboard();
	double sp = std::sin(pitch);
	double sr = std::sin(roll);
	double t = env.sim_time;
	bool volgend = _nat_t >= 0.0 && absf(t - _nat_t - dt) < 0.002;  // vorige stap bekend? (na een sprong niet)
	_nat_t = t;
	double fz = 0.0;
	double m_st = 0.0;
	double m_ro = 0.0;
	double m_h = MASS * 1.8;
	double i_y = MASS * std::pow(0.25 * LOA, 2.0) * 1.8;
	double c_h = 2.0 * ZETA * std::sqrt(RHO * G * _awp * m_h) / _awp;  // demping per m² waterlijn
	PackedFloat64Array eta;
	Vector3 pr = pos + f3 * PROP_X;
	double eta_schroef = 0.0;
	for (int64_t i = 0; i < VAKKEN; i++) {
		Variant k = _vak[i];
		double x = getal(k[0]);
		double z = getal(k[2]);
		double d = getal(k[4]);
		double som = 0.0;
		for (int64_t kant = 0; kant < 2; kant++) {
			double zz = kant == 1 ? z : -z;
			double h = 0.0;
			if (true) {
				Vector3 p = pos + f3 * x + s3 * zz;
				h = env.golfdruk(p.x, p.z, d, t);
			}
			double nat = h - (heave + x * sp + zz * sr);
			double dn = volgend ? clampf((nat - _nat0[i * 2 + kant]) / dt, -1.5, 1.5) : 0.0;
			_nat0[i * 2 + kant] = nat;
			double f = getal(k[1]) * 0.5 * (RHO * G * nat + c_h * dn);
			fz += f;
			m_st += f * x;
			m_ro += f * zz;
			som += h * 0.5;
			if (kant == 1 && true) {
				eta.append(som);
				// dwarse golfhelling duwt de romp opzij
				double hl = som * 2.0 - h;
				_golf_y = (i == 0 ? 0.0 : _golf_y) - RHO * G * getal(k[3]) * (h - hl) / (2.0 * z);
				_golf_n = (i == 0 ? 0.0 : _golf_n) - RHO * G * getal(k[3]) * (h - hl) / (2.0 * z) * x;
			}
		}
	}
	_golf_x = 0.0;
	for (int64_t i = 0; i < eta.size(); i++) {
		int64_t a = maxi(i - 1, 0);
		int64_t b = mini(i + 1, VAKKEN - 1);
		_golf_x -= RHO * G * getal(_vak[i][3]) * (eta[b] - eta[a]) / (getal(_vak[b][0]) - getal(_vak[a][0]));
	}
	if (true) {
		eta_schroef = env.water_height(pr.x, pr.z, t);
	}
	// deel van de schroefcirkel onder water
	double diep = clampf((eta_schroef - (heave + PROP_X * sp + PROP_Y * std::cos(roll))) / PROP_R, -1.0, 1.0);
	schroef_nat = 1.0 - (std::acos(diep) - diep * std::sqrt(1.0 - diep * diep)) / GD_PI;

	// Inzakken (Tuck): 1,46·inhoud/L²·F²/sqrt(1-F²), F = vaart / golfsnelheid in dit ondiepe water
	double fd = minf(absf(u) / std::sqrt(G * DIEPTE), 0.85);
	fz -= RHO * G * _awp * 1.46 * MASS / RHO / (LWL * LWL) * fd * fd / std::sqrt(1.0 - fd * fd);
	for (Variant l : trek) {
		fz += (Vector3(l[1])).y;
	}
	_heave_v += fz / m_h * dt;
	heave += _heave_v * dt;

	// rollen: zijkrachten onder het zwaartepunt laten de boot in de bocht naar buiten hellen; het schroefkoppel helt mee
	double i_x = MASS * std::pow(0.40 * BWL, 2.0) * 1.2;
	double k_rol = MASS * G * (_gm + KG);  // wat de vakken hierboven al geven, plus het drukpunt
	double i_vlak = 0.0;
	for (Variant k : _vak) {
		i_vlak += RHO * G * getal(k[1]) * getal(k[2]) * getal(k[2]);
	}
	double m_rol = m_ro - (MASS * G * _gm - i_vlak) * sr + y_hull * (KG + 0.28) + y_achter * (KG - RUDDER_Y) - y_wind * (WIND_Y_CE - KG) + PROP_HAND * prop_q * getal(gear) + _m_rol_lijn;
	_roll_v += (m_rol - 2.0 * 0.07 * std::sqrt(k_rol * i_x) * _roll_v) / i_x * dt;
	roll = clampf(roll + _roll_v * dt, -0.6, 0.6);

	// stampen: boven Fn 0,35 klimt de boeg op de boeggolf en zakt het hek in het dal. Gas geven of afstoppen duwt onder
	// het zwaartepunt en trekt de boeg omhoog of omlaag.
	double fn = absf(u) / std::sqrt(G * LWL);
	double trim_vaart = deg_to_rad(_tabel(Variant::lijst({0.0, 0.25, 0.35, 0.45, 0.55}), Variant::lijst({0.0, 0.1, 0.6, 2.4, 3.6}), fn)) * (u > 0.0 ? 1.0 : 0.3);
	double m_gas = ((1.0 - THRUST_DED) * thrust - r_hull) * (KG - PROP_Y);
	_pitch_v += (m_st + _k_stamp * trim_vaart + m_gas + _m_stamp_lijn) / i_y * dt;
	pitch += _pitch_v * dt;
	if (std::isnan(pitch) || std::isnan(roll) || std::isnan(heave)) {
		pitch = 0.0;
		roll = 0.0;
		heave = 0.0;
		_pitch_v = 0.0;
		_roll_v = 0.0;
		_heave_v = 0.0;
	}
}

}  // namespace zeil
