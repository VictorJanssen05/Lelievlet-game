// Uitleg staat in kiezer.h.
#include "kiezer.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double PER_M = 0.12, BLIJFT = 0.2;      // een meter verder telt als zoveel rad opzij; en zoveel beter moet een ander punt zijn
constexpr double ZELFDE = 0.35;                   // m: dichter bij elkaar is hetzelfde punt
double vlak(const Vector3& a, const Vector3& b) { return std::hypot(a.x - b.x, a.z - b.z); }
}  // namespace

int Kiezer::kies(const std::vector<Vector3>& punten, const Vector3& ik, const double* kijk, int stap) {
	int hier = -1;
	double dicht = ZELFDE;
	for (size_t i = 0; er && i < punten.size(); i++) if (const double d = vlak(punten[i], was); d < dicht) dicht = d, hier = static_cast<int>(i);
	if (hier < 0) zelf = false;
	const auto hoek = [&](int i) { return std::atan2(punten[static_cast<size_t>(i)].z - ik.z, punten[static_cast<size_t>(i)].x - ik.x); };      // met de klok mee
	int uit = -1;
	double best = 1e9;
	if (stap != 0 && hier >= 0) {
		for (int i = 0; i < static_cast<int>(punten.size()); i++) {
			if (i == hier) continue;
			double om = std::fmod((hoek(i) - hoek(hier)) * stap + 2.0 * GD_TAU, GD_TAU);
			if (om < 1e-9) om = i * stap > hier * stap ? 1e-9 : GD_TAU;      // recht achter elkaar
			if (om < best) best = om, uit = i;
		}
		if (uit < 0) uit = hier;
		zelf = true;
	} else if (zelf) uit = hier;
	else {
		const Vector2 heen = kijk ? Vector2(-std::cos(*kijk), std::sin(*kijk)) : Vector2();
		for (int i = 0; i < static_cast<int>(punten.size()); i++) {
			const Vector3& p = punten[static_cast<size_t>(i)];
			const double d = vlak(p, ik);
			double hoe = (kijk ? std::acos(clampf(((p.x - ik.x) * heen.x + (p.z - ik.z) * heen.y) / maxf(d, 0.01), -1.0, 1.0)) : 0.0) + PER_M * d;
			if (i == hier) hoe -= BLIJFT;
			if (hoe < best) best = hoe, uit = i;
		}
	}
	er = uit >= 0;
	if (er) was = punten[static_cast<size_t>(uit)];
	return uit;
}

}  // namespace vletspel
