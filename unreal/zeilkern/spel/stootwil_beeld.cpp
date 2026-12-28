// Wie welke stootwil over het boord tilt (stootwillen.h): de fokkenmaat de voorste, wie op de middelste bank zit de achterste. Met zijn vieren neemt daar ieder zijn eigen kant.
#include "helling.h"

namespace vletspel {

void VletSpel::Binnen::teken_stootwillen(double dt) {
	const int aantal = nieuw.aan_boord, kant = beeld.kant == 1 ? 1 : 0, midden = middelste();
	const auto klus = [&](int wie, std::vector<int> wil) {
		Stootwillen::Klus k{wie, false, std::move(wil)};
		if (wie < 0) return k;
		const Overstap& gang = mensen.gang(wie);
		const bool lijn = wie < 3 && sluis_hand[wie - 1].f > 0.0;
		k.mag = !lijn && !roeier.bezig() && !gang.onderweg() && gang.bij_mast() <= 0.0 && gang.duikt() < 0.1 && gang.hangt() < 0.3 && !(hozer.bezig() && hozer.wie == wie) && !(zwaardhand.bezig() && zwaardhand.wie == wie);
		return k;
	};
	const bool iemand = !film && !schouw && stoot != 0 && aan_stuur < 0 && aantal > 1 && !helling->droog();
	const bool vier = aantal == Bemanning::PLEKKEN;
	stootwillen.volg(dt, stoot == 1, {klus(iemand ? 1 : -1, {2 + kant, 3 - kant}),      // eerst die naast hem hangt
		klus(iemand && aantal > 2 ? vier ? 5 - midden : midden : -1, vier ? std::vector<int>{kant} : std::vector<int>{kant, 1 - kant}),
		klus(iemand && vier ? midden : -1, vier ? std::vector<int>{1 - kant} : std::vector<int>())});
	for (int i = 0; i < Stootwillen::AANTAL; i++) {
		Houding& h = beeld.deel[STOOTWIL + i];
		const std::array<double, 3> p = stootwillen.plek(i);
		h = houding({Basis(), Vector3(p[0], p[1], p[2])});
		h.zichtbaar = !schouw && stoot != 0 && nieuw.deel[STOOTWIL + i].zichtbaar;
	}
	if (!iemand) return;
	const auto& maat = houdingen.boot[0].maat[0];
	for (int k = 0; k < Stootwillen::KLUSSEN; k++) {
		if (!stootwillen.bezig(k) || stootwillen.wie(k) < 0) continue;
		const Opvarende& o = mensen.wie[static_cast<size_t>(stootwillen.wie(k))];
		if (o.zichtbaar) o.lijf->zet(stootwillen.til(dt, k, lijf, o.lijf->stand_nu(), {&maat[1], &maat[0]}));
	}
}

}  // namespace vletspel
