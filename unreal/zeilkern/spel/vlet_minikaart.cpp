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

/// Waar jij bent: te voet, in een motorboot of in je vlet.
Vector2 VletSpel::Binnen::hier() const {
	if (te_voet) return Vector2(loper.x, loper.z);
	const Vector3 p = aan_stuur >= 0 ? motorboten[aan_stuur].boot->plek() : vlet.pos;
	return Vector2(p.x, p.z);
}

std::vector<MeterDing> VletSpel::kaartje(double breed) const {
	const bool eigen_kaart = b->bezig() || b->samen->race() || b->klus->bezig(), vol = (b->meters.toon & (TOON_METEN | TOON_GRAFIEKEN)) != 0;      // daar staan dan de cijfers
	if (eigen_kaart || vol || b->film) return {};
	MiniKaart::Boot jij;
	std::vector<MiniKaart::Stip> stippen;
	if (b->samen->aan()) {
		for (const net::Speler& s : b->samen->klant.spelers) if (const auto p = b->samen->waar(s.id)) stippen.push_back({p->x, p->y, b->samen->kleur_van(s.boot), s.naam});
	} else for (const AndereBoot& a : b->anderen) stippen.push_back({a.boot.plek.x, a.boot.plek.z, vloot()[a.vloot].scherm, ""});
	const Vector2 hier = b->hier();
	jij = {hier.x, hier.y, b->te_voet ? b->loper.koers : b->aan_stuur >= 0 ? b->motorboten[b->aan_stuur].boot->koers() : b->vlet.get_compass_heading()};
	if (b->te_voet || b->aan_stuur >= 0) stippen.push_back({b->vlet.pos.x, b->vlet.pos.z, vloot()[b->boot_nr].scherm, ""});      // zo vind je je eigen boot terug
	return b->minikaart.beeld(breed, static_cast<int>(wil(KAARTJE)), jij, stippen, b->env.wind_vec());
}

}  // namespace vletspel
