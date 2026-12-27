// De kleuren van je zeiler, en wat die van het plaatje op het model maken.
#include "zeiler.h"

#include <algorithm>
#include <cmath>

namespace eigen {

const uint32_t HUID[HUIDEN] = {0xF7D5BB, 0xEAB792, 0xCD9064, 0x94613F, 0x5E3B27};
const uint32_t HAAR[HAREN] = {0x2A1C13, 0x5B3A1F, 0x9C6330, 0xD8B26A, 0xC0442C, 0xE7E2D8};
const uint32_t STOF[STOFFEN] = {0xC0392B, 0x1F5FA8, 0x2E8B57, 0xF1C40F, 0xE67E22, 0x8E44AD, 0x1D2B3A, 0xECF0F1, 0x16A085, 0xD35480};
const char* const MENS[MENSEN] = {"Joe", "Kort haar", "Paardenstaart", "Lang haar", "Jongste", "Vlecht"};

namespace {
const uint32_t VEST[VESTEN] = {0xE8501E, 0x24406E, 0xF0B71C};      // oranje, donkerblauw, geel
constexpr Tint HAARPLAATJE{0.16, 0.14, 0.12};      // gemiddelde kleur
constexpr int LICHT = 1;                           // de huid van het model

Tint rgb(uint32_t k) { return {((k >> 16) & 255) / 255.0, ((k >> 8) & 255) / 255.0, (k & 255) / 255.0}; }
double lineair(double c) { return c < 0.04045 ? c / 12.92 : std::pow((c + 0.055) / 1.055, 2.4); }
Tint lineair(const Tint& t) { return {lineair(t.r), lineair(t.g), lineair(t.b)}; }
Tint meng(const Tint& a, const Tint& b, double f) { return {a.r + (b.r - a.r) * f, a.g + (b.g - a.g) * f, a.b + (b.b - a.b) * f}; }
}

void keur(Zeiler& z) {
	const auto binnen = [](int& v, int n) { if (v < 0 || v >= n) v = 0; };
	binnen(z.huid, HUIDEN);
	binnen(z.haar, HAREN);
	binnen(z.jas, STOFFEN);
	binnen(z.broek, STOFFEN);
	binnen(z.wie, MENSEN);
}

Zeiler willekeurig(const Zeiler& nu, uint32_t zaad) {
	const auto volgende = [&](int n) {
		zaad = zaad * 1664525u + 1013904223u;
		return static_cast<int>((zaad >> 16) % static_cast<uint32_t>(n));
	};
	Zeiler z = nu;
	z.gekozen = true;
	z.huid = volgende(HUIDEN);
	z.haar = volgende(HAREN);
	z.jas = volgende(STOFFEN);
	z.broek = volgende(STOFFEN);
	z.wie = volgende(MENSEN);
	return z;
}

Zeiler iemand(int nummer) {
	constexpr int N = 9, HUIDEN_VAN[N] = {1, 0, 3, 1, 2, 0, 4, 1, 2}, HAREN_VAN[N] = {1, 3, 0, 2, 0, 4, 0, 3, 1}, SHIRTS[N] = {1, 6, 2, 0, 4, 3, 5, 7, 1}, BROEKEN[N] = {6, 6, 8, 6, 9, 6, 8, 6, 9};
	const int n = nummer < 0 ? -nummer : nummer, i = n % N;
	Zeiler z;
	z.huid = HUIDEN_VAN[i];
	z.haar = HAREN_VAN[i];
	z.jas = SHIRTS[(n + n / N) % N];
	z.broek = BROEKEN[i];
	z.wie = (n + n / 4 + 1) % MENSEN;
	z.gekozen = true;
	return z;
}

Tint tint(const Zeiler& gegeven, MensDeel deel) {
	Zeiler z = gegeven;
	keur(z);
	switch (deel) {
		case HAND: case ROMP: case GEZICHT: case VOETEN: case BENEN: {
			const Tint h = rgb(HUID[z.huid]), l = rgb(HUID[LICHT]);
			const auto deel_van = [](double a, double b) { return std::fmin(1.0, std::pow(a / b, 0.75)); };
			return lineair({deel_van(h.r, l.r), deel_van(h.g, l.g), deel_van(h.b, l.b)});
		}
		case HAARDOS: {
			const Tint h = rgb(HAAR[z.haar]);
			const double licht = 0.2126 * h.r + 0.7152 * h.g + 0.0722 * h.b;
			const Tint m = meng(h, {licht, licht, licht}, 0.3);
			return lineair({m.r / HAARPLAATJE.r, m.g / HAARPLAATJE.g, m.b / HAARPLAATJE.b});
		}
		case BROEK: return lineair(meng(rgb(STOF[z.broek]), rgb(0xB9A27C), 0.15));
		case SHIRT: case SHIRT_RAND: return lineair(rgb(STOF[z.jas]));
		case ZWEMVEST: return lineair(rgb(VEST[(z.wie + z.jas) % VESTEN]));
		default: return {};
	}
}

}  // namespace eigen
