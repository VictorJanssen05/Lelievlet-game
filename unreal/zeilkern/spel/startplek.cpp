// Beginnen waar je wilt, in de boot die je wilt: een plek uit STARTPLEKKEN (gebied.h), met je zeilboot of met een motorboot.
#include "gebied.h"
#include "ligplaatsen.h"
#include "samen.h"

namespace vletspel {

/// motor: welke van motorboten(), of -1 voor je zeilboot. Met een motorboot ligt je zeilboot zolang aan de steiger.
void VletSpel::begin_op(int plek, int motor) {
	const Startplek& hier = STARTPLEKKEN[plek];
	const bool steiger = hier.soort == Startplek::STEIGER;
	const double koers = deg_to_rad(hier.koers);
	const auto vrij = [&] { const Vector2 p(hier.x, hier.z); return b->samen->doet_mee() ? b->samen->naast(p, koers, 0) : p; };
	if (!b->samen->doet_mee()) for (Binnen::Motorplek& m : b->motorboten) b->leg_motorboot(m);      // een nieuwe tocht: anders drijft de vorige boot hier nog
	if (motor < 0) {
		if (steiger) return zet_start_steiger();
		const Vector2 p = vrij();
		return zet_start(p.x, p.y, hier.koers);
	}
	zet_start_steiger();
	if (motor == 0) motor = b->samen->vrije_rib();
	if (motor < 0 || motor >= static_cast<int>(b->motorboten.size()) || b->motorboten[motor].volgt) {
		b->samen->meld("Die boot is al bezet");
		return;
	}
	Binnen::Motorplek& m = b->motorboten[motor];
	const bool ligplaats = steiger && !m.extra;      // een extra RIB heeft er geen
	if (!ligplaats) b->te_voet = false;      // hij ligt niet naast je: dan stap je niet over de rand, je zit er al in
	b->in_motorboot_stappen(motor);
	if (b->aan_stuur != motor) return;
	b->leg_motorboot(m);
	m.weg = false;
	if (ligplaats) return b->lees_meters();
	const Vector2 p = vrij();
	b->leg_neer(m, p.x, p.y, koers);
	m.boot->vast = false;
	m.vormen_bij = Vector2(1e9, 1e9);
	b->meng_motorboten(1.0, 0.0);
	b->lees_meters();
}

}  // namespace vletspel
