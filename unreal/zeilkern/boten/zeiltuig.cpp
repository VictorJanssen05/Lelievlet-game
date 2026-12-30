// Uitleg staat in zeiltuig.h.
#include "zeiltuig.h"

namespace boten {

namespace {
constexpr double LUCHT = 1.225, RHO = 1000.0;
constexpr double ZWAARD_S = 4.0;                                   // s om te laten zakken (schatting)
constexpr double VAN[Zeiltuig::ZEILEN + 1] = {0.10, 0.52, 0.76, 0.0}, TOT[Zeiltuig::ZEILEN + 1] = {0.54, 0.76, 1.0, 0.10};      // grootzeil, fok, kluiver, boegspriet
constexpr double DRAAI = 1.8;                                      // rad/s die een giek of schoothoek hooguit haalt
constexpr double AFGEDEKT = 0.35;                                  // voor de wind staan de voorzeilen in de luwte van het grootzeil
struct Rij { double graden, lift, weerstand; };
// Zeil met gaffel, naar de metingen in Marchaj, Aero-hydrodynamics of Sailing: de lift is het grootst rond 27 graden en valt daarna langzaam terug;
// dwars op de wind blijft er een vlakke plaat over. Zonder de weerstand die bij de lift hoort, die volgt uit hoe slank het tuig is.
constexpr Rij TABEL[] = {{0, 0.0, 0.05}, {4, 0.15, 0.05}, {8, 0.62, 0.04}, {12, 0.95, 0.05}, {18, 1.22, 0.07}, {27, 1.38, 0.15}, {36, 1.28, 0.33},
	{50, 1.05, 0.65}, {65, 0.70, 0.95}, {90, 0.05, 1.22}, {120, -0.55, 1.00}, {150, -0.65, 0.50}, {180, 0.0, 0.08}};
}  // namespace

Vector2 Zeiltuig::grijpt(double hoek) {
	const double g = clampf(rad_to_deg(absf(hoek)), 0.0, 180.0);
	for (size_t i = 1; i < std::size(TABEL); i++) if (g <= TABEL[i].graden) {
		const double t = (g - TABEL[i - 1].graden) / (TABEL[i].graden - TABEL[i - 1].graden);
		return Vector2(lerpf(TABEL[i - 1].lift, TABEL[i].lift, t), lerpf(TABEL[i - 1].weerstand, TABEL[i].weerstand, t));
	}
	return Vector2(0.0, TABEL[std::size(TABEL) - 1].weerstand);
}

double Zeiltuig::uit_midden(int nr, double schoot) {
	return deg_to_rad(nr == GROOT ? lerpf(5.0, 80.0, clampf(schoot, 0.0, 1.0)) : lerpf(nr == FOK ? 12.0 : 14.0, 75.0, clampf(schoot, 0.0, 1.0)));      // een voorzeil komt niet verder binnen dan zijn leioog
}

void Zeiltuig::lees(const Variant& m, double zwaartepunt) {
	const char* const naam[] = {"grootzeil", "fok", "kluiver"};
	kg_y = zwaartepunt;
	double a = 0.0, hoog = 0.0;
	for (size_t i = 0; i < ZEILEN; i++) {
		const Variant& q = m[naam[i]];
		zeilen[i].a = getal(q["a"]), zeilen[i].y = getal(q["y"]), zeilen[i].x_as = getal(q["x_as"]), zeilen[i].arm = getal(q["arm"]);
		a += zeilen[i].a;
		hoog = maxf(hoog, getal(q["hoog"]));
	}
	slank = 1.1 * std::pow(hoog + 1.0, 2.0) / a;      // de zeilen werken samen als een vleugel; onder de giek door lekt er wind
	const Variant& z = m["zwaard"];
	zw_a = getal(z["a"]), zw_x = getal(z["x"]), zw_y = getal(z["y"]);
	const double s = 2.0 * std::pow(getal(z["diep"]), 2.0) / zw_a;      // het wateroppervlak werkt maar half als spiegel
	zw_cl = GD_TAU * s / (s + 2.0);
}

void Zeiltuig::strijk() {
	wens = {};
	neer = 0.0;
	kracht = moment = zwaard_kracht = Vector3();
	for (Zeil& z : zeilen) z.op = z.hoek = z.snel = z.invalshoek = z.bol = 0.0, z.kracht = Vector3();
}

double Zeiltuig::deel(int nr, double stand) { return smoothstep(VAN[nr], TOT[nr], stand); }

void Zeiltuig::zet(double stand, double giek) {
	strijk();
	for (int i = 0; i < ZEILEN; i++) zeilen[static_cast<size_t>(i)].op = deel(i, stand), zeilen[static_cast<size_t>(i)].hoek = giek;
	neer = zwaard_neer(stand, giek) ? 1.0 : 0.0;
}

bool Zeiltuig::staat() const {
	for (const Zeil& z : zeilen) if (z.op > 0.01) return true;
	return false;
}

void Zeiltuig::trim(double hoek) {
	for (int i = 0; i < ZEILEN; i++) {
		const double strak = i == GROOT ? lerpf(6.0, 20.0, zeilen[FOK].op) : 22.0;      // zolang de fok niet staat laten ze het grootzeil los, anders loeft ze op
		const double wil = maxf(absf(hoek) - deg_to_rad(strak), 0.0), dicht = uit_midden(i, 0.0);
		wens.schoot[static_cast<size_t>(i)] = clampf((wil - dicht) / (uit_midden(i, 1.0) - dicht), 0.0, 1.0);
	}
}

void Zeiltuig::stap(const std::function<Vector3(const Vector3&)>& wind, const std::function<Vector2(double)>& zij, double rol, double dt) {
	kracht = moment = zwaard_kracht = Vector3();
	const double vol = zeilen[GROOT].op;
	double kant_groot = 0.0;
	for (int i = 0; i < ZEILEN; i++) {
		const size_t n = static_cast<size_t>(i);
		Zeil& z = zeilen[n];
		z.op = clampf(wens.hijs[n], 0.0, 1.0);
		const double cd = std::cos(z.hoek), sd = std::sin(z.hoek);
		const Vector3 p(z.x_as - z.arm * cd, z.y, z.arm * sd), w = wind(p);
		const double v2 = w.x * w.x + w.z * w.z, gamma = std::atan2(static_cast<double>(w.z), -static_cast<double>(w.x));      // 0 = recht van voren, + = hij waait naar stuurboord
		// de wind duwt het zeil naar lij tot de schoot strak staat; zonder druk wappert het met de wind mee
		const double grens = uit_midden(i, wens.schoot[n]), naar = z.op < 0.05 ? 0.0 : clampf(gamma, -grens, grens);
		const double vaart = clampf((naar - z.hoek) * 3.0, -DRAAI, DRAAI) * clampf(std::sqrt(v2) / 3.0, 0.15, 1.0);
		z.snel = move_toward(z.snel, vaart, 6.0 * dt);
		z.hoek += z.snel * dt;
		const double inval = std::atan2(std::sin(gamma - z.hoek), std::cos(gamma - z.hoek)), kant = inval >= 0.0 ? 1.0 : -1.0;
		z.invalshoek = inval;
		z.bol = move_toward(z.bol, kant * clampf((rad_to_deg(absf(inval)) - 3.0) / 8.0, 0.0, 1.0) * z.op, 3.0 * dt);
		if (i == GROOT) kant_groot = signf(z.hoek);
		const Vector2 c = grijpt(inval);
		const double lift = c.x, rem = c.y + lift * lift / (GD_PI * slank);
		double druk = 0.5 * LUCHT * v2 * z.a * z.op;
		if (i != GROOT && signf(z.hoek) == kant_groot) druk *= lerpf(1.0, AFGEDEKT, vol * clampf((rad_to_deg(absf(gamma)) - 125.0) / 35.0, 0.0, 1.0));
		const double cg = std::cos(gamma), sg = std::sin(gamma);
		z.kracht = Vector3(sg * lift * kant - cg * rem, 0.0, cg * lift * kant + sg * rem) * druk;
		kracht += z.kracht;
		moment += (p - Vector3(0.0, kg_y, 0.0)).cross(z.kracht);
	}
	// alleen het zwaard aan lij staat neer; het maakt voor de kracht niet uit aan welke kant dat is
	neer = move_toward(neer, clampf(wens.zwaard, 0.0, 1.0), dt / ZWAARD_S);
	if (zw_a <= 0.0) return;
	const Vector2 q = zij(zw_x);
	const double v2 = static_cast<double>(q.x) * q.x + static_cast<double>(q.y) * q.y, drift = std::atan2(static_cast<double>(q.y), absf(q.x) + 1e-3);
	const double cl = clampf(zw_cl * std::sin(drift), -0.95, 0.95), a = zw_a * std::sin(neer * GD_PI * 0.5) * std::cos(rol);
	const double cw = 0.012 + cl * cl / (GD_PI * 0.9 * zw_cl) + 1.1 * std::pow(std::sin(drift), 2.0);
	zwaard_kracht = Vector3(-cw * signf(q.x), 0.0, -cl) * (0.5 * RHO * v2 * a);
}

}  // namespace boten
