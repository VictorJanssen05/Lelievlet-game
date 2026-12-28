// Iemand die zit steekt zijn arm op en zwaait, met de arm van iemand die echt zwaait. De rest van zijn lijf blijft zitten.
#include <algorithm>
#include <cmath>

#include "lijf.h"
#include "../bron/gd.h"
#include "lijf_reken.h"

namespace vletspel {

using namespace lijf_reken;

namespace {
constexpr double OP = 0.45;      // s om zijn arm op te steken, en om hem weer neer te leggen
}

double Lijf::groet(int kant, double t, uint32_t wie, double sterk) {
	if (!gebaren || scharnier.empty() || !arm[kant].er) return 0.0;
	const std::vector<int>& l = gebaren->van(Gebaren::ZWAAI, false);
	const int klem_nr = l[wie % l.size()];
	const double duur = gebaren->klemmen[static_cast<size_t>(klem_nr)].duur;
	if (t <= 0.0 || t >= duur) return duur;
	const double f = sterk * zeil::smoothstep(0.0, OP, t) * (1.0 - zeil::smoothstep(duur - OP, duur, t));
	Botten zo;
	const auto hoog = [&](int k) { return punt(&zo[static_cast<size_t>(arm[k].hand) * PER_BOT], arm[k].pols)[1]; };
	gebaren->botten(gebaren->op(klem_nr, duur * 0.5, false), vingers(), zo);
	const int zwaait = hoog(0) > hoog(1) ? 0 : 1;      // met welke hand hij in de opname zwaait
	gebaren->botten(gebaren->op(klem_nr, t, zwaait != kant), vingers(), zo);
	const Botten eerst = nu;
	for (int nr = arm[kant].hand - 3; nr < arm[kant].hand + 5; nr++) {      // van zijn schouder tot zijn vingers, elk bot ten opzichte van het vorige
		const size_t b = static_cast<size_t>(nr) * PER_BOT, o = static_cast<size_t>(OUDER[nr]) * PER_BOT;
		float van_[PER_BOT], naar_[PER_BOT], mix[PER_BOT];
		los_van(&eerst[o], &eerst[b], van_);
		los_van(&zo[o], &zo[b], naar_);
		draai_naar(van_, naar_, f, mix);
		vast_aan(&nu[o], mix, &nu[b]);
		for (size_t k = 9; k < 12; k++) nu[b + k] = 0.0f;
		const P3 hier = punt(&nu[o], scharnier[static_cast<size_t>(nr)]), nog = punt(&nu[b], scharnier[static_cast<size_t>(nr)]);
		for (size_t k = 0; k < 3; k++) nu[b + 9 + k] = static_cast<float>(hier[k] - nog[k]);
	}
	oud = true;
	return duur;
}

}  // namespace vletspel
