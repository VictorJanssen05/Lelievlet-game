// Wat de speler met de sleeplijn doet: de knop en het keuzewiel (slepen.h).
#include "langszij.h"
#include "slepen.h"

namespace vletspel {

namespace {
const char* const NIETS = "Geen boot dichtbij. Vaar er vlak voor of vlak achter";
}

void VletSpel::Binnen::Slepen::bedien() {
	std::string& zeg = b.meters.bericht;
	int motor = b.aan_stuur;
	if (motor < 0 && b.te_voet) {
		const Motorplek* m = b.schip();
		if (m && m->dek->aan_boord) motor = static_cast<int>(m - b.motorboten.data());
	}
	if (motor >= 0) {
		const int ik = MOTOR + motor;
		if (achter_wie(ik) >= 0) zeg = los_van(ik);
		else if (const Keus k = kies(ik, true); k.id >= 0) zeg = haak(k.voor, k.id);
		else zeg = leeg(ik) ? NIETS : los_achterste(ik);
	} else if (b.te_voet) zeg = "Slepen begint in een boot";
	else if (b.sleper >= 0 && hulp.doet != Hulp::SLEEPT) zeg = los_van(EIGEN);
	else if (const Keus k = hulp.doet == Hulp::WEG || hulp.doet == Hulp::GAAT || !leeg(EIGEN) ? kies(EIGEN, false) : Keus(); k.id >= 0) zeg = haak(k.voor, k.id);
	else if (!leeg(EIGEN)) wiel(2);
	else zeg = roep_hulp();
}

/// Uit het keuzewiel van je zeilboot: 1 wat er het dichtst bij ligt aan een lijn, ook als het vastligt; 2 de sleep los, de laatste eerst.
void VletSpel::Binnen::Slepen::wiel(int wat) {
	std::string& zeg = b.meters.bericht;
	if (wat == 3) {      // langszij vast of los
		const int ik = b.aan_stuur >= 0 ? MOTOR + b.aan_stuur : EIGEN;
		if (!b.te_voet) zeg = b.langszij->vast(ik) || ik == EIGEN ? b.langszij->los(ik) : b.langszij->maak_vast(b.aan_stuur, b.langszij->zoek(b.aan_stuur));
		return;
	}
	if (b.te_voet || b.aan_stuur >= 0) return;
	if (wat == 1) {
		const Keus k = kies(EIGEN, true);
		zeg = k.id >= 0 ? haak(k.voor, k.id) : NIETS;
	} else zeg = los_achterste(EIGEN);
}

}  // namespace vletspel
