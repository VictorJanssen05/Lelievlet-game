// De loopkaart inlezen en opzoeken wat er op een plek ligt, met dezelfde regels als walker.gd (wal_op).
#include "loopkaart.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace vletspel {

namespace {
constexpr double WADEN = -0.45;      // m, tot hier kun je bij een strandje staan
constexpr double LEUNING = 0.25, AAN_WAL = 0.6;      // m: zo dik telt een leuning; zo ver van de kade begint hij; in het midden sluiten de leuningen op elkaar aan
constexpr double ONBEKEND = -2.0;                    // m: buiten de kaart telt alles zonder vakje als diep water
int32_t nummer(int x, int z) { return x * 4096 + z; }
}

bool Loopkaart::lees(const std::string& bin) {
	const size_t land = static_cast<size_t>(N) * N * 2, per = 4 + static_cast<size_t>(TEGEL) * TEGEL * 2;
	if (bin.size() < land + 4) return false;
	int32_t aantal = 0;
	std::memcpy(&aantal, bin.data() + land, 4);
	if (aantal < 0 || bin.size() != land + 4 + static_cast<size_t>(aantal) * per) return false;
	grond.resize(static_cast<size_t>(N) * N);
	std::memcpy(grond.data(), bin.data(), land);
	tegels.clear();
	const char* p = bin.data() + land + 4;
	for (int32_t i = 0; i < aantal; i++, p += per) {
		int16_t plek[2];
		std::memcpy(plek, p, 4);
		std::vector<int16_t>& t = tegels[nummer(plek[0], plek[1])];
		t.resize(static_cast<size_t>(TEGEL) * TEGEL);
		std::memcpy(t.data(), p + 4, per - 4);
	}
	return true;
}

int16_t Loopkaart::vakje(double x, double z) const {
	const int i = static_cast<int>(std::floor(x / VAK)), j = static_cast<int>(std::floor(z / VAK));
	const auto t = tegels.find(nummer(i >> 6, j >> 6));      // 64 vakjes per tegel
	return t == tegels.end() ? NIETS : t->second[static_cast<size_t>((j & 63) * TEGEL + (i & 63))];
}

bool Loopkaart::tegel(double x, double z) const {
	return tegels.count(nummer(static_cast<int>(std::floor(x / VAK)) >> 6, static_cast<int>(std::floor(z / VAK)) >> 6)) > 0;
}

double Loopkaart::land(double x, double z) const {
	if (buiten(x, z)) return ONBEKEND;
	const double fx = std::clamp((x + HALF) / STAP, 0.0, N - 1.001), fz = std::clamp((z + HALF) / STAP, 0.0, N - 1.001);
	const int i = static_cast<int>(fx), j = static_cast<int>(fz);
	const auto h = [&](int a, int b) { return static_cast<double>(grond[static_cast<size_t>(b) * N + static_cast<size_t>(a)] & ~1) * 0.001; };
	const double u = fx - i, v = fz - j;
	return (h(i, j) * (1.0 - u) + h(i + 1, j) * u) * (1.0 - v) + (h(i, j + 1) * (1.0 - u) + h(i + 1, j + 1) * u) * v;
}

/// Ligt dit punt op het vlot, met ruim m extra opzij, en begin en eind m korter?
static bool op_vlot(const Loopkaart::Vlot& v, double x, double z, double ruim = 0.0, double begin = 0.0, double eind = 0.0) {
	const double dx = x - v.x, dz = z - v.z, langs = dx * v.lx + dz * v.lz;
	return langs >= begin - v.half_lang && langs <= v.half_lang - eind && std::fabs(dz * v.lx - dx * v.lz) <= v.half_breed + ruim;
}

const Loopkaart::Plank* Loopkaart::plank_op(double x, double z) const {
	for (const Plank& p : planken) if (op_vlot(p, x, z)) return &p;
	return nullptr;
}

bool Loopkaart::houdt_tegen(double x, double z) const {
	if (muur(x, z) || (buiten(x, z) && !tegel(x, z))) return true;
	if (planken.empty() || plank_op(x, z)) return false;
	for (const Plank& p : planken) if (p.leuning && op_vlot(p, x, z, LEUNING, AAN_WAL, -LEUNING)) return true;
	return false;
}

const Loopkaart::Vlot* Loopkaart::vlot(double x, double z) const {
	for (const Vlot& v : vlotten) if (op_vlot(v, x, z)) return &v;
	return plank_op(x, z);
}

bool Loopkaart::vloer(double x, double z) const { return vlot(x, z) || (vakje(x, z) & ~1) != NIETS; }

Grond Loopkaart::op(double x, double z) const {
	if (const Vlot* v = vlot(x, z)) return {v->hoogte, false};
	const int16_t v = vakje(x, z);
	if ((v & ~1) != NIETS) {
		const double h = (v & ~1) * 0.001 + (hoger ? hoger(x, z) : 0.0);
		return {h, h < WADEN};
	}
	const double g = land(x, z);
	if (g <= WADEN) return {g, true};
	const int i = static_cast<int>(std::lround((x + HALF) / STAP)), j = static_cast<int>(std::lround((z + HALF) / STAP));
	const bool strand = (grond[static_cast<size_t>(std::clamp(j, 0, N - 1)) * N + static_cast<size_t>(std::clamp(i, 0, N - 1))] & 1) != 0;
	return {g, g < -0.05 && !strand};      // alleen bij een strandje kun je pootjebaden
}

bool Loopkaart::droog(double x, double z) const {
	const Grond g = op(x, z);
	return !g.water && g.hoogte > 0.02 && !muur(x, z);
}

}  // namespace vletspel
