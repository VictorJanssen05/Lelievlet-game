// Wanneer je zichtbaar in of uit een open boot stapt (overboord.h): na Enter, bij je eigen boot en bij de RIB, Baldur, Whaly en Animal.
#include "eigen.h"
#include "helling.h"

#include <algorithm>

namespace vletspel {

namespace {
struct Boord { const char* boot; double hoog; };      // m boven het nulpunt van de boot, gemeten aan de romp waar de stuurman zit
constexpr Boord BOORD[] = {{"rib", 0.26}, {"baldur", 0.42}, {"whaly", 0.46}, {"animal", 0.35}};
constexpr double VLET = 0.52, SCHOUW = 0.63;
}

/// Bij een schip met een dek loop je zelf van boord, en wie zwemt klimt er nog zonder beweging in.
void VletSpel::Binnen::begin_overboord(bool uit, int motor) {
	overboord.stop();
	if (loper.zwemt || film) return;
	if (motor >= 0) {
		const MotorBeeld& m = motor_beeld[static_cast<size_t>(motor)];
		const bool open = std::any_of(std::begin(BOORD), std::end(BOORD), [&](const Boord& q) { return m.sleutel == q.boot; });
		if (!open || (uit && !m.mensen)) return;
	}
	overboord_boot = motor;
	overboord.begin(uit);
}

/// Na alle boten en mensen van dit beeld.
void VletSpel::Binnen::teken_overboord(double dt) {
	if (!overboord.bezig()) return;
	const bool uit = overboord.gaat_uit();
	const bool klopt = uit ? te_voet && !loper.zwemt : !te_voet && aan_stuur == overboord_boot;
	if (!klopt || helling->droog()) return overboord.stop();
	Bootrand rand;
	Stand3 boot, zitplek;
	Lijf* zit = nullptr;
	if (overboord_boot < 0) {
		boot = zitplek = stand(beeld.boot);
		const Vector3 f = boot.basis * Vector3(half_lang - half_breed, 0.0, 0.0);
		rand = {Vector2(boot.plek.x - f.x, boot.plek.z - f.z), Vector2(boot.plek.x + f.x, boot.plek.z + f.z), half_breed, schouw ? SCHOUW : VLET};
		zit = mensen.wie[0].lijf.get();
	} else {
		const MotorBeeld& m = motor_beeld[static_cast<size_t>(overboord_boot)];
		const Vorm v = motorboten[static_cast<size_t>(overboord_boot)].vorm();
		boot = stand(m.boot);
		for (const auto& d : m.delen) if (d.man) zitplek = boot * stand(d.stand);
		rand = {v.a, v.b, v.r, 0.4};
		for (const Boord& q : BOORD) if (m.sleutel == q.boot) rand.hoog = q.hoog;
		if (m.mensen) zit = m.mensen->wie[0].lijf.get();
	}
	if (!zit) return overboord.stop();
	const Stand3 wal{draai_y(GD_PI * 0.5 - loper.koers), Vector3(loper.x, loper.y, loper.z)};
	const std::vector<float> nu = overboord.volg(dt, lijf, zit->stand_nu(), zitplek, lijf.stand_nu(), wal, boot, rand, !uit);
	(uit ? lijf : *zit).zet(nu);
}

/// Waar je nu in je boot zit, op de kaart: daar stap je het liefst uit.
Vector2 VletSpel::Binnen::mijn_zitplek() const {
	Stand3 plek = stand(beeld.boot);
	const Lijf* zit = mensen.wie[0].lijf.get();
	if (aan_stuur >= 0) {
		const MotorBeeld& m = motor_beeld[static_cast<size_t>(aan_stuur)];
		plek = stand(m.boot);
		for (const auto& d : m.delen) if (d.man) plek = plek * stand(d.stand);
		zit = m.mensen ? m.mensen->wie[0].lijf.get() : nullptr;
	}
	if (!zit) return {plek.plek.x, plek.plek.z};
	const std::array<double, 3> h = zit->heup_in(zit->stand_nu());
	const Vector3 p = plek * Vector3(h[0], h[1], h[2]);
	return {p.x, p.z};
}

}  // namespace vletspel
