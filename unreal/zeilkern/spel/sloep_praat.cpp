// Uitleg staat in sloep_praat.h.
#include "sloep_praat.h"

#include <algorithm>

namespace vletspel {

namespace {
const std::vector<const char*> SCOUTS = {
	"Hé scouts, waar zijn jullie zwemvesten?",
	"Moeten die kinderen geen zwemvest aan?",
	"Mooi bootje! Nu nog zwemvesten.",
	"Zonder zwemvest? Dat zou ik niet doen!",
	"Weet jullie leiding dat er geen zwemvesten aan boord zijn?",
	"Wij hebben er nog wel een over, hoor!",
	"Als er straks eentje in valt, zeg ik niks.",
	"Goed gezeild! Maar trek een zwemvest aan.",
	"Dat water is koud, jongens. Zwemvest aan!",
	"Onze hond heeft er wel een aan!",
	"Kunnen jullie allemaal wel zwemmen?",
	"Een zwemvest staat ook heel stoer, hoor!"};
const std::vector<const char*> ZWEMT = {
	"Zie je wel! Daarom dus een zwemvest!",
	"Daar ligt er een in. Wat zei ik nou?",
	"Gaat het? Met een zwemvest dreef je nu lekker!"};
const std::vector<const char*> SLUIS = {
	"Ook in de sluis hoort een zwemvest aan!",
	"We hebben toch even. Trek maar vast een zwemvest aan!",
	"Wachten jullie ook? Tijd zat voor een zwemvest!"};
constexpr double DUURT = 5.0, ADEM = 5.0, ADEM_BIJ = 6.0;      // s
constexpr double KLAAR = 75.0;                                 // s zonder iets te zeggen na de laatste zin
}

uint32_t SloepPraat::gooi(uint32_t n) {
	lot = lot * 1664525u + 1013904223u;
	return (lot >> 12) % n;
}

void SloepPraat::kies(const std::vector<const char*>& uit, int begin) {
	int i = static_cast<int>(gooi(static_cast<uint32_t>(uit.size())));
	for (size_t k = 0; k < uit.size() && std::find(net.begin(), net.end(), begin + i) != net.end(); k++) i = (i + 1) % static_cast<int>(uit.size());
	zin = uit[static_cast<size_t>(i)];
	nr = begin + i + 1;
	net.push_back(begin + i);
	if (net.size() > 8) net.erase(net.begin());
}

void SloepPraat::zet(int nummer, int wie) {
	zin.clear();
	nr = nummer;
	spreker = wie;
	const std::vector<const char*>& uit = nr > 200 ? SLUIS : nr > 100 ? ZWEMT : SCOUTS;
	const int i = (nr - 1) % 100;
	if (nr > 0 && i < static_cast<int>(uit.size())) zin = uit[static_cast<size_t>(i)];
	tijd = zin.empty() ? 0.0 : DUURT;      // neem jij het over, dan stopt hij vanzelf
}

void SloepPraat::stap(double dt, const Ziet& z, int mensen) {
	if (tijd > 0.0) {
		tijd -= dt;
		if (tijd <= 0.0) zin.clear();
		return;
	}
	rust -= dt;
	if (rust > 0.0 || mensen < 1 || !(z.scouts || z.zwemt)) return;
	if (gezegd >= PER_KEER) gezegd = 0;
	if (z.zwemt) kies(ZWEMT, 100);
	else if (z.sluis && gooi(2) == 0) kies(SLUIS, 200);
	else kies(SCOUTS, 0);
	spreker = mensen > 1 ? (spreker + 1 + static_cast<int>(gooi(static_cast<uint32_t>(mensen - 1)))) % mensen : 0;      // steeds een ander
	tijd = DUURT;
	rust = ++gezegd >= PER_KEER ? KLAAR : ADEM + ADEM_BIJ * gooi(100) / 100.0;
}

}  // namespace vletspel
