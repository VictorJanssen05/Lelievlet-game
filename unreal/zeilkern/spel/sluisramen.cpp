// Welke ramen bij het Kralingseverlaat 's avonds verlicht zijn: het sluishuis en het bedieningshuisje.
// De maten zijn die van gereedschap/sluis/huis.py en huisjes.py (bedieningshuisje); verandert daar een raam, dan hier ook.
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double ZICHT = 250.0;                                    // m
constexpr double GROND = 2.12, D0 = 8.15, L0 = 10.2, L1 = 17.5;     // het sluishuis: hoogte van de vloer, en zijn muren dwars en langs
constexpr double GODOT_LANG = 28.6435;                             // m: het huis meet vanaf de deur die hier stond voor de kolk op de echte maat kwam (maat.py)
constexpr double ERKER = D0 - 0.62 + 0.03;
constexpr double HUISJE_A = 1.9, HUISJE_B = 5.9, HUISJE_D = 1.75, HUISJE_DIEP = 2.6;      // het bedieningshuisje: langs, dwars vanaf de kolk, en hoe diep
constexpr double VOOR = 0.018;                                     // m voor de muur: net voor het glas, achter het kozijn

/// langs: het raam ligt langs de kolk op dwars = vast; anders staat het er dwars op, op langs = vast. uit: kant waar buiten is.
struct Raam { bool langs; double vast, uit, van, tot, onder, boven; };
constexpr Raam HUIS[] = {
	{true, ERKER, -1.0, 12.9, 15.9, GROND + 0.62, GROND + 2.35},      // de erker, en zijn twee zijkanten
	{false, 12.93, -1.0, D0 - 0.62, D0, GROND + 0.62, GROND + 2.35},
	{false, 15.87, 1.0, D0 - 0.62, D0, GROND + 0.62, GROND + 2.35},
	{true, D0, -1.0, 10.9, 12.3, GROND + 3.55, GROND + 4.95},        // boven brandt er in een kamer licht
	{false, L0, -1.0, 9.0, 10.6, GROND + 0.9, GROND + 2.25},
	{false, L1, 1.0, 9.3, 10.5, GROND + 0.9, GROND + 2.25},
};
}

std::vector<SluisRaam> VletSpel::sluisramen() const {
	std::vector<SluisRaam> uit;
	const Vector2 ik = b->mijn_plek();
	if (!b->plas.op_route(ik.x)) return uit;
	const route::Sluis& s = b->plas.route->sluizen.lijst[0];
	if (ik.distance_to((s.a + s.b) * 0.5) > ZICHT) return uit;
	Vector2 nul = s.b - s.r * GODOT_LANG;
	const auto erbij = [&](const Raam& r) {
		SluisRaam q;
		const double muur = r.vast + r.uit * VOOR;
		for (int i = 0; i < 4; i++) {
			const double u = i == 0 || i == 3 ? r.van : r.tot;
			const Vector2 p = nul + s.r * (r.langs ? u : muur) + s.q * (r.langs ? muur : u);
			q.hoek[i] = {static_cast<double>(p.x), i < 2 ? r.onder : r.boven, static_cast<double>(p.y)};
		}
		uit.push_back(q);
	};
	for (const Raam& r : HUIS) erbij(r);
	nul = s.a;
	const double y = route::Sluizen::KADE[0], voor = s.half + HUISJE_D;
	erbij({true, voor, -1.0, HUISJE_A + 0.1, HUISJE_B - 0.1, y + 0.98, y + 2.05});
	for (const double kant : {-1.0, 1.0}) erbij({false, kant < 0.0 ? HUISJE_A : HUISJE_B, kant, voor + 0.1, voor + HUISJE_DIEP - 0.1, y + 0.98, y + 2.05});
	return uit;
}

}  // namespace vletspel
