// Het rolrif in beeld: het doek om de giek, welk stuk van het zeil er nog staat, en de bindsels boven de rol (scripts/render/rif_beeld.gd).
#include "vlet_binnen.h"

namespace vletspel {

namespace rif {

constexpr int LANGS = 40, ROND = 28;
constexpr double GIEK_R = 0.034, LAAG = 0.002 / GD_PI;      // m: halve dikte van de giek met wat eromheen zit, en hoeveel een meter doek de rol dikker maakt (data/vlet_physics.json)
constexpr double RAND = 0.004, RAND_BREED = 0.05;           // m: bij het voorlijk is de rol dikker, daar zit de tape met de ogen
constexpr double KAM = 0.016, KAM_BREED = 0.35;             // m en rad: bovenaan loopt het doek van de rol het zeil in
constexpr double GAT = 0.020;                               // m: zo ver sluit het eind van de rol om de giek
constexpr int OGEN = 10;                                    // vakken tussen de ogen van het voorlijk, zoals in gereedschap/zeildoek.py
constexpr double VRIJ = 0.055;                              // m boven de giek: lager zit een bindsel in de rol

std::vector<float> uv(const ZeilVorm& vorm, int kant, double deel) {
	std::vector<float> uit = kant == 0 ? vorm.uv_bb : vorm.uv_sb;
	if (deel <= 0.0) return uit;
	const size_t rij = static_cast<size_t>(DOEK_NU) + 1, top = uit.size() - 2 * rij;
	const std::vector<float> heel = uit;
	const auto tussen = [](const Vector2& a, const Vector2& b, double t) { return Vector2(lerpf(a.x, b.x, t), lerpf(a.y, b.y, t)); };
	const auto hoek = [&](size_t i) { return Vector2(heel[i], heel[i + 1]); };
	const Vector2 hals = hoek(0), schoot = hoek(2 * (rij - 1)), piek = hoek(top + 2 * (rij - 1));
	const Vector2 voor(hals.x, lerpf(hals.y, piek.y, deel)), achter = tussen(schoot, piek, deel);      // waar het doek van de giek komt
	for (size_t k = 0; k < uit.size(); k += 2) {
		const size_t i = k / 2 % rij, j = k / 2 / rij;
		const Vector2 p = tussen(tussen(voor, achter, static_cast<double>(i) / DOEK_NU), hoek(top + 2 * i), static_cast<double>(j) / DOEK_NV);
		uit[k] = static_cast<float>(p.x);
		uit[k + 1] = static_cast<float>(p.y);
	}
	return uit;
}

double dikte(double m, double langs) { return std::sqrt(GIEK_R * GIEK_R + LAAG * m) + RAND * std::exp(-langs * langs / (RAND_BREED * RAND_BREED)); }

/// De rol in de assen van de giek. Het achterlijk loopt naar voren, dus elke volgende slag begint iets verder van de nok.
static void maak_rol(RifRol& uit, const SailCloth& g, const Vector3& heel, const ZeilVorm& vorm) {
	const double lang = g.boom_len - g.luff_off, schuin = (g.boom_len - heel.z) / heel.y;      // zoveel gaat het achterlijk per meter omhoog naar voren
	const size_t rij = static_cast<size_t>(DOEK_NU) + 1, top = vorm.uv_bb.size() - 2 * rij;
	const double u0 = vorm.uv_bb[0], u1 = vorm.uv_bb[2 * (rij - 1)], v0 = vorm.uv_bb[1], v1 = vorm.uv_bb[top + 2 * (rij - 1) + 1];
	uit.doek.punten.clear();
	uit.vorm.uv_bb.clear();
	for (int i = 0; i <= LANGS + 2; i++) {      // de buitenste twee ringen sluiten de rol om de giek
		const double f = static_cast<double>(std::min(std::max(i - 1, 0), LANGS)) / LANGS, langs = lang * (1.0 - (1.0 - f) * (1.0 - f)) * 0.998;      // dichter op elkaar bij de schoothoek
		const double m = minf(g.rif_m, (lang - langs) / schuin), r = dikte(m, langs);
		for (int k = 0; k <= ROND; k++) {
			const double h = GD_TAU * k / ROND, boven = minf(h, GD_TAU - h) / KAM_BREED;
			const double plooi = 0.0015 * std::sin(h * 3.0 + f * 19.0) * std::sin(f * 31.0 + h);
			const double rr = i == 0 || i == LANGS + 2 ? GAT : r + plooi + KAM * std::exp(-boven * boven);
			uit.doek.punten.push_back(punt(Vector3(-g.luff_off - langs, rr * std::cos(h), rr * std::sin(h))));
			uit.vorm.uv_bb.push_back(static_cast<float>(lerpf(u0, u1, langs / lang)));
			uit.vorm.uv_bb.push_back(static_cast<float>(lerpf(v0, v1, maxf(m - r * h, 0.0) / heel.y)));
		}
	}
	if (uit.vorm.driehoeken_bb.empty()) {
		for (int i = 0; i < LANGS + 2; i++) {
			for (int k = 0; k < ROND; k++) {
				const int a = i * (ROND + 1) + k, o = a + ROND + 1;
				for (const int q : {a, a + 1, o, a + 1, o + 1, o}) uit.vorm.driehoeken_bb.push_back(q);
			}
		}
	}
}

}  // namespace rif

/// Voor je eigen boot en voor die van een ander. Alleen een vlet heeft een rolrif.
void VletSpel::Binnen::maak_rif(RifRol& rol, SailCloth& g, const ZeilVorm& net, bool is_schouw) {
	rol.er = !is_schouw && g.rif_m > 0.001;
	if (!rol.er || rol.m == g.rif_m) return;
	rol.m = g.rif_m;
	rif::maak_rol(rol, g, g._heel_zeil(), net);
	std::vector<Vector3> v;
	for (const Punt& p : rol.doek.punten) v.push_back(vec(p));
	zeil_af(rol.doek, v, rol.vorm);
	rol.bindsels.clear();
	const double onder = g.foot_dy, slag = g._heel_zeil().x / rif::OGEN;
	for (int i = 0; i < rif::OGEN; i++) {
		Houding h = houding(Stand3{Basis(), Vector3(0.0, onder + slag * i - g.rif_m, 0.0)});
		h.zichtbaar = h.plek.y > rif::VRIJ;
		rol.bindsels.push_back(h);
	}
}

}  // namespace vletspel
