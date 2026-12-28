// De zwanen in het spel: welk water, welke steigers en welke boten zij zien. Iedere speler heeft bij samen zeilen zijn eigen zwanen.
#include "vlet_binnen.h"
#include "vrij.h"

namespace vletspel {

static constexpr double OM_DE = 330.0;               // m tussen twee groepjes op de vaarroute
static constexpr double VAN_DE_SLUIS = 75.0;         // m: verder dan ze van hun plek gaan, dus nooit door een deur of een sprong in het water

/// Plekken midden op de vaarroute, om de zoveel meter, en niet vlak bij een sluis.
static std::vector<Vector2> langs_route(const route::Vaarroute& r) {
	std::vector<Vector2> uit;
	double nog = 0.0;
	for (size_t i = 1; i < r.lijn.size(); i++) {
		const double lang = r.lijn[i].distance_to(r.lijn[i - 1]);
		for (double d = 0.0; d < lang; d += 5.0) {
			nog -= 5.0;
			const Vector2 p = r.lijn[i - 1] + (r.lijn[i] - r.lijn[i - 1]) * (d / lang);
			if (nog > 0.0 || r.sluizen.ver(p) < VAN_DE_SLUIS) continue;
			uit.push_back(p);
			nog = OM_DE;
		}
	}
	return uit;
}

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
	if (!zwanen.begonnen() && plas.route) water.vaarweg = langs_route(*plas.route);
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
