// Wie er komt, waar hij langs loopt en wat hij roept. Zelfde getallen als helling_hulp.gd.
#include "hulp.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double HOORT = 30.0, LOOP_V = 2.6, TERUG_V = 1.3;      // m; m/s heen in een drafje, terug rustig
const char* const ANTWOORD[] = {"Ik kom!", "Ja, wacht!", "Ik help mee!", "Onderweg!", "Tuurlijk!"};
constexpr double DRAAI = 2.6, ZWAAI_OM = 11.0, ZWAAIT_S = 2.2;    // rad/s; s
// waar de scouts zitten, kletsen en lopen (shore_scouts.gd). naar: waar hij heen kijkt, of tot waar hij loopt; v: m/s, 0 = hij blijft op zijn plek
constexpr struct { Plek p, naar; bool zit; double v; bool zwaait, hoort; } THUIS[] = {
	{{11.0, -32.92}, {11.0, -31.0}, true, 0.0, false, true}, {{12.0, -31.08}, {12.0, -33.0}, true, 0.0, false, true}, {{12.1, -32.90}, {12.1, -31.0}, true, 0.0, false, true},      // de picknicktafel
	{{10.2, -2.6}, {9.2, -2.3}, false, 0.0, true, true}, {{9.0, -2.9}, {10.0, -2.7}, false, 0.0, false, true}, {{24.6, -1.9}, {24.9, -0.9}, false, 0.0, false, true},
	{{12.0, -1.0}, {12.0, 28.0}, false, 1.1, false, true}, {{19.2, -44.5}, {19.2, -34.8}, false, 1.3, false, true}, {{14.6, -37.0}, {12.8, -25.0}, false, 1.2, false, true},
	{{-5.90, -3.29}, {-7.8, -4.3}, true, 0.0, false, false}, {{-7.0, -5.8}, {-7.8, -4.3}, false, 0.0, false, false}};      // bij de vuurplaats van Stella Maris: die roep je niet
}

Hulp::Hulp(const Terrein& t) : weg({-2, -50, 32, 90, 1.0, 2}, [&t](const Plek& p) { return t.vloer(p) && !t.geblokt(p, 0.35); }) {
	for (const auto& q : THUIS) {
		Helper h;
		h.start = h.p = q.p;
		const double ver = afstand(q.p, q.naar), deel = q.v > 0.0 ? toeval.randf() : 0.0;
		h.kijk_a = (q.naar.a - q.p.a) / ver;
		h.kijk_d = (q.naar.d - q.p.d) / ver;
		h.p.a += (q.naar.a - q.p.a) * deel;
		h.p.d += (q.naar.d - q.p.d) * deel;
		wie.push_back(h);
	}
}

int Hulp::tel(Helper::Fase f) const { return static_cast<int>(std::count_if(wie.begin(), wie.end(), [f](const Helper& h) { return h.fase == f; })); }

int Hulp::roep(const Plek& van, const Plaatsen& plaats, int hooguit) {
	weg.rooster();
	std::vector<Helper*> nieuw;
	int vol = 0;
	for (size_t i = 0; i < wie.size(); i++) {
		Helper& h = wie[i];
		if (h.fase == Helper::HEEN || h.fase == Helper::BEZIG) vol++;
		else if (THUIS[i].hoort && afstand(van, h.p) < HOORT) nieuw.push_back(&h);
	}
	// wie het dichtstbij is, krijgt de voorste vrije plek; zijn er genoeg handen, dan blijft de rest waar hij was
	std::sort(nieuw.begin(), nieuw.end(), [&](const Helper* x, const Helper* y) { return afstand(van, x->p) < afstand(van, y->p); });
	nieuw.resize(std::min(nieuw.size(), static_cast<size_t>(std::max(0, hooguit - vol))));
	int i = 1;
	for (Helper* h : nieuw) {
		const auto bezet = [&](int nr) { return std::any_of(wie.begin(), wie.end(), [&](const Helper& q) { return (q.fase == Helper::HEEN || q.fase == Helper::BEZIG) && q.plaats == nr; }); };
		while (bezet(i)) i++;
		if (h->fase == Helper::THUIS) {
			h->wacht = 0.3 + 0.8 * toeval.randf();
			h->start = h->p;      // wie liep, gaat straks daar verder
		}
		h->fase = Helper::HEEN;
		h->plaats = i;
		h->pad = weg.pad(h->p, plaats(i));
		h->zegt = ANTWOORD[i % 5];
		h->zegt_t = 2.5;
	}
	return static_cast<int>(nieuw.size());
}

void Hulp::naar_huis(bool juich) {
	bool gebouwd = false;
	for (Helper& h : wie) {
		if (h.fase != Helper::HEEN && h.fase != Helper::BEZIG) continue;
		if (!gebouwd) weg.rooster();
		gebouwd = true;
		h.fase = Helper::TERUG;
		h.wacht = juich ? 3.0 + toeval.randf() : 0.4;
		h.juicht = juich;
		h.pad = weg.pad(h.p, h.start);
		if (!juich || (h.plaats != 2 && h.plaats != 5)) continue;      // niet allemaal door elkaar
		h.zegt = h.plaats == 2 ? "Hij staat!" : "Goed zo!";
		h.zegt_t = 2.6;
	}
}

void Hulp::leef(size_t nr, double dt) {
	Helper& h = wie[nr];
	const auto& q = THUIS[nr];
	const Plek& doel = q.v > 0.0 && h.terug ? q.p : q.naar;
	const Plek& van = q.v > 0.0 ? h.p : q.p;
	const double ver = afstand(van, doel);
	h.vaart = 0.0;
	double af = 0.0;
	if (ver > 0.01) {      // rustig omdraaien, en dan pas lopen
		const double nu = std::atan2(h.kijk_d, h.kijk_a);
		af = std::remainder(std::atan2(doel.d - van.d, doel.a - van.a) - nu, 6.283185307179586);
		const double hoek = nu + std::clamp(af, -DRAAI * dt, DRAAI * dt);
		h.kijk_a = std::cos(hoek);
		h.kijk_d = std::sin(hoek);
	}
	h.doet = q.zit ? Helper::ZIT : q.zwaait && std::fmod(tijd, ZWAAI_OM) < ZWAAIT_S ? Helper::ZWAAIT : q.v > 0.0 ? Helper::LOOPT : Helper::STAAT;
	if (q.v <= 0.0 || std::fabs(af) > 0.6) return;
	const double stap = q.v * dt;
	if (ver <= stap) {
		h.terug = !h.terug;
		return;
	}
	h.vaart = q.v;
	h.p.a += (doel.a - h.p.a) / ver * stap;
	h.p.d += (doel.d - h.p.d) / ver * stap;
}

void Hulp::verder(double dt, const Plaatsen& plaats, double v, double kijk_a, double kijk_d) {
	tijd += dt;
	for (size_t i = 0; i < wie.size(); i++) {
		Helper& h = wie[i];
		if (h.fase == Helper::THUIS) {
			leef(i, dt);
			continue;
		}
		h.zegt_t -= dt;
		if (h.zegt_t <= 0.0) h.zegt.clear();
		h.wacht -= dt;
		h.vaart = 0.0;
		if (h.fase == Helper::BEZIG) {
			h.p = plaats(h.plaats);
			h.vaart = std::fabs(v);
			h.kijk_a = kijk_a;
			h.kijk_d = kijk_d;
			continue;
		}
		if (h.wacht > 0.0) continue;
		h.juicht = false;
		if (h.fase == Helper::HEEN) h.pad.back() = plaats(h.plaats);      // de kar gaat ondertussen door
		h.vaart = h.fase == Helper::HEEN ? LOOP_V : TERUG_V;
		const Plek doel = h.pad.front();
		const double ver = afstand(h.p, doel), stap = h.vaart * dt;
		if (ver > stap) {
			h.kijk_a = (doel.a - h.p.a) / ver;
			h.kijk_d = (doel.d - h.p.d) / ver;
			h.p.a += h.kijk_a * stap;
			h.p.d += h.kijk_d * stap;
			continue;
		}
		h.p = doel;
		h.pad.erase(h.pad.begin());
		if (h.pad.empty()) h.fase = h.fase == Helper::HEEN ? Helper::BEZIG : Helper::THUIS;
	}
}

}  // namespace helling
