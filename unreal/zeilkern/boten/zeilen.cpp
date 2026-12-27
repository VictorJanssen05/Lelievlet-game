// Krachten van grootzeil en fok samen (scripts/physics4/p4_sails.gd).
#include "zeilen.h"

namespace boten {

static constexpr double LUCHT = 1.225, HALS = 0.895, ONDER_VLAK = 4.89, ONDER_Z = -1.60, ONDER_KOORDE = 2.80, BOVEN_VLAK = 3.26, BOVEN_Z = -3.35, BOVEN_KOORDE = 2.60;
static constexpr double FOK_X = 2.00, FOK_Z = -1.65, FOK_KOORDE = 1.15, FOK_VLAK = 4.00, SAMEN = 0.45;

/// Hoger waait het harder: 1 op 10 m.
static Vector3 wind_op(const Vector3& punt, double phi, const Vector3& wind) {
	const double f = std::pow(maxf(0.5, -rechtop(punt, phi).z) / 10.0, 0.14);
	return Vector3(wind.x * f, wind.y * f, 0.0);
}

static Kracht zeil(const Vaart& st, const Vector3& hals, double stand, double koorde, double vlak, Soort soort, double draai, double sterker, const Vector3& wind) {
	Profiel p{soort, hals, stand, 0.25 * koorde, koorde, vlak, LUCHT};
	p.draai = draai;
	p.sterker = sterker;
	return kracht_op(p, st, wind);
}

Zeilen zeilen(const Vaart& st, double giek, double giek_v, double fok, double fok_v, int bak, const Vector3& wind) {
	Zeilen uit;
	uit.fok_stand = bak != 0 ? bak * deg_to_rad(35.0) : fok;
	const double kant = giek < 0.0 ? -1.0 : 1.0, twist = deg_to_rad(6.0 + 14.0 * (absf(giek) / GIEK_MAX));
	const Vector3 onder(HALS, 0.0, ONDER_Z), boven(HALS, 0.0, BOVEN_Z), voor(FOK_X, 0.0, FOK_Z);
	const Vector3 w_onder = wind_op(onder, st.phi, wind), w_boven = wind_op(boven, st.phi, wind), w_fok = wind_op(voor, st.phi, wind);
	// eerst elk zeil alleen
	uit.onder_los = zeil(st, onder, giek, ONDER_KOORDE, ONDER_VLAK, GROOTZEIL, 0.0, 1.0, w_onder);
	const Kracht fok_los = zeil(st, voor, uit.fok_stand, FOK_KOORDE, FOK_VLAK, FOK, 0.0, 1.0, w_fok);
	const double wind_van = uit.wind_van = std::atan2(-uit.onder_los.stroom.y, -uit.onder_los.stroom.x), a = absf(wind_van), binnen = GD_PI - a;
	const bool verkeerd = absf(giek) > deg_to_rad(15.0) && wind_van * kant > 0.0 && binnen < deg_to_rad(50.0) && binnen > deg_to_rad(8.0);
	const double gijp = deg_to_rad(12.0 + 6.0 * (1.0 - absf(giek) / GIEK_MAX));
	// dan met elkaars invloed, als ze aan dezelfde kant staan
	const bool samen = giek * uit.fok_stand > 0.0;
	double tegen = 0.0, op = 0.0, harder = 1.0, luwte = 1.0;
	if (samen && a > deg_to_rad(125.0)) luwte = 1.0 - 0.62 * glijdend(deg_to_rad(125.0), deg_to_rad(165.0), a);
	if (samen) {
		const double spleet = glijdend(deg_to_rad(115.0), deg_to_rad(85.0), a), schoten = clampf((absf(giek) - absf(uit.fok_stand) + deg_to_rad(15.0)) / deg_to_rad(20.0), 0.5, 1.5);
		tegen = deg_to_rad(clampf(4.5 * absf(fok_los.cl) * SAMEN * spleet * schoten, 0.0, 8.0));
		op = deg_to_rad(clampf(3.5 * absf(uit.onder_los.cl) * SAMEN * spleet, 0.0, 6.0));
		harder = 1.0 + 0.16 * maxf(0.0, absf(uit.onder_los.cl) / 1.25) * SAMEN * spleet * (absf(uit.onder_los.aanval) > deg_to_rad(20.0) ? 0.35 : 1.0);
	}
	uit.onder = samen ? zeil(st, onder, giek, ONDER_KOORDE, ONDER_VLAK, GROOTZEIL, kant * tegen, 1.0, w_onder) : uit.onder_los;
	uit.boven = zeil(st, boven, giek + kant * twist, BOVEN_KOORDE, BOVEN_VLAK, GROOTZEIL, samen ? kant * 0.5 * tegen : 0.0, 1.0, w_boven);
	uit.fok = samen || harder * luwte != 1.0 ? zeil(st, voor, uit.fok_stand, FOK_KOORDE, FOK_VLAK, FOK, samen ? -kant * op : 0.0, harder * luwte, w_fok) : fok_los;
	// wat de giek laat draaien: de wind, zijn gewicht, demping, en bij binnen de wind varen de gijp
	double m = uit.onder.moment + uit.boven.moment + 22.0 * 9.81 * 1.25 * std::sin(st.phi) * std::cos(giek) - 18.0 * giek_v - 12.0 * giek_v * absf(giek_v);
	if (verkeerd && binnen > gijp) m += -kant * 9.0 * uit.boven.druk * BOVEN_KOORDE * minf(1.0, (binnen - gijp) / deg_to_rad(10.0));
	uit.giek_moment = m;
	uit.fok_moment = bak != 0 ? 0.0 : uit.fok.moment - 1.5 * fok_v - fok_v * absf(fok_v);
	return uit;
}

}  // namespace boten
