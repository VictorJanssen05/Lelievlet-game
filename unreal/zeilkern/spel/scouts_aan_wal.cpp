// De scouts bij Maasgroep 18 en Stella Maris die hun eigen gang gaan, en de kleren van iedereen die kan komen helpen (scripts/world/shore_scouts.gd).
// Wie waar zit of loopt, staat in helling/hulp.cpp.
#include "helling.h"

namespace vletspel {

using namespace helling;

namespace {
constexpr double ZICHT = 130.0;      // m: verder weg zijn ze te klein om te missen
// nummers uit HUID, HAAR en STOF (eigen/zeiler.h)
constexpr int MENSEN = 11, HUIDEN[MENSEN] = {1, 0, 3, 1, 2, 0, 4, 1, 2, 0, 3}, HAREN[MENSEN] = {1, 3, 0, 2, 0, 4, 0, 3, 1, 2, 0}, SHIRTS[MENSEN] = {1, 6, 2, 0, 4, 3, 5, 7, 1, 6, 2}, BROEKEN[MENSEN] = {6, 6, 8, 6, 9, 6, 8, 6, 9, 8, 6};
constexpr LijfStand::Soort DOET[] = {LijfStand::GANG, LijfStand::ZIT, LijfStand::GANG, LijfStand::ZWAAI};      // Helper::Doet
}

eigen::Zeiler VletSpel::Binnen::Helling::kleren(size_t i) {
	eigen::Zeiler z;
	i %= MENSEN;
	z.huid = HUIDEN[i];
	z.haar = HAREN[i];
	z.jas = SHIRTS[i];
	z.broek = BROEKEN[i];
	z.gekozen = true;
	return z;
}

Lijf& VletSpel::Binnen::Helling::lijf_van(size_t i) {
	if (!lijven[i]) {
		lijven[i] = std::make_unique<Lijf>(b.lijf);
		lijven[i]->volg(3.7 * static_cast<double>(i), {});      // anders kijken ze allemaal tegelijk om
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
		l.volg(dt, {DOET[h.doet], h.vaart, 0.0});
		const Grond g = b.kaart.op(x, z);
		uit.push_back({{x, g.water ? KADE : g.hoogte, z}, t.koers(h.kijk_a, h.kijk_d), &l, "", b.boot_nr, kleren(i), "", {}});
	}
}

}  // namespace vletspel
