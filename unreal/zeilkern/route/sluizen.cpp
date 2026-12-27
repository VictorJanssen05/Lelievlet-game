// Schutten: deuren dicht, water omhoog of omlaag, deuren aan de andere kant open.
#include "sluizen.h"

#include <cmath>

namespace route {

namespace {
constexpr double PUNT = 0.331;           // tan van de hoek van de dichte deuren
constexpr double DICHTER_VRIJ = 1.2;     // m, voor deuren_dik: met 2.4 is de deur al weg als de boeg van de vlet hem raakt
constexpr double DIK = 0.6;              // m: een boot met vaart schiet door een dunne deur heen; daarom is hij aan de andere kant dikker
constexpr double KNOP = 30.0;            // m van de kolk: zo ver kun je hem nog bedienen
constexpr double HOEK = 0.32;            // rad, zo schuin staat een dichte deur

double hoog_zijde(int nr) { return nr == 0 ? -1.0 : 1.0; }      // aan welke kant het hoge water ligt
Vector2 draai(const Vector2& v, double h) { return Vector2(v.x * std::cos(h) - v.y * std::sin(h), v.x * std::sin(h) + v.y * std::cos(h)); }
double tot_lijn(const Vector2& p, const Vector2& a, const Vector2& b) {
	const Vector2 d = b - a;
	const double l2 = d.dot(d), t = l2 > 0.0 ? clampf((p - a).dot(d) / l2, 0.0, 1.0) : 0.0;
	return p.distance_to(a + d * t);
}
}

void Sluizen::lees(const Variant& bron) {
	lijst.clear();
	for (const Variant& v : bron) {
		Sluis s;
		s.naam = v["naam"].tekst();
		s.a = Vector2(getal(v["a"][0]), getal(v["a"][1]));
		s.b = Vector2(getal(v["b"][0]), getal(v["b"][1]));
		s.lang = s.a.distance_to(s.b);
		s.r = (s.b - s.a) / s.lang;
		s.q = Vector2(s.r.y, -getal(s.r.x));
		s.half = getal(v["half"]);
		lijst.push_back(s);
	}
}

int Sluizen::gebied(double x, double z) const {
	if (x > BRUG_OOST || lijst.size() < 2) return PLAS;
	for (int nr = 0; nr < 2; nr++) {
		const Sluis& s = lijst[static_cast<size_t>(nr)];
		const Vector2 p = Vector2(x, z) - s.a;
		const double dwars = absf(p.dot(s.q));
		const double langs = p.dot(s.r) - hoog_zijde(nr) * maxf(s.half - dwars, 0.0) * PUNT;      // met de V van de deuren mee
		const bool in_kolk = langs >= 0.0 && langs <= s.lang && dwars < s.half + 0.6;
		if (nr == 0 && langs >= 0.0) return in_kolk ? KOLK : PLAS;
		if (nr == 1 && langs > s.lang) return SCHIE;
		if (nr == 1 && in_kolk) return KOLK + 1;
	}
	return BOEZEM;
}

double Sluizen::peil(double x, double z, double t) const {
	const int g = gebied(x, z);
	return g < KOLK ? PEIL[g] : kolk_peil(g - KOLK, t);
}

double Sluizen::peil_vast(double x, double z) const {
	const int g = gebied(x, z);
	return g < KOLK ? PEIL[g] : minf(PEIL[water_aan(g - KOLK, 0)], PEIL[water_aan(g - KOLK, 1)]);
}

double Sluizen::kolk_peil(int nr, double t) const {
	const int naar = stand[nr].kant;
	const double k = clampf((t - stand[nr].toen - DICHT) / VUL, 0.0, 1.0);
	return lerpf(PEIL[water_aan(nr, 1 - naar)], PEIL[water_aan(nr, naar)], smoothstep(0.0, 1.0, k));
}

double Sluizen::deur_open(int nr, int kant, double t) const {
	const double f = t - stand[nr].toen;
	return kant == stand[nr].kant ? clampf((f - DICHT - VUL) / OPEN, 0.0, 1.0) : 1.0 - clampf(f / DICHT, 0.0, 1.0);
}

double Sluizen::bezig(int nr, double t) const { return maxf(0.0, stand[nr].toen + SCHUT - t); }

int Sluizen::knop_bij(const Vector2& p) const {
	if (p.x < BRUG_OOST + KNOP)
		for (size_t nr = 0; nr < lijst.size(); nr++) if (tot_lijn(p, lijst[nr].a, lijst[nr].b) < KNOP) return static_cast<int>(nr);
	return -1;
}

std::string Sluizen::schut(const Vector2& p, double t, const std::vector<Vector2>& boten) {
	const int nr = knop_bij(p);
	if (nr < 0) return "Vaar of loop eerst naar de sluis";
	if (bezig(nr, t) > 0.0) return "De sluis is al bezig";
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const Vector2 d = stand[nr].kant == 0 ? s.a : s.b;
	for (const Vector2& b : boten)
		if (absf((b - d).dot(s.r)) < 3.2 && absf((b - d).dot(s.q)) < s.half + 0.5) return "Er ligt een boot tussen de deuren. Vaar eerst door";
	stand[nr] = {1 - stand[nr].kant, t};
	return "";
}

/// Dicht staan ze in een V met de punt naar het hoge water, open liggen ze die kant op langs de muur.
void Sluizen::bladen(int nr, int kant, double open, Blad uit[2]) const {
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const Vector2 p = kant == 0 ? s.a : s.b, hoog = s.r * hoog_zijde(nr);
	for (int i = 0; i < 2; i++) {
		const double zij = i == 0 ? -1.0 : 1.0;
		const Vector2 h = p + s.q * (zij * s.half), dicht = s.q * (-zij * std::cos(HOEK)) + hoog * std::sin(HOEK);
		const double om = std::atan2(dicht.x * hoog.y - dicht.y * hoog.x, dicht.dot(hoog));
		uit[i] = {h, h + draai(dicht, om * open) * (s.half / std::cos(HOEK))};
	}
}

void Sluizen::deuren_bij(double x, double z, double t, Variant& uit, double vrij) const {
	const Vector2 p(x, z);
	for (int nr = 0; nr < static_cast<int>(lijst.size()); nr++) {
		const Sluis& s = lijst[static_cast<size_t>(nr)];
		for (int kant = 0; kant < 2; kant++) {
			const Vector2 d = kant == 0 ? s.a : s.b;
			if (d.distance_squared_to(p) > 400.0) continue;
			const double open = deur_open(nr, kant, t);
			if (open > 0.97 || (absf((p - d).dot(s.r)) < vrij && absf((p - d).dot(s.q)) < s.half)) continue;
			Blad blad[2];
			bladen(nr, kant, open, blad);
			for (const Blad& b : blad) uit.append(Variant::boek({{"a", b.scharnier}, {"b", b.eind}, {"r", DEUR_R}}));
		}
	}
}

void Sluizen::deuren_dik(double x, double z, double t, Variant& uit) const {
	Variant dun = Variant::lijst({});
	deuren_bij(x, z, t, dun, DICHTER_VRIJ);
	for (const Variant& d : dun) {
		const Vector2 a = d["a"], b = d["b"], r = (b - a) / maxf(a.distance_to(b), 0.01), n(r.y, -r.x);
		const Vector2 weg = n * ((Vector2(x, z) - a).dot(n) > 0.0 ? DEUR_R - DIK : DIK - DEUR_R);
		uit.append(Variant::boek({{"a", a + weg}, {"b", b + weg}, {"r", DIK}}));
	}
}

}  // namespace route
