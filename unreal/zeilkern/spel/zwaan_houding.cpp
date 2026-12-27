// Hoe een zwaan zijn hals houdt, en waar de botten van een vogel dan staan. De houdingen zijn uitgeprobeerd met gereedschap/zwaan/kijk_zwaan.py.
#include <cmath>

#include "zwaan_botten.h"
#include "zwanen.h"

namespace vletspel {

using namespace zeil;

const WaterVogel& zwaan_soort() {
	static const ZwaanHouding ZWEM{{-2, -5, -7, -6, -3, -2, 4}, {}};
	static const ZwaanHouding RUSTEND{{12, 14, 16, 10, -22, -20, -6}, {}};                               // kop laag tussen de vleugels
	static const ZwaanHouding KOP_ONDER{{-18, -45, -52, -32, 2, 20, 70}, {}};
	static const ZwaanHouding KOP_BOVEN{{-6, -23, -31, -17, -3, 5, 47}, {}};                             // tussen twee happen in
	static const ZwaanHouding POETSEND{{0, 6, 12, 8, 0, -10, -34}, {6, 18, 30, 34, 30, 26, 20}};
	static const ZwaanHouding HOOG{{-10, -15, -17, 8, 28, 11, 9}, {}};
	static const WaterVogel SOORT{"zwaan", 7, ZWAAN_HALS, ZWAAN_SNAVEL, ZWAAN_LANG, ZWAAN_BREED, 6, 2, 1.7, 1.2, 0.42, 1.5, 2.4, 500.0, 0.0,      // ongeveer 2,5 m/s haalt hij zonder te vliegen
		ZWEM, RUSTEND, KOP_ONDER, KOP_BOVEN, POETSEND, HOOG};
	return SOORT;
}

const ZwaanHouding& Zwaan::stand(Doet d) const {
	const WaterVogel& s = WaterVogel::van(soort);
	switch (d) {
		case RUST: return s.rust;
		case EET: return duik > 0.0 ? s.kop_onder : s.kop_boven;
		case POETST: return s.poetst;
		case KIJKT_OP: return s.kijkt_op;
		default: return s.zwemt;
	}
}

void ZwaanHouding::naar(const ZwaanHouding& h, double deel) {
	for (int i = 0; i < 7; i++) {
		omhoog[i] += (h.omhoog[i] - omhoog[i]) * deel;
		opzij[i] += (h.opzij[i] - opzij[i]) * deel;
	}
}

/// Eerst het lijf, dan elk gewricht en het laatst de kop; per bot de drie assen en het nulpunt, net als bij de mensen (wal/lijf.h).
void ZwaanHouding::botten(float* uit, double kijk, const WaterVogel& soort) const {
	Basis draai;
	Vector3 plek;
	const auto schrijf = [&](int bot) {
		const Vector3 k[4] = {draai.kolom(0), draai.kolom(1), draai.kolom(2), plek};
		for (int i = 0; i < 4; i++) {
			uit[bot * 12 + i * 3] = static_cast<float>(k[i].x);
			uit[bot * 12 + i * 3 + 1] = static_cast<float>(k[i].y);
			uit[bot * 12 + i * 3 + 2] = static_cast<float>(k[i].z);
		}
	};
	schrijf(0);
	const int n = soort.gewrichten;
	for (int i = 0; i < n; i++) {
		const double deel = i >= n - 3 ? kijk * (i == n - 1 ? 0.5 : 0.25) : 0.0;      // kijken doet hij met de bovenste helft van zijn hals
		const Vector3 om(soort.hals[i][0], soort.hals[i][1], 0.0);
		const Basis erbij = Basis(Vector3(0, 1, 0), -deg_to_rad(opzij[i] + deel)) * Basis(Vector3(0, 0, 1), deg_to_rad(omhoog[i]));
		plek = plek + draai * (om - erbij * om);
		draai = draai * erbij;
		schrijf(i + 1);
	}
}

}  // namespace vletspel
