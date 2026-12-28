// Het kaartje tijdens het varen: wanneer het er is, en wie erop staan. Hoe het eruitziet staat in minikaart.cpp.
#include "../boten/vloot.h"
#include "vlet_binnen.h"
#include "samen.h"
#include "helling.h"
#include "klus.h"

namespace vletspel {

/// wissel: klein, groot, uit, en weer klein.
void VletSpel::Binnen::kaart_verder(bool wissel) {
	if (wissel) {
		static const char* const NU[] = {"Kaartje weg", "Kaartje klein", "Kaartje groot"};
		const int stand = (static_cast<int>(wil(KAARTJE)) + 1) % 3;
		zet_voorkeur(KAARTJE, stand);
		meters.bericht = NU[stand];
	}
	if (wil(KAARTJE) > 0.5) minikaart.ververs(env);
}

std::vector<MeterDing> VletSpel::kaartje(double breed) const {
	const bool eigen_kaart = b->bezig() || b->samen->race() || b->klus->bezig(), vol = (b->meters.toon & (TOON_METEN | TOON_GRAFIEKEN)) != 0;      // daar staan dan de cijfers
	if (eigen_kaart || vol || b->film) return {};
	MiniKaart::Boot jij;
	std::vector<MiniKaart::Stip> stippen;
	for (const AndereBoot& a : b->anderen) stippen.push_back({a.boot.plek.x, a.boot.plek.z, vloot()[a.vloot].scherm});
	const Vector3 vlet = b->vlet.pos;
	if (b->te_voet) jij = {b->loper.x, b->loper.z, b->loper.koers};
	else if (b->aan_stuur >= 0) {
		const Vector3 p = b->motorboten[b->aan_stuur].boot->plek();
		jij = {p.x, p.z, b->motorboten[b->aan_stuur].boot->koers()};
	} else jij = {vlet.x, vlet.z, b->vlet.get_compass_heading()};
	if (b->te_voet || b->aan_stuur >= 0) stippen.push_back({vlet.x, vlet.z, vloot()[b->boot_nr].scherm, "Je boot"});      // zo vind je je eigen boot terug
	if (wil(KAARTJE) > 1.5) {      // op het grote kaartje ook waar de motorboten en de sluis liggen
		for (size_t i = 0; i < b->motorboten.size(); i++) {
			const Vector3 p = b->motorboten[i].boot->plek();
			if (!b->motorboten[i].weg && static_cast<int>(i) != b->aan_stuur) stippen.push_back({p.x, p.z, kleur::DIM, b->motorboten[i].naam});
		}
		if (b->plas.route && !b->plas.route->sluizen.lijst.empty()) {      // de eerste sluis vanaf de plas ligt net naast de kaart: dan staat hij op de rand
			const route::Sluis& s = b->plas.route->sluizen.lijst[0];
			const double rand = b->minikaart.rand() - 14.0;
			stippen.push_back({clampf((s.a.x + s.b.x) * 0.5, -rand, rand), clampf((s.a.y + s.b.y) * 0.5, -rand, rand), kleur::BLAUW, "Naar de sluis"});
		}
	}
	return b->minikaart.beeld(breed, static_cast<int>(wil(KAARTJE)), jij, stippen, b->env.wind_vec());
}

}  // namespace vletspel
