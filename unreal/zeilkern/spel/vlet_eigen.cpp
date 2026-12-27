// VletSpel aan je profiel: jouw zeiler en jouw eigen vlet (eigen/eigen_staat.h).
#include "eigen.h"

namespace vletspel {

bool VletSpel::Binnen::Eigen::vaart() const { return p.vlet.er && b.vloot == &boten::DE_PLAS && b.boot_nr == p.vlet.plek; }

const eigen::Profiel& VletSpel::profiel(int* versie) const {
	if (versie) *versie = b->eigen->versie;
	return b->eigen->p;
}
std::string VletSpel::profiel_tekst() const { return eigen::profiel_tekst(b->eigen->p); }
bool VletSpel::zet_profiel(const std::string& tekst) {
	if (!eigen::lees_profiel(tekst, b->eigen->p)) return false;
	b->eigen->veranderd();
	return true;
}

}  // namespace vletspel
