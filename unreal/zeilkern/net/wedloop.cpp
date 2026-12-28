// De fasen van een wedstrijd tussen spelers. De klok is die van de server.
#include "wedloop.h"

namespace net {

Wedloop::Vaarder* WedloopLeider::zoek(int id) {
	for (Wedloop::Vaarder& v : stand.vaarders) if (v.id == id) return &v;
	return nullptr;
}

void WedloopLeider::opnieuw(const std::vector<Speler>& spelers) {
	stand.fase = Wedloop::WACHT;
	stand.ronde = (stand.ronde + 1) & 0xFFFF;
	stand.start_t = 0.0;
	stand.vaarders.clear();
	nog.clear();
	start_nu = false;
	eerste_t = -1.0;
	for (const Speler& s : spelers) stand.vaarders.push_back({s.id, 0, -1.0, false, s.naam});
	anders = true;
}

void WedloopLeider::erbij(const Speler& s, double t) {
	const bool mee = stand.fase == Wedloop::WACHT || stand.fase == Wedloop::AFTELLEN || (stand.fase == Wedloop::BEZIG && t - stand.start_t < NAKOMER);
	if (mee && !zoek(s.id)) stand.vaarders.push_back({s.id, 0, -1.0, false, s.naam});
	anders = true;
}

void WedloopLeider::weg(int id) {
	// wie al binnen is blijft in de uitslag staan
	std::erase_if(stand.vaarders, [&](const Wedloop::Vaarder& v) { return v.id == id && v.tijd < 0.0; });
	if (Wedloop::Vaarder* v = zoek(id)) v->id = 0;
	nog.erase(id);
	anders = true;
}

void WedloopLeider::hernoem(int id, const std::string& naam) {
	if (Wedloop::Vaarder* v = zoek(id)) v->naam = naam;
	anders = true;
}

void WedloopLeider::voortgang(int id, const Wens& w) {
	Wedloop::Vaarder* v = zoek(id);
	if (!v || w.ronde != stand.ronde || stand.fase != Wedloop::BEZIG || v->tijd >= 0.0 || v->gestopt) return;
	v->poort = std::max(v->poort, w.nr);
	nog[id] = w.b;
	if (w.a >= 0.0) v->tijd = w.a;
	v->gestopt = w.a < -1.5;
	sorteer();
	anders = true;
}

void WedloopLeider::wens(const Wens& w, const std::vector<Speler>& spelers) {
	switch (w.soort) {
		case Wens::RACE_KEUS: {
			const int soort = std::clamp(w.nr, 0, BANEN - 1);
			stand.aftellen = static_cast<int>(std::clamp(w.a, 10.0, 600.0));
			stand.zelf_start = w.b > 0.5;
			anders = true;
			if (soort != stand.soort) {
				stand.soort = soort;
				opnieuw(spelers);
			}
			break;
		}
		case Wens::RACE_START: start_nu = stand.fase == Wedloop::WACHT; break;
		case Wens::RACE_OPNIEUW: opnieuw(spelers); break;
		default: break;
	}
}

/// Binnen voor onderweg voor gestopt; onderweg telt eerst het doel en dan de meters.
void WedloopLeider::sorteer() {
	const auto rang = [&](const Wedloop::Vaarder& v) { return v.tijd >= 0.0 ? 0 : v.gestopt ? 2 : 1; };
	std::stable_sort(stand.vaarders.begin(), stand.vaarders.end(), [&](const Wedloop::Vaarder& p, const Wedloop::Vaarder& q) {
		if (rang(p) != rang(q)) return rang(p) < rang(q);
		if (rang(p) == 0) return p.tijd < q.tijd;
		if (p.poort != q.poort) return p.poort > q.poort;
		const auto np = nog.find(p.id), nq = nog.find(q.id);
		return np != nog.end() && nq != nog.end() && np->second < nq->second - 1.0;
	});
}

void WedloopLeider::stap(double t, const std::vector<Speler>& spelers) {
	if (spelers.empty()) {
		if (stand.fase != Wedloop::WACHT) opnieuw(spelers);
		return;
	}
	const Wedloop::Fase was = stand.fase;
	switch (stand.fase) {
		case Wedloop::WACHT:
			if (stand.zelf_start && !start_nu) break;
			start_nu = false;
			stand.fase = Wedloop::AFTELLEN;
			stand.start_t = t + stand.aftellen;
			break;
		case Wedloop::AFTELLEN:
			if (t >= stand.start_t) stand.fase = Wedloop::BEZIG;
			break;
		case Wedloop::BEZIG: {
			if (stand.vaarders.empty()) return opnieuw(spelers);      // wie meedeed is weg; wie toekeek hoeft niet te wachten
			bool klaar = true;
			const Wedloop::Vaarder* eerste = nullptr;
			for (const Wedloop::Vaarder& v : stand.vaarders) {
				klaar = klaar && (v.tijd >= 0.0 || v.gestopt);
				if (!eerste && v.tijd >= 0.0) eerste = &v;
			}
			if (!klaar && eerste && eerste_t < 0.0) {
				eerste_t = t;
				zin = eerste->naam + " is binnen! De rest heeft nog " + std::to_string(static_cast<int>(NA_EERSTE / 60.0)) + " minuten.";
			}
			if (!klaar && t - stand.start_t < MAX_DUUR && (eerste_t < 0.0 || t - eerste_t < NA_EERSTE)) break;
			for (Wedloop::Vaarder& v : stand.vaarders) v.gestopt = v.tijd < 0.0;
			stand.fase = Wedloop::UITSLAG;
			eind_t = t;
			break;
		}
		case Wedloop::UITSLAG:
			if (t - eind_t > UITSLAG_S) opnieuw(spelers);
			break;
	}
	anders = anders || stand.fase != was;
}

}  // namespace net
