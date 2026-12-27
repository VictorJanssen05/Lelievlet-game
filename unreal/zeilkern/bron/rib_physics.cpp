// Gemaakt uit scripts/physics/rib_physics.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "rib_physics.h"

namespace zeil {

const Vector3 RibPhysics::SCHROEF = Vector3(-LENGTH * 0.5 - 0.15 + CG_AFT, -0.42, 0.0);

RibPhysics::RibPhysics() {
	_build_points();
}

void RibPhysics::_build_points() {
	_pts.clear();
	_nrm.clear();
	_area.clear();
	int64_t nx = SECTIES;
	int64_t nz = DWARS;
	double half_b = BEAM * 0.5 - 0.12;
	for (int64_t i = 0; i < nx; i++) {
		double fx = (getal(i) + 0.5) / getal(nx);  // 0 = spiegel, 1 = boeg
		double x = -LENGTH * 0.5 + fx * LENGTH + CG_AFT;
		double narrow = fx < 0.65 ? 1.0 : lerpf(1.0, 0.35, (fx - 0.65) / 0.35);
		double rocker = fx < 0.6 ? 0.0 : 0.22 * std::pow((fx - 0.6) / 0.4, 1.6);  // boeg loopt op
		for (int64_t k = 0; k < nz; k++) {
			double fz = (getal(k) + 0.5) / getal(nz) * 2.0 - 1.0;
			double z = fz * half_b * narrow;
			double y = -0.18 + absf(z) * std::tan(DEADRISE) + rocker;
			_pts.append(Vector3(x, y, z));
			Vector3 n = Vector3(0.0, std::cos(DEADRISE), -signf(z) * std::sin(DEADRISE));
			if (rocker > 0.0) {
				n = (n + Vector3(-0.6 * (fx - 0.6), 0.0, 0.0)).normalized();
			}
			_nrm.append(n.normalized());
			_area.append(LENGTH / getal(nx) * (2.0 * half_b * narrow) / getal(nz));
		}
	}
}

void RibPhysics::reset_state(double x, double z, double compass_heading, double y) {
	pos = Vector3(x, y, z);
	basis = Basis(Vector3::UP, GD_PI * 0.5 - compass_heading);
	vel = Vector3::ZERO;
	omega = Vector3::ZERO;
	throttle = 0.0;
	steer = 0.0;
	_prev_throttle = 0.0;
	vent = 0.0;
	_leg_slip = 0.0;
	air_time = 0.0;
	airborne = false;
	hang = 0.0;
	speed = 0.0;
	thrust = 0.0;
}

Vector3 RibPhysics::forward() {
	return basis.kolom(0);
}

// Maten die het water en de golven nodig hebben; de Baldur (BaldurPhysics) heeft andere.
double RibPhysics::massa() {
	return MASS;
}

Vector3 RibPhysics::schroef() {
	return SCHROEF;
}

double RibPhysics::stuw_vol() {
	return T_STATIC;
}

double RibPhysics::lengte() {
	return LENGTH;
}

double RibPhysics::get_compass_heading() {
	Vector3 f = basis.kolom(0);
	return std::atan2(f.x, -f.z);
}

void RibPhysics::step(EnvState& env, LakeData* lake, double dt) {
	double h = dt / getal(SUBSTEPS);
	for (int64_t _s = 0; _s < SUBSTEPS; _s++) {
		_substep(env, lake, h);
	}
	speed = Vector2(vel.x, vel.z).length();
	Vector3 f = basis.kolom(0);
	trim_angle = std::asin(clampf(f.y, -1.0, 1.0));
}

void RibPhysics::_substep(EnvState& env, LakeData* lake, double dt) {
	Vector3 force = Vector3(0.0, -MASS * G, 0.0);
	Vector3 torque = Vector3::ZERO;
	double t = env.sim_time;
	int64_t wet = 0;
	double schuin = turbo ? 0.0 : vel.dot(basis.kolom(2)) / maxf(vel.length(), 2.0);  // > 0: hij glijdt naar stuurboord weg
	for (int64_t i = 0; i < _pts.size(); i++) {
		Vector3 rw = basis * _pts[i];
		Vector3 pw = pos + rw;
		double wh = env.water_height(pw.x, pw.z, t);
		double d = wh - pw.y;
		if (d <= 0.0) {
			continue;
		}
		wet += 1;
		double a = _area[i];
		Vector3 n = basis * _nrm[i];
		Vector3 v_pt = vel + omega.cross(rw);
		Vector3 f = Vector3::ZERO;
		// hydrostatisch (alleen verticaal) + zachte demping
		f.y += RHO * G * a * minf(d, D_MAX);
		// hydrodynamische druk langs de normaal (water stroomt tegen de bodem aan)
		double vn = v_pt.dot(n);
		Vector3 vt = v_pt - n * vn;
		double vtl = vt.length();
		if (vn < 0.0) {
			f += n * (0.5 * RHO * a * CN * (-vn) * (-vn + DYN_LIFT * vtl) * clampf(1.0 + SCHUIN * schuin * _pts[i].z, 0.2, 2.0));
		}
		// wrijving langs de bodem + golfmaken bij lage snelheid
		f -= vt * (0.5 * RHO * a * CF * vtl + a * LOW_DRAG);
		// dwarsweerstand (boot-lokaal z)
		Vector3 side = basis.kolom(2);
		double vs = v_pt.dot(side);
		f -= side * (0.5 * RHO * a * CLAT * vs * absf(vs) * 0.25);
		// verticale demping (golfmaking/spray) zodat hij niet blijft stuiteren
		f.y -= (v_pt.y < 0.0 ? 260.0 : 30.0) * a * v_pt.y;  // water zuigt niet
		force += f;
		torque += rw.cross(f);
	}
	wet_frac = getal(wet) / getal(_pts.size());

	// Motor: schroef onder de spiegel
	Vector3 prop_local = SCHROEF;
	Vector3 prop_w = pos + basis * prop_local;
	thrust = 0.0;
	double prop_depth = env.water_height(prop_w.x, prop_w.z, t) - prop_w.y;
	// Doorslaan (ventilatie): schroef te dicht bij het oppervlak, of de poot glijdt dwars in een
	// krappe bocht op snelheid en zuigt lucht mee. Blijft hangen tot je gas terugneemt.
	double load_k = clampf((throttle - 0.4) / 0.4, 0.0, 1.0);
	double v_k = clampf((speed - 5.0) / 4.0, 0.0, 1.0);
	double trig = maxf(clampf((VENT_DEPTH - prop_depth) / 0.12, 0.0, 1.0), clampf((_leg_slip - 0.16) / 0.14, 0.0, 1.0) * v_k);
	if (basis.kolom(0).y < 0.1) {  // in een wheelie zit de schroef juist diep
		trig = maxf(trig, clampf((trim - 0.85) / 0.15, 0.0, 1.0) * clampf((speed - 12.0) / 2.0, 0.0, 1.0) * 0.5);
	}
	trig *= turbo ? 0.0 : load_k;
	if (trig > vent) {
		vent = move_toward(vent, trig, dt * 8.0);
	} else {
		vent = move_toward(vent, trig, dt * (throttle < 0.5 ? 2.0 : 0.35));
	}
	if (prop_depth > 0.03) {
		double u_fwd = vel.dot(basis.kolom(0));
		double p_eff = (turbo ? P_TURBO : P_MAX) * PROP_EFF;
		double tmag = 0.0;
		if (throttle >= 0.0) {
			tmag = throttle * minf(turbo ? T_TURBO : T_STATIC, p_eff / maxf(absf(u_fwd), 0.5));
		} else {
			tmag = throttle * T_STATIC * REVERSE_FRAC;
		}
		double steer_ang = uitslag();  // + = schroef duwt de spiegel naar bakboord = boeg naar stuurboord
		double trim_ang = lerpf(-0.05, 0.12, trim);
		Vector3 dir_local = Vector3(std::cos(steer_ang) * std::cos(trim_ang), std::sin(trim_ang), -std::sin(steer_ang) * std::cos(trim_ang));
		if (tmag > 0.0) {
			tmag *= 1.0 - VENT_LOSS * vent;
		}
		Vector3 tw = basis * dir_local * tmag;
		thrust = tmag;
		if (tmag > 0.0) {
			// schroefkoppel (rechtsdraaiend: boot rolt naar bakboord) en zijkracht van de schroef
			torque -= basis.kolom(0) * PROP_Q * throttle * (1.0 - 0.6 * vent);
			Vector3 fw = basis.kolom(2) * PROP_WALK * tmag;
			force += fw;
			torque += (basis * prop_local).cross(fw);
		}
		force += tw;
		torque += (basis * prop_local).cross(tw);
		// wheelie-moment: alleen vooruit, groeit sterk met de trim, plus een gasstoot
		if (tmag > 0.0) {
			double punch = clampf((throttle - _prev_throttle) / dt, 0.0, 3.0);
			// hoe steiler, hoe meer de stuwlijn door het draaipunt (de spiegel) gaat: het moment valt weg
			double p_now = std::asin(clampf(basis.kolom(0).y, -1.0, 1.0));
			double arm_k = clampf(std::cos(clampf(p_now, 0.0, GD_PI) * 2.0), 0.0, 1.0);
			double m_w = lerpf(tmag, throttle * T_STATIC, 0.6) * (WHEELIE_ARM * trim * trim + PUNCH_K * punch * trim) * arm_k;
			torque += basis.kolom(2) * m_w;
		}
	}
	_prev_throttle = throttle;
	if (turbo) {
		Vector3 om = basis.kolom(1).cross(Vector3::UP) * TURBO_VEER - (omega - Vector3::UP * omega.y) * TURBO_DEMP;
		om += basis.kolom(2) * TURBO_VEER * TURBO_BOEG * clampf(speed / 8.0, 0.0, 1.0);
		torque = Vector3::UP * torque.y + om;
	}
	// luchtlift onder de opstaande bodem (alleen met boeg omhoog en vaart vooruit)
	double pitch = std::asin(clampf(basis.kolom(0).y, -1.0, 1.0));
	double u_air = vel.dot(basis.kolom(0));
	if (pitch > 0.05 && u_air > 2.0 && !turbo) {
		double lift = 0.5 * 1.2 * u_air * u_air * BOW_AIR * std::sin(2.0 * pitch);
		Vector3 lp = basis * Vector3(0.35, 0.0, 0.0);
		Vector3 lf = Vector3::UP * lift;
		force += lf;
		torque += lp.cross(lf);
	}

	// Motorpoot/skeg als kielvlak: zijkracht achterin houdt hem op koers (vinlift ~ 4/rad)
	Vector3 leg_local = Vector3(-LENGTH * 0.5 - 0.15 + CG_AFT, -0.3, 0.0);
	Vector3 leg_r = basis * leg_local;
	Vector3 leg_w = pos + leg_r;
	if (leg_w.y < env.water_height(leg_w.x, leg_w.z, t)) {
		Vector3 vl = vel + omega.cross(leg_r);
		// de poot draait mee met het stuur: invalshoek = drift + stuuruitslag (overtrekt bij ~20°)
		double sa = uitslag();
		Vector3 leg_side = basis * Vector3(std::sin(sa), 0.0, std::cos(sa));
		double uf = absf(vl.dot(basis.kolom(0)));
		double vs_l = clampf(vl.dot(leg_side), -0.35 * uf - 0.5, 0.35 * uf + 0.5);
		_leg_slip = absf(vl.dot(leg_side)) / (uf + 1.0);
		// een poot vol lucht heeft weinig grip: de spiegel glijdt weg (spin-out)
		Vector3 fl = -leg_side * (0.5 * RHO * LEG_AREA * (4.0 * uf * vs_l + 1.2 * vs_l * absf(vs_l))) * (1.0 - 0.6 * vent);
		force += fl;
		torque += leg_r.cross(fl);
	}

	// Luchtweerstand
	double vmag = vel.length();
	force -= vel * (0.5 * 1.2 * AIR_CDA * vmag);

	// Wal (land_sdf) en vaste obstakels (kade, steigers, boten)
	on_land = false;
	if (lake != nullptr && !((static_cast<bool>(water_override) && water_override(pos.x, pos.z)))) {
		double s = lake->land_sdf(pos.x, pos.z);
		if (s > -1.2) {
			on_land = true;
			Vector2 g = lake->land_grad(pos.x, pos.z);
			double push = 4000.0 * (s + 1.2);
			force += Vector3(-g.x * push, 0.0, -g.y * push) - Vector3(vel.x, 0.0, vel.z) * 300.0;
		}
	}
	bool touching = false;
	Vector2 hull_a = Vector2(pos.x - basis.kolom(0).x * 0.75, pos.z - basis.kolom(0).z * 0.75);
	Vector2 hull_b = Vector2(pos.x + basis.kolom(0).x * 0.75, pos.z + basis.kolom(0).z * 0.75);
	for (Variant ob : obstacles) {
		Variant cp = BoatPhysics::closest_points_segments(hull_a, hull_b, ob["a"], ob["b"]);
		Vector2 dv = (Vector2(cp[0])) - (Vector2(cp[1]));
		double dist = dv.length();
		double reach = getal(ob["r"]) + BEAM * 0.5;
		if (dist >= reach || dist < 1e-5) {
			continue;
		}
		touching = true;
		Vector2 nn = dv / dist;
		Vector3 rel = Vector3((Vector2(cp[0])).x - pos.x, 0.0, (Vector2(cp[0])).y - pos.z);
		Vector2 ov = ob.get("v", Vector2::ZERO);  // snelheid van een varende boot
		Vector3 vp = vel + omega.cross(rel) - Vector3(ov.x, 0.0, ov.y);
		double vn2 = vp.x * nn.x + vp.z * nn.y;
		double fmag = maxf(0.0, 9000.0 * (reach - dist) - 900.0 * vn2);
		Vector3 fw = Vector3(nn.x, 0.0, nn.y) * fmag;
		force += fw;
		torque += rel.cross(fw);
	}
	if (touching && !_was_touching) {
		impact_count += 1;
	}
	_was_touching = touching;

	// Wheelie: de bestuurder vangt het stampen op met zijn lijf (extra stampdemping met de boeg los)
	double pitch_now = std::asin(clampf(basis.kolom(0).y, -1.0, 1.0));
	if (pitch_now > 0.12) {
		Vector3 wq = basis.kolom(2) * omega.dot(basis.kolom(2));
		torque -= wq * WHEELIE_DAMP * clampf((pitch_now - 0.12) / 0.2, 0.0, 1.0);
	}
	// Chine walk en stampen: een korte V-bodem die op topsnelheid met de motor uitgetrimd alleen nog op
	// zijn kiel loopt, heeft bijna geen rol- en stampstabiliteit: kleine schommelingen groeien aan
	// tot de tubes het water raken. Gas terug of intrimmen haalt het eruit.
	double hi = clampf((speed - 12.5) / 2.5, 0.0, 1.0) * clampf(1.6 - wet_frac * 2.0, 0.0, 1.0);
	chine_walk = turbo ? 0.0 : hi * clampf((trim - 0.55) / 0.3, 0.0, 1.0);
	porpoise = turbo ? 0.0 : clampf((speed - 11.0) / 3.0, 0.0, 1.0) * clampf((trim - 0.65) / 0.3, 0.0, 1.0);
	if (chine_walk > 0.0) {
		torque += basis.kolom(0) * (CW_K * omega.dot(basis.kolom(0)) + 10.0 * std::sin(t * 5.1)) * chine_walk;
	}
	if (porpoise > 0.0 && pitch_now < 0.12) {
		torque += basis.kolom(2) * (PP_K * omega.dot(basis.kolom(2)) + 8.0 * std::sin(t * 6.3)) * porpoise;
	}
	if (!turbo) {
		torque += _hang(dt, BESTUURDER, LEUN);
	}
	// Rotatiedemping (water + lucht)
	torque -= omega * (40.0 + 260.0 * wet_frac);

	// Integratie (semi-impliciet Euler)
	vel += force / MASS * dt;
	Basis i_world = _inv_inertia_world();
	omega += i_world * torque * dt;
	pos += vel * dt;
	if (omega.length_squared() > 1e-10) {
		basis = Basis(omega.normalized(), omega.length() * dt) * basis;
	}
	basis = basis.orthonormalized();

	airborne = wet == 0;
	air_time = airborne ? air_time + dt : 0.0;
	planing = speed > 5.0 && wet_frac < 0.6;
	double pa = std::asin(clampf(basis.kolom(0).y, -1.0, 1.0));
	wheelie = pa > deg_to_rad(10.0) && air_time < 0.4 ? pa : 0.0;  // korte hupjes tellen mee
	// Veiligheidsnet: nooit NaN of eindeloos zinken
	if (std::isnan(pos.x) || std::isnan(vel.x)) {
		vel = Vector3::ZERO;
		omega = Vector3::ZERO;
		pos.y = 0.0;
		basis = Basis(Vector3::UP, 0.0);
	}
}

// Moment van de stuurman die de bocht in leunt. Hij reageert op de kracht opzij, dus vanzelf meer bij meer snelheid.
Vector3 RibPhysics::_hang(double dt, double kg, double ver, double tegen) {
	double opzij = -omega.y * vel.dot(basis.kolom(0)) / (LEUN_G * G);  // > 0: bocht naar stuurboord
	hang = lerpf(hang, clampf(clampf(opzij, -1.0, 1.0) * ver + tegen, -maxf(ver, absf(tegen)), maxf(ver, absf(tegen))), 1.0 - std::exp(-dt * 4.0));
	return (basis.kolom(2) * hang).cross(Vector3(0.0, -kg * G, 0.0));
}

// Hoek van de motorpoot (rad).
double RibPhysics::uitslag() {
	return steer * STEER_MAX * (turbo ? minf(1.0, TURBO_STUUR_V / maxf(speed, 0.1)) : 1.0);
}

Basis RibPhysics::_inv_inertia_world() {
	Basis inv = basis_schaal(Vector3(1.0 / inertia_body.x, 1.0 / inertia_body.y, 1.0 / inertia_body.z));
	return basis * inv * basis.transposed();
}

// Kapseisd? (te ver op zijn kant of ondersteboven)
bool RibPhysics::is_capsized() {
	return basis.kolom(1).y < 0.15;
}

}  // namespace zeil
