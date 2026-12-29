// Zie vlaggen.h. Een vlag is hier geen stoffensom maar een vorm: elke rij doek loopt vanaf de stok met de wind mee, zakt door als het
// zacht waait, en golven lopen met de wind naar het losse eind. Elke rij houdt zijn lengte, dus het doek rekt niet uit.
#include "vlaggen.h"

#include "stand3.h"

namespace vletspel {

namespace {

constexpr double SLAP = 2.6;        // m/s: hierbij hangt de vlag onder 45 graden
constexpr double TRAAG = 0.6;       // s: zo snel volgt hij de wind
constexpr double STOK = 0.05;       // m van het hart van de stok tot het doek

double golflengte(double lang) { return 0.48 * lang + 0.25; }      // m: ruim anderhalve golf in het doek

constexpr Vlaggen::Vlag DE_PLAS[] = {
	{Vlaggen::WAL, 0, "nederland", {-595.270, 10.977, -58.459}, {-595.270, 9.923, -58.459}, 1.7},      // aan de gaffel van de mast van Maasgroep 18
	{Vlaggen::WAL, 0, "scouting", {-594.181, 9.615, -56.866}, {-594.181, 8.685, -56.866}, 1.5},        // aan de ra
	{Vlaggen::WAL, 0, "nederland", {-564.416, 9.558, -81.685}, {-564.416, 8.442, -81.685}, 1.8},        // aan zijn eigen mast
	{Vlaggen::AVONTUUR, 0, "nederland", {-12.080, 3.546, 0.0}, {-11.776, 2.730, 0.0}, 1.32},           // aan de schuine stok op de spiegel
	{Vlaggen::BALDUR, 0, "nederland", {-0.619, 1.971, 0.245}, {-0.534, 1.580, 0.245}, 0.6},                // aan de stok op de beting (gereedschap/baldur.py)
};
constexpr Vlaggen::Vlag HARDERHAVEN[] = {
	{Vlaggen::WAL, 0, "nederland", {-388.0, 9.408, -417.2}, {-388.0, 8.288, -417.2}, 1.8},
	{Vlaggen::PONTON, 0, "nederland", {0.216, 4.07, 0.0}, {0.216, 3.17, 0.0}, 1.35},
	{Vlaggen::PONTON, 1, "nederland", {-1.885, 3.91, 0.90}, {-1.885, 3.01, 0.90}, 1.35},
	{Vlaggen::PONTON, 2, "nederland", {-0.259, 4.45, 0.0}, {-0.259, 3.55, 0.0}, 1.35},
};

}  // namespace

void Vlaggen::begin(int gebied) {
	if (gebied == 0) vlaggen.assign(std::begin(DE_PLAS), std::end(DE_PLAS));
	else vlaggen.assign(std::begin(HARDERHAVEN), std::end(HARDERHAVEN));
	standen.clear();
	uit.clear();
	const std::vector<Vlag> alle = std::move(vlaggen);
	vlaggen.clear();
	for (const Vlag& v : alle) erbij(v);
}

void Vlaggen::erbij(const Vlag& v) {
	vlaggen.push_back(v);
	standen.emplace_back();
	standen.back().klok = 7.3 * static_cast<double>(standen.size() - 1);      // elke vlag op zijn eigen moment
	uit.emplace_back();
	uit.back().soort = v.soort;
	uit.back().zichtbaar = v.aan == WAL;
}

void Vlaggen::zet(size_t nr, const Houding& h, const Punt& vaart) {
	standen[nr].op = h;
	standen[nr].vaart = vaart;
	uit[nr].zichtbaar = h.zichtbaar;
}

void Vlaggen::verder(const Wind& wind, double dt) {
	for (size_t i = 0; i < vlaggen.size(); i++) {
		Stand& s = standen[i];
		if (!uit[i].zichtbaar) continue;
		const Vector3 plek = stand(s.op) * vec(vlaggen[i].top);
		Vector3 w = vec(wind(punt(plek))) - vec(s.vaart);
		w.y = 0.0;
		s.klok += dt;
		// kleine draaiingen en vlaagjes die de wind op het water niet heeft: huizen en bomen
		const double t = s.klok, draai = 0.10 * std::sin(0.83 * t) + 0.07 * std::sin(1.71 * t + 1.0), kracht = 1.0 + 0.14 * std::sin(0.57 * t + 2.0) + 0.09 * std::sin(1.33 * t);
		w = Vector3(w.x * std::cos(draai) - w.z * std::sin(draai), 0.0, w.x * std::sin(draai) + w.z * std::cos(draai)) * kracht;
		s.wind = s.begonnen ? punt(vec(s.wind).lerp(w, 1.0 - std::exp(-dt / TRAAG))) : punt(w);
		s.begonnen = true;
		const double loopt = 0.35 + 0.42 * vec(s.wind).length();      // m/s: de golven lopen trager dan de wind
		s.fase = std::fmod(s.fase + GD_TAU / golflengte(vlaggen[i].lang) * loopt * dt, GD_TAU * 1000.0);
		teken(vlaggen[i], s, uit[i]);
	}
}

void Vlaggen::teken(const Vlag& v, const Stand& s, VlagBeeld& b) const {
	constexpr int NU = VlagBeeld::NU, NV = VlagBeeld::NV, RIJ = NU + 1;
	const Stand3 op = stand(s.op);
	const Vector3 top = op * vec(v.top), onder = op * vec(v.onder), wind = vec(s.wind);
	const double u = maxf(wind.length(), 0.05), hoog = (onder - top).length(), slap = (SLAP / u) * (SLAP / u);
	const Vector3 mee = wind.length() > 0.05 ? wind * (1.0 / u) : Vector3(1.0, 0.0, 0.0), dwars(-mee.z, 0.0, mee.x), neer(0.0, -1.0, 0.0);
	const double k = GD_TAU / golflengte(v.lang), stap = v.lang / NU, wapper = 0.18 + 0.62 * clampf((u - 1.0) / 6.0, 0.0, 1.0);
	std::vector<Vector3> p(static_cast<size_t>(RIJ * (NV + 1)));
	for (int j = 0; j <= NV; j++) {
		const double f = static_cast<double>(j) / NV, h = f * hoog;
		Vector3 q = top.lerp(onder, f) + mee * STOK;
		for (int i = 0; i <= NU; i++) {
			p[static_cast<size_t>(j * RIJ + i)] = q;
			const double x = (i + 0.5) * stap, deel = x / v.lang;
			const double hang = std::atan(slap * (0.6 + 0.8 * deel)), plooi = std::sin(hang) * std::sin(hang);      // 0 strak in de wind, 1 langs de stok
			const double uitslag = wapper * std::cos(hang) * std::sqrt(minf(deel * 1.6, 1.0));
			// een grote golf die onderaan achterloopt, een kleinere die er schuin doorheen loopt, en af en toe een slag die het losse eind omgooit
			const double groot = k * x - s.fase + 1.5 * h, klein = 1.9 * k * x - 1.73 * s.fase - 2.4 * h + 1.0, eind = deel * deel * std::sin(0.37 * s.fase - 1.2 * h);
			const double hoek = uitslag * (std::sin(groot) + 0.34 * std::sin(klein) + 0.35 * eind)
					+ plooi * 1.25 * std::sin(8.0 * f + 2.5 * deel + 0.25 * std::sin(s.fase * 0.5));
			const double zak = hang + 0.20 * uitslag * deel * std::sin(groot * 0.8 + 1.9);      // de boven- en onderrand golven op en neer
			const Vector3 langs = mee * std::cos(hoek) + dwars * std::sin(hoek);
			q += (langs * std::cos(zak) + neer * std::sin(zak)) * stap;
		}
	}
	b.punten.resize(p.size());
	b.normalen.resize(p.size());
	for (int j = 0; j <= NV; j++) {
		for (int i = 0; i <= NU; i++) {
			const auto bij = [&](int a, int c) { return p[static_cast<size_t>(std::clamp(c, 0, NV) * RIJ + std::clamp(a, 0, NU))]; };
			const Vector3 n = (bij(i + 1, j) - bij(i - 1, j)).cross(bij(i, j + 1) - bij(i, j - 1));
			const size_t nr = static_cast<size_t>(j * RIJ + i);
			b.punten[nr] = punt(p[nr]);
			b.normalen[nr] = punt(n.length_squared() > 1e-12 ? n.normalized() : dwars);
		}
	}
}

}  // namespace vletspel
