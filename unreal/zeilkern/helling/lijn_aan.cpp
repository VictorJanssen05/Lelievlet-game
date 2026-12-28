// Een scout komt aanlopen als je aanlegt, pakt je lijn aan en legt hem vast.
#include "hulp.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double KOMT = 26.0, RUIM = 1.2;                 // m: van verder weg komt niemand; zo ver mag de boot schuiven voor hij meeloopt
constexpr double LOOPT_DOOR = 16.0;                       // m
constexpr double GEDULD = 40.0;                           // s
constexpr double HURK = 1.4, BIND = 2.6, KLAAR = 5.0;     // per s, en s sinds de lijn vastligt: dan staat hij weer op, en dan gaat hij
const char* const KOM[] = {"Gooi je lijn maar!", "Ik pak je lijn wel!", "Kom maar, ik heb je!"};
const char* const VAST[] = {"Hij ligt vast!", "Zo, die zit!", "Vast! Mooi aangelegd!"};
}

bool Hulp::pak_lijn(const Plek& rand, const Plek& hij) {
	if (lijn_nr >= 0) {
		Helper& h = wie[static_cast<size_t>(lijn_nr)];
		const Plek nu = h.pad.empty() ? h.p : h.pad.back();
		lijn_rand = rand;
		if (afstand(nu, hij) < RUIM || lijn_t >= 0.0) return true;
		const std::vector<Plek> pad = weg.pad(h.p, hij);
		if (!weg.heel(h.p, pad)) return false;
		h.pad = pad;
		h.fase = Helper::LIJN_HEEN;
		return true;
	}
	weg.rooster();
	std::vector<size_t> er;
	for (size_t i = 0; i < wie.size(); i++) if (hoort(i) && wie[i].fase == Helper::THUIS && wie[i].zit <= 0.0 && afstand(wie[i].p, hij) < KOMT) er.push_back(i);
	std::sort(er.begin(), er.end(), [&](size_t x, size_t y) { return afstand(wie[x].p, hij) < afstand(wie[y].p, hij); });
	for (const size_t i : er) {
		Helper& h = wie[i];
		const std::vector<Plek> pad = weg.pad(h.p, hij);
		if (!weg.heel(h.p, pad)) continue;
		h.start = h.p;
		h.pad = pad;
		h.fase = Helper::LIJN_HEEN;
		h.wacht = 0.3 + 0.6 * gril.randf();
		h.groet_t = 0.0;
		h.groet_over = -1.0;
		h.zegt = KOM[static_cast<size_t>(gril.randf() * 3.0) % 3];
		h.zegt_t = 3.0;
		lijn_nr = static_cast<int>(i);
		lijn_rand = rand;
		lijn_t = -1.0;
		return true;
	}
	return false;
}

void Hulp::lijn_klaar(bool vast) {
	if (lijn_nr < 0 || lijn_t >= 0.0) return;
	Helper& h = wie[static_cast<size_t>(lijn_nr)];
	if (vast && (h.fase == Helper::LIJN || afstand(h.p, h.pad.back()) < LOOPT_DOOR)) {      // hij is er bijna: dan legt hij hem nog even goed vast
		lijn_t = 0.0;
		return;
	}
	h.fase = Helper::LIJN_TERUG;      // je was hem voor, of je vaart door
	h.wacht = 0.5;
	h.pad = weg.pad(h.p, h.start);
	lijn_nr = -1;
}

/// Hij staat klaar, hurkt bij de rand om hem vast te leggen, en gaat dan weer.
void Hulp::hand_aan_lijn(Helper& h, double dt) {
	draai(h, lijn_rand.a - h.p.a, lijn_rand.d - h.p.d, 4.0, dt);
	const double wil = lijn_t >= 0.0 && lijn_t < BIND ? 1.0 : 0.0;
	h.buk += std::clamp(wil - h.buk, -HURK * dt, HURK * dt);
	if (lijn_t < 0.0) {
		if (h.wacht < -GEDULD) lijn_klaar(false);      // je legt toch niet aan
		return;
	}
	const bool net = lijn_t < BIND && lijn_t + dt >= BIND;
	lijn_t += dt;
	if (net) {
		h.zegt = VAST[static_cast<size_t>(gril.randf() * 3.0) % 3];
		h.zegt_t = 2.4;
	}
	if (lijn_t < KLAAR) return;
	h.fase = Helper::LIJN_TERUG;
	h.pad = weg.pad(h.p, h.start);
	lijn_nr = -1;
}

}  // namespace helling
