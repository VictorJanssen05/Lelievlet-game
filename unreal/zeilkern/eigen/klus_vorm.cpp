// De vorm van een kras, een schuurspoor of kapotte lak, uit een getal (KlusPlek.vorm_van in Godot).
#include <cmath>

#include "klus_plek.h"
#include "plaats.h"

namespace eigen {

namespace {
struct Toeval {      // splitmix64
	uint64_t s;
	double een() {
		uint64_t z = (s += 0x9E3779B97F4A7C15ull);
		z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9ull;
		z = (z ^ (z >> 27)) * 0x94D049BB133111EBull;
		return static_cast<double>((z ^ (z >> 31)) >> 11) / 9007199254740992.0;
	}
	double tussen(double a, double b) { return a + (b - a) * een(); }
	int heel(int a, int b) { return a + static_cast<int>(een() * (b - a + 1)); }
};

double hoekpunt(int x, int y, int zaad) {
	uint32_t h = static_cast<uint32_t>(x) * 374761393u + static_cast<uint32_t>(y) * 668265263u + static_cast<uint32_t>(zaad) * 2147483647u;
	h = (h ^ (h >> 13)) * 1274126177u;
	return static_cast<double>((h ^ (h >> 16)) & 0xFFFFu) / 32767.5 - 1.0;
}

double laag(double x, double y, int zaad) {
	const double fx = std::floor(x), fy = std::floor(y);
	const int ix = static_cast<int>(fx), iy = static_cast<int>(fy);
	const double u = trap(0.0, 1.0, x - fx), v = trap(0.0, 1.0, y - fy);
	const double a = hoekpunt(ix, iy, zaad), b = hoekpunt(ix + 1, iy, zaad), c = hoekpunt(ix, iy + 1, zaad), d = hoekpunt(ix + 1, iy + 1, zaad);
	return a + (b - a) * u + (c - a + (a - b - c + d) * u) * v;
}

/// Vloeiende ruis, -1..1, met steeds fijnere lagen eroverheen.
double ruis(double x, double y, int zaad) {
	double uit = 0.0, sterk = 0.52, f = 0.05;
	for (int i = 0; i < 4; i++, sterk *= 0.5, f *= 2.0) uit += sterk * laag(x * f, y * f, zaad + i * 131);
	return uit;
}
}

std::vector<float> vorm_van(Soort soort, double hoek, int zaad) {
	constexpr int N = KlusPlek::N;
	std::vector<float> uit(N * N, 0.0f);
	struct Haal { double m, van, tot, dik, bocht; };
	std::vector<Haal> lijnen;
	Toeval r{static_cast<uint64_t>(zaad) + 77u};
	if (soort != SCHRAM) {
		const int aantal = soort == KRAS ? r.heel(2, 4) : r.heel(5, 8);
		for (int k = 0; k < aantal; k++) {
			const double m = r.tussen(-0.34, 0.34) * (soort == KRAS ? 0.7 : 1.0), l = k > 0 ? r.tussen(0.35, 0.84) : 0.84;
			const double x0 = l < 0.8 ? r.tussen(-0.84, 0.841 - l * 2.0) : -0.84;
			const double dik = soort == KRAS ? r.tussen(0.045, 0.08) : r.tussen(0.07, 0.15);
			lijnen.push_back({m, x0, x0 + l * 2.0, dik, r.tussen(-0.10, 0.10)});
		}
	}
	const double co = std::cos(hoek), si = std::sin(hoek);
	for (int y = 0; y < N; y++) {
		for (int x = 0; x < N; x++) {
			const double px = (x + 0.5) / N * 2.0 - 1.0, py = (y + 0.5) / N * 2.0 - 1.0;
			const double qx = px * co + py * si, qy = py * co - px * si;
			double v = 0.0;
			if (soort == SCHRAM) {      // langer dan hoog, met rafelige randen
				v = std::clamp((1.0 - std::hypot(qx / 0.86, qy / 0.50) - 0.42 * ruis(x * 0.55, y * 1.5, zaad)) / 0.35, 0.0, 1.0);
			} else {
				for (const Haal& w : lijnen) {
					const double af = std::fabs(qy - w.m - w.bocht * qx * qx - 0.03 * ruis(x * 0.9, zaad % 100, zaad));
					v = std::max(v, std::clamp(1.35 * (1.0 - af / w.dik), 0.0, 1.0) * trap(w.van, w.van + 0.22, qx) * trap(w.tot, w.tot - 0.22, qx));
				}
				if (soort == SCHUUR) v *= std::clamp(0.75 + 1.1 * ruis(x * 0.7, y * 4.0, zaad), 0.0, 1.0);
			}
			uit[static_cast<size_t>(y * N + x)] = static_cast<float>(v);
		}
	}
	return uit;
}

}  // namespace eigen
