// Handen op een touw: allebei de armen buigen zo dat de handen achter elkaar op dezelfde lijn liggen, wat de rest van het lijf ook doet.
#include "lijf.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr size_t PER_BOT = 12;
using P3 = std::array<double, 3>;
P3 min(const P3& a, const P3& b) { return {a[0] - b[0], a[1] - b[1], a[2] - b[2]}; }
P3 plus(const P3& a, const P3& b, double k = 1.0) { return {a[0] + b[0] * k, a[1] + b[1] * k, a[2] + b[2] * k}; }
double in(const P3& a, const P3& b) { return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]; }
P3 uit(const P3& a, const P3& b) { return {a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]}; }
P3 een(const P3& a) { const double l = std::sqrt(in(a, a)); return l > 1e-9 ? P3{a[0] / l, a[1] / l, a[2] / l} : P3{0.0, 1.0, 0.0}; }
/// v gedraaid zoals de kortste draai van richting a naar richting b.
P3 draai(const P3& v, const P3& a, const P3& b) {
	const P3 k = uit(a, b);
	const double c = in(a, b);
	if (c < -0.9999) return v;
	return plus(plus(plus({0.0, 0.0, 0.0}, v, c), uit(k, v)), k, in(k, v) / (1.0 + c));
}
P3 punt(const float* m, const P3& r) {
	P3 p{};
	for (size_t k = 0; k < 3; k++) p[k] = m[k] * r[0] + m[3 + k] * r[1] + m[6 + k] * r[2] + m[9 + k];
	return p;
}
/// Een bot draaien van richting a naar b om punt van, dat zelf naar punt naar gaat.
void beweeg(float* m, const P3& a, const P3& b, const P3& van, const P3& naar) {
	for (size_t r = 0; r < 4; r++) {
		P3 v{m[r * 3], m[r * 3 + 1], m[r * 3 + 2]};
		v = r < 3 ? draai(v, a, b) : plus(naar, draai(min(v, van), a, b));
		for (size_t k = 0; k < 3; k++) m[r * 3 + k] = static_cast<float>(v[k]);
	}
}
}  // namespace

/// Waar twee botten in rust aan elkaar zitten: het midden van de huid die aan allebei vastzit.
std::array<double, 3> Lijf::gewricht(int a, int c) const {
	P3 som{};
	double alles = 1e-9;
	for (size_t i = 0; i < vast->bot.size(); i += 4) {
		double wa = 0.0, wc = 0.0;
		for (size_t k = i; k < i + 4; k++) {
			if (vast->bot[k] == a) wa += vast->gewicht[k];
			if (vast->bot[k] == c) wc += vast->gewicht[k];
		}
		for (size_t k = 0; k < 3; k++) som[k] += wa * wc * vast->rust[i / 4 * 3 + k];
		alles += wa * wc;
	}
	for (double& s : som) s /= alles;
	return som;
}

/// De botten van de export: schouder, bovenarm, onderarm, hand en vier vingers, eerst links en tien verder rechts (gereedschap/export/te_voet.gd).
void Lijf::zoek_gewrichten() {
	scharnier.clear();
	for (int b = 0; b < botten && botten == MENS_BOTTEN; b++) scharnier.push_back(gewricht(OUDER[b], b));
	for (int kant = 0; kant < 2; kant++) {
		Arm& q = arm[kant];
		q.hand = palm_bot - (kant == 0 ? 10 : 0);
		q.er = q.hand >= 3 && q.hand + 4 < botten;
		if (!q.er) continue;
		q.schouder = gewricht(q.hand - 3, q.hand - 2);
		q.elleboog = gewricht(q.hand - 2, q.hand - 1);
		q.pols = gewricht(q.hand - 1, q.hand);
		q.palm = {kant == 0 ? -palm[0] : palm[0], palm[1], palm[2]};
		q.er = std::fabs(q.pols[0]) > std::fabs(q.elleboog[0]) && std::fabs(q.elleboog[0]) > std::fabs(q.schouder[0]) && (q.pols[0] > 0.0) == (kant == 0);
	}
}

/// Buigt boven- en onderarm tot de pols op naar zit, of zo dichtbij als kan; de hand moet daarna zelf nog mee. Geeft waar de pols kwam.
std::array<double, 3> Lijf::buig_arm(int kant, std::array<double, 3> naar) {
	const Arm& q = arm[kant];
	return buig(q.hand - 2, q.schouder, q.elleboog, q.pols, naar, 0.08);
}

/// Hetzelfde voor elke twee botten achter elkaar, ook dij en scheen. begin, knik en eind zijn de gewrichten in rust; zak: hoeveel de knik omlaag wil.
/// knikt: als het lijf ver van zijn houding is, waar de knik dan heen wijst; anders blijft hij aan de kant waar hij was.
std::array<double, 3> Lijf::buig(int bot, const P3& begin, const P3& knik_rust, const P3& eind, P3 naar, double zak, const P3* knikt) {
	const auto m = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };
	const P3 s = punt(m(bot), begin), e = punt(m(bot), knik_rust), w = punt(m(bot + 1), eind);
	const double boven = std::sqrt(in(min(e, s), min(e, s))), onder = std::sqrt(in(min(w, e), min(w, e)));
	P3 lijn = min(naar, s);
	const double ver = std::clamp(std::sqrt(in(lijn, lijn)), std::fabs(boven - onder) + 0.02, (boven + onder) * 0.985);
	lijn = een(lijn);
	naar = plus(s, lijn, ver);
	// de elleboog blijft aan de kant waar hij was, en zakt een beetje
	P3 opzij = knikt ? *knikt : plus(min(e, s), {0.0, -zak, 0.0});
	opzij = een(plus(opzij, lijn, -in(opzij, lijn)));
	const double langs = (ver * ver + boven * boven - onder * onder) / (2.0 * ver);
	const P3 knik = plus(plus(s, lijn, langs), opzij, std::sqrt(std::fmax(0.0, boven * boven - langs * langs)));
	beweeg(m(bot), een(min(e, s)), een(min(knik, s)), s, s);
	beweeg(m(bot + 1), een(min(w, e)), een(min(naar, knik)), e, knik);
	return naar;
}

/// Zet een voet een stukje anders neer (naar voren, naar buiten, omhoog); hij houdt zijn stand, knie en dij gaan mee.
void Lijf::zet_voet(int kant, const double (&erbij)[3]) {
	const int dij = kant == 0 ? 1 : 4;
	float* voet = &nu[static_cast<size_t>(dij + 2) * PER_BOT];
	const float* heup = &nu[0];
	const P3 enkel = punt(voet, scharnier[static_cast<size_t>(dij + 2)]);
	const double lang = std::fmax(1e-6, std::hypot(heup[6], heup[8])), x = heup[6] / lang, z = heup[8] / lang, buiten = kant == 0 ? -1.0 : 1.0;      // waar hij heen zit, en rechts daarvan
	const P3 naar = plus(enkel, {x * erbij[0] - z * erbij[1] * buiten, erbij[2], z * erbij[0] + x * erbij[1] * buiten});
	const P3 kwam = buig(dij, scharnier[static_cast<size_t>(dij)], scharnier[static_cast<size_t>(dij + 1)], scharnier[static_cast<size_t>(dij + 2)], naar, 0.0);
	for (size_t k = 0; k < 3; k++) voet[9 + k] += static_cast<float>(kwam[k] - enkel[k]);
}

std::array<double, 3> Lijf::reik(int kant, const std::array<double, 3>& doel) {
	const Arm& q = arm[kant];
	const auto m = [&](int nr) { return &nu[static_cast<size_t>(nr) * PER_BOT]; };
	const P3 w = punt(m(q.hand - 1), q.pols), p = punt(m(q.hand), q.palm);
	const P3 naar = buig_arm(kant, plus(doel, min(w, p)));      // de hand zelf houdt zijn stand
	for (int nr = q.hand; nr < q.hand + 5; nr++) beweeg(m(nr), {1.0, 0.0, 0.0}, {1.0, 0.0, 0.0}, w, naar);
	return punt(m(q.hand), q.palm);
}

Greep Lijf::grijp(double kant) {
	const P3 a = punt(&nu[static_cast<size_t>(arm[0].hand) * PER_BOT], arm[0].palm), b = punt(&nu[static_cast<size_t>(arm[1].hand) * PER_BOT], arm[1].palm);
	if (!arm[0].er || !arm[1].er) return {b, b};
	const double x = 0.5 * (a[0] + b[0]), y = 0.5 * (a[1] + b[1]) - 0.10, hoe = over * over * (3.0 - 2.0 * over);
	const int dicht = kant > 0.0 ? 1 : 0;      // de hand aan de kant van het touw zit achteraan, dicht bij zijn heup
	const auto mik = [&](const P3& nu_, const P3& daar) { return plus(nu_, min(daar, nu_), hoe); };
	Greep g;
	g.voor = reik(1 - dicht, mik(dicht == 1 ? a : b, {x + 0.11, y + 0.02, kant * 0.06}));
	g.achter = reik(dicht, mik(dicht == 1 ? b : a, {x - 0.07, y - 0.01, kant * 0.13}));
	oud = true;
	return g;
}

}  // namespace vletspel
