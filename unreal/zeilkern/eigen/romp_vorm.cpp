// Een deuk uitrekenen: hoe ver elk punt opschuift, en waar de platen fijner verdeeld moeten worden.
#include "romp_vorm.h"

#include <map>
#include <unordered_map>
#include <utility>

#include "plaats.h"

namespace eigen {

namespace {
constexpr double FIJN = 6.0, FIJN_MIN = 0.018, GEEN = 1e9;      // rond een deuk zijn de randen hoogstens straal / FIJN lang, en nooit korter dan FIJN_MIN m
constexpr int DIEPST = 24;                                      // noodrem

/// Vlak bij de boeg liggen beide boorden binnen de straal: een klap op stuurboord duwt bakboord niet naar buiten.
double kant(const Plaats& q, const Plaats& p, const Plaats& n) {
	if (std::fabs(n.z) < 0.35 || std::fabs(p.z) < 0.03) return 1.0;
	return trap(0.0, std::min(0.06, std::fabs(p.z)), q.z * (p.z < 0.0 ? -1.0 : 1.0));
}

/// Zo lang mag een rand hier zijn.
double bij_deuk(const Plaats& a, const Plaats& b, const std::vector<Kuil>& kuil) {
	double kleinst = GEEN;
	for (const Kuil& k : kuil) if (lang2(op_stuk(k.p, a, b) - k.p) < k.r * k.r) kleinst = std::min(kleinst, std::max(FIJN_MIN, k.r / FIJN));
	return kleinst;
}

double straal(const Plaats& m, const Plaats& a, const Plaats& b, const Plaats& c) { return std::sqrt(std::max({lang2(a - m), lang2(b - m), lang2(c - m)})); }

/// Ligt de deuk midden op een grote plaat, zonder een rand te raken? Dan komt er een punt in het midden van de plaat bij.
bool middenin(const Plaats& a, const Plaats& b, const Plaats& c, const std::vector<Kuil>& kuil) {
	const Plaats m = (a + b + c) * (1.0 / 3.0);
	const double groot = straal(m, a, b, c);
	for (const Kuil& k : kuil) {
		if (groot < std::max(FIJN_MIN, k.r / FIJN) || ver(m, k.p) > groot + k.r) continue;
		Plaats n = kruis(b - a, c - a);
		if (lang2(n) < 1e-14) continue;
		n = een_lang(n);
		const Plaats q = k.p - n * punt(n, k.p - a);
		if (ver(q, k.p) < k.r && punt(n, kruis(b - a, q - a)) >= 0.0 && punt(n, kruis(c - b, q - b)) >= 0.0 && punt(n, kruis(a - c, q - c)) >= 0.0) return true;
	}
	return false;
}

int te_lang(const Plaats* t, const std::vector<Kuil>& kuil) {
	int m = 0;
	for (int e = 0; e < 3; e++) if (ver(t[e], t[(e + 1) % 3]) > bij_deuk(t[e], t[(e + 1) % 3], kuil)) m |= 1 << e;
	return m;
}

struct Punten {      // van een mesh, als Plaats
	Mesh& m;
	Plaats p(uint32_t i) const { return {m.p[i * 3], m.p[i * 3 + 1], m.p[i * 3 + 2]}; }
	Plaats n(uint32_t i) const { return {m.n[i * 3], m.n[i * 3 + 1], m.n[i * 3 + 2]}; }
	static void zet(std::vector<float>& v, uint32_t i, const Plaats& w) {
		v[i * 3] = static_cast<float>(w.x);
		v[i * 3 + 1] = static_cast<float>(w.y);
		v[i * 3 + 2] = static_cast<float>(w.z);
	}
	/// Een punt midden tussen deze punten.
	uint32_t erbij(const std::vector<uint32_t>& van) const {
		const uint32_t nieuw = static_cast<uint32_t>(m.punten());
		const double deel = 1.0 / static_cast<double>(van.size());
		Plaats q{}, r{0.0, 0.0, 0.0};
		for (const uint32_t i : van) { q = q + p(i) * deel; r = r + n(i); }
		m.p.resize(m.p.size() + 3);
		m.n.resize(m.n.size() + 3);
		zet(m.p, nieuw, q);
		zet(m.n, nieuw, een_lang(r));
		for (auto [rij, breed] : {std::pair<std::vector<float>*, size_t>{&m.raak, 4}, {&m.uv, 2}}) {
			if (rij->empty()) continue;
			for (size_t c = 0; c < breed; c++) {
				double som = 0.0;
				for (const uint32_t i : van) som += (*rij)[i * breed + c] * deel;
				rij->push_back(static_cast<float>(c == 3 ? (*rij)[van[0] * breed + 3] : som));      // de vierde is alleen links- of rechtsom
			}
		}
		return nieuw;
	}
};
}

const std::vector<std::vector<int>>& patroon(int randen) {
	static const std::vector<std::vector<int>> P[8] = {{{0, 1, 2}}, {{0, 3, 2}, {3, 1, 2}}, {{1, 4, 0}, {4, 2, 0}}, {{3, 1, 4}, {0, 3, 4}, {0, 4, 2}}, {{2, 5, 1}, {5, 0, 1}},
		{{5, 0, 3}, {2, 5, 3}, {2, 3, 1}}, {{4, 2, 5}, {1, 4, 5}, {1, 5, 0}}, {{0, 3, 5}, {3, 1, 4}, {5, 4, 2}, {3, 4, 5}}};
	return P[randen & 7];
}

std::vector<Kuil> kuilen(const std::vector<Deuk>& deuken) {
	std::vector<Kuil> uit;
	for (const Deuk& d : deuken) {
		const Plaats n = een_lang(d.n);
		Plaats a = kruis({0.0, 1.0, 0.0}, n);
		a = lang(a) > 0.1 ? een_lang(a) : Plaats{1.0, 0.0, 0.0};
		const Plaats b = kruis(n, a);
		uit.push_back({d.p, n, d.r, d.diep * 0.80});
		const double h = (d.zaad % 628) * 0.01;
		for (int k = 0; k < 2; k++) {
			const double w = h + k * 2.4;
			uit.push_back({d.p + (a * std::cos(w) + b * std::sin(w)) * (d.r * 0.34), n, d.r * (0.52 - 0.12 * k), d.diep * 0.26});
		}
	}
	return uit;
}

void duw(Plaats& q, Plaats& n, const std::vector<Kuil>& kuil) {
	Plaats u{}, m = n;
	for (const Kuil& k : kuil) {
		const Plaats d = q - k.p;
		const double rr = k.r * k.r, s = lang2(d) / rr;
		if (s >= 1.0) continue;
		const double e = (1.0 - s) * kant(q, k.p, k.n);
		u = u - k.n * (k.diep * e * (1.0 - s));
		m = m + d * (-4.0 * k.diep * e / rr * punt(k.n, n));      // helling van de kuil
	}
	q = q + u;
	n = een_lang(m);
}

VelOpRomp op_huid(const Vel& vel, const std::vector<Kuil>& kuil, double til) {
	struct Stuk { Plaats p[3], n[3]; int diep; };
	VelOpRomp uit;
	std::vector<Stuk> stapel;
	std::vector<Kuil> bij;
	for (size_t i = 0; i + 2 < vel.p.size(); i += 3) {
		const Plaats mid = (vel.p[i] + vel.p[i + 1] + vel.p[i + 2]) * (1.0 / 3.0);
		const double groot = straal(mid, vel.p[i], vel.p[i + 1], vel.p[i + 2]);
		bij.clear();
		for (const Kuil& k : kuil) if (ver(mid, k.p) < k.r + groot + 0.001) bij.push_back(k);
		stapel.push_back({{vel.p[i], vel.p[i + 1], vel.p[i + 2]}, {vel.n[i], vel.n[i + 1], vel.n[i + 2]}, 0});
		while (!stapel.empty()) {
			const Stuk t = stapel.back();
			stapel.pop_back();
			if (!bij.empty() && t.diep < DIEPST) {
				const int m = te_lang(t.p, bij);
				if (m != 0) {
					Plaats p[6], n[6];
					for (int e = 0; e < 3; e++) {
						const int f = (e + 1) % 3;
						p[e] = t.p[e];
						n[e] = t.n[e];
						p[3 + e] = (t.p[e] + t.p[f]) * 0.5;
						n[3 + e] = een_lang(t.n[e] + t.n[f]);
					}
					for (const std::vector<int>& s : patroon(m)) stapel.push_back({{p[s[0]], p[s[1]], p[s[2]]}, {n[s[0]], n[s[1]], n[s[2]]}, t.diep + 1});
					continue;
				}
				if (middenin(t.p[0], t.p[1], t.p[2], bij)) {
					const Plaats mp = (t.p[0] + t.p[1] + t.p[2]) * (1.0 / 3.0), mn = een_lang(t.n[0] + t.n[1] + t.n[2]);
					for (int e = 0; e < 3; e++) stapel.push_back({{t.p[e], t.p[(e + 1) % 3], mp}, {t.n[e], t.n[(e + 1) % 3], mn}, t.diep + 1});
					continue;
				}
			}
			for (int e = 0; e < 3; e++) {
				Plaats p = t.p[e], n = t.n[e];
				if (!bij.empty()) duw(p, n, bij);
				uit.gaaf.push_back(t.p[e]);
				uit.p.push_back(p + n * til);
				uit.n.push_back(n);
			}
		}
	}
	return uit;
}

bool vervorm(const Mesh& bron, const std::vector<Kuil>& kuil, bool fijn, Mesh& uit) {
	std::map<size_t, std::vector<Kuil>> raak;      // begin van een driehoek -> de kuilen die hem kunnen raken
	const auto plek = [&](uint32_t i) { return Plaats{bron.p[i * 3], bron.p[i * 3 + 1], bron.p[i * 3 + 2]}; };
	for (size_t t = 0; t + 2 < bron.hoek.size(); t += 3) {
		const Plaats a = plek(bron.hoek[t]), b = plek(bron.hoek[t + 1]), c = plek(bron.hoek[t + 2]);
		const Plaats mid = (a + b + c) * (1.0 / 3.0);
		for (const Kuil& k : kuil) {
			if (std::fabs(mid.x - k.p.x) > k.r + 6.0) continue;
			if (ver(mid, k.p) < k.r + straal(mid, a, b, c)) raak[t].push_back(k);
		}
	}
	if (raak.empty()) return false;
	uit = bron;
	Punten m{uit};
	std::unordered_map<uint64_t, uint32_t> midden;      // rand -> nieuw punt, zodat de buren het delen
	std::vector<bool> doen(uit.punten(), false);
	struct Drie { uint32_t h[3]; int diep; };
	std::vector<Drie> stapel;
	for (const auto& [t, bij] : raak) {
		stapel.push_back({{bron.hoek[t], bron.hoek[t + 1], bron.hoek[t + 2]}, 0});
		bool eerste = true;
		while (!stapel.empty()) {
			const Drie q = stapel.back();
			stapel.pop_back();
			const Plaats p[3] = {m.p(q.h[0]), m.p(q.h[1]), m.p(q.h[2])};
			const int rand = fijn && q.diep < DIEPST ? te_lang(p, bij) : 0;
			if (rand != 0) {
				uint32_t h[6] = {q.h[0], q.h[1], q.h[2], 0, 0, 0};
				for (int e = 0; e < 3; e++) {
					if (!(rand & (1 << e))) continue;
					const uint32_t i = q.h[e], j = q.h[(e + 1) % 3];
					const uint64_t sleutel = static_cast<uint64_t>(std::min(i, j)) << 32 | std::max(i, j);
					const auto er = midden.find(sleutel);
					h[3 + e] = er != midden.end() ? er->second : (midden[sleutel] = m.erbij({i, j}));
				}
				for (const std::vector<int>& s : patroon(rand)) stapel.push_back({{h[s[0]], h[s[1]], h[s[2]]}, q.diep + 1});
				continue;
			}
			if (fijn && q.diep < DIEPST && middenin(p[0], p[1], p[2], bij)) {
				const uint32_t mid = m.erbij({q.h[0], q.h[1], q.h[2]});
				for (int e = 0; e < 3; e++) stapel.push_back({{q.h[e], q.h[(e + 1) % 3], mid}, q.diep + 1});
				continue;
			}
			doen.resize(uit.punten(), false);
			for (int e = 0; e < 3; e++) {
				doen[q.h[e]] = true;
				if (eerste) uit.hoek[t + static_cast<size_t>(e)] = q.h[e];
				else uit.hoek.push_back(q.h[e]);
			}
			eerste = false;
		}
	}
	for (uint32_t i = 0; i < doen.size(); i++) {
		if (!doen[i]) continue;
		Plaats p = m.p(i), n = m.n(i);
		duw(p, n, kuil);
		Punten::zet(uit.p, i, p);
		Punten::zet(uit.n, i, n);
	}
	return true;
}

}  // namespace eigen
