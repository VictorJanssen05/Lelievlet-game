// De krachtpijlen, zeilpunten en luchtstroom op het scherm, en de uitleg van de kleuren op het zeil.
#include <algorithm>
#include <cmath>

#include "uitleg.h"

namespace vletspel {

namespace {

using namespace kleur;

struct P2 { double x = 0.0, y = 0.0; };

Punt tussen(const Punt& a, const Punt& b, double t) { return {a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t}; }

/// Van a naar b op het scherm. Ligt een van de twee achter de camera, dan alleen het stuk ervoor.
bool stuk(const Oog& oog, Punt a, Punt b, P2& pa, P2& pb) {
	const bool a_er = oog.op_scherm(a, pa.x, pa.y), b_er = oog.op_scherm(b, pb.x, pb.y);
	if (a_er && b_er) return true;
	if (!a_er && !b_er) return false;
	const Punt goed = a_er ? a : b;
	Punt ver = a_er ? b : a, er = goed;
	P2& p = a_er ? pb : pa;
	for (int i = 0; i < 8; i++) {
		const Punt m = tussen(er, ver, 0.5);
		P2 q;
		if (oog.op_scherm(m, q.x, q.y)) er = m, p = q;
		else ver = m;
	}
	return er.x != goed.x || er.y != goed.y || er.z != goed.z;
}

/// Hoeveel beeldpunten m meter daar is.
double beeldpunten(const Oog& oog, const Punt& p, double m) {
	P2 a, b;
	if (!oog.op_scherm(p, a.x, a.y) || !oog.op_scherm({p.x + oog.rechts.x, p.y + oog.rechts.y, p.z + oog.rechts.z}, b.x, b.y)) return 0.0;
	return std::hypot(b.x - a.x, b.y - a.y) * m;
}

float f(double w) { return static_cast<float>(w); }

void pijl(Doek& d, const P2& a, const P2& b, double straal, uint32_t kleur) {
	const double dx = b.x - a.x, dy = b.y - a.y, lang = std::hypot(dx, dy);
	if (lang < 3.0) return;
	const double ux = dx / lang, uy = dy / lang, kop = std::fmin(straal * 6.0, lang * 0.45), half = kop * 0.5;
	const P2 hals{b.x - ux * kop, b.y - uy * kop};
	d.lijn({f(a.x), f(a.y), f(hals.x + ux), f(hals.y + uy)}, kleur, straal * 2.0);
	d.vlak({f(b.x), f(b.y), f(hals.x - uy * half), f(hals.y + ux * half), f(hals.x + uy * half), f(hals.y - ux * half)}, kleur);
}

struct Vak { double x, y, b, h; };

/// Teksten die over elkaar of over een stip zouden vallen, schuiven opzij, en anders omlaag tot er plaats is.
void tekst(Doek& d, std::vector<Vak>& bezet, const Merk& m, const P2& p) {
	constexpr double MAAT = 23.0, REGEL = 27.0, LUCHT = 8.0;
	std::vector<std::string> regels{""};
	for (const char c : m.tekst) {
		if (c == '\n') regels.emplace_back();
		else regels.back().push_back(c == '.' ? ',' : c);      // 7,7 m/s
	}
	double breed = 0.0;
	for (const std::string& r : regels) breed = std::fmax(breed, tekst_breed(r, MAAT));
	Vak v{p.x - breed * 0.5 - 12.0, p.y - 17.0, breed + 24.0, REGEL * static_cast<double>(regels.size()) + 8.0};
	const auto botst = [&](const Vak& o) { return v.x < o.x + o.b + LUCHT && o.x < v.x + v.b + LUCHT && v.y < o.y + o.h + LUCHT && o.y < v.y + v.h + LUCHT; };
	const auto vrij = [&] { return std::none_of(bezet.begin(), bezet.end(), botst); };
	const double midden = v.x;
	for (const double kant : {0.0, 1.0, -1.0}) {      // liefst op zijn plek, anders er net naast
		v.x = midden + kant * (v.b * 0.5 + 34.0);
		if (vrij()) break;
	}
	if (!vrij()) v.x = midden;
	for (bool schuift = true; schuift;) {      // opnieuw kijken na elke keer schuiven: hij kan op een andere terechtkomen
		schuift = false;
		for (const Vak& o : bezet) {
			if (!botst(o)) continue;
			v.y = o.y + o.h + LUCHT + 0.001;
			schuift = true;
		}
	}
	bezet.push_back(v);
	if (v.y > p.y) d.lijn({f(p.x), f(p.y), f(p.x), f(v.y)}, m.kleur, 2.0);      // zo zie je nog waar hij bij hoort
	d.vak(v.x, v.y, v.b, v.h, ACHTER, 10.0);
	for (size_t i = 0; i < regels.size(); i++) d.tekst(v.x + v.b * 0.5, v.y + 3.0 + REGEL * static_cast<double>(i), regels[i], m.kleur, MAAT, 0);
}

/// Wat de kleuren op het zeil betekenen; onder de snelheid.
void drukkleuren(Doek& d) {
	static const struct { uint32_t kleur; const char* naam; } RIJ[] = {{0x38F57AFF, "Trekt goed"}, {0xFFF28CFF, "Klappert"}, {0xFF4029FF, "Te strak"}, {0x40B8FFFF, "Staat bak"}, {0xCC80FFFF, "Wind duwt van achter"}};
	d.vak(28, 190, 340, 200, ACHTER);
	double y = 204.0;
	for (const auto& r : RIJ) {
		d.vak(50, y + 4.0, 24, 24, r.kleur, 6.0);
		d.tekst(88, y, r.naam, WIT, 24);
		y += 35.0;
	}
}

}  // namespace

std::vector<MeterDing> uitlegbeeld(const Uitleg& u, const Oog& oog) {
	Doek d;
	std::vector<Vak> bezet;
	for (const Merk& m : u.merken) {
		P2 a, b;
		if (m.soort == Merk::STIP) {
			if (!oog.op_scherm(m.punten[0], a.x, a.y)) continue;
			const double r = std::fmin(40.0, std::fmax(6.0, beeldpunten(oog, m.punten[0], m.dik)));
			d.vlak(boog(a.x, a.y, r, 0.0, 360.0, 20), m.kleur);
			bezet.push_back({a.x - r * 0.7, a.y - r * 0.7, r * 1.4, r * 1.4});
		} else if (m.soort == Merk::PIJL) {
			const double straal = std::fmin(14.0, std::fmax(2.0, beeldpunten(oog, tussen(m.punten[0], m.punten[1], 0.5), m.dik)));
			if (stuk(oog, m.punten[0], m.punten[1], a, b)) pijl(d, a, b, straal, m.kleur);
		} else {
			std::vector<float> lijn;
			const auto af = [&] { if (lijn.size() >= 4) d.lijn(lijn, m.kleur, 3.0); lijn.clear(); };
			for (size_t i = 0; i + 1 < m.punten.size(); i++) {
				if (!stuk(oog, m.punten[i], m.punten[i + 1], a, b)) { af(); continue; }
				if (lijn.empty()) lijn = {f(a.x), f(a.y)};
				lijn.push_back(f(b.x));
				lijn.push_back(f(b.y));
			}
			af();
		}
	}
	for (const Merk& m : u.merken) {      // de teksten boven alles
		P2 p;
		if (!m.tekst.empty() && oog.op_scherm(m.bij, p.x, p.y)) tekst(d, bezet, m, p);
	}
	if (u.toon & TOON_DRUK) drukkleuren(d);
	return d.uit;
}

}  // namespace vletspel
