// Gemaakt uit scripts/physics/baldur_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "baldur_physics.h"

namespace zeil {

const Vector3 BaldurPhysics::NEER = Vector3(-0.125, -0.77, 0.0);

const Vector3 BaldurPhysics::_KLEM = Vector3(0.0, -286.0, 693.0);

const Vector3 BaldurPhysics::_VIN_PLAAT = Vector3(262.0, 100.0, 188.0);

const Variant BaldurPhysics::FN = Variant::lijst({0.0, 0.2, 0.3, 0.4, 0.5, 0.65, 0.8, 1.0, 1.3, 2.5});

const Variant BaldurPhysics::RW = Variant::lijst({0.0, 0.002, 0.010, 0.032, 0.062, 0.066, 0.054, 0.030, 0.010, 0.003});

// Alles waarin de open motorboten verschillen, uit motorboten.json. Daarna reset_state.
void BaldurPhysics::zet(Variant maten) {
	massa_kg = getal(maten["massa_kg"]);
	lang = getal(maten["lang"]);
	breed = getal(maten["breed"]);
	statisch = getal(maten["statisch"]);
	vermogen = getal(maten["vermogen"]);
	schroef_eta = getal(maten["schroef_eta"]);
	kantel_vrij = getal(maten["kantel_vrij"]);
	staart = getal(maten["staart"]);
	lucht = getal(maten["lucht"]);
	c_zuig = getal(maten["c_zuig"]);
	c_wrijf = getal(maten["c_wrijf"]);
	c_schuin = getal(maten["c_schuin"]);
	c_grip = getal(maten["c_grip"]);
	c_zij = getal(maten["c_zij"]);
	poot = getal(maten["poot"]);
	rem_los = getal(maten["rem_los"]);
	uitloop = getal(maten["uitloop"]);
	lang_demp = getal(maten["lang_demp"]);
	klap = getal(maten["klap"]);
	golf_lang = getal(maten["golf_lang"]);
	golf_deel = getal(maten["golf_deel"]);
	stil = getal(maten["stil"]);
	vinnen = ja(maten["vinnen"]);
	_x0 = getal(maten["x0"]);
	kantel = kantel_vrij;
	schroef_plek = _drie(maten["schroef"]);
	inertia_body = _drie(maten["traagheid"]);
	_pts.clear();
	_nrm.clear();
	_area.clear();
	_paneel_v.clear();
	_vin.clear();
	_sectie.clear();
	for (Variant p : maten["vin"]) {
		_vin.append(_drie(p));
	}
	for (Variant p : maten["panelen"]) {
		Vector3 plek = _drie(p);
		Vector3 v = Vector3(getal(p[3]), getal(p[4]), getal(p[5]));
		_pts.append(plek);
		_paneel_v.append(v);
		_nrm.append(v.normalized());
		_area.append(v.length());
		_sectie.append(clampi(geheel((plek.x - _x0) / lang * SECTIES), 0, SECTIES - 1));
	}
}

Vector3 BaldurPhysics::_drie(Variant p) {
	return Vector3(getal(p[0]), getal(p[1]), getal(p[2]));
}

void BaldurPhysics::reset_state(double x, double z, double compass_heading, double y) {
	RibPhysics::reset_state(x, z, compass_heading, y);
	basis = basis * Basis(Vector3::BACK, stil);  // zo ligt hij stil: kont iets dieper
	_rust = 0.0;
	u = 0.0;
	lever = 0.0;
	rudder_cmd = 0.0;
	rudder = 0.0;
	rpm = 0.0;
	trek = Variant::lijst({});
	sleept = false;
	kantel = kantel_vrij;
}

bool BaldurPhysics::start_engine() {
	running = running || absf(lever) < NEUTRAL;
	return running;
}

void BaldurPhysics::stop_engine() {
	running = false;
}

Vector3 BaldurPhysics::starboard() {
	return basis.kolom(2);
}

double BaldurPhysics::yaw_hoek() {
	return std::atan2(-basis.kolom(0).z, basis.kolom(0).x);
}

double BaldurPhysics::massa() {
	return massa_kg;
}

Vector3 BaldurPhysics::schroef() {
	return schroef_plek;
}

double BaldurPhysics::stuw_vol() {
	return statisch;
}

double BaldurPhysics::lengte() {
	return lang;
}

double BaldurPhysics::uitslag() {
	return rudder;
}

Variant BaldurPhysics::capsule() {
	Vector2 f = Vector2(basis.kolom(0).x, basis.kolom(0).z).normalized();
	Vector2 c = Vector2(pos.x, pos.z);
	return Variant::boek({{"a", c + f * (_x0 + breed * 0.5)}, {"b", c + f * (_x0 + lang - 0.45)}, {"r", breed * 0.5}, {"v", Vector2(vel.x, vel.z)}});
}

// Gas dat de motor krijgt, na het neutrale stukje van de handel.
double BaldurPhysics::gas() {
	return absf(lever) < NEUTRAL || !running ? 0.0 : signf(lever) * (absf(lever) - NEUTRAL) / (1.0 - NEUTRAL);
}

void BaldurPhysics::step(EnvState& env, LakeData* lake, double dt) {
	throttle = move_toward(throttle, gas(), dt * 1.8);
	rudder = move_toward(rudder, rudder_cmd * ROER_MAX, dt * 1.1);
	kantel = move_toward(kantel, sleept ? KANTEL_SLEEP : kantel_vrij, dt * 0.2);
	RibPhysics::step(env, lake, dt);
	u = vel.dot(basis.kolom(0));
	double doel = !running ? 0.0 : 850.0 + 4850.0 * absf(throttle) * (0.72 + 0.28 * clampf(absf(u) / rem_v, 0.0, 1.0));
	rpm = lerpf(rpm, doel, 1.0 - std::exp(-dt * 6.0));
}

void BaldurPhysics::_substep(EnvState& env, LakeData* lake, double dt) {
	Vector3 force = Vector3(0.0, -massa_kg * G, 0.0);
	Vector3 torque = Vector3::ZERO;
	double t = env.sim_time;
	double rust = 0.0;  // m3, wat hij aan water wegdrukt
	// het water onder de boot: hoogte op 7 x 2 plekken, daartussen is het vlak genoeg
	PackedFloat32Array hoog;
	hoog.resize(SECTIES * 2);
	for (int64_t j = 0; j < SECTIES * 2; j++) {
		Vector3 q = Vector3(_x0 + (std::floor(j / 2.0) + 0.5) / SECTIES * lang, 0.0, j % 2 == 1 ? water_z : -water_z);
		Vector3 w = pos + basis * q;
		hoog[j] = env.water_height(w.x, w.z, t);
	}
	double nat = 0.0;
	water_weerstand = 0.0;
	double alles = 0.0;
	double vlak = Vector2(vel.x, vel.z).length();
	double hard = smoothstep(ROMP_VAN, ROMP_TOT, vlak);  // 0 onder de rompsnelheid, 1 erboven
	double kalm = (1.0 - lang_demp) * (1.0 - hard) * vel.dot(basis.kolom(0));
	double kalm_dwars = dwars_vrij * (1.0 - hard) * vel.dot(basis.kolom(2));
	double schuin = vel.dot(basis.kolom(2)) / maxf(vel.length(), 2.0);  // > 0: hij glijdt naar stuurboord weg
	for (int64_t i = 0; i < _pts.size(); i++) {
		double a = _area[i];
		alles += a;
		Vector3 rw = basis * _pts[i];
		double d = hoog[_sectie[i] * 2 + (_pts[i].z > 0.0 ? 1 : 0)] - pos.y - rw.y;
		if (d <= -0.05) {
			continue;
		}
		double deel = clampf((d + 0.05) / 0.1, 0.0, 1.0);  // een paneel gaat niet in één keer onder
		d = maxf(d, 0.0);
		nat += a * deel;
		Vector3 n = basis * _nrm[i];
		Vector3 vp = vel + omega.cross(rw);
		double vn = vp.dot(n);
		Vector3 vt = vp - n * vn;
		double vl = vt.length();
		Vector3 f = Vector3(0.0, -n.y * RHO * G * minf(d, 0.6) * a, 0.0);  // opgeteld precies het gewicht van het weggedrukte water
		double stuw = 0.0;
		if (_nrm[i].y > -0.7) {  // zijkant: het water glijdt er in de lengte langs, alleen dwars bewegen geeft druk
			double vd = (vp - basis.kolom(0) * vp.dot(basis.kolom(0))).dot(n);
			if (vd > 0.0) {
				stuw = -0.5 * RHO * a * C_DRUK * vd * (vd + c_zij * vl);
			}
		} else if (vn > 0.0) {
			stuw = -0.5 * RHO * a * C_DRUK * vn * (vn + C_PLANEER * vl) * clampf(1.0 + c_schuin * schuin * _pts[i].z, 0.2, 2.0);
		} else {
			stuw = minf(0.5 * RHO * a * c_zuig * -vn * vl, ZUIG_MAX * RHO * G * a * d + 60.0 * a);
		}
		f += n * (stuw - C_DEMP * a * (vn - kalm * basis.kolom(0).dot(n) - kalm_dwars * basis.kolom(2).dot(n))) * deel;
		if (_nrm[i].y <= -0.7) {  // kiel, kimmen en vinnen snijden in het water: grip in de bocht
			double dw = vp.dot(basis.kolom(2));
			f -= basis.kolom(2) * (0.5 * RHO * a * c_grip * dw * (absf(dw) + 0.35 * vl) * deel);
		}
		water_weerstand -= f.x * basis.kolom(0).x + f.z * basis.kolom(0).z;
		f -= vt * (0.5 * RHO * a * c_wrijf * vl * deel);
		rust += maxf(f.y, 0.0) / (RHO * G);
		force += f;
		torque += rw.cross(f);
	}
	wet_frac = nat / alles;
	_rust = nat > 0.0 ? lerpf(_rust, rust, 1.0 - std::exp(-dt / 0.3)) : 0.0;
	// golfweerstand: hoe verder hij uit het water is, hoe minder
	if (nat > 0.0 && vlak > 0.05) {
		double r = massa_kg * G * ThorPhysics::_tabel(FN, RW, vlak / std::sqrt(G * golf_lang)) * golf_deel * clampf(_rust * RHO / massa_kg, 0.0, 1.5);
		force -= Vector3(vel.x, 0.0, vel.z) / vlak * r;
		water_weerstand += r;
	}

	// de vinnen
	vin_kracht = 0.0;
	if (vinnen) {
		Vector3 neer = std::cos(VIN_HOEK) * basis.kolom(1) - std::sin(VIN_HOEK) * basis.kolom(0);
		for (const Vector3& p : _vin) {
			Vector3 r = basis * p;
			Vector3 w = pos + r;
			double diep = env.water_height(w.x, w.z, t) - w.y;
			if (diep < 0.0) {
				continue;
			}
			Vector3 v = vel + omega.cross(r);
			double vx = v.dot(basis.kolom(0));
			double vy = v.dot(neer);
			double alfa = clampf(-vy / maxf(absf(vx), 0.5) * (1.0 - NEERSTROOM), -0.30, 0.30);
			double q = 0.5 * RHO * vx * vx * VIN_OPP;
			double half = clampf(diep / 0.03, 0.0, 1.0) * (0.5 + 0.5 * clampf(diep / 0.25, 0.0, 1.0));  // vlak onder het oppervlak draagt een plaat half
			double lift = q * VIN_LIFT * alfa * half - 0.5 * RHO * VIN_OPP * 1.2 * vy * absf(vy) * half;
			Vector3 f = neer * lift - basis.kolom(0) * signf(vx) * q * 0.007 * half;
			vin_kracht += lift;
			force += f;
			torque += r.cross(f);
		}
	}

	// motor
	Vector3 pr = basis * schroef_plek;
	Vector3 pw = pos + pr;
	double onder = env.water_height(pw.x, pw.z, t) - pw.y;
	thrust = 0.0;
	if (onder > 0.0) {
		double ux = vel.dot(basis.kolom(0));
		double happen = clampf(onder / 0.12, 0.0, 1.0);  // te dicht bij het oppervlak hapt de schroef lucht
		thrust = throttle * minf(statisch, vermogen * schroef_eta / maxf(vlak, 0.5)) * happen;
		if (throttle < 0.0) {
			thrust = throttle * statisch * ACHTERUIT * happen;
		}
		Vector3 ri = Vector3(std::cos(rudder) * std::cos(kantel), std::sin(kantel), -std::sin(rudder) * std::cos(kantel));
		Vector3 f = basis * ri * thrust;
		// de poot is ook een roer: hij draait mee met het stuur
		Vector3 v = vel + omega.cross(pr);
		Vector3 zij = basis * Vector3(std::sin(rudder), 0.0, std::cos(rudder));
		double lang_ = absf(v.dot(basis.kolom(0)));
		double dwars = clampf(v.dot(zij), -0.3 * lang_ - 0.5, 0.3 * lang_ + 0.5);
		f -= zij * (0.5 * RHO * poot * (3.2 * lang_ * dwars + 1.2 * dwars * absf(dwars)));
		// van het gas af; met een lijn eraan loopt hij langer uit, anders vaart de sleep hem achterop
		double los = trek.is_empty() && !sleept ? maxf(0.0, 1.0 - absf(throttle) / 0.1) : 0.0;
		los *= hard;
		f -= basis.kolom(0) * (0.5 * RHO * (staart + REM * maxf(0.0, 1.0 - absf(throttle) / 0.35) + rem_los * los) * ux * absf(ux));
		force -= basis.kolom(0) * (uitloop * los * clampf(wet_frac / 0.4, 0.0, 1.0) * ux);
		force += f;
		torque += pr.cross(f);
	}

	force -= vel * (0.6 * lucht * vel.length());
	double scheef = 0.0;  // N·m waarmee de lijn hem opzij trekt
	for (Variant l : trek) {
		Vector3 m = (basis * (Vector3(l[0]))).cross(Vector3(l[1]));
		force += Vector3(l[1]);
		torque += m;
		scheef += m.dot(basis.kolom(0));
	}
	torque += _hang(dt, STUURMAN, HANG, sleept ? clampf(-scheef / 300.0, -1.0, 1.0) * HANG_SLEEP : 0.0);
	torque -= basis.kolom(0) * omega.dot(basis.kolom(0)) * STIL_ROL * wet_frac * 3.0;
	double weg = klap * wet_frac * smoothstep(KLAP_VAN, KLAP_TOT, -vel.dot(basis.kolom(0)));
	if (weg > 0.0) {
		Vector3 hek = basis.kolom(0) * KLAP_X;
		double glijdt = (vel + omega.cross(hek)).dot(basis.kolom(2));
		Vector3 houdt = basis.kolom(2) * (-0.5 * RHO * weg * glijdt * (2.5 * absf(vel.dot(basis.kolom(0))) + 1.2 * absf(glijdt)));
		force += houdt;
		torque += hek.cross(houdt);
		torque -= basis.kolom(1) * (KLAP_MUNK * weg * absf(vel.dot(basis.kolom(0))) * vel.dot(basis.kolom(2)));
	}
	torque -= omega * (60.0 + 260.0 * wet_frac);

	Variant stoot = _rand(lake);
	force += Vector3(stoot[0]);
	torque += Vector3(stoot[1]);

	vel += force / massa_kg * dt;
	omega += _inv_inertia_world() * torque * dt;
	pos += vel * dt;
	if (omega.length_squared() > 1e-10) {
		basis = Basis(omega.normalized(), omega.length() * dt) * basis;
	}
	basis = basis.orthonormalized();
	airborne = nat <= 0.0;
	air_time = airborne ? air_time + dt : 0.0;
	planing = vlak > 6.0 && wet_frac < 0.36;
	if (std::isnan(pos.x) || std::isnan(vel.x)) {
		vel = Vector3::ZERO;
		omega = Vector3::ZERO;
		pos.y = 0.0;
		basis = Basis::IDENTITY;
	}
}

// Kracht en moment van de wal en van alles waar je tegenaan kunt varen.
Variant BaldurPhysics::_rand(LakeData* lake) {
	Vector3 force = Vector3::ZERO;
	Vector3 torque = Vector3::ZERO;
	on_land = false;
	if (lake != nullptr && !((static_cast<bool>(water_override) && water_override(pos.x, pos.z)))) {
		double s = lake->land_sdf(pos.x, pos.z);
		if (s > -1.6) {
			on_land = true;
			Vector2 g = lake->land_grad(pos.x, pos.z);
			double duw = 12000.0 * (s + 1.6);
			force += Vector3(-g.x * duw, 0.0, -g.y * duw) - Vector3(vel.x, 0.0, vel.z) * 900.0;
		}
	}
	bool raakt = false;
	Variant c = capsule();
	for (Variant ob : obstacles) {
		Variant cp = BoatPhysics::closest_points_segments(c["a"], c["b"], ob["a"], ob["b"]);
		Vector2 dv = (Vector2(cp[0])) - (Vector2(cp[1]));
		double ver = dv.length();
		double reik = getal(ob["r"]) + breed * 0.5;
		if (ver >= reik || ver < 1e-5) {
			continue;
		}
		Vector2 n = dv / ver;
		Vector3 arm = Vector3((Vector2(cp[0])).x - pos.x, 0.0, (Vector2(cp[0])).y - pos.z);
		Vector2 ov = ob.get("v", Vector2::ZERO);
		Vector3 v = vel + omega.cross(arm) - Vector3(ov.x, 0.0, ov.y);
		double vn = v.x * n.x + v.z * n.y;
		if (!raakt && !_was_touching) {
			last_impact = maxf(-vn, 0.0);
		}
		raakt = true;
		Vector3 f = Vector3(n.x, 0.0, n.y) * maxf(0.0, 30000.0 * (reik - ver) - 3500.0 * vn);
		force += f;
		torque += arm.cross(f);
	}
	if (raakt && !_was_touching) {
		impact_count += 1;
	}
	_was_touching = raakt;
	return Variant::lijst({force, torque});
}

}  // namespace zeil
