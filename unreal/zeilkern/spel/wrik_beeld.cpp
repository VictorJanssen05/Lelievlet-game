// Wanneer er iemand staat te wrikken: jij, met je zeilen neer en los van de kant, en de stuurlui van andere boten (wrikker.h).
#include "helling.h"

namespace vletspel {

namespace {
using Dicht = const std::vector<float>*;
}

void VletSpel::Binnen::teken_wrikken(double dt) {
	const bool aan = !film && !te_voet && aan_stuur < 0 && vast == 0 && sleper < 0 && !helling->droog() && ja(invoer["wrikstand"]) && maxf(vlet.main_hoist, vlet.jib_hoist) < 0.05 && !overboord.bezig();
	wrikker.duik(plat);
	wrikker.volg(dt, schouw, aan, invoer["wrik"], beeld.roer);
	if (!wrikker.bezig()) return;
	beeld.deel[RIEM] = houding(wrikker.riem());
	if (te_voet || aan_stuur >= 0) return;
	const auto& maat = houdingen.boot[schouw ? 1 : 0].maat[0];
	const Dicht dicht[2] = {&maat[1], &maat[0]};      // aan stuurboord houdt de fokkenmaat de schoot links vast, aan bakboord rechts
	Lijf& wie = *mensen.wie[0].lijf;
	wie.zet(wrikker.sta(dt, lijf, wie.stand_nu(), dicht));
}

void VletSpel::Binnen::wrik_ander(AndereBoot& uit, double dt) {
	if (!uit.wrikt && !uit.wrikker) return;
	if (!uit.wrikker) uit.wrikker = std::make_shared<Wrikker>();
	Wrikker& w = *uit.wrikker;
	w.duik(uit.plat);
	w.volg(dt, uit.schouw, uit.wrikt && uit.bemand, uit.wrik, 0.0);
	uit.riem = houding(w.riem());
	if (!w.bezig()) {
		uit.wrikker.reset();
		return;
	}
	const auto& maat = houdingen.boot[uit.schouw ? 1 : 0].maat[0];
	const Dicht dicht[2] = {&maat[1], &maat[0]};
	Lijf& wie = *uit.mensen->wie[0].lijf;
	wie.zet(w.sta(dt, lijf, wie.stand_nu(), dicht));
}

}  // namespace vletspel
