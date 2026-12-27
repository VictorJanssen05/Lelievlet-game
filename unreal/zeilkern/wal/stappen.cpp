// Per rondje van de benen zet je twee voeten neer: aan het begin en halverwege.
#include "stappen.h"

namespace vletspel {

static constexpr double SPRONG = 0.75, RENNEN = 0.6, LOPEN = 0.42, SLUIPEN = 0.25;      // hoe hard
static constexpr double STIL = 0.15, REN_VANAF = 3.2;                                   // m/s

void Stappen::stap(const Loper& loper, const Lijf& lijf, const Loopkaart& kaart, bool kade) {
	const LijfStand s = loper.stand();
	const int nu = lijf.rondje() < 0.5 ? 0 : 1;
	const bool landt = s.soort == LijfStand::LANDEN, geland = landt && !stond;
	const bool stap = s.soort == LijfStand::GANG && s.vaart > STIL && nu != voet;
	voet = nu;
	stond = landt;
	sterkte = geland ? SPRONG : !stap ? 0.0 : s.buk > 0.5 ? SLUIPEN : s.vaart > REN_VANAF ? RENNEN : LOPEN;
	waarop = loper.op_dek ? Ondergrond::HOUT : !kaart.vloer(loper.x, loper.z) ? Ondergrond::GRAS : kade ? Ondergrond::STEEN : Ondergrond::HOUT;
}

}  // namespace vletspel
