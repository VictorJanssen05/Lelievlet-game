// De plaatjes maakt gereedschap/plaskaart.py. Donkere vlekken op het water zijn vlagen, lichte zijn stiltes, net als op de plas zelf.
#include "minikaart.h"

#include <cmath>
#include <cstdlib>

#include "hud_maat.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;

static constexpr double VOL = 0.45;            // zoveel meer of minder wind dan gemiddeld is de volle kleur
static constexpr int RIJEN = 1;                // per beeld
static constexpr int STAPPEN = 6;              // zoveel tinten donker en licht
static constexpr uint32_t HARD = 0x08123000, STIL = 0xD7EBF500, JIJ = 0xFF4A2EFF;

void MiniKaart::begin(const Plas& plas, const std::string& naam, double half_) {
	plaatje = naam;
	half = half_;
	for (int j = 0; j < FIJN; j++) for (int i = 0; i < FIJN; i++) nat[static_cast<size_t>(j * FIJN + i)] = plas.land_sdf(midden(i, FIJN), midden(j, FIJN)) < -half / FIJN;
}

void MiniKaart::ververs(EnvState& env) {
	for (int k = 0; k < RIJEN; k++, rij = (rij + 1) % N) {
		for (int i = 0; i < N; i++) {
			vlaag[static_cast<size_t>(rij * N + i)] = static_cast<float>(clampf((env.gust_at(midden(i, N), midden(rij, N), env.sim_time) - 1.0) / VOL, -1.0, 1.0));
		}
	}
}

int MiniKaart::stap(int i, int j) const {
	const double u = clampf((i + 0.5) * N / FIJN - 0.5, 0.0, N - 1.001), v = clampf((j + 0.5) * N / FIJN - 0.5, 0.0, N - 1.001);
	const int a = static_cast<int>(u), b = static_cast<int>(v);
	const auto w = [&](int di, int dj) { return static_cast<double>(vlaag[static_cast<size_t>((b + dj) * N + a + di)]); };
	return static_cast<int>(std::lround(STAPPEN * lerpf(lerpf(w(0, 0), w(1, 0), u - a), lerpf(w(0, 1), w(1, 1), u - a), v - b)));
}

std::vector<MeterDing> MiniKaart::beeld(double breed, int groot, const Boot& jij, const std::vector<Stip>& stippen, const Vector2& wind) const {
	Doek d;
	if (groot < 1 || absf(jij.x) > half || absf(jij.z) > half) return d.uit;
	const double maat = groot > 1 ? GROOT / hud_maat(breed) : KLEIN, x = breed - HUD_RAND - maat, y = BOVEN;
	d.vak(x - 5, y - 5, maat + 10, maat + 10, ACHTER, 8);
	d.plaatje(x, y, maat, plaatje);
	MeterDing water;      // alles in een vorm: duizend losse vormen kosten Unreal te veel tijd
	water.soort = MeterDing::VAKKEN;
	const double vak = maat / FIJN;
	const auto tint = [&](int i, int j) { return i < FIJN && nat[static_cast<size_t>(j * FIJN + i)] ? stap(i, j) : 0; };
	for (int j = 0; j < FIJN; j++) {
		for (int i = 0, eind; i < FIJN; i = eind) {
			const int w = tint(i, j);
			for (eind = i + 1; eind < FIJN && tint(eind, j) == w;) eind++;
			if (w == 0) continue;
			for (const double p : {x + i * vak, y + j * vak, x + eind * vak, y + (j + 1) * vak}) water.punten.push_back(static_cast<float>(p));
			water.kleuren.push_back((w > 0 ? HARD : STIL) | static_cast<uint32_t>(std::abs(w) * (w > 0 ? 170 : 120) / STAPPEN));
		}
	}
	d.uit.push_back(std::move(water));
	bovenop(d, breed, x, y, maat, half, groot, jij, stippen, wind);
	return d.uit;
}

void MiniKaart::bovenop(Doek& d, double breed, double x, double y, double maat, double half, int groot, const Boot& jij, const std::vector<Stip>& stippen, const Vector2& wind) {
	const double s = maat / (2.0 * half), k = groot > 1 ? 1.6 : 1.0;
	const auto px = [&](double wx) { return x + maat * 0.5 + wx * s; };
	const auto py = [&](double wz) { return y + maat * 0.5 + wz * s; };
	for (const Stip& p : stippen) {
		if (std::fabs(p.x) > half || std::fabs(p.z) > half) continue;
		d.vlak(boog(px(p.x), py(p.z), 5.5 * k, 0.0, 360.0, 12), WIT);
		d.vlak(boog(px(p.x), py(p.z), 4.0 * k, 0.0, 360.0, 12), p.kleur);
	}
	if (groot > 1) namen(d, stippen, x, y, maat, half);
	// jouw boot: een pijltje met een witte rand
	const double fx = std::sin(jij.koers), fy = -std::cos(jij.koers);
	for (const double r : {1.45, 1.0}) {
		const double l = 11.0 * k * r, b = 6.5 * k * r, bx = px(jij.x), by = py(jij.z);
		d.vlak({static_cast<float>(bx + fx * l), static_cast<float>(by + fy * l), static_cast<float>(bx - fx * l * 0.75 - fy * b), static_cast<float>(by - fy * l * 0.75 + fx * b),
				static_cast<float>(bx - fx * l * 0.75 + fy * b), static_cast<float>(by - fy * l * 0.75 - fx * b)}, r > 1.0 ? WIT : JIJ);
	}
	// de wind, rechts boven in de hoek, en het noorden
	const double wx = x + maat - 24.0 * k, wy = y + 24.0 * k, h = 13.0 * k;
	const auto punt = [&](double langs, double opzij) { return std::pair<float, float>(static_cast<float>(wx + wind.x * langs - wind.y * opzij), static_cast<float>(wy + wind.y * langs + wind.x * opzij)); };
	const auto a = punt(-h, 0.0), b = punt(h, 0.0), l = punt(h * 0.3, h * 0.6), r = punt(h * 0.3, -h * 0.6);
	d.vlak(boog(wx, wy, h * 1.45, 0.0, 360.0, 20), ACHTER);
	d.lijn({a.first, a.second, b.first, b.second}, BLAUW, 3.0 * k);
	d.lijn({l.first, l.second, b.first, b.second, r.first, r.second}, BLAUW, 3.0 * k);
	d.tekst(x + 10, y + 6, "N", WIT, 20.0 * k);
	if (groot == 1) hud_groot(d.uit, 0, RECHTSBOVEN, breed);      // groot is hij al, en dan moet hij boven de windroos passen
}

void MiniKaart::namen(Doek& d, const std::vector<Stip>& stippen, double x, double y, double maat, double half) {
	constexpr double LETTER = 18.0, HOOG = 24.0, NAAST = 13.0;
	struct Bord { double x, y, b; const std::string* naam; };
	std::vector<Bord> al;
	for (const Stip& p : stippen) {
		if (p.naam.empty() || std::fabs(p.x) > half || std::fabs(p.z) > half) continue;
		const double px = x + (p.x / half + 1.0) * maat * 0.5, py = y + (p.z / half + 1.0) * maat * 0.5, b = tekst_breed(p.naam, LETTER) + 10.0;
		Bord n{px + NAAST + b < x + maat ? px + NAAST : px - NAAST - b, clampf(py - HOOG * 0.5, y, y + maat - HOOG), b, &p.naam};
		bool dubbel = false;
		for (size_t i = 0; i < al.size() && !dubbel; i++) {
			dubbel = *al[i].naam == p.naam && std::fabs(al[i].x - n.x) < 60.0 && std::fabs(al[i].y - n.y) < 60.0;
			if (dubbel || std::fabs(al[i].y - n.y) >= HOOG || n.x + n.b < al[i].x || al[i].x + al[i].b < n.x) continue;
			n.y = al[i].y + HOOG + 1.0;      // eronder, en dan opnieuw kijken of het daar vrij is
			i = static_cast<size_t>(-1);
		}
		if (dubbel || n.y + HOOG > y + maat) continue;
		al.push_back(n);
		d.vak(n.x, n.y, n.b, HOOG, ACHTER, 6);
		d.tekst(n.x + 5.0, n.y, p.naam, WIT, LETTER);
	}
}

}  // namespace vletspel
