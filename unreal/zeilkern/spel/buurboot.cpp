// Welke andere boot met mensen erin het dichtst bij een boot is: daar kijkt de bemanning naar, en iemand zwaait (bemanning.cpp).
#include "bemanning.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double ZELF = 1.0;      // m: wie zo dichtbij is, is deze boot zelf
}

void VletSpel::Binnen::zoek_buur(Gevoel& g, const Houding& boot) const {
	const auto kijk = [&](const Punt& p) {
		const double x = p.x - boot.plek.x, z = p.z - boot.plek.z, ver = std::hypot(x, z);
		if (ver >= g.ver || ver < ZELF) return;
		g.ver = ver;
		g.buur = {(x * boot.x.x + z * boot.x.z) / ver, (x * boot.y.x + z * boot.y.z) / ver, (x * boot.z.x + z * boot.z.z) / ver};
	};
	if (!te_voet && aan_stuur < 0) kijk(beeld.boot.plek);
	for (const AndereBoot& a : anderen) if (a.bemand && !a.kaal) kijk(a.boot.plek);
	for (size_t i = 0; i < motorboten.size(); i++) {
		const Motorplek& m = motorboten[i];
		if (m.weg || (static_cast<int>(i) != aan_stuur && !m.volgt)) continue;
		const Vector3 p = m.boot->plek();
		kijk({p.x, p.y, p.z});
	}
}

}  // namespace vletspel
