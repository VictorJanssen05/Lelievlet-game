// Uitleg staat in zeeschouw.h.
#include "zeeschouw.h"

#include "../bron/schip_botsing.h"

namespace boten {

namespace {
constexpr double RHO = 1000.0, LUCHT = 1.225, NU = 1.14e-6, G = 9.81, DT = Motorboot::STAP;
constexpr double VORM_K = 0.22, RUW = 0.0008;                      // meer wrijving dan een vlakke plaat, en aangroei
constexpr double WIND_HOOG = 4.0, WIND_MACHT = 0.14;               // de wind neemt toe met de hoogte, zoals bij de vlet
constexpr double VOL = 1.2;                                        // golfweerstand keer zo veel als bij de Thor: ze is voller (lengte / inhoud^(1/3) = 3,8 tegen 4,2)
constexpr double X_VR = 0.4;                                       // zie ThorPhysics
constexpr double RECHT = 0.5, RECHT_ONDER = 0.9;                   // de scheg richt de schroefstraal; de rest van het blad steekt eronder uit en staat bijna vrij
constexpr double ACHTERUIT = 0.65, SCHEEF_ACHTER = 0.10, SCHEEF_VOOR = 0.03, STIL_A = 0.05;      // stuwkracht achteruit, schroefeffect, rem van een stille schroef in m2
constexpr double ROER_CN = 1.05, STRAAL = 0.6, ROER_SNEL = 0.55;   // overtrokken blad, versnelling van de schroefstraal bij het roer, rad/s waarmee je de helmstok verzet
constexpr double VLIEGWIEL = 0.35, WRIJVING = 7.0, OVER = 0.95;    // kg m2, N m, rendement van de keerkoppeling
constexpr double STIJF = 1.2e5, DEMP = 1.4e4;                      // tegen de wal

struct Punt2 { double x, y; };
constexpr Punt2 REST[] = {{0.0, 0.0}, {0.15, 0.0003}, {0.20, 0.0008}, {0.25, 0.0020}, {0.30, 0.0050}, {0.35, 0.0115}, {0.40, 0.0240}, {0.425, 0.0340}, {0.45, 0.0450}, {0.475, 0.0560}, {0.50, 0.0660}, {0.55, 0.0800}, {0.60, 0.0900}};
constexpr Punt2 KOPPEL[] = {{500.0, 34.0}, {900.0, 46.0}, {1400.0, 54.0}, {2000.0, 58.0}, {2600.0, 57.0}, {3000.0, 54.0}, {3400.0, 49.6}, {3600.0, 0.0}};      // 49,6 N m bij 3400 toeren is 24 pk

template <size_t N>
double tabel(const Punt2 (&t)[N], double x) {
	if (x <= t[0].x) return t[0].y;
	for (size_t i = 1; i < N; i++) if (x <= t[i].x) return lerpf(t[i - 1].y, t[i].y, (x - t[i - 1].x) / (t[i].x - t[i - 1].x));
	return t[N - 1].y;
}
}  // namespace

Zeeschouw::Zeeschouw(const Variant& m) {
	const auto g = [&](const char* deel, const char* wat) { return getal(m[deel][wat]); };
	kg = getal(m["massa"]), lang = getal(m["lengte"]), lwl = getal(m["lwl"]), bwl = getal(m["bwl"]), nat = getal(m["nat"]);
	roer_a = g("roer", "a"), roer_x = g("roer", "x"), roer_y = g("roer", "y"), roer_in = g("roer", "in_straal");
	const double slank = std::pow(g("roer", "hoog"), 2.0) / roer_a;
	roer_cl = 6.13 * slank / (slank + 2.25);
	schroef_x = g("schroef", "x"), schroef_y = g("schroef", "y");
	wind_zij = g("wind", "zij"), wind_voor = g("wind", "voor"), wind_x = g("wind", "x"), wind_y = g("wind", "y");
	const double dx = getal(m["om"]), zwaar = getal(m["zwaartepunt"]);
	double vol = 0.0, kb = 0.0, wl = 0.0;
	for (const Variant& q : m["spanten"]) {
		const Span s{getal(q[0]), getal(q[1]), getal(q[2]), getal(q[3]), getal(q[4])};
		spanten.push_back(s);
		const double mee = RHO * GD_PI * 0.5 * s.diep * s.diep;
		dwars_m += mee * 0.85 * dx;
		dwars_i += mee * 0.85 * dx * s.x * s.x;
		vol += s.opp * dx, kb += s.opp * s.druk * dx, wl += std::pow(s.breed, 3.0) / 12.0 * dx;
	}
	gm = (kb + wl) / vol - zwaar;
	kg_y = zwaar;
	zijvlak.lees(m["zijvlak"]);
	if (m.has("zeilen")) tuig.lees(m["zeilen"], zwaar);
	maak_vakken(dx);
	omtrek = SchipBotsing::omtrek(lang, getal(m["breed"]), 1.6, 0.5, getal(m["midden"]));
	std::vector<Vector2> p;
	for (const Variant& q : omtrek) p.push_back(q);
	rand = bolle_rand(p);
}

Basis Zeeschouw::houding() const {
	return Basis(Vector3(0.0, 1.0, 0.0), yaw) * Basis(Vector3(0.0, 0.0, 1.0), stamp) * Basis(Vector3(1.0, 0.0, 0.0), -rol);
}

void Zeeschouw::geef_stoot(const Lichaam& l) {
	const Vector3 w = snelheid() + Vector3(l.d_vaart.x, 0.0, l.d_vaart.y);
	pos += Vector3(l.d_plek.x, 0.0, l.d_plek.y);
	yaw -= l.d_koers;
	r += l.d_draait;
	neem_vaart(w);
}

void Zeeschouw::zet_neer(double x, double z, double k) {
	pos = Vector3(x, 0.0, z);
	yaw = GD_PI * 0.5 - k;
	u = v = r = diep = stamp = rol = diep_v = stamp_v = rol_v = hendel = roer = rpm = stuw = schroef_q = schroef_n = 0.0;
	in_water = 1.0;
	golven = {};
	nat_t = -1.0;
	draait_motor = zeilen_op = false;
	hijs = 0.0;
	tuig.strijk();
	zeil_k = zeil_m = Vector3();
}

void Zeeschouw::houd_vast(const Vector3& p, double k) {
	pos = Vector3(p.x, 0.0, p.z);
	yaw = GD_PI * 0.5 - k;
	u = v = r = 0.0;
}

void Zeeschouw::op_golf(const Golfvlak& g, const Vector2& begin, bool op) {
	const Vector3 f = voor(), s = zij();
	const double kant = op ? 1.0 : -1.0;
	diep += kant * (g.hoog + g.helling.dot(Vector2(pos.x, pos.z) - begin));
	stamp += kant * std::atan(g.helling.dot(Vector2(f.x, f.z)));
	rol += kant * std::atan(g.helling.dot(Vector2(s.x, s.z)));
}

void Zeeschouw::waarden(Stand& s) const {
	s.w[W_ROER] = roer;
	s.w[W_SCHROEF] = schroef_n * GD_TAU * HAND;
	s.w[W_HENDEL] = hendel;
	s.w[W_TOEREN] = rpm;
	s.w[W_KOERS] = -yaw;
	s.w[W_HANG] = tuig.zeil(Zeiltuig::GROOT).bol;
	s.w[W_TRIM] = hijs;
	s.w[W_DEUR] = tuig.zeil(Zeiltuig::GROOT).hoek;
}

double Zeeschouw::koppel(double n) { return tabel(KOPPEL, n); }

double Zeeschouw::weerstand(double vx) const {
	const double a = absf(vx);
	if (a < 1e-4) return 0.0;
	const double cf = 0.075 / std::pow(std::log10(maxf(a * lwl / NU, 1e5)) - 2.0, 2.0);
	return 0.5 * RHO * nat * (cf * (1.0 + VORM_K) + RUW) * a * a + VOL * tabel(REST, a / std::sqrt(G * lwl)) * kg * G;
}

/// Toeren, stuwkracht en het koppel op de schroefas.
void Zeeschouw::motor() {
	const int stand = absf(hendel) < NEUTRAL ? 0 : hendel > 0.0 ? 1 : -1;
	schroef_n = rpm / 60.0 / GEAR * stand;
	const double va = u * (1.0 - WAKE), n = absf(schroef_n);
	stuw = schroef_q = 0.0;
	if (stand != 0 && n > 0.05) {
		const double j = va / (n * PROP_D) * stand;
		const double kt = j < 0.0 ? KT0 * (1.0 - 0.4 * j) : KT0 * (1.0 - j / J_T), kq = j < 0.0 ? KQ0 * (1.0 - 0.4 * j) : KQ0 * (1.0 - j / J_Q);
		stuw = kt * RHO * n * n * std::pow(PROP_D, 4.0) * stand * (stand < 0 ? ACHTERUIT : 1.0) * in_water;
		schroef_q = kq * RHO * n * n * std::pow(PROP_D, 5.0) * in_water;
	} else stuw = -0.5 * RHO * STIL_A * va * absf(va);
	const double wil = lerpf(RPM_STAT, RPM_VOL, clampf((absf(hendel) - NEUTRAL - 0.05) / (0.95 - NEUTRAL), 0.0, 1.0));
	const double brandstof = draait_motor ? clampf((wil - rpm) * 0.015 + 0.18, 0.0, 1.0) : 0.0;
	const double wrijf = rpm > 1.0 ? WRIJVING * (0.4 + 0.6 * rpm / 1000.0) + (draait_motor ? 0.0 : 20.0) : 0.0;
	rpm = maxf(0.0, rpm + (brandstof * (koppel(rpm) + wrijf) - schroef_q / GEAR / OVER - wrijf) / VLIEGWIEL * DT * 60.0 / GD_TAU);      // koppel() is wat er aan de as overblijft
	if (draait_motor && rpm < RPM_AF) draait_motor = false;
}

/// Kracht haaks op het roerblad: een deel staat in de schroefstraal, de rest in het volgwater van de romp.
double Zeeschouw::op_roer() const {
	const double va = u * (1.0 - WAKE), opzij = v + r * roer_x;
	double uit = 0.0;
	for (const bool straal : {true, false}) {
		double ur = va;
		const double dwars = opzij * (straal ? RECHT : RECHT_ONDER);
		if (straal && stuw > 0.0) ur += STRAAL * (std::sqrt(maxf(va * absf(va) + 8.0 * stuw / (RHO * GD_PI * PROP_D * PROP_D), 0.0)) - va);
		const double hoek = roer + std::atan2(dwars, absf(ur) + 1e-3) * (ur < 0.0 ? -1.0 : 1.0);
		uit += 0.5 * RHO * roer_a * (straal ? roer_in : 1.0 - roer_in) * (ur * ur + dwars * dwars) * clampf(roer_cl * std::sin(hoek), -ROER_CN, ROER_CN) * (ur >= 0.0 ? 1.0 : -0.6);
	}
	return uit;
}

/// Wat het water tegen de romp duwt: de weerstand vooruit, en opzij de romp en de scheg.
Zeeschouw::Zij Zeeschouw::langs_de_romp() const {
	const Zijvlak::Kracht k = zijvlak.water(u, v, r, {});
	return {k.x - weerstand(u) * signf(u), k.y, k.n};
}

/// Hijsen en strijken gaat in een vaste volgorde: boegspriet omlaag, grootzeil, fok, kluiver.
void Zeeschouw::bemanning(bool aan_boord) {
	if (!aan_boord) zeilen_op = false;
	hijs = move_toward(hijs, zeilen_op ? 1.0 : 0.0, DT / Zeiltuig::HIJS_S);
	for (int i = 0; i < Zeiltuig::ZEILEN; i++) tuig.wens.hijs[static_cast<size_t>(i)] = Zeiltuig::deel(i, hijs);
	if (!trimt) return;
	tuig.trim(wind_hoek);
	tuig.wens.zwaard = Zeiltuig::zwaard_neer(hijs, tuig.zeil(Zeiltuig::GROOT).hoek) ? 1.0 : 0.0;
}

void Zeeschouw::neem_tuig(double stand, double giek) {
	hijs = clampf(stand, 0.0, 1.0);
	zeilen_op = hijs > 0.5;
	tuig.zet(hijs, giek);
}

/// Wat de zeilen en het zwaard doen. wind: m/s in de wereld, op 4 m hoogte.
void Zeeschouw::zeil(const Vector2& wind) {
	const Basis b = houding(), terug = b.transposed();
	const Vector3 vaart(u, 0.0, v), draai(-rol_v, -r, stamp_v), om(0.0, kg_y, 0.0);
	const auto op = [&](const Vector3& p) {
		const double hier = std::pow(maxf(0.3, (b * p).y) / WIND_HOOG, WIND_MACHT);
		return terug * Vector3(wind.x * hier, 0.0, wind.y * hier) - vaart - draai.cross(p - om);
	};
	const Vector3 w = op(Vector3(0.0, 4.0, 0.0));
	wind_hoek = std::atan2(static_cast<double>(w.z), -static_cast<double>(w.x));
	tuig.stap(op, [&](double x) { return Vector2(u, v + r * x); }, rol, DT);
	zeil_k = b * tuig.kracht;
	zeil_m = tuig.moment;
}

void Zeeschouw::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) {
	if (bemand) {
		const double was = hendel;
		hendel = clampf(hendel + clampf(in.gas, -1.0, 1.0) * 0.5 * DT, -1.0, 1.0);
		if (in.neutraal || (was != 0.0 && signf(was) != signf(hendel))) hendel = 0.0;      // hij klikt in het midden
		roer = move_toward(roer, clampf(std::isnan(in.roer_naar) ? in.stuur : in.roer_naar, -1.0, 1.0) * ROER_VOL, ROER_SNEL * DT);
		if (!draait_motor && absf(hendel) <= NEUTRAL) draait_motor = true, rpm = maxf(rpm, 600.0);
	} else {
		hendel = 0.0;
		draait_motor = false;
		roer = move_toward(roer, 0.0, ROER_SNEL * DT);
	}
	bemanning(bemand);
	pos.y = 0.0;
	motor();
	const Vector3 f3 = voor(), s3 = zij();
	const Zij water = langs_de_romp();
	const double op = op_roer(), y_roer = -1.15 * op * std::cos(roer), x_roer = -absf(op * std::sin(roer)) * 0.7 * (u >= 0.0 ? 1.0 : -1.0);
	// een schroef die rechtsom draait, trekt het achterschip achteruit naar bakboord
	const double scheef = hendel < -NEUTRAL ? -HAND * SCHEEF_ACHTER * absf(stuw) : hendel > NEUTRAL ? HAND * SCHEEF_VOOR * absf(stuw) * clampf(1.0 - absf(u) / 2.0, 0.0, 1.0) : 0.0;

	const Vector2 w = env.wind_vec_at(pos.x, pos.z, env.sim_time) * env.wind_speed * env.gust_at(pos.x, pos.z, env.sim_time);
	const double wx = w.x * f3.x + w.y * f3.z - u, wy = w.x * s3.x + w.y * s3.z - v, wv = std::hypot(wx, wy);
	zeil(w);
	const Vector3 zw = tuig.zwaard_kracht;
	const double y_wind = 0.5 * LUCHT * wind_zij * 0.9 * wv * wy;
	const double x_wind = wind_x - 0.18 * (absf(std::atan2(wy, -wx)) - GD_PI * 0.5) * lang;      // van voren grijpt hij voorlijk aan (Blendermann)

	const Variant bots = SchipBotsing::krachten(pos, f3, s3, Vector3(u, v, r), omtrek, Variant::lijst({}), plas, STIJF, DEMP);
	if (ja(bots["raak"]) && !raakt) klappen++;
	raakt = ja(bots["raak"]);

	Zij lijn;
	for (const Variant& l : trek) {
		const Vector3 p = l[0], k = l[1];
		const double kx = k.dot(f3), ky = k.dot(s3);
		lijn.x += kx, lijn.y += ky, lijn.n += p.x * ky - p.z * kx;
	}
	const double fx = zeil_k.dot(f3) + zw.x + lijn.x + (stuw > 0.0 ? 1.0 - ZOG : 1.0) * stuw + water.x + x_roer + 0.5 * LUCHT * wind_voor * 0.8 * wv * wx + getal(bots["x"]) + golven.x;
	const double fy = zeil_k.dot(s3) + zw.z + lijn.y + water.y + y_roer + scheef + y_wind + getal(bots["y"]) + golven.y;
	const double nz = -(houding() * zeil_m).y + zw.z * tuig.zwaard_x() + lijn.n + water.n + y_roer * roer_x + scheef * schroef_x + y_wind * x_wind + getal(bots["n"]) + golven.n;
	const double mx = kg * 1.06, du = (fx + (kg + X_VR * dwars_m) * v * r) / mx, dv = (fy - mx * u * r) / (kg + dwars_m);
	u += du * DT;
	v += dv * DT;
	r += nz / traag_z() * DT;
	if (std::isnan(u) || std::isnan(v) || std::isnan(r)) u = v = r = 0.0;
	pos += (voor() * u + zij() * v) * DT;
	yaw -= r * DT;
	deinen(env, trek, water.y, y_roer + scheef, y_wind);
}

}  // namespace boten
