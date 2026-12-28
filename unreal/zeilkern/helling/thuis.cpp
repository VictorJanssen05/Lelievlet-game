// Wat de scouts aan wal doen als niemand roept: zitten, om de beurt praten, naar een boot kijken die aankomt, zwaaien, en heen en weer lopen (scripts/world/shore_scouts.gd).
#include "hulp.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double TAU = 6.283185307179586;
constexpr double DRAAI = 2.0, OMKIJK = 1.5;                       // rad/s: naar zijn plek, en naar iets waar hij naar kijkt
constexpr double STAPJE = 0.4;                                     // m/s voor zijn benen als hij zich omdraait
constexpr double VER = 45.0, DICHTBIJ = 7.0;                       // m: zo ver ziet hij een boot, en iemand te voet
constexpr double NEK = 1.15, ACHTER = 1.9, OMDRAAI = 0.9;          // rad: verder draait zijn hoofd niet, wat achter een zittende scout is ziet hij niet, en vanaf hier draait wie staat zich om
constexpr double GROET_BOOT = 32.0, GROET_JIJ = 10.0, GROET_S = 2.4;      // m, s
constexpr double OOG_STAAT = 1.6, OOG_ZIT = 1.15, RAND = 0.47;     // m boven zijn voeten; hoogte van een bank
constexpr double VEER = 4.0;                                       // 1/s: hoe vlot zijn hoofd draait
// waar de scouts zitten, kletsen en lopen. naar: waar hij heen kijkt, of tot waar hij loopt; v: m/s, 0 = hij blijft op zijn plek; rand: hij zit op de rand van de kade
constexpr struct { Plek p, naar; bool zit, rand; double v; int groep; bool hoort; } THUIS[] = {
	{{11.0, -32.92}, {11.0, -31.0}, true, false, 0.0, 0, true}, {{12.0, -31.08}, {12.0, -33.0}, true, false, 0.0, 0, true}, {{12.1, -32.90}, {12.1, -31.0}, true, false, 0.0, 0, true},      // de picknicktafel
	{{10.2, -2.6}, {9.2, -2.3}, false, false, 0.0, 1, true}, {{9.0, -2.9}, {10.0, -2.7}, false, false, 0.0, 1, true}, {{26.6, -0.62}, {26.3, 2.0}, true, true, 0.0, -1, true},
	{{12.0, -1.0}, {12.0, 28.0}, false, false, 1.1, -1, true}, {{19.2, -44.5}, {19.2, -34.8}, false, false, 1.3, -1, true}, {{14.6, -37.0}, {12.8, -25.0}, false, false, 1.2, -1, true},
	{{-5.90, -3.29}, {-7.8, -4.3}, true, false, 0.0, 2, false}, {{-7.0, -5.8}, {-7.8, -4.3}, false, false, 0.0, 2, false}};      // bij de vuurplaats van Stella Maris: die roep je niet

/// Beweegt x vloeiend naar doel, zonder er voorbij te schieten.
void veer(double& x, double& v, double doel, double dt) {
	v += (VEER * VEER * (doel - x) - 2.0 * VEER * v) * dt;
	x += v * dt;
}
}

bool Hulp::hoort(size_t nr) { return THUIS[nr].hoort; }

double Hulp::draai(Helper& h, double da, double dd, double snel, double dt) {
	const double nu = std::atan2(h.kijk_d, h.kijk_a), af = std::remainder(std::atan2(dd, da) - nu, TAU);
	const double hoek = nu + std::clamp(af, -snel * dt, snel * dt);
	h.kijk_a = std::cos(hoek);
	h.kijk_d = std::sin(hoek);
	return af;
}

void Hulp::begin() {
	gril.zet_seed(4177);
	for (const auto& q : THUIS) {
		Helper h;
		h.start = h.p = q.p;
		const double ver = afstand(q.p, q.naar), deel = q.v > 0.0 ? toeval.randf() : 0.0;
		h.kijk_a = (q.naar.a - q.p.a) / ver;
		h.kijk_d = (q.naar.d - q.p.d) / ver;
		h.p.a += (q.naar.a - q.p.a) * deel;
		h.p.d += (q.naar.d - q.p.d) * deel;
		h.zit = q.zit ? 1.0 : 0.0;
		h.laag = q.rand ? RAND : 0.0;
		h.let_t = 3.0 * gril.randf();
		wie.push_back(h);
	}
}

void Hulp::klets(double dt) {
	for (int g = 0; g < 3; g++) {
		Gesprek& q = gesprek[g];
		q.over -= dt;
		std::vector<int> er;
		for (size_t i = 0; i < wie.size(); i++) if (THUIS[i].groep == g && wie[i].fase == Helper::THUIS) er.push_back(static_cast<int>(i));
		const bool weg = std::find(er.begin(), er.end(), q.spreekt) == er.end();
		if (er.size() < 2) q.spreekt = -1;
		else if (q.over <= 0.0 || (weg && q.spreekt >= 0)) {      // de volgende, of het is even stil
			std::erase(er, q.spreekt);
			q.spreekt = gril.randf() < 0.22 ? -1 : er[static_cast<size_t>(gril.randf() * static_cast<double>(er.size())) % er.size()];
			q.over = q.spreekt < 0 ? 1.5 + 4.0 * gril.randf() : 3.0 + 6.5 * gril.randf();
		}
		for (size_t i = 0; i < wie.size(); i++) if (THUIS[i].groep == g) wie[i].praat = static_cast<int>(i) == q.spreekt;
	}
}

bool Hulp::waar(size_t nr, Plek& p, double& hoog) const {
	const int op = wie[nr].let_op;
	if (op > 0) {
		const Helper& h = wie[static_cast<size_t>(op - 1)];
		p = h.p;
		hoog = h.zit > 0.5 ? OOG_ZIT - h.laag : OOG_STAAT;
		return h.fase == Helper::THUIS;
	}
	for (const Ziet& z : ziet) if (op < 0 && z.id == -op - 1) {
		p = z.p;
		hoog = z.hoog;
		return afstand(p, wie[nr].p) < VER * 1.2;
	}
	return false;
}

/// Kiest af en toe iets anders om naar te kijken, en draait zijn hoofd en zo nodig zichzelf erheen.
void Hulp::let_op(size_t nr, double dt) {
	Helper& h = wie[nr];
	const auto& q = THUIS[nr];
	const bool loopt = q.v > 0.0 && h.rust <= 0.0;
	const auto opzij = [&](const Plek& p) { return std::remainder(std::atan2(p.d - h.p.d, p.a - h.p.a) - std::atan2(h.kijk_d, h.kijk_a), TAU); };
	h.let_t -= dt;
	if (h.let_t <= 0.0) {
		h.let_t = 1.4 + 4.2 * gril.randf();
		std::vector<std::pair<double, int>> keus = {{loopt ? 1.6 : 0.5, 0}};      // vaker nergens naar als hij loopt
		for (const Ziet& z : ziet) {
			const double ver = afstand(z.p, h.p), bereik = z.boot ? VER : DICHTBIJ;
			if (ver > bereik || (z.boot && z.vaart < 0.3) || (std::fabs(opzij(z.p)) > (loopt ? 1.0 : ACHTER) && (loopt || h.zit > 0.5))) continue;
			keus.push_back({(z.boot ? 2.8 : 1.6) * (1.0 - ver / bereik) + 0.1, -z.id - 1});
		}
		if (q.groep >= 0) {
			const int spreekt = gesprek[q.groep].spreekt;
			for (size_t i = 0; i < wie.size(); i++) if (i != nr && THUIS[i].groep == q.groep && wie[i].fase == Helper::THUIS) keus.push_back({spreekt == static_cast<int>(i) ? 2.2 : spreekt == static_cast<int>(nr) ? 1.3 : 0.4, static_cast<int>(i) + 1});
		}
		double som = 0.0;
		for (const auto& k : keus) som += k.first;
		double lot = gril.randf() * som;
		h.let_op = 0;
		for (const auto& [kans, wat] : keus) {
			if (lot < kans) {
				h.let_op = wat;
				break;
			}
			lot -= kans;
		}
	}
	Plek p;
	double hoog = 0.0, kop = 0.0, op = 0.0;
	const bool ziet_iets = waar(nr, p, hoog);
	if (ziet_iets) {
		const double af = opzij(p), oog = h.zit > 0.5 ? OOG_ZIT - h.laag : OOG_STAAT;
		if (h.zit < 0.5 && !loopt && std::fabs(af) > OMDRAAI) {
			draai(h, p.a - h.p.a, p.d - h.p.d, OMKIJK, dt);
			h.vaart = STAPJE;
		}
		if (std::fabs(af) < ACHTER) {
			kop = std::clamp(af, -NEK, NEK);
			op = std::clamp(std::atan2(hoog - oog, std::fmax(0.5, afstand(p, h.p))), -0.45, 0.25);
		}
	}
	veer(h.kop, h.kop_v, kop, dt);
	veer(h.op, h.op_v, op, dt);

	// groeten: niet iedereen, ieder een tikje later, en daarna een poos niet
	h.groet_rust -= dt;
	h.groet_t -= dt;
	if (h.groet_over >= 0.0) {
		h.groet_over -= dt;
		if (h.groet_over < 0.0 && ziet_iets) h.groet_t = GROET_S;
	} else if (ziet_iets && h.let_op < 0 && h.zit < 0.5 && h.groet_rust <= 0.0 && std::fabs(opzij(p)) < 1.0) {
		const auto z = std::find_if(ziet.begin(), ziet.end(), [&](const Ziet& x) { return x.id == -h.let_op - 1; });
		if (afstand(p, h.p) < (z->boot ? GROET_BOOT : GROET_JIJ)) {
			const bool doet = gril.randf() < 0.65;
			h.groet_rust = doet ? 45.0 + 40.0 * gril.randf() : 15.0;
			if (doet) {
				h.groet_over = 0.2 + 1.6 * gril.randf();
				h.let_t = std::fmax(h.let_t, h.groet_over + GROET_S + 0.5);
			}
		}
	}
}

void Hulp::leef(size_t nr, double dt) {
	Helper& h = wie[nr];
	const auto& q = THUIS[nr];
	h.vaart = h.buk = 0.0;
	h.juicht = false;
	h.zegt.clear();
	h.rust -= dt;
	let_op(nr, dt);
	const bool zwaait = h.groet_t > 0.0;
	const Plek& doel = q.v > 0.0 && h.terug ? q.p : q.naar;
	const Plek& van = q.v > 0.0 ? h.p : q.p;
	const double ver = afstand(van, doel);
	double af = 0.0;
	Plek waar_dan;
	double hoog = 0.0;
	const bool kijkt_om = h.zit < 0.5 && h.let_op != 0 && (q.v <= 0.0 || h.rust > 0.0) && waar(nr, waar_dan, hoog);
	if (ver > 0.01 && !zwaait && !kijkt_om && (q.v <= 0.0 || h.rust <= 0.0)) {      // rustig omdraaien, en dan pas lopen
		af = draai(h, doel.a - van.a, doel.d - van.d, DRAAI, dt);
		if (std::fabs(af) > 0.1) h.vaart = STAPJE;
	}
	if (q.zit) h.zit = std::fmin(1.0, h.zit + (std::fabs(af) < 0.2 ? dt * 2.0 : 0.0));
	h.doet = q.zit && h.zit > 0.0 ? Helper::ZIT : zwaait ? Helper::ZWAAIT : q.v > 0.0 ? Helper::LOOPT : Helper::STAAT;
	if (q.v <= 0.0 || zwaait || h.rust > 0.0 || std::fabs(af) > 0.6) return;
	const double stap = q.v * dt;
	const bool boot = ver > stap && in_de_weg(h.p, {h.p.a + (doel.a - h.p.a) / ver * stap, h.p.d + (doel.d - h.p.d) / ver * stap});      // dan gaat hij weer terug
	if (ver <= stap || boot) {      // aan het eind blijft hij even staan
		h.terug = !h.terug;
		h.rust = 2.5 + 8.0 * gril.randf();
		return;
	}
	h.vaart = q.v;
	h.p.a += (doel.a - h.p.a) / ver * stap;
	h.p.d += (doel.d - h.p.d) / ver * stap;
}

}  // namespace helling
