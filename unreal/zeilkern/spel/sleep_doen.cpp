// Wat de speler met de sleeplijn doet: de knop en het keuzewiel, en een lijn die achter een paal klem zit (slepen.h).
#include "langszij.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double KLEM_S = 4.0, KLEM_N = 500.0, KLEM_V = 0.3, OVERHEEN_S = 3.0;      // s, N en m/s: zo zit een boot klem achter een paal, en s dat zijn lijn eroverheen hangt
const char* const NIETS = "Geen boot dichtbij. Vaar er vlak voor of vlak achter";
}

/// De knop voor een boot erbij. Losgooien doet hij niet: dat is de andere, en die houd je in.
void VletSpel::Binnen::Slepen::bedien() {
	const int id = ik();
	std::string& zeg = b.meters.bericht;
	if (id < 0) zeg = "Slepen begint in een boot";
	else if (id != EIGEN) wiel(zoek_overnemer(id) >= 0 ? 6 : 1);
	else if (hulp.doet == Hulp::SLEEPT || hulp.doet == Hulp::KOMT) zeg = roep_hulp();
	else if (const Keus k = achter_wie(EIGEN) >= 0 ? Keus() : kies(EIGEN, false); k.id >= 0) zeg = haak(k.voor, k.id);
	else if (!leeg(EIGEN) || achter_wie(EIGEN) >= 0) wiel(1);
	else zeg = roep_hulp();
}

/// Uit het keuzewiel. 1: wat er het dichtst bij ligt aan een lijn, ook als het vastligt; 2: de laatste boot van de sleep los; 3: langszij vast of los;
/// 4: de sleep los; 5: los van wie jou sleept; 6: de sleep overgeven.
void VletSpel::Binnen::Slepen::wiel(int wat) {
	std::string& zeg = b.meters.bericht;
	const int id = ik();
	if (wat == 3) {      // langszij vast of los
		if (!b.te_voet) zeg = b.langszij->wiel(b.aan_stuur >= 0 ? MOTOR + b.aan_stuur : static_cast<int>(EIGEN));
		return;
	}
	if (id < 0) return;
	if (wat == 2) zeg = los_achterste(id);
	else if (wat == 4) zeg = los(id);
	else if (wat == 5) zeg = achter_wie(id) >= 0 ? los_van(id) : NIETS;
	else if (wat == 6) {
		const int daar = zoek_overnemer(id, true);
		geef_licht = true;
		zeg = daar >= 0 ? geef_over(id, daar) : "Geen schip dichtbij om je sleep aan te geven";
	}
	else {
		const Keus k = kies(id, true);
		zeg = k.id >= 0 ? haak(k.voor, k.id) : NIETS;
	}
}

/// Midden in een sleep kan niemand een lijn vrij sturen die achter een paal haakt. Zit de boot zo een paar tellen klem, dan tilt de bemanning de lijn
/// over de paal heen. De voorste lijn blijft haken: daar stuurt de sleper zelf omheen.
void VletSpel::Binnen::Slepen::til_over(int voor, const Vector3& v, boten::Sleep& nu) {
	boten::Sleep::Link& l = nu.links[0];
	double& t = klem[voor];
	if (t >= 0.0) t = l.om.haakt() > 0 && l.f > KLEM_N && std::hypot(v.x, v.z) < KLEM_V ? t + STAP : 0.0;
	else t = minf(t + STAP, 0.0);
	if (t > KLEM_S) t = -OVERHEEN_S;
	if (t >= 0.0) return;
	l.om.vergeet();
	nu.palen = nullptr;
}

}  // namespace vletspel
