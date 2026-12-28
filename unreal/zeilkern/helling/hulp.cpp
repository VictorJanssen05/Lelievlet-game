// Wie er komt, waar hij langs loopt en wat hij roept. Zelfde getallen als helling_hulp.gd. Wat ze doen als je niet roept, staat in thuis.cpp.
#include "hulp.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double HOORT = 30.0, LOOP_V = 2.6, TERUG_V = 1.3;      // m; m/s heen in een drafje, terug rustig
const char* const ANTWOORD[] = {"Ik kom!", "Ja, wacht!", "Ik help mee!", "Onderweg!", "Tuurlijk!"};
constexpr double DRAAI = 4.5;                                     // rad/s als hij loopt
}

Hulp::Hulp(const Terrein& t) : weg({-2, -50, 32, 90, 1.0, 2}, [&t](const Plek& p) { return t.vloer(p) && !t.geblokt(p, 0.35); }) {
	begin();
}

int Hulp::tel(Helper::Fase f) const { return static_cast<int>(std::count_if(wie.begin(), wie.end(), [f](const Helper& h) { return h.fase == f; })); }

int Hulp::roep(const Plek& van, const Plaatsen& plaats, int hooguit) {
	weg.rooster();
	std::vector<Helper*> nieuw;
	int vol = 0;
	for (size_t i = 0; i < wie.size(); i++) {
		Helper& h = wie[i];
		if (h.fase == Helper::HEEN || h.fase == Helper::BEZIG) vol++;
		else if (hoort(i) && afstand(van, h.p) < HOORT) nieuw.push_back(&h);
	}
	// wie het dichtstbij is, krijgt de voorste vrije plek; zijn er genoeg handen, dan blijft de rest waar hij was
	std::sort(nieuw.begin(), nieuw.end(), [&](const Helper* x, const Helper* y) { return afstand(van, x->p) < afstand(van, y->p); });
	nieuw.resize(std::min(nieuw.size(), static_cast<size_t>(std::max(0, hooguit - vol))));
	int i = 1;
	for (Helper* h : nieuw) {
		const auto bezet = [&](int nr) { return std::any_of(wie.begin(), wie.end(), [&](const Helper& q) { return (q.fase == Helper::HEEN || q.fase == Helper::BEZIG) && q.plaats == nr; }); };
		while (bezet(i)) i++;
		if (lijn_nr >= 0 && h == &wie[static_cast<size_t>(lijn_nr)]) lijn_nr = -1;      // de kar gaat voor
		if (!h->helpt()) {
			h->wacht = 0.3 + 0.8 * toeval.randf();
			if (h->fase == Helper::THUIS) h->start = h->p;      // wie liep, gaat straks daar verder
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

void Hulp::verder(double dt, const Plaatsen& plaats, double v, double kijk_a, double kijk_d) {
	klets(dt);
	for (size_t i = 0; i < wie.size(); i++) {
		Helper& h = wie[i];
		if (h.fase == Helper::THUIS) {
			leef(i, dt);
			continue;
		}
		const double op = std::fmin(1.0, dt * 4.0);      // opstaan, en weer voor zich kijken
		h.zit = std::fmax(0.0, h.zit - dt * 2.0);
		h.praat = false;
		if (h.fase != Helper::LIJN) {
			h.kop -= h.kop * op;
			h.op -= h.op * op;
			h.kop_v = h.op_v = 0.0;
			h.buk = std::fmax(0.0, h.buk - dt * 2.0);
		}
		h.zegt_t -= dt;
		if (h.zegt_t <= 0.0) h.zegt.clear();
		h.wacht -= dt;
		h.vaart = 0.0;
		if (h.fase == Helper::BEZIG) {
			h.p = plaats(h.plaats);
			h.vaart = std::fabs(v);
			draai(h, kijk_a, kijk_d, DRAAI, dt);
			continue;
		}
		if (h.fase == Helper::LIJN) {
			hand_aan_lijn(h, dt);
			continue;
		}
		if (h.wacht > 0.0) continue;
		h.juicht = false;
		if (h.fase == Helper::HEEN) h.pad.back() = plaats(h.plaats);      // de kar gaat ondertussen door
		h.vaart = h.fase == Helper::HEEN || h.fase == Helper::LIJN_HEEN ? LOOP_V : TERUG_V;
		const Plek doel = h.pad.front();
		const double ver = afstand(h.p, doel), stap = h.vaart * dt;
		if (ver > stap) {
			draai(h, doel.a - h.p.a, doel.d - h.p.d, DRAAI, dt);
			h.p.a += (doel.a - h.p.a) / ver * stap;
			h.p.d += (doel.d - h.p.d) / ver * stap;
			continue;
		}
		h.p = doel;
		h.pad.erase(h.pad.begin());
		if (h.pad.empty()) h.fase = h.fase == Helper::HEEN ? Helper::BEZIG : h.fase == Helper::LIJN_HEEN ? Helper::LIJN : Helper::THUIS;
	}
}

}  // namespace helling
