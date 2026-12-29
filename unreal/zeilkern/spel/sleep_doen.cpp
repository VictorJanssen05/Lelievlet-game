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
		const auto& links = b.motorboten[static_cast<size_t>(motor)].sleep.links;
		if (achter_wie(MOTOR + motor) >= 0) zeg = los_van(motor);
		else if (const Keus k = kies(motor, true); k.id >= 0) zeg = haak(k.motor, k.id);
		else if (links.empty() && !leeg(motor)) zeg = los(motor);
		else if (links.empty()) zeg = NIETS;
		else {
			zeg = "Je gooide " + naam(links.back().id) + " los";
			laat_los(links.back().id);
		}
	} else if (b.te_voet) zeg = "Slepen begint in een boot";
	else if (b.sleper >= 0 && hulp.doet != Hulp::SLEEPT) {
		laat_los(EIGEN);
		zeg = "Sleep losgegooid";
	} else if (const Keus k = hulp.doet == Hulp::WEG || hulp.doet == Hulp::GAAT || !leeg(ZEIL) ? kies(ZEIL, false) : Keus(); k.id >= 0) zeg = haak(k.motor, k.id);
	else if (!leeg(ZEIL)) wiel(2);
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
	const auto& links = lijnen(ZEIL).links;
	if (wat == 1) {
		const Keus k = kies(ZEIL, true);
		zeg = k.id >= 0 ? haak(k.motor, k.id) : NIETS;
	} else if (links.empty()) zeg = los(ZEIL);
	else {
		zeg = "Je gooide " + naam(links.back().id) + " los";
		laat_los(links.back().id);
	}
}

}  // namespace vletspel
