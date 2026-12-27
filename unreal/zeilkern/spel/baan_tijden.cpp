// Je beste tijden en sterren per parkoers: bijhouden, en bewaren als een regel tekst.
#include "baan_spel.h"

#include <algorithm>
#include <cstdio>
#include <sstream>

namespace vletspel {

using namespace wedstrijd;

BaanSpel::Score BaanSpel::score(const std::string& id) const {
	const auto i = scores.find(id);
	return i == scores.end() ? Score() : i->second;
}

bool BaanSpel::bewaar() {
	if (voordoen || proef || loop->stand != BaanLoop::BINNEN) return false;
	Score& s = scores[baan().id];
	const bool sneller = s.tijd <= 0.0 || klok() < s.tijd;
	s.sterren = std::max(s.sterren, sterren());
	if (sneller) s.tijd = klok();
	return sneller;
}

std::string BaanSpel::voortgang() const {
	std::string uit;
	char t_[24];
	for (const auto& [id, s] : scores) {
		std::snprintf(t_, sizeof t_, "=%d/%.1f", s.sterren, s.tijd);
		uit += (uit.empty() ? "" : " ") + id + t_;
	}
	return uit;
}

void BaanSpel::lees_voortgang(const std::string& regel) {
	scores.clear();
	std::istringstream in(regel);
	for (std::string stuk; in >> stuk;) {
		const size_t i = stuk.find('=');
		Score s;
		if (i != std::string::npos && std::sscanf(stuk.c_str() + i + 1, "%d/%lf", &s.sterren, &s.tijd) == 2) scores[stuk.substr(0, i)] = {std::clamp(s.sterren, 0, 3), s.tijd};
	}
}

}  // namespace vletspel
