// Hozen in beeld (hozer.h).
#include "hozer.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "vuist.h"

namespace vletspel {

namespace {
struct Boot { Vector3 rust; double heup_x; };      // waar de puts staat (gereedschap/wrikriem.py), en waar zijn heupen zijn als hij schept: net voor zijn bank
const Boot BOOT[2] = {{{0.23, -0.1163, -0.33}, -0.25}, {{0.23, -0.218, -0.33}, -0.17}};
constexpr double PERIODE = 2.6;                      // s per schep
constexpr double DUUR = 1.5, PAKT = 0.6;             // s van zitten tot scheppen, en welk deel daarvan hij naar de puts reikt
constexpr double HART = 0.12, RAND = 0.165, STRAAL = 0.135;      // m boven de bodem: het midden van de puts en waar zijn handen zijn; en hoe ver die uit het midden zijn
constexpr double HEUP_Z = -0.12, ENKEL = 0.075;      // m: hij zit bijna midden in de boot; zijn enkel boven de vloer
constexpr double NAAR_LIJ = 0.26;                  // m uit het midden: zijn heupen als hij gooit
constexpr double VOET[2] = {-0.36, 0.12};            // m: zijn linker- en rechtervoet, aan weerszijden van de zwaardkast

/// Een schep, in m boven de vloer en in rad. kantelt: naar voren, van hem af; draait: hoe ver hij zich naar lij draait; buk: hoe ver zijn hoofd voor zijn heupen is.
struct Sleutel { double t, x, y, z, opzij, kantelt, draait, heup, buk; };
constexpr Sleutel SCHEP[] = {
	{0.00, 0.12, 0.19, -0.24, 0.0, -0.60, 0.00, 0.37, 1.42},      // op zijn kant door het water, naar zich toe
	{0.16, 0.05, 0.15, -0.23, 0.0, -0.42, 0.00, 0.37, 1.40},
	{0.42, 0.21, 0.60, -0.20, 0.0, 0.00, 0.35, 0.47, 0.68},      // rechtop omhoog
	{0.56, 0.24, 0.74, -0.10, 0.14, -0.15, 0.55, 0.49, 0.58},
	{0.70, 0.10, 0.80, 0.0, 0.62, 1.55, 1.30, 0.49, 0.55},      // en met een zwaai over het boord
	{0.78, 0.10, 0.79, 0.0, 0.64, 1.75, 1.30, 0.49, 0.55}};
constexpr int AANTAL = static_cast<int>(std::size(SCHEP));

double glad(double x) { return zeil::smoothstep(0.0, 1.0, x); }

/// Een waarde uit de schep op moment t, zonder schokken: door elke sleutel een vloeiende lijn.
double op(double Sleutel::*wat, double t) {
	int i = AANTAL - 1;
	while (i > 0 && SCHEP[i].t > t) i--;
	const auto w = [&](int k) { return SCHEP[(k + AANTAL) % AANTAL].*wat; };
	const auto s = [&](int k) { return SCHEP[(k + AANTAL) % AANTAL].t + (k < 0 ? -1.0 : k >= AANTAL ? 1.0 : 0.0); };
	const auto helt = [&](int k) {      // bij een omkeerpunt vlak, anders schiet hij door
		const double voor = (w(k) - w(k - 1)) / (s(k) - s(k - 1)), na = (w(k + 1) - w(k)) / (s(k + 1) - s(k));
		return voor * na <= 0.0 ? 0.0 : 2.0 * voor * na / (voor + na);
	};
	const double lang = s(i + 1) - s(i), u = (t - s(i)) / lang, u2 = u * u, u3 = u2 * u;
	return w(i) * (2.0 * u3 - 3.0 * u2 + 1.0) + helt(i) * lang * (u3 - 2.0 * u2 + u) + w(i + 1) * (3.0 * u2 - 2.0 * u3) + helt(i + 1) * lang * (u3 - u2);
}
}

Stand3 Hozer::rust(bool schouw) { return {Basis(), BOOT[schouw ? 1 : 0].rust}; }

void Hozer::volg(double dt, bool schouw, bool aan, double lij) {
	if (schouw != is_schouw) klaar = 0.0;
	is_schouw = schouw;
	if (klaar <= 0.0) fase = 0.0, kant = lij < 0.0 ? -1.0 : 1.0;
	klaar = zeil::move_toward(klaar, aan ? 1.0 : 0.0, dt / DUUR);
	plek = rust(schouw);
	if (klaar <= 0.0) return;
	if (klaar >= 1.0) fase += dt / PERIODE;
	fase -= std::floor(fase);
	if (fase < 0.4) kant = zeil::move_toward(kant, lij < 0.0 ? -1.0 : 1.0, dt * 4.0);
	const double f = glad((klaar - PAKT) / (1.0 - PAKT)), vloer = plek.plek.y;
	const Basis hoe = Basis(Vector3(0.0, 1.0, 0.0), -kant * op(&Sleutel::draait, fase) * f) * Basis(Vector3(0.0, 0.0, 1.0), -op(&Sleutel::kantelt, fase) * f);
	const Vector3 hart(op(&Sleutel::x, fase), vloer + op(&Sleutel::y, fase), op(&Sleutel::z, fase) + kant * op(&Sleutel::opzij, fase));
	const Vector3 nu = (plek.plek + Vector3(0.0, HART, 0.0)).lerp(hart, f);
	plek = {hoe, nu - hoe.kolom(1) * HART};
}

Vector3 Hozer::greep(int k) const { return plek * Vector3(0.0, RAND, k == 0 ? -STRAAL : STRAAL); }

std::vector<float> Hozer::schep(Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht) {
	const double f = glad((klaar - PAKT) / (1.0 - PAKT)), vloer = BOOT[is_schouw ? 1 : 0].rust.y, x = BOOT[is_schouw ? 1 : 0].heup_x;
	const double draait = op(&Sleutel::draait, fase) * f, diep = SCHEP[0].buk, laag = SCHEP[0].heup;
	const std::array<double, 3> heup = lijf.heup_in(zat);
	Verzet v;
	v.schuif[0] = x - heup[0];
	v.schuif[1] = vloer + laag + (op(&Sleutel::heup, fase) - laag) * f - heup[1];
	v.schuif[2] = HEUP_Z + (kant * NAAR_LIJ - HEUP_Z) * draait / SCHEP[AANTAL - 1].draait - heup[2];
	const double wijst = std::atan2(-zat[8], zat[6]);
	v.draai = std::remainder(-kant * 0.80 * draait - wijst, zeil::GD_TAU);
	v.buk = diep + (op(&Sleutel::buk, fase) - diep) * f;
	for (int k = 0; k < 2; k++) {
		v.enkel[k][0] = x + 0.10;
		v.enkel[k][1] = vloer + ENKEL;
		v.enkel[k][2] = VOET[k];
		const Vector3 hier = greep(k), langs = plek.basis.kolom(1), naar = plek.basis.kolom(2) * (k == 0 ? 1.0 : -1.0);
		Verzet::Hand& h = v.hand[k];
		h.f = h.knik = 1.0;
		h.plek = {hier.x, hier.y, hier.z};
		if (!dicht[static_cast<size_t>(k)] || dicht[static_cast<size_t>(k)]->empty()) continue;
		const Vector3 heen = (plek.basis.kolom(0) + naar * 0.5 - langs * 0.4).normalized();
		vuist[k] = *dicht[static_cast<size_t>(k)];
		draai_vuist(lijf, vuist[k], k, {heen.x, heen.y, heen.z}, {langs.x, langs.y, langs.z});
		h.zoals = &vuist[k];
	}
	std::vector<float> uit = lijf.verzet(zat, v);
	const double wil = v.buk;
	for (int keer = 0; keer < 2; keer++) {      // de een zat rechter dan de ander, maar scheppen doen ze even diep
		v.buk += wil + lijf.achterover(uit);
		uit = lijf.verzet(zat, v);
	}
	return klaar >= PAKT ? uit : lijf.tussen(zat, uit, glad(klaar / PAKT));
}

}  // namespace vletspel
