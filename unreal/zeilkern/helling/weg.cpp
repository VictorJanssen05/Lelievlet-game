// Een route om muren en boten heen: A* over vakjes, en daarna de knikken eruit.
#include "weg.h"

#include <algorithm>
#include <queue>

namespace helling {

void Weg::rooster() {
	dicht.assign(static_cast<size_t>(v.na * v.nd), false);
	for (int k = 0; k < v.na * v.nd; k++) dicht[static_cast<size_t>(k)] = !loopbaar(midden(k % v.na, k / v.na));
}

/// Het dichtstbijzijnde vrije vakje, of -1.
int Weg::vakje(const Plek& p) const {
	int beste = -1;
	double ver = 1e9;
	const int ca = static_cast<int>(std::lround(p.a / v.maat)) - v.a0, cd = static_cast<int>(std::lround(p.d / v.maat)) - v.d0;
	for (int a = ca - v.rond; a <= ca + v.rond; a++) for (int d = cd - v.rond; d <= cd + v.rond; d++) {
		const double af = afstand(p, midden(a, d));
		if (!vrij(a, d) || af >= ver) continue;
		ver = af;
		beste = d * v.na + a;
	}
	return beste;
}

bool Weg::vrij_zicht(const Plek& p, const Plek& q) const {
	const int n = static_cast<int>(std::ceil(afstand(p, q) / 0.3));
	for (int k = 1; k < n; k++) if (!loopbaar({p.a + (q.a - p.a) * k / n, p.d + (q.d - p.d) * k / n})) return false;
	return true;
}

bool Weg::heel(const Plek& van, const std::vector<Plek>& pad) const {
	Plek p = van;
	for (const Plek& q : pad) {
		if (!vrij_zicht(p, q)) return false;
		p = q;
	}
	return !pad.empty();
}

std::vector<Plek> Weg::pad(const Plek& van, const Plek& naar) const {
	std::vector<Plek> ruw;
	const int begin = vakje(van), eind = vakje(naar);
	if (begin >= 0 && eind >= 0) {      // A*, schuin alleen als beide vakjes ernaast vrij zijn
		std::vector<double> tot(dicht.size(), 1e9);
		std::vector<int> uit(dicht.size(), -1);
		std::priority_queue<std::pair<double, int>, std::vector<std::pair<double, int>>, std::greater<>> rij;
		const auto nog = [&](int k) { return std::hypot(k % v.na - eind % v.na, k / v.na - eind / v.na); };
		tot[static_cast<size_t>(begin)] = 0.0;
		rij.push({nog(begin), begin});
		while (!rij.empty() && rij.top().second != eind) {
			const int k = rij.top().second, a = k % v.na, d = k / v.na;
			rij.pop();
			for (int da = -1; da <= 1; da++) for (int dd = -1; dd <= 1; dd++) {
				if ((da == 0 && dd == 0) || !vrij(a + da, d + dd) || !vrij(a + da, d) || !vrij(a, d + dd)) continue;
				const int q = (d + dd) * v.na + a + da;
				const double w = tot[static_cast<size_t>(k)] + std::hypot(da, dd);
				if (w >= tot[static_cast<size_t>(q)] - 1e-9) continue;
				tot[static_cast<size_t>(q)] = w;
				uit[static_cast<size_t>(q)] = k;
				rij.push({w + nog(q), q});
			}
		}
		if (tot[static_cast<size_t>(eind)] < 1e9) for (int k = eind; k >= 0; k = uit[static_cast<size_t>(k)]) ruw.push_back(midden(k % v.na, k / v.na));
		std::reverse(ruw.begin(), ruw.end());
	}
	ruw.push_back(naar);
	std::vector<Plek> uit;
	Plek p = van;
	for (size_t i = 0; i < ruw.size(); i++) {
		size_t j = ruw.size() - 1;
		while (j > i && !vrij_zicht(p, ruw[j])) j--;
		p = ruw[j];
		uit.push_back(p);
		i = j;
	}
	return uit;
}

}  // namespace helling
