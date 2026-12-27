// Wat iemand uit zichzelf doet: ieder kiest op zijn eigen moment een andere opname, in zijn eigen tempo, en staat net anders dan een ander.
#include <algorithm>
#include <cmath>

#include "gebaren.h"

namespace vletspel {

namespace {
constexpr double OVERGANG = 0.6;      // s, als hij iets anders gaat doen
constexpr double GEBAAR_KANS = 0.4, KIJK_KANS = 0.55;      // hoe vaak er na rustig staan of zitten een gebaar komt; in een boot vaker
bool past(const Gebaren::Klem& k, Gewoonte::Wil wil) {
	if (wil != Gewoonte::VAREN) return true;
	return k.naam.find("relaxed") == std::string::npos && k.naam.find("waiting_02") == std::string::npos;      // languit of met zijn ellebogen op zijn knieen
}
/// Een draai van hoek rad om de as x (0), y (1) of z (2) voor de draai die er al was.
void draai(Gebaren::Draai& q, size_t as, double hoek) {
	const double c = std::cos(hoek * 0.5), s = std::sin(hoek * 0.5);
	const size_t a = (as + 1) % 3, b = (as + 2) % 3;
	const Gebaren::Draai o = q;
	q[as] = c * o[as] + s * o[3];
	q[a] = c * o[a] - s * o[b];
	q[b] = c * o[b] + s * o[a];
	q[3] = c * o[3] - s * o[as];
}
}  // namespace

double Gewoonte::kans() {
	toeval = toeval * 1664525u + 1013904223u;
	return (toeval >> 8) / 16777216.0;
}

void Gewoonte::word(uint32_t wie) {
	if (wie == zaad) return;
	zaad = wie;
	toeval = wie * 2654435761u + 977u;
	for (int i = 0; i < 4; i++) kans();
	spiegel = kans() < 0.5;
	anders = kans() < 0.4;
	// zijn bouw en houding: gelijk verdeeld, zodat wie dicht bij elkaar staat (nummers die elkaar opvolgen) altijd duidelijk verschilt
	const auto deel = [&](double stap) { return std::fmod(0.5 + stap * static_cast<double>(wie % 100000u), 1.0); };
	tempo = 0.86 + 0.28 * deel(0.6180340);
	krom = -0.04 + 0.15 * deel(0.7548777);
	scheef = (deel(0.5698403) - 0.5) * 0.09;
	hoofd = (deel(0.8191725) - 0.5) * 0.16;
	armen = -0.02 + 0.14 * deel(0.6710436);
	benen = -0.03 + 0.11 * deel(0.5497005);
	nu = vorige = -1;
	over = 1.0;
}

int Gewoonte::kies(const Gebaren& g, Wil wil) {
	Gebaren::Groep groep = Gebaren::STAAN;
	const bool net_gebaar = nu >= 0 && (g.klemmen[static_cast<size_t>(nu)].groep == Gebaren::GEBAAR || g.klemmen[static_cast<size_t>(nu)].groep == Gebaren::ZITGEBAAR);
	const bool gebaar = !net_gebaar && kans() < (wil == VAREN ? KIJK_KANS : GEBAAR_KANS);
	switch (wil) {
		case RUST: groep = gebaar ? Gebaren::GEBAAR : Gebaren::STAAN; break;
		case PRATEN: groep = Gebaren::PRAAT; break;
		case ZWAAIEN: groep = Gebaren::ZWAAI; break;
		case JUICHEN: groep = Gebaren::JUICH; break;
		case ZITTEN: case VAREN: groep = gebaar ? Gebaren::ZITGEBAAR : Gebaren::ZIT; break;
	}
	const std::vector<int>& l = g.van(groep, anders);
	int uit = l[static_cast<size_t>(kans() * static_cast<double>(l.size())) % l.size()];
	for (int keer = 0; keer < 12 && (uit == nu || uit == vorige || !past(g.klemmen[static_cast<size_t>(uit)], wil)); keer++) uit = l[static_cast<size_t>(kans() * static_cast<double>(l.size())) % l.size()];
	return past(g.klemmen[static_cast<size_t>(uit)], wil) ? uit : l[0];
}

/// Zijn eigen houding: wat meer of minder krom, zijn hoofd net anders, zijn armen losser en zijn voeten verder uit elkaar.
void Gewoonte::eigen(Gebaren::Stand& s) const {
	for (size_t b = 7; b < Gebaren::BOTTEN; b++) {
		draai(s.bot[b], 0, b == 7 ? krom * 0.5 : krom);
		draai(s.bot[b], 2, b == 7 ? scheef * 0.5 : scheef);
	}
	for (const size_t b : {10, 11, 12}) {      // links, en zes verder rechts
		draai(s.bot[b], 2, armen);
		draai(s.bot[b + 6], 2, -armen);
	}
	const bool zit = s.heup[1] < 0.75;      // zittend gaan zijn knieen uit elkaar, staand zijn benen
	for (const size_t b : {1, 2}) {
		draai(s.bot[b], zit ? 1 : 2, zit ? benen * 2.0 : benen);
		draai(s.bot[b + 3], zit ? 1 : 2, zit ? -benen * 2.0 : -benen);
	}
	for (const size_t b : {13, 14}) {
		draai(s.bot[b], 0, -krom * 0.8);
		draai(s.bot[b], 2, hoofd - scheef);
	}
}

const Gebaren::Stand& Gewoonte::volg(double dt, const Gebaren& g, Wil wil) {
	const bool eerst = nu < 0;
	if (eerst || wil != doet) {
		if (!eerst) {
			van = stand;
			over = 0.0;
		}
		vorige = nu;
		nu = kies(g, wil);
		// wie er al was, was al ergens mee bezig; een gebaar begint bij het begin
		t = eerst || wil == PRATEN || wil == ZITTEN || wil == VAREN ? kans() * g.klemmen[static_cast<size_t>(nu)].duur : 0.0;
		doet = wil;
	}
	t += dt * tempo;
	while (t >= g.klemmen[static_cast<size_t>(nu)].duur) {
		t -= g.klemmen[static_cast<size_t>(nu)].duur;
		const int was = nu;
		nu = kies(g, wil);
		vorige = was;
	}
	stand = g.op(nu, t, spiegel);
	eigen(stand);
	if (over < 1.0) {
		over = std::min(1.0, over + dt / OVERGANG);
		stand = Gebaren::meng(van, stand, over * over * (3.0 - 2.0 * over));
	}
	return stand;
}

Gebaren::Stand Gewoonte::gewoon(const Gebaren& g) const {
	Gebaren::Stand s = g.op(std::max(nu, 0), 0.0, spiegel);
	eigen(s);
	return s;
}

}  // namespace vletspel
