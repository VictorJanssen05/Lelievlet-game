// De scouts bij Maasgroep 18 en Stella Maris die hun eigen gang gaan (scripts/world/shore_scouts.gd).
// Wie waar zit of loopt, staat in helling/hulp.cpp.
#include "helling.h"
#include "../eigen/zeiler.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double ZICHT = 130.0;      // m: verder weg zijn ze te klein om te missen
constexpr double BIJ_ELKAAR = 2.5;      // m: wie zo dicht bij iemand staat, praat ermee
constexpr LijfStand::Soort DOET[] = {LijfStand::GANG, LijfStand::ZIT, LijfStand::GANG, LijfStand::ZWAAI};      // Helper::Doet
}

Lijf& VletSpel::Binnen::Helling::lijf_van(size_t i) {
	if (!lijven[i]) {
		lijven[i] = std::make_unique<Lijf>(b.lijf);
		lijven[i]->word(200u + static_cast<uint32_t>(i));      // ieder doet uit zichzelf iets anders
	}
	return *lijven[i];
}

void VletSpel::Binnen::Helling::zet_thuis(double dt, std::vector<AndereLoper>& uit) {
	const Vector2 ik = b.mijn_plek();
	// wie een andere speler helpt, is niet ook nog thuis
	for (size_t i = static_cast<size_t>(ander.helpers); i < hulp.wie.size(); i++) {
		const Helper& h = hulp.wie[i];
		if (h.fase != Helper::THUIS) continue;
		double x = 0.0, z = 0.0;
		t.naar_kaart(h.p, x, z);
		if (ik.distance_to(Vector2(x, z)) > ZICHT) continue;
		Lijf& l = lijf_van(i);
		bool praat = false;
		for (size_t k = 0; k < hulp.wie.size() && !praat; k++) praat = k != i && hulp.wie[k].fase == Helper::THUIS && hulp.wie[k].vaart == 0.0 && afstand(h.p, hulp.wie[k].p) < BIJ_ELKAAR;
		l.volg(dt, {DOET[h.doet], h.vaart, 0.0, praat});
		const Grond g = b.kaart.op(x, z);
		uit.push_back({{x, g.water ? KADE : g.hoogte, z}, t.koers(h.kijk_a, h.kijk_d), &l, "", b.boot_nr, eigen::iemand(static_cast<int>(i)), "", {}});
	}
}

}  // namespace vletspel
