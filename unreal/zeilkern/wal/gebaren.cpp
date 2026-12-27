// De opnames van echte mensen lezen en op elk moment een stand geven. Wie wat doet staat in gewoonte.cpp.
#include "gebaren.h"

#include <algorithm>
#include <cmath>
#include <cstring>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr size_t PER_BEELD = Gebaren::BOTTEN * 4 + 3, PER_BOT = 12;
constexpr double SCHAAL = 0.97;      // zo groot is iemand ten opzichte van het model in rust
const char* const GROEP[Gebaren::GROEPEN] = {"staan", "gebaar", "praat", "zwaai", "juich", "zit", "zitgebaar"};
// de volgorde in gebaren.bin: heupen, linkerbeen, rechterbeen, romp en borst, linkerarm, nek en hoofd, rechterarm
constexpr int OUDER[Gebaren::BOTTEN] = {0, 0, 1, 2, 0, 4, 5, 0, 7, 8, 9, 10, 11, 8, 13, 8, 15, 16, 17};
constexpr int ANDER[Gebaren::BOTTEN] = {0, 4, 5, 6, 1, 2, 3, 7, 8, 15, 16, 17, 18, 13, 14, 9, 10, 11, 12};      // links en rechts
constexpr int IN_LIJF[Gebaren::BOTTEN] = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 17, 18, 19, 20, 21, 22};      // van de 27 botten van het lijf
constexpr int HANDEN[2] = {12, 22};

Gebaren::Draai naar(const Gebaren::Draai& a, const Gebaren::Draai& b, double f) {
	double in = 0.0, lang = 0.0;
	for (size_t i = 0; i < 4; i++) in += a[i] * b[i];
	const double kant = in < 0.0 ? -1.0 : 1.0, hoek = std::acos(std::min(1.0, std::fabs(in)));
	double fa = 1.0 - f, fb = f * kant;
	if (hoek > 1e-3) {
		fa = std::sin((1.0 - f) * hoek) / std::sin(hoek);
		fb = std::sin(f * hoek) / std::sin(hoek) * kant;
	}
	Gebaren::Draai q{};
	for (size_t i = 0; i < 4; i++) {
		q[i] = a[i] * fa + b[i] * fb;
		lang += q[i] * q[i];
	}
	for (double& x : q) x /= std::sqrt(lang);
	return q;
}
}  // namespace

std::string Gebaren::lees(const std::string& json, const std::string& bin) {
	bool goed = false;
	const zeil::Variant d = zeil::Variant::lees_json(json, &goed);
	if (!goed || !d.has("klemmen") || !d.has("gewricht") || !d.has("scharnier")) return "gebaren.json";
	const int beelden = static_cast<int>(zeil::geheel(d["beelden"]));
	if (beelden < 1 || bin.size() != static_cast<size_t>(beelden) * PER_BEELD * 2) return "gebaren.bin";
	for (size_t b = 0; b < BOTTEN; b++) for (int k = 0; k < 3; k++) gewricht[b][static_cast<size_t>(k)] = zeil::getal(d["gewricht"][static_cast<int>(b)][k]);
	scharnier.clear();
	for (const zeil::Variant& q : d["scharnier"]) scharnier.push_back({zeil::getal(q[0]), zeil::getal(q[1]), zeil::getal(q[2])});
	klemmen.clear();
	for (auto& g : lijst) for (std::vector<int>& l : g) l.clear();
	for (const zeil::Variant& q : d["klemmen"]) {
		Klem k;
		k.naam = q["naam"].tekst();
		k.anders = k.naam[0] == 'f';
		k.eerste = static_cast<int>(zeil::geheel(q["eerste"]));
		k.beelden = static_cast<int>(zeil::geheel(q["beelden"]));
		k.duur = zeil::getal(q["duur"]);
		const std::string groep = q["groep"].tekst();
		int nr = 0;
		while (nr < GROEPEN && groep != GROEP[nr]) nr++;
		if (nr == GROEPEN || k.eerste < 0 || k.beelden < 1 || k.eerste + k.beelden > beelden || k.duur <= 0.0) return "gebaren.json";
		k.groep = static_cast<Groep>(nr);
		lijst[nr][k.anders ? 1 : 0].push_back(static_cast<int>(klemmen.size()));
		klemmen.push_back(k);
	}
	for (const auto& g : lijst) if (g[0].empty()) return "gebaren.json";
	getallen.resize(bin.size() / 2);
	std::memcpy(getallen.data(), bin.data(), bin.size());
	return "";
}

Gebaren::Stand Gebaren::op(int klem, double t, bool spiegel) const {
	const Klem& k = klemmen[static_cast<size_t>(klem)];
	double f = t / k.duur;
	f = (f - std::floor(f)) * k.beelden;
	const int a = std::min(static_cast<int>(f), k.beelden - 1), b = (a + 1) % k.beelden;
	const int16_t *pa = &getallen[static_cast<size_t>(k.eerste + a) * PER_BEELD], *pb = &getallen[static_cast<size_t>(k.eerste + b) * PER_BEELD];
	const double w = f - a;
	Stand s;
	for (size_t i = 0; i < BOTTEN; i++) {
		Draai qa{}, qb{};
		for (size_t j = 0; j < 4; j++) {
			qa[j] = pa[i * 4 + j] / 32767.0;
			qb[j] = pb[i * 4 + j] / 32767.0;
		}
		Draai q = naar(qa, qb, w);
		if (spiegel) q = {q[0], -q[1], -q[2], q[3]};
		s.bot[static_cast<size_t>(spiegel ? ANDER[i] : static_cast<int>(i))] = q;
	}
	for (size_t j = 0; j < 3; j++) s.heup[j] = (pa[BOTTEN * 4 + j] + (pb[BOTTEN * 4 + j] - pa[BOTTEN * 4 + j]) * w) * 1e-4;
	if (spiegel) s.heup[0] = -s.heup[0];
	return s;
}

Gebaren::Stand Gebaren::meng(const Stand& a, const Stand& b, double f) {
	Stand s;
	for (size_t i = 0; i < BOTTEN; i++) s.bot[i] = naar(a.bot[i], b.bot[i], f);
	for (size_t j = 0; j < 3; j++) s.heup[j] = a.heup[j] + (b.heup[j] - a.heup[j]) * f;
	return s;
}

void Gebaren::botten(const Stand& s, const std::vector<float>& vingers, std::vector<float>& uit) const {
	uit.resize(27 * PER_BOT);
	P3 plek[BOTTEN];
	for (size_t b = 0; b < BOTTEN; b++) {
		const Draai& q = s.bot[b];
		const double x = q[0], y = q[1], z = q[2], w = q[3];
		const double r[3][3] = {{1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)}, {2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)}, {2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)}};
		float* m = &uit[static_cast<size_t>(IN_LIJF[b]) * PER_BOT];
		for (size_t as = 0; as < 3; as++) {      // van de assen van het model naar die van het lijf: x = waar hij heen kijkt
			m[as * 3] = static_cast<float>(r[2][as] * SCHAAL);
			m[as * 3 + 1] = static_cast<float>(r[1][as] * SCHAAL);
			m[as * 3 + 2] = static_cast<float>(-r[0][as] * SCHAAL);
		}
		const P3& g = gewricht[b];
		if (b == 0) plek[0] = {s.heup[2], s.heup[1], -s.heup[0]};
		else {
			const float* o = &uit[static_cast<size_t>(IN_LIJF[OUDER[b]]) * PER_BOT];
			for (size_t k = 0; k < 3; k++) plek[b][k] = o[k] * g[0] + o[3 + k] * g[1] + o[6 + k] * g[2] + o[9 + k];
		}
		for (size_t k = 0; k < 3; k++) m[9 + k] = static_cast<float>(plek[b][k] - m[k] * g[0] - m[3 + k] * g[1] - m[6 + k] * g[2]);
	}
	for (const int hand : HANDEN) {      // vingers en duim zitten aan de hand zoals in de andere stand
		const float *oud = &vingers[static_cast<size_t>(hand) * PER_BOT], *nu = &uit[static_cast<size_t>(hand) * PER_BOT];
		for (int v = hand + 1; v < hand + 5; v++) {
			const float* van = &vingers[static_cast<size_t>(v) * PER_BOT];
			float* m = &uit[static_cast<size_t>(v) * PER_BOT];
			for (size_t as = 0; as < 4; as++) {
				double los[3], p[3];
				for (size_t k = 0; k < 3; k++) p[k] = van[as * 3 + k] - (as == 3 ? oud[9 + k] : 0.0f);
				for (size_t k = 0; k < 3; k++) los[k] = (oud[k * 3] * p[0] + oud[k * 3 + 1] * p[1] + oud[k * 3 + 2] * p[2]) / (SCHAAL * SCHAAL);
				for (size_t k = 0; k < 3; k++) m[as * 3 + k] = static_cast<float>(nu[k] * los[0] + nu[3 + k] * los[1] + nu[6 + k] * los[2] + (as == 3 ? nu[9 + k] : 0.0f));
			}
		}
	}
}

}  // namespace vletspel
