// De letters van een naam achter elkaar zetten, en de driehoeken van de boeiplaat eronder uitzoeken.
#include "naam_plaat.h"

#include <algorithm>
#include <cmath>
#include <cstring>

#include "../net/naam_filter.h"

namespace eigen {

namespace {
constexpr double MIDDEN = 1.92, VOOR = 2.42;               // m voor het midden van de boot; verder naar voren wordt de plaat te smal
constexpr double HOOG = 0.072, LAAG = 0.046, LANG = 1.45, SMAL = 0.74, TIL = 0.0015, RAND = 0.06;      // m; SMAL: zo ver mogen letters in elkaar
constexpr double KADER = 0.60;                             // deel van het plaatje dat een hoofdletter hoog is
constexpr int PX = 96, STAPPEN = 60, LUCHT = PX / 8;
constexpr double STAP = 0.05;

struct Lezer {
	const std::string& t;
	size_t i = 0;
	bool goed = true;
	template <class T> T een() {
		T w{};
		if (i + sizeof(T) > t.size()) goed = false;
		else std::memcpy(&w, t.data() + i, sizeof(T));
		i += sizeof(T);
		return w;
	}
};

Plaats operator+(const Plaats& a, const Plaats& b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
Plaats operator*(const Plaats& a, double f) { return {a.x * f, a.y * f, a.z * f}; }
double ver(const Plaats& a, const Plaats& b) { return std::sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y) + (a.z - b.z) * (a.z - b.z)); }
Plaats een_lang(const Plaats& a) {
	const double l = std::sqrt(a.x * a.x + a.y * a.y + a.z * a.z);
	return l > 0.0 ? a * (1.0 / l) : a;
}

/// Welke stukken overblijven als deze randen doormidden gaan: 0-2 = hoeken, 3-5 = midden van rand 0-1, 1-2 en 2-0.
std::vector<std::vector<int>> patroon(int randen) {
	switch (randen) {
		case 1: return {{0, 3, 2}, {3, 1, 2}};
		case 2: return {{1, 4, 0}, {4, 2, 0}};
		case 4: return {{2, 5, 1}, {5, 0, 1}};
		case 3: return {{3, 1, 4}, {0, 3, 4}, {0, 4, 2}};
		case 6: return {{4, 2, 5}, {1, 4, 5}, {1, 5, 0}};
		case 5: return {{5, 0, 3}, {2, 5, 3}, {2, 3, 1}};
		default: return {{0, 3, 5}, {3, 1, 4}, {5, 4, 2}, {3, 4, 5}};
	}
}
}

bool NaamPlaat::lees(const std::string& ruw) {
	Lezer in{ruw};
	std::vector<Strook> s;
	for (int i = 0; i < STAPPEN; i++) {
		const float a = in.een<float>(), b = in.een<float>(), c = in.een<float>();
		s.push_back({a, b, c});
	}
	std::vector<Hoek> h;
	const int n = in.een<int32_t>();
	for (int i = 0; i < n && in.goed; i++) {
		float w[6];
		for (float& q : w) q = in.een<float>();
		h.push_back({{w[0], w[1], w[2]}, {w[3], w[4], w[5]}});
	}
	std::map<uint32_t, Letter> l;
	const int aantal = in.een<int32_t>();
	for (int i = 0; i < aantal && in.goed; i++) {
		const uint32_t code = in.een<uint32_t>();
		Letter q;
		q.b = in.een<uint16_t>();
		q.h = in.een<uint16_t>();
		q.x = in.een<float>();
		q.y = in.een<float>();
		q.verder = in.een<float>();
		const size_t maat = static_cast<size_t>(q.b) * static_cast<size_t>(q.h);
		if (in.i + maat > ruw.size()) return false;
		q.punten.assign(ruw.begin() + static_cast<long>(in.i), ruw.begin() + static_cast<long>(in.i + maat));
		in.i += maat;
		l[code] = q;
	}
	std::map<std::pair<uint32_t, uint32_t>, float> p;
	const int k = in.een<int32_t>();
	for (int i = 0; i < k && in.goed; i++) {
		const uint32_t a = in.een<uint16_t>(), b = in.een<uint16_t>();
		p[{a, b}] = in.een<float>();
	}
	if (!in.goed || in.i != ruw.size() || h.size() % 3 != 0) return false;
	stroken = s;
	plaat = h;
	letters = l;
	paren = p;
	return true;
}

LetterBeeld NaamPlaat::beeld(const std::string& naam) const {
	const std::u32string t = net::van_utf8(naam);
	std::vector<double> begin;
	double x = LUCHT;
	for (size_t i = 0; i < t.size(); i++) {
		begin.push_back(std::round(x));      // de pen staat altijd op een heel beeldpunt, maar de rest telt door
		const auto l = letters.find(t[i]);
		if (l == letters.end()) continue;
		x += l->second.verder;
		const auto p = i + 1 < t.size() ? paren.find({t[i], t[i + 1]}) : paren.end();
		if (p != paren.end()) x += p->second;
	}
	LetterBeeld uit;
	uit.breed = static_cast<int>(std::round(x - LUCHT)) + LUCHT * 2;
	uit.hoog = static_cast<int>(std::lround(PX / KADER));
	uit.verhouding = static_cast<double>(uit.breed) / PX;
	uit.punten.assign(static_cast<size_t>(uit.breed) * static_cast<size_t>(uit.hoog), 0);
	const double basis = std::round(uit.hoog * 0.5 + PX * 0.5);
	for (size_t i = 0; i < t.size(); i++) {
		const auto l = letters.find(t[i]);
		if (l == letters.end()) continue;
		const Letter& q = l->second;
		const int ox = static_cast<int>(std::lround(begin[i] + q.x)), oy = static_cast<int>(std::lround(basis + q.y));
		for (int y = 0; y < q.h; y++) {
			for (int k = 0; k < q.b; k++) {
				if (ox + k < 0 || oy + y < 0 || ox + k >= uit.breed || oy + y >= uit.hoog) continue;
				uint8_t& doel = uit.punten[static_cast<size_t>((oy + y) * uit.breed + ox + k)];
				doel = std::max(doel, q.punten[static_cast<size_t>(y * q.b + k)]);
			}
		}
	}
	return uit;
}

NaamPlaat::Strook NaamPlaat::strook(double x) const {
	const double f = std::clamp(x / STAP - 0.5, 0.0, STAPPEN - 1.001);
	const size_t i = static_cast<size_t>(f);
	const double d = f - static_cast<double>(i);
	const Strook &a = stroken[i], &b = stroken[i + 1];
	return {a.onder + (b.onder - a.onder) * d, a.boven + (b.boven - a.boven) * d, a.lengte + (b.lengte - a.lengte) * d};
}

NaamVorm NaamPlaat::vorm(const std::string& naam, const std::function<void(Plaats&, Plaats&)>& duw) const {
	NaamVorm uit;
	if (!er() || naam.empty()) return uit;
	const double v = beeld(naam).verhouding;
	double h = HOOG;
	if (v * h > LANG) h = std::min(std::max(LAAG, LANG / (v * SMAL)), HOOG);
	const double b = std::min(v * h, LANG);
	const double midden = std::min(strook(MIDDEN).lengte, strook(VOOR).lengte - b * 0.5);      // lange namen groeien naar achteren
	struct Stuk { Hoek vlak[3], echt[3]; int diep; };
	std::vector<Stuk> stapel;
	for (size_t i = 0; i < plaat.size(); i += 3) {
		const auto [x0, x1] = std::minmax({plaat[i].p.x, plaat[i + 1].p.x, plaat[i + 2].p.x});
		if (strook(x1).lengte < midden - b * 0.5 || strook(x0).lengte > midden + b * 0.5) continue;
		Stuk s;
		for (size_t j = 0; j < 3; j++) {
			s.vlak[j] = s.echt[j] = plaat[i + j];
			if (duw) duw(s.echt[j].p, s.echt[j].n);
		}
		s.diep = 0;
		stapel.push_back(s);
		while (!stapel.empty()) {
			const Stuk g = stapel.back();
			stapel.pop_back();
			int randen = 0;
			for (int e = 0; e < 3; e++) if (g.diep < 6 && ver(g.vlak[e].p, g.vlak[(e + 1) % 3].p) > RAND) randen |= 1 << e;
			if (randen) {
				Hoek vlak[6], echt[6];
				for (int e = 0; e < 3; e++) {
					vlak[e] = g.vlak[e];
					echt[e] = g.echt[e];
					const int n = (e + 1) % 3;
					vlak[3 + e].p = (g.vlak[e].p + g.vlak[n].p) * 0.5;
					echt[3 + e] = {(g.echt[e].p + g.echt[n].p) * 0.5, een_lang(g.echt[e].n + g.echt[n].n)};
				}
				for (const std::vector<int>& q : patroon(randen)) {
					Stuk k;
					for (int e = 0; e < 3; e++) k.vlak[e] = vlak[q[e]], k.echt[e] = echt[q[e]];
					k.diep = g.diep + 1;
					stapel.push_back(k);
				}
				continue;
			}
			for (int e = 0; e < 3; e++) {
				const Plaats& q = g.vlak[e].p;
				const Strook t = strook(q.x);
				uit.punten.push_back(g.echt[e].p + g.echt[e].n * TIL);
				uit.normalen.push_back(g.echt[e].n);
				uit.uv.push_back(static_cast<float>(0.5 + (t.lengte - midden) / b * (q.z > 0.0 ? 1.0 : -1.0)));
				uit.uv.push_back(static_cast<float>(0.5 - (q.y - (t.onder + t.boven) * 0.5) / h * KADER));
			}
		}
	}
	return uit;
}

}  // namespace eigen
