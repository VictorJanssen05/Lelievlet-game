// De weg van de sleepboot van de computer over open water (slepen.h): de kortste over een raster, liefst ruim van steigers en de kant.
#include <queue>

#include "ligplaatsen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double VAK = 3.0, RAND = 90.0;                   // m: grootte van een vakje, en zo ver buiten begin en eind zoekt hij nog
constexpr int64_t MEEST = 400;                             // vakjes langs een kant
constexpr double DICHT = 1.3, KRAP = 3.0, RUIM = 10.0;     // m vrij water: hier kan hij niet door, hier liever niet, en hier zonder zorgen
}

std::vector<Vector2> VletSpel::Binnen::Slepen::vaarweg(const Vector2& p, const Vector2& q) const {
	const Vector2 laag(minf(p.x, q.x) - RAND, minf(p.y, q.y) - RAND);
	const int64_t nx = static_cast<int64_t>((absf(p.x - q.x) + 2.0 * RAND) / VAK) + 1, nz = static_cast<int64_t>((absf(p.y - q.y) + 2.0 * RAND) / VAK) + 1;
	if (nx > MEEST || nz > MEEST) return {};
	const auto vakje = [&](const Vector2& w) { return static_cast<int64_t>((w.y - laag.y) / VAK) * nx + static_cast<int64_t>((w.x - laag.x) / VAK); };
	const auto midden = [&](int64_t k) { return laag + Vector2((static_cast<double>(k % nx) + 0.5) * VAK, (static_cast<double>(k / nx) + 0.5) * VAK); };
	std::vector<double> vrij(static_cast<size_t>(nx * nz));
	for (int64_t k = 0; k < nx * nz; k++) vrij[static_cast<size_t>(k)] = -b.plas.land_sdf(midden(k).x, midden(k).y);
	const auto leg = [&](const Vector2& a, const Vector2& c, double r) {
		const double om = r + RUIM;
		const int64_t x0 = maxi(0, static_cast<int64_t>((minf(a.x, c.x) - om - laag.x) / VAK)), x1 = mini(nx - 1, static_cast<int64_t>((maxf(a.x, c.x) + om - laag.x) / VAK));
		const int64_t z0 = maxi(0, static_cast<int64_t>((minf(a.y, c.y) - om - laag.y) / VAK)), z1 = mini(nz - 1, static_cast<int64_t>((maxf(a.y, c.y) + om - laag.y) / VAK));
		for (int64_t z = z0; z <= z1; z++) for (int64_t x = x0; x <= x1; x++) {
			double& d = vrij[static_cast<size_t>(z * nx + x)];
			d = minf(d, wedstrijd::afstand_lijnstuk(midden(z * nx + x), a, c) - r);
		}
	};
	for (const Vorm& v : b.vormen) leg(v.a, v.b, v.r);
	for (const Motorplek& m : b.motorboten) if (!m.weg && m.boot->vast) leg(m.vorm().a, m.vorm().b, m.breed);
	for (int i = 0; b.ligplaatsen->kan() && i < b.ligplaatsen->aantal(); i++) {
		if (!b.ligplaatsen->te_zien(i)) continue;
		const Punt& w = b.ligplaatsen->boot(i).boot.plek;
		leg(Vector2(w.x, w.z), Vector2(w.x, w.z), 1.5);
	}
	const int64_t van = vakje(p), eind = vakje(q);
	const auto prijs = [&](int64_t k) {
		const double d = vrij[static_cast<size_t>(k)];
		return k == van ? 1.0 : d < DICHT ? 1e9 : d < KRAP ? 25.0 : 1.0 + 4.0 * clampf((RUIM - d) / (RUIM - KRAP), 0.0, 1.0);
	};
	std::vector<double> tot(vrij.size(), 1e9);
	std::vector<int64_t> uit(vrij.size(), -1);
	std::priority_queue<std::pair<double, int64_t>, std::vector<std::pair<double, int64_t>>, std::greater<>> rij;
	tot[static_cast<size_t>(van)] = 0.0;
	rij.push({0.0, van});
	while (!rij.empty() && rij.top().second != eind) {
		const auto [w, k] = rij.top();
		rij.pop();
		if (w > tot[static_cast<size_t>(k)]) continue;
		for (int64_t dz = -1; dz <= 1; dz++) for (int64_t dx = -1; dx <= 1; dx++) {
			const int64_t x = k % nx + dx, z = k / nx + dz, n = z * nx + x;
			if (x < 0 || z < 0 || x >= nx || z >= nz || n == k) continue;
			const double som = w + prijs(n) * std::hypot(dx, dz);
			if (som >= 1e9 || som >= tot[static_cast<size_t>(n)]) continue;
			tot[static_cast<size_t>(n)] = som;
			uit[static_cast<size_t>(n)] = k;
			rij.push({som, n});
		}
	}
	if (uit[static_cast<size_t>(eind)] < 0) return {};
	std::vector<Vector2> weg;
	for (int64_t k = eind; k != van; k = uit[static_cast<size_t>(k)]) weg.push_back(midden(k));
	weg.push_back(p);
	std::reverse(weg.begin(), weg.end());
	for (int ronde = 0; ronde < 3; ronde++) for (size_t i = 1; i + 1 < weg.size(); i++) weg[i] = (weg[i - 1] + weg[i] * 2.0 + weg[i + 1]) * 0.25;      // de hoekjes eraf
	return weg;
}

}  // namespace vletspel
