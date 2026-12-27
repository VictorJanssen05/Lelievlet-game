// Het vel over de romp waarop alle krassen en kapotte lak getekend worden, en de plaatjes erbij (scripts/render/schade_vel.gd).
#include "boot_schade.h"
#include "plaats.h"

namespace eigen {

namespace {
constexpr int N = KlusPlek::N, VAKKEN = SchadeBeeld::VAKKEN, ZIJDE = SchadeBeeld::ZIJDE, PLEKKEN = SchadeBeeld::PLEKKEN;
constexpr double TIL = 0.003;      // m dat het vel van de romp af ligt

struct Hoek { double u, v; Plaats p, n; };

/// Knip een driehoek af op de rand van zijn vak, anders lekt de buurman in het plaatje erin.
std::vector<Hoek> knip(std::vector<Hoek> h) {
	for (int rand = 0; rand < 4 && !h.empty(); rand++) {
		std::vector<Hoek> uit;
		const auto binnen = [&](const Hoek& q) { const double w = rand < 2 ? q.u : q.v; return rand % 2 == 0 ? w : 1.0 - w; };
		for (size_t i = 0; i < h.size(); i++) {
			const Hoek &a = h[i], &b = h[(i + 1) % h.size()];
			const double da = binnen(a), db = binnen(b);
			if (da >= 0.0) uit.push_back(a);
			if (da * db < 0.0) {
				const double t = da / (da - db);
				uit.push_back({a.u + (b.u - a.u) * t, a.v + (b.v - a.v) * t, a.p + (b.p - a.p) * t, a.n + (b.n - a.n) * t});
			}
		}
		h.swap(uit);
	}
	return h;
}

/// Vakjes waar echt romp onder zit.
void vul_driehoek(std::vector<uint8_t>& r, const double (&u)[3], const double (&v)[3]) {
	const auto van = [](const double (&w)[3]) { return std::clamp(static_cast<int>(std::floor(std::min({w[0], w[1], w[2]}) * N - 0.5)), 0, N); };
	const auto tot = [](const double (&w)[3]) { return std::clamp(static_cast<int>(std::ceil(std::max({w[0], w[1], w[2]}) * N + 0.5)), 0, N); };
	for (int y = van(v); y < tot(v); y++) {
		for (int x = van(u); x < tot(u); x++) {
			const double px = (x + 0.5) / N, py = (y + 0.5) / N;
			int links = 0, rechts = 0;
			for (int e = 0; e < 3; e++) {
				const int f = (e + 1) % 3;
				const double w = (u[f] - u[e]) * (py - v[e]) - (v[f] - v[e]) * (px - u[e]);
				links += w >= 0.0;
				rechts += w <= 0.0;
			}
			if (links == 3 || rechts == 3) r[static_cast<size_t>(y * N + x)] = 1;
		}
	}
}

uint8_t byte(double w) { return static_cast<uint8_t>(std::clamp(w, 0.0, 1.0) * 255.0 + 0.5); }
}

void BootSchade::maak_vel(Bezit& q) const {
	KlusPlek& k = *q.k;
	const Vel onder = romp.onder(k.d.zone, k.d.p, k.d.n, k.d.r);
	if (k.grootte() == 0) {
		std::vector<uint8_t> hier(static_cast<size_t>(N * N), 0);
		for (size_t i = 0; i < onder.p.size(); i += 3) {
			double u[3], v[3];
			for (size_t j = 0; j < 3; j++) k.uv(onder.p[i + j], u[j], v[j]);
			vul_driehoek(hier, u, v);
		}
		k.vul(hier);
	}
	const VelOpRomp vel = op_huid(onder, putten, TIL);
	q.p.clear();
	q.n.clear();
	q.uv.clear();
	for (size_t i = 0; i < vel.p.size(); i += 3) {
		std::vector<Hoek> h(3);
		for (size_t j = 0; j < 3; j++) {
			k.uv(vel.gaaf[i + j], h[j].u, h[j].v);
			h[j].p = vel.p[i + j];
			h[j].n = vel.n[i + j];
		}
		h = knip(std::move(h));
		for (size_t j = 1; j + 1 < h.size(); j++) {
			for (const size_t w : {size_t{0}, j, j + 1}) {
				q.p.insert(q.p.end(), {static_cast<float>(h[w].p.x), static_cast<float>(h[w].p.y), static_cast<float>(h[w].p.z)});
				q.n.insert(q.n.end(), {static_cast<float>(h[w].n.x), static_cast<float>(h[w].n.y), static_cast<float>(h[w].n.z)});
				q.uv.insert(q.uv.end(), {static_cast<float>((q.vak % VAKKEN + std::clamp(h[w].u, 0.0, 1.0)) / VAKKEN), static_cast<float>((q.vak / VAKKEN + std::clamp(h[w].v, 0.0, 1.0)) / VAKKEN)});
			}
		}
	}
}

/// Het raster van een plek in zijn vak van de twee plaatjes.
void BootSchade::teken(const Bezit& q) {
	for (int y = 0; y < N; y++) {
		for (int x = 0; x < N; x++) {
			const size_t naar = static_cast<size_t>(((q.vak / VAKKEN * N + y) * ZIJDE + q.vak % VAKKEN * N + x) * 4);
			uint8_t w[8];
			q.k->beeld(y * N + x, w);
			if (x == 0 || y == 0 || x == N - 1 || y == N - 1) w[6] = 0;
			for (size_t c = 0; c < 4; c++) b.a[naar + c] = w[c], b.b[naar + c] = w[4 + c];
		}
	}
	q.k->veranderd = false;
}

const SchadeBeeld& BootSchade::beeld() {
	if (!romp.er()) return b;
	if (b.a.empty()) {
		b.a.assign(static_cast<size_t>(ZIJDE * ZIJDE * 4), 0);
		b.b = b.a;
		b.eig.assign(static_cast<size_t>(PLEKKEN * SchadeBeeld::RIJEN * 4), 0);
	}
	if (nieuwe_vorm) {
		nieuwe_vorm = false;
		b.vorm_versie++;
		b.punten.clear();
		b.normalen.clear();
		b.uv.clear();
		for (Bezit& q : bezit) {
			if (q.p.empty()) maak_vel(q);
			q.k->veranderd = true;
			b.punten.insert(b.punten.end(), q.p.begin(), q.p.end());
			b.normalen.insert(b.normalen.end(), q.n.begin(), q.n.end());
			b.uv.insert(b.uv.end(), q.uv.begin(), q.uv.end());
		}
	}
	bool anders = false;
	std::vector<uint8_t> eig(b.eig.size(), 0);
	for (const Bezit& q : bezit) {
		const KlusPlek& k = *q.k;
		if (k.veranderd) {
			teken(q);
			anders = true;
		}
		const SpulInfo& verf = SPUL[VERF_ROOD + static_cast<int>(k.d.zone)];
		const auto zet = [&](int rij, double r, double g, double bl, double w) {
			uint8_t* naar = &eig[static_cast<size_t>((rij * PLEKKEN + q.vak) * 4)];
			naar[0] = byte(r), naar[1] = byte(g), naar[2] = byte(bl), naar[3] = byte(w);
		};
		if (k.hout() && lak) zet(0, ((lak >> 16) & 255) / 255.0, ((lak >> 8) & 255) / 255.0, (lak & 255) / 255.0, 1.0);
		else zet(0, verf.r, verf.g, verf.b, k.hout() ? 1.0 : 0.0);
		double gloed = 0.0;
		for (const Deuk& d : deuken) if (ver(d.p, k.d.p) < d.r) gloed = std::max(gloed, warm(d));
		zet(1, k.d.ernst, k.d.r * 2.0 / 0.6, (k.d.zaad % 97) / 255.0, k.d.stap == DROGEN ? 1.0 - k.droog_t / KlusPlek::DROOG_T : 0.0);
		zet(2, &k == wijs ? 1.0 : 0.0, trap(VERS * 0.4, VERS, k.klaar_t), gloed, k.d.stap == GRONDEN ? 1.0 : 0.0);
	}
	if (eig != b.eig) {
		b.eig = eig;
		anders = true;
	}
	if (anders) b.plaat_versie++;
	return b;
}

}  // namespace eigen
