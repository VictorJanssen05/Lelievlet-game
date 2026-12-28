// Roepen bij samen zeilen: wat jij kiest gaat naar de server, en wat een ander roept staat even bij zijn naam en onder in beeld.
#include "roepen.h"
#include "samen.h"

namespace vletspel {

namespace {
constexpr double STAAT_ER = 6.0;      // s
}

/// Voor de rekenstappen, na voor().
void VletSpel::Binnen::Samen::roep(double dt, const Invoer& in) {
	if (!aan()) return roep_keus.dicht();
	const int gekozen = roep_keus.volg(dt, in.roepen), nr = in.roep > 0 ? in.roep - 1 : gekozen;
	if (nr >= 0 && nr < ROEP_ZINNEN) {
		roep_keus.dicht();
		if (klant.spelers.size() < 2) melding = "Er is nog niemand die je hoort";
		else klant.wens({net::Wens::ROEP, nr, 0.0, 0.0, 0});
	}
	for (; !klant.geroepen.empty(); klant.geroepen.pop_front()) {
		const auto [id, zin] = klant.geroepen.front();
		const net::Speler* s = klant.zoek(id);
		if (!s || zin >= ROEP_ZINNEN) continue;      // een nieuwere zin die wij nog niet kennen
		const std::string tekst = ROEPEN_LIJST[zin].zin;
		if (id == klant.welkom.id) {
			melding = "Je roept: " + tekst;
			continue;
		}
		melding = s->naam + " roept: " + tekst;
		for (Ander& a : anderen) if (a.id == id) {
			a.roept = tekst;
			a.roept_tot = beeld_nu + STAAT_ER;
		}
	}
	for (Ander& a : anderen) if (beeld_nu > a.roept_tot) a.roept.clear();
}

}  // namespace vletspel
