// Cijfers op het grootzeil stempelen.
#include "zeilnummer.h"

#include <algorithm>
#include <cmath>

namespace eigen {

namespace {
constexpr int BREED = 300, HALF = 54;      // beeldpunten: zoveel doek wordt eerst schoongemaakt
constexpr int MIDDEN_Y = 437;
constexpr int MIDDEN_X[2] = {337, 689}, SCHOON[2] = {510, 514};      // SCHOON: een x waar op dezelfde hoogte leeg doek ligt
constexpr int TUSSEN[2] = {34, 20};
constexpr int WIT[3] = {247, 240, 230};
constexpr int MAAT = 1024;
}

bool ZeilCijfers::lees(const std::string& ruw) {
	size_t i = 0;
	std::vector<std::vector<Cijfer>> uit(2, std::vector<Cijfer>(10));
	for (auto& maat : uit) {
		for (Cijfer& c : maat) {
			if (i + 2 > ruw.size()) return false;
			c.b = static_cast<unsigned char>(ruw[i]);
			c.h = static_cast<unsigned char>(ruw[i + 1]);
			const size_t n = static_cast<size_t>(c.b * c.h);
			i += 2;
			if (n == 0 || i + n > ruw.size()) return false;
			c.punten.assign(ruw.begin() + static_cast<long>(i), ruw.begin() + static_cast<long>(i + n));
			i += n;
		}
	}
	if (i != ruw.size()) return false;
	maten = uit;
	return true;
}

void ZeilCijfers::zet(std::vector<uint8_t>& beeld, int breed, int hoog, bool stuurboord, const std::string& nummer) const {
	if (!er() || breed != MAAT || hoog != MAAT || beeld.size() != static_cast<size_t>(MAAT) * MAAT * 4) return;
	const int k = stuurboord ? 1 : 0, mx = MIDDEN_X[k];
	const auto punt = [&](int x, int y) { return beeld.begin() + static_cast<long>(y * breed + x) * 4; };
	for (int y = MIDDEN_Y - HALF; y < MIDDEN_Y + HALF; y++) for (int x = mx - BREED / 2; x < mx + BREED / 2; x++) std::copy_n(punt(SCHOON[k], y), 4, punt(x, y));
	const size_t m = nummer.size() < 4 ? 0 : 1;
	int lang = -TUSSEN[m], h = 0;
	for (const char c : nummer) {
		if (c < '0' || c > '9') return;
		lang += maten[m][static_cast<size_t>(c - '0')].b + TUSSEN[m];
		h = std::max(h, maten[m][static_cast<size_t>(c - '0')].h);
	}
	// het doek ligt gespiegeld op het zeil: van rechts naar links
	int rechts = mx - lang / 2 + lang - 1;
	const int boven = MIDDEN_Y - h / 2;
	for (const char c : nummer) {
		const Cijfer& q = maten[m][static_cast<size_t>(c - '0')];
		for (int y = 0; y < q.h; y++) {
			for (int x = 0; x < q.b; x++) {
				const int a = q.punten[static_cast<size_t>(y * q.b + x)];
				const auto p = punt(rechts - x, boven + y);
				// het beeld staat zoals in Unreal: blauw, groen, rood, dekking
				for (int e = 0; e < 3; e++) p[e] = static_cast<uint8_t>(std::lround((p[e] * (255 - a) + WIT[2 - e] * a) / 255.0));
			}
		}
		rechts -= q.b + TUSSEN[m];
	}
}

}  // namespace eigen
