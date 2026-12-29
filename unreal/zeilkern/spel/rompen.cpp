// Kiest de dichtstbijzijnde rompen en zet ze in de tabel voor het watermateriaal. Uitleg staat in rompen.h.
#include "rompen.h"

#include <algorithm>

#include "vlet_spel.h"

namespace vletspel {

namespace {
const char* const VORMEN[] = {"vlet", "schouw", "baldur", "whaly", "animal", "thor", "rib", "avontuur", "aphrodite", "jeugd", "sloep"};      // de volgorde in rompatlas.png
constexpr double ZICHT = 150.0;      // m, verder weg zie je het water in een boot niet
}  // namespace

int Rompen::vorm(const std::string& soort) {
	int i = 0;
	for (const char* v : VORMEN) {
		if (soort == v) return i;
		i++;
	}
	return -1;
}

void Rompen::begin(double x, double z) {
	x0 = x;
	z0 = z;
	lijst.clear();
}

void Rompen::erbij(int vorm, const Houding& b, const RompVak& v) {
	const double dx = b.plek.x - x0, dz = b.plek.z - z0, ver = dx * dx + dz * dz;
	if (vorm < 0 || v.breedte <= 0.0 || ver > ZICHT * ZICHT) return;
	const double w[RIJEN * 4] = {dx, b.plek.y, dz, 1.0, b.x.x, b.x.y, b.x.z, static_cast<double>(vorm), b.y.x, b.y.y, b.y.z, v.breedte, b.z.x, b.z.y, b.z.z, 0.0, v.x0, v.y0, 1.0 / v.w, 1.0 / v.h};
	Romp r;
	r.ver = ver;
	for (int i = 0; i < RIJEN * 4; i++) r.w[i] = static_cast<float>(w[i]);
	lijst.push_back(r);
}

const std::vector<float>& Rompen::klaar() {
	std::sort(lijst.begin(), lijst.end(), [](const Romp& a, const Romp& b) { return a.ver < b.ver; });
	uit.assign(static_cast<size_t>(MAX) * RIJEN * 4, 0.0f);
	for (size_t i = 0; i < lijst.size() && i < static_cast<size_t>(MAX); i++) {
		for (size_t r = 0; r < static_cast<size_t>(RIJEN); r++) std::copy(lijst[i].w + r * 4, lijst[i].w + r * 4 + 4, uit.begin() + static_cast<std::ptrdiff_t>((r * MAX + i) * 4));
	}
	return uit;
}

}  // namespace vletspel
