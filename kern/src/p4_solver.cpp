#include "intern.h"

namespace vlet {
namespace {

Toestand afgeleide(const Toestand& s, const Krachten& f, const Massa& m) {
	const double psi = s[2], u = s[4], v = s[5], r = s[7];
	const double m_u = m.m_total + m.m11, m_v = m.m_total + m.m22;
	return {u * std::cos(psi) - v * std::sin(psi), u * std::sin(psi) + v * std::cos(psi), r, s[6],
		(f.sum_fx + m_v * v * r) / m_u, (f.sum_fy - m_u * u * r) / m_v,
		f.sum_k / (m.I_xx + m.I_44), (f.sum_n - (m.m22 - m.m11) * u * v) / (m.I_zz + m.I_66)};
}

Toestand plus(Toestand a, const Toestand& b, double h) {
	for (size_t i = 0; i < a.size(); ++i) a[i] += h * b[i];
	return a;
}

// Een scharnier dat door zijn schoot wordt tegengehouden. Geeft de snelheid waarmee hij tegen de schoot slaat, anders 0.
double scharnier(double& hoek, double& omega, double tau, double traagheid, double max_hoek, double dt) {
	omega += tau / traagheid * dt;
	hoek += omega * dt;
	if (std::fabs(hoek) <= max_hoek) return 0.0;
	const double kant = teken(hoek);
	hoek = kant * max_hoek;
	if (omega * kant <= 0.0) return 0.0;
	const double klap = omega;
	omega = 0.0;
	return klap;
}

}  // namespace

Krachten krachten(const Toestand& s, const ZeilStand& zeil, const Stuurstand& stand, const Omgeving& omg) {
	const Beweging st{s[4], s[5], s[6], s[7], s[3]};
	VuileWind wind{omg.wind_x, omg.wind_y};
	if (!omg.fleet.empty()) wind = vuile_wind(omg.wind_x, omg.wind_y, s[0], s[1], s[2], omg.fleet);
	const Vec2 w = world_to_level(wind.x, wind.y, s[2]);
	const RompKracht romp = romp_kracht(st, stand);
	const ZeilKracht z = zeil_kracht(st, zeil, stand.jib_mode, {w.x, w.y, 0.0});

	Krachten uit;
	uit.sum_fx = romp.Fx_hull + omg.ext.x;
	uit.sum_fy = omg.ext.y;
	uit.sum_k = roll_moment(st.phi, st.p, stand.crew);
	uit.sum_n = omg.ext.N;
	const auto tel_op = [&uit](const VlakKracht& k) {
		uit.sum_fx += k.F_0.x;
		uit.sum_fy += k.F_0.y;
		uit.sum_k += k.K;
		uit.sum_n += k.N;
	};
	for (const auto& strip : romp.strips) tel_op(strip);
	for (const VlakKracht* k : {&romp.centerboard, &romp.rudder, &z.main_low, &z.main_high, &z.jib}) tel_op(*k);
	uit.tau_main = z.tau_main;
	uit.tau_jib = z.tau_jib;
	uit.gamma_aw = z.gamma_aw;
	uit.delta_jib = z.delta_jib;

	Meting& m = uit.meting;
	m.geldig = true;
	m.apparent_speed = std::hypot(z.main_low1.w_raw_b.x, z.main_low1.w_raw_b.y);
	m.apparent_angle = z.gamma_aw;
	m.alpha_main = z.main_low.alpha;
	m.alpha_jib = z.jib.alpha;
	m.alpha_rudder = romp.rudder.alpha;
	m.alpha_board = romp.centerboard.alpha;
	m.rudder_stalled = std::fabs(m.alpha_rudder) > rad(18.0) && std::fabs(m.alpha_rudder) < kPi - rad(18.0);
	m.is_by_the_lee = z.is_by_the_lee;
	m.sum_fx = uit.sum_fx;
	m.sum_fy = uit.sum_fy;
	m.sum_k = uit.sum_k;
	m.sum_n = uit.sum_n;
	m.fleet_scale = wind.speed_scale;
	m.fleet_shift = wind.angle_shift;
	return uit;
}

void Vlet::vaste_stap(const Stuurstand& stand, const Omgeving& omg, double dt) {
	const Massa m = mass_properties(stand.crew);
	const Toestand s0{X, Y, psi, phi, u, v, p, r};
	const Krachten f1 = krachten(s0, zeil, stand, omg);
	const Toestand k1 = afgeleide(s0, f1, m);
	const Toestand s1 = plus(s0, k1, 0.5 * dt);
	const Toestand k2 = afgeleide(s1, krachten(s1, zeil, stand, omg), m);
	const Toestand s2 = plus(s0, k2, 0.5 * dt);
	const Toestand k3 = afgeleide(s2, krachten(s2, zeil, stand, omg), m);
	const Toestand s3 = plus(s0, k3, dt);
	const Toestand k4 = afgeleide(s3, krachten(s3, zeil, stand, omg), m);
	Toestand s = s0;
	for (size_t i = 0; i < s.size(); ++i) s[i] += dt / 6.0 * (k1[i] + 2.0 * k2[i] + 2.0 * k3[i] + k4[i]);
	X = s[0];
	Y = s[1];
	psi = normalize_angle(s[2]);
	phi = s[3];
	u = s[4];
	v = s[5];
	p = s[6];
	r = s[7];

	bool gijp = false;
	const double klap = scharnier(zeil.delta_main, zeil.omega_main, f1.tau_main, c::I_BOOM, klem(stand.main_sheet_max, 0.0, MAIN_MAX), dt);
	if (klap != 0.0) {
		const Klapgijp g = gybe_impact(klap, teken(klap), m.I_xx + m.I_44, m.I_zz + m.I_66);
		p += g.dp;
		r += g.dr;
		gijp = g.gybe;
	}
	if (stand.jib_mode == FokStand::Auto) {
		scharnier(zeil.delta_jib, zeil.omega_jib, f1.tau_jib, c::I_JIB_PIVOT, klem(stand.jib_sheet_max, 0.0, MAIN_MAX), dt);
	} else {
		zeil.delta_jib = f1.delta_jib;
		zeil.omega_jib = 0.0;
	}
	time += dt;

	meting_ = f1.meting;
	meting_.time = time;
	meting_.speed_over_water = std::hypot(u, v);
	meting_.leeway_angle = meting_.speed_over_water > 0.05 ? std::atan2(v, u) : 0.0;
	meting_.gybe_event = gijp;
	double crew_mass = 0.0;
	for (const auto& b : stand.crew) crew_mass += b.mass;
	meting_.is_flooding = is_flooding(phi, crew_mass);
}

const Meting& Vlet::vooruit(const Stuurstand& stand, const Omgeving& omg, double beeld_dt) {
	acc_ += klem(beeld_dt, 0.0, kMaxBeeld);
	bool gijp = false;
	while (acc_ >= stap) {
		acc_ -= stap;
		vaste_stap(stand, omg, stap);
		gijp = gijp || meting_.gybe_event;
	}
	meting_.gybe_event = gijp;
	return meting_;
}

}  // namespace vlet
