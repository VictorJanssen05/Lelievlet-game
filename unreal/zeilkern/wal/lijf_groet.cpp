// Iemand die zit steekt zijn arm op en zwaait, met de arm van iemand die echt zwaait. De rest van zijn lijf blijft zitten.
#include <algorithm>
#include <cmath>
#include <iterator>

#include "lijf.h"
#include "../bron/gd.h"
#include "lijf_reken.h"

namespace vletspel {

using namespace lijf_reken;

namespace {
constexpr double OP = 0.45;      // s om zijn arm op te steken, en om hem weer neer te leggen
/// Stukken uit de opnames van juichen: welke, vanaf waar en hoelang (s).
struct Stuk { int opname; double van, duur; };
constexpr Stuk SAMEN[] = {{1, 0.7, 2.4}, {2, 0.8, 3.6}, {1, 10.1, 3.0}, {0, 11.7, 2.6}, {1, 5.8, 2.2}};      // twee armen omhoog, of klappen
constexpr Stuk EEN[] = {{1, 2.7, 2.2}, {1, 7.9, 1.7}, {1, 10.1, 2.8}};                                       // een vuist in de lucht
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
	arm_uit(zo, kant, f);
	return duur;
}

/// Zijn arm zoals in die houding, van zijn schouder tot zijn vingers.
void Lijf::arm_uit(const std::vector<float>& zo, int kant, double f) {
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
}

double Lijf::juich(const bool (&vrij)[2], double t, uint32_t wie) {
	if (!gebaren || scharnier.empty() || (!vrij[0] && !vrij[1])) return 0.0;
	const bool twee = vrij[0] && vrij[1];
	const Stuk& s = twee ? SAMEN[wie % std::size(SAMEN)] : EEN[wie % std::size(EEN)];
	const std::vector<int>& l = gebaren->van(Gebaren::JUICH, false);
	if (t <= 0.0 || t >= s.duur || static_cast<size_t>(s.opname) >= l.size()) return s.duur;
	const double f = zeil::smoothstep(0.0, OP, t) * (1.0 - zeil::smoothstep(s.duur - OP, s.duur, t));
	Botten zo;
	gebaren->botten(gebaren->op(l[static_cast<size_t>(s.opname)], s.van + t, twee ? wie % 2 == 1 : vrij[0]), vingers(), zo);      // in de opname is het zijn rechterarm
	for (int kant = 0; kant < 2; kant++) if (vrij[kant] && arm[kant].er) arm_uit(zo, kant, f);
	return s.duur;
}

}  // namespace vletspel
