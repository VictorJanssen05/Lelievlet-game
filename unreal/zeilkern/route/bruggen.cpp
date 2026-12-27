// Onder welke brug lig je, welke komt eraan, en wat doet een brug met een staande mast.
#include "bruggen.h"

#include <cmath>

namespace route {

namespace {
constexpr double VAK = 24.0;                                  // m, zoekvakken
constexpr double MAST_K = 9000.0, MAST_C = 2600.0, MAST_R = 0.35;      // N/m, Ns/m en m: de mast tegen de rand van een brug

int in_vak(double w) { return static_cast<int>(std::floor(w / VAK)); }
Vector2 op_lijn(const Vector2& p, const Vector2& a, const Vector2& b) {
	const Vector2 d = b - a;
	const double l2 = d.dot(d);
	return l2 > 0.0 ? a + d * clampf((p - a).dot(d) / l2, 0.0, 1.0) : a;
}
template <class M, class T> void zet(M& vakken, const Vector2& lo, const Vector2& hi, const T& wat) {
	for (int j = in_vak(lo.y); j <= in_vak(hi.y); j++) for (int i = in_vak(lo.x); i <= in_vak(hi.x); i++) vakken[{i, j}].push_back(wat);
}
}

void Bruggen::lees(const Variant& bron) {
	for (const Variant& v : bron) {
		Brug b;
		b.onder = getal(v["onder"]);
		b.boven = getal(v["boven"]);
		Vector2 lo(1e9, 1e9), hi(-1e9, -1e9);
		for (const Variant& p : v["vlak"]) {
			const Vector2 q(getal(p[0]), getal(p[1]));
			b.vlak.append(q);
			lo = Vector2(minf(lo.x, q.x), minf(lo.y, q.y));
			hi = Vector2(maxf(hi.x, q.x), maxf(hi.y, q.y));
		}
		b.midden = (lo + hi) * 0.5;
		for (const Variant& l : v["rand"]) {
			const Vector2 p(getal(l[0]), getal(l[1])), q(getal(l[2]), getal(l[3]));
			b.rand.push_back({p, q});
			zet(rand_vak, Vector2(minf(p.x, q.x) - 2.0, minf(p.y, q.y) - 2.0), Vector2(maxf(p.x, q.x) + 2.0, maxf(p.y, q.y) + 2.0), std::make_pair(p, q));
		}
		zet(vlak_vak, lo, hi, static_cast<int>(bruggen.size()));
		bruggen.push_back(b);
	}
}

const Brug* Bruggen::boven(const Vector2& p) const {
	const auto v = vlak_vak.find({in_vak(p.x), in_vak(p.y)});
	if (v != vlak_vak.end()) for (const int i : v->second) if (punt_in_veelhoek(p, bruggen[static_cast<size_t>(i)].vlak)) return &bruggen[static_cast<size_t>(i)];
	return nullptr;
}

const Brug* Bruggen::bij(const Vector2& p, double ver, double& afstand) const {
	const Brug* uit = nullptr;
	afstand = ver;
	for (const Brug& b : bruggen) {
		if (b.midden.distance_to(p) > ver + 150.0) continue;
		double d = 0.0;
		if (!punt_in_veelhoek(p, b.vlak)) {
			d = GD_INF;
			for (const auto& l : b.rand) d = minf(d, op_lijn(p, l.first, l.second).distance_to(p));
		}
		if (d < afstand) {
			afstand = d;
			uit = &b;
		}
	}
	return uit;
}

Vector2 Bruggen::mast_kracht(const Vector2& p, const Vector2& v) const {
	Vector2 f;
	const auto rand = rand_vak.find({in_vak(p.x), in_vak(p.y)});
	if (rand == rand_vak.end()) return f;
	for (const auto& l : rand->second) {
		const Vector2 d = p - op_lijn(p, l.first, l.second);
		const double af = std::sqrt(d.dot(d));
		if (af >= MAST_R || af <= 1e-4) continue;
		const Vector2 n = d / af;
		f = f + n * maxf(0.0, MAST_K * (MAST_R - af) - MAST_C * v.dot(n));
	}
	return f;
}

}  // namespace route
