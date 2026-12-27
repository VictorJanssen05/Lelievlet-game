// Wie er komt, waar hij langs loopt en wat hij roept. Zelfde getallen als helling_hulp.gd.
#include "hulp.h"

#include <algorithm>
#include <queue>

namespace helling {

namespace {
constexpr double HOORT = 30.0, LOOP_V = 2.6, TERUG_V = 1.3;      // m; m/s heen in een drafje, terug rustig
const char* const ANTWOORD[] = {"Ik kom!", "Ja, wacht!", "Ik help mee!", "Onderweg!", "Tuurlijk!"};
// waar de scouts van Maasgroep 18 zitten, kletsen en lopen (shore_scouts.gd); bij wie heen en weer loopt het midden
constexpr Plek THUIS[] = {{11.0, -32.92}, {12.0, -31.08}, {12.1, -32.90}, {10.2, -2.6}, {9.0, -2.9}, {24.6, -1.9}, {12.0, 13.5}, {19.2, -39.6}, {13.7, -31.0}};
}

Hulp::Hulp(const Terrein& terrein) : t(terrein) {
	for (const Plek& p : THUIS) {
		Helper h;
		h.start = h.p = p;
		wie.push_back(h);
	}
}

int Hulp::tel(Helper::Fase f) const { return static_cast<int>(std::count_if(wie.begin(), wie.end(), [f](const Helper& h) { return h.fase == f; })); }

int Hulp::roep(const Plek& van, const Plaatsen& plaats, int hooguit) {
	rooster();
	std::vector<Helper*> nieuw;
	int vol = 0;
	for (Helper& h : wie) {
		if (h.fase == Helper::HEEN || h.fase == Helper::BEZIG) vol++;
		else if (afstand(van, h.p) < HOORT) nieuw.push_back(&h);
	}
	// wie het dichtstbij is, krijgt de voorste vrije plek; zijn er genoeg handen, dan blijft de rest waar hij was
	std::sort(nieuw.begin(), nieuw.end(), [&](const Helper* x, const Helper* y) { return afstand(van, x->p) < afstand(van, y->p); });
	nieuw.resize(std::min(nieuw.size(), static_cast<size_t>(std::max(0, hooguit - vol))));
	int i = 1;
	for (Helper* h : nieuw) {
		const auto bezet = [&](int nr) { return std::any_of(wie.begin(), wie.end(), [&](const Helper& q) { return (q.fase == Helper::HEEN || q.fase == Helper::BEZIG) && q.plaats == nr; }); };
		while (bezet(i)) i++;
		if (h->fase == Helper::THUIS) h->wacht = 0.3 + 0.8 * toeval.randf();
		h->fase = Helper::HEEN;
		h->plaats = i;
		h->pad = pad(h->p, plaats(i));
		h->zegt = ANTWOORD[i % 5];
		h->zegt_t = 2.5;
	}
	return static_cast<int>(nieuw.size());
}

void Hulp::naar_huis(bool juich) {
	bool gebouwd = false;
	for (Helper& h : wie) {
		if (h.fase != Helper::HEEN && h.fase != Helper::BEZIG) continue;
		if (!gebouwd) rooster();
		gebouwd = true;
		h.fase = Helper::TERUG;
		h.wacht = juich ? 3.0 + toeval.randf() : 0.4;
		h.juicht = juich;
		h.pad = pad(h.p, h.start);
		if (!juich || (h.plaats != 2 && h.plaats != 5)) continue;      // niet allemaal door elkaar
		h.zegt = h.plaats == 2 ? "Hij staat!" : "Goed zo!";
		h.zegt_t = 2.6;
	}
}

void Hulp::verder(double dt, const Plaatsen& plaats, double v, double kijk_a, double kijk_d) {
	for (Helper& h : wie) {
		if (h.fase == Helper::THUIS) continue;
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

// ---------------------------------------------------------------- de weg zoeken
void Hulp::rooster() {
	dicht.assign(static_cast<size_t>(NA * ND), false);
	for (int d = 0; d < ND; d++) for (int a = 0; a < NA; a++) dicht[static_cast<size_t>(d * NA + a)] = !loopbaar({static_cast<double>(a + A0), static_cast<double>(d + D0)});
}

/// Het dichtstbijzijnde vrije vakje, of -1.
int Hulp::vakje(const Plek& p) const {
	int beste = -1;
	double ver = 1e9;
	const int ca = static_cast<int>(std::lround(p.a)) - A0, cd = static_cast<int>(std::lround(p.d)) - D0;
	for (int a = ca - 2; a <= ca + 2; a++) for (int d = cd - 2; d <= cd + 2; d++) {
		const double af = afstand(p, {static_cast<double>(a + A0), static_cast<double>(d + D0)});
		if (!vrij(a, d) || af >= ver) continue;
		ver = af;
		beste = d * NA + a;
	}
	return beste;
}

bool Hulp::vrij_zicht(const Plek& p, const Plek& q) const {
	const int n = static_cast<int>(std::ceil(afstand(p, q) / 0.3));
	for (int k = 1; k < n; k++) if (!loopbaar({p.a + (q.a - p.a) * k / n, p.d + (q.d - p.d) * k / n})) return false;
	return true;
}

std::vector<Plek> Hulp::pad(const Plek& van, const Plek& naar) const {
	std::vector<Plek> ruw;
	const int begin = vakje(van), eind = vakje(naar);
	if (begin >= 0 && eind >= 0) {      // A*, schuin alleen als beide vakjes ernaast vrij zijn
		std::vector<double> tot(dicht.size(), 1e9);
		std::vector<int> uit(dicht.size(), -1);
		std::priority_queue<std::pair<double, int>, std::vector<std::pair<double, int>>, std::greater<>> rij;
		const auto nog = [&](int k) { return std::hypot(k % NA - eind % NA, k / NA - eind / NA); };
		tot[static_cast<size_t>(begin)] = 0.0;
		rij.push({nog(begin), begin});
		while (!rij.empty() && rij.top().second != eind) {
			const int k = rij.top().second, a = k % NA, d = k / NA;
			rij.pop();
			for (int da = -1; da <= 1; da++) for (int dd = -1; dd <= 1; dd++) {
				if ((da == 0 && dd == 0) || !vrij(a + da, d + dd) || !vrij(a + da, d) || !vrij(a, d + dd)) continue;
				const int q = (d + dd) * NA + a + da;
				const double w = tot[static_cast<size_t>(k)] + std::hypot(da, dd);
				if (w >= tot[static_cast<size_t>(q)] - 1e-9) continue;
				tot[static_cast<size_t>(q)] = w;
				uit[static_cast<size_t>(q)] = k;
				rij.push({w + nog(q), q});
			}
		}
		if (tot[static_cast<size_t>(eind)] < 1e9) for (int k = eind; k >= 0; k = uit[static_cast<size_t>(k)]) ruw.push_back({static_cast<double>(k % NA + A0), static_cast<double>(k / NA + D0)});
		std::reverse(ruw.begin(), ruw.end());
	}
	ruw.push_back(naar);
	std::vector<Plek> weg;
	Plek p = van;
	for (size_t i = 0; i < ruw.size(); i++) {
		size_t j = ruw.size() - 1;
		while (j > i && !vrij_zicht(p, ruw[j])) j--;
		p = ruw[j];
		weg.push_back(p);
		i = j;
	}
	return weg;
}

}  // namespace helling
