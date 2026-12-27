// De zwanen in het spel: welk water, welke steigers en welke boten zij zien. Iedere speler heeft bij samen zeilen zijn eigen zwanen.
#include "vlet_binnen.h"
#include "vrij.h"

namespace vletspel {

void VletSpel::Binnen::zet_zwanen(const Punt& oog, double dt) {
	if (!vrij->mag || film) return zwanen.leeg();
	Zwanen::Water water;
	water.oever = [this](double x, double z) { return plas.land_sdf(x, z); };
	water.hoogte = [this](double x, double z) { return plas.water_y(env, x, z, beeld.tijd) + (aan_stuur >= 0 ? motorboten[aan_stuur].hek : hek).hoogte(x, z); };
	water.palen = [this](const Vector2& p, double ruim, std::vector<Vector2>& uit) {
		for (const Vorm& v : vormen) {
			const Vector2 ab = v.b - v.a;
			const double l2 = ab.dot(ab), t = l2 > 0.0 ? clampf((p - v.a).dot(ab) / l2, 0.0, 1.0) : 0.0;
			const Vector2 q = v.a + ab * t;
			const double ver = p.distance_to(q);
			if (ver < ruim + v.r) uit.push_back(ver > 1e-6 ? q + (p - q) * (minf(v.r, ver) / ver) : q);
		}
	};
	if (!zwanen.begonnen()) zwanen.begin(water, plas.vertrek, Plas::MAAT * 0.42, 20261227u);
	std::vector<Zwanen::Boot> boten;
	const auto boot = [&](const Houding& h, double half, double breed) {
		const Vector2 voor(h.x.x, h.x.z);
		boten.push_back({Vector2(h.plek.x, h.plek.z), voor.length() > 1e-6 ? voor.normalized() : Vector2(1.0, 0.0), half, breed, {}});
	};
	boot(beeld.boot, 2.8, 1.0);
	for (size_t m = 0; m < motorboten.size(); m++) if (!motorboten[m].weg) boot(motor_beeld[m].boot, (motorboten[m].voor - motorboten[m].achter) * 0.5, motorboten[m].breed);
	for (const AndereBoot& a : anderen) boot(a.boot, 2.8, 1.0);
	zwanen.verder(water, boten, Vector2(oog.x, oog.z), dt);
}

const std::vector<ZwaanBeeld>& VletSpel::zwanen() const { return b->zwanen.beeld(); }

}  // namespace vletspel
