// Schutten: deuren dicht, schuiven open zodat het water erin of eruit loopt, en bij gelijk water de deuren aan de andere kant open.
#include "sluizen.h"

#include <algorithm>
#include <cmath>

namespace route {

namespace {
constexpr double PUNT = 0.331;           // tan van de hoek van de dichte deuren
constexpr double KIER = 0.2;             // deel van de breedte: door zo'n kier past nog geen boot (1,2 m bij de Bergsluis)
constexpr double DIK = 0.6;              // m: een boot met vaart schiet door een dunne deur heen; daarom is een dichte deur aan de andere kant dikker
constexpr double KNOP[2] = {30.0, 75.0};      // m van de kolk: zo ver kun je hem nog bedienen; bij de Bergsluis ligt de wachtplaats verder weg
constexpr double DUW = 130.0, ZUIG = 90.0, WOEL = 55.0;      // N op een vlet, als het water op zijn hardst loopt
constexpr double VOOR = 5.2, BREED[2] = {5.0, 1.0};           // m: zo ver lopen de kades door voorbij de deuren, en naast de kolk
constexpr double RAND_VOOR = 0.04, RAND_HOOG = 0.045;      // m: de dekstenen (kolk.py) steken 2,4 cm uit en zijn hooguit 3,4 cm hoger dan de kade; met een lijn van 8 mm erbij
constexpr double BOLDER_OM = 4.1, BOLDER_IN = 1.02, BOLDER_HOOG = 0.18;      // m: tussen twee bolders, achter de rand van de kade, en zo hoog zit je lijn erop
constexpr double DRAAI_VRIJ = 0.2;       // m die een schip van een draaiende deur af moet blijven
constexpr double HOEK = 0.32;            // rad, zo schuin staat een dichte deur

/// Hoeveel er door de schuiven kon stromen, in s met alles open. Uit de wet van Torricelli volgt dat de wortel van het verschil hiermee gelijk op afneemt.
double doorgelaten(double s) { return s <= 0.0 ? 0.0 : s < Sluizen::SCHUIF ? s * s / (2.0 * Sluizen::SCHUIF) : s - Sluizen::SCHUIF * 0.5; }
/// De wortel van wat er van het verschil over is, s seconden nadat de schuiven opengingen: 1 naar 0.
double rest(double s) { return 1.0 - clampf(doorgelaten(s) / doorgelaten(Sluizen::VUL), 0.0, 1.0); }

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

/// Eerst loopt het water hard, en hoe kleiner het verschil wordt, hoe langzamer.
double Sluizen::kolk_peil(int nr, double t) const {
	const int naar = stand[nr].kant;
	const double r = rest(t - stand[nr].toen - DICHT);
	return lerpf(PEIL[water_aan(nr, naar)], PEIL[water_aan(nr, 1 - naar)], r * r);
}

double Sluizen::schuif_open(int nr, int kant, double t) const {
	const double s = t - stand[nr].toen - DICHT;
	return kant != stand[nr].kant ? 0.0 : clampf(s / SCHUIF, 0.0, 1.0) * clampf((VUL + OPEN - s) / SCHUIF, 0.0, 1.0);
}

double Sluizen::straal(int nr, double t) const {
	const double s = t - stand[nr].toen - DICHT;
	return s <= 0.0 || s >= VUL ? 0.0 : schuif_open(nr, stand[nr].kant, t) * rest(s);
}

double Sluizen::stijging(int nr, double t) const {
	const int naar = stand[nr].kant;
	return 2.0 * straal(nr, t) / doorgelaten(VUL) * (PEIL[water_aan(nr, naar)] - PEIL[water_aan(nr, 1 - naar)]);
}

double Sluizen::verval(int nr, int kant, double t) const { return absf(PEIL[water_aan(nr, kant)] - kolk_peil(nr, t)); }

/// Vullen duwt een boot van de schuiven weg, legen trekt hem ernaartoe. Dicht bij de deur het hardst, en het water woelt heen en weer.
Vector2 Sluizen::stroom(const Vector2& p, double t) const {
	const int g = gebied(p.x, p.y);
	if (g < KOLK) return Vector2();
	const int nr = g - KOLK, naar = stand[nr].kant;
	const double hard = straal(nr, t);
	if (hard <= 0.0) return Vector2();
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const Vector2 weg = naar == 0 ? s.r : s.r * -1.0;      // van de schuiven de kolk in
	const double ver = absf((p - (naar == 0 ? s.a : s.b)).dot(s.r)), dichtbij = std::exp(-ver / 12.0);
	const double langs = (stijging(nr, t) > 0.0 ? DUW : -ZUIG) * (0.35 + 0.65 * dichtbij) + WOEL * dichtbij * std::sin(t * 1.7 + ver * 0.6);
	return (weg * langs + s.q * (WOEL * (0.4 + 0.6 * dichtbij) * std::sin(t * 1.1 + ver * 0.45))) * hard;
}

bool Sluizen::kade_bij(const Vector2& p, double& hoogte) const {
	for (size_t nr = 0; nr < lijst.size(); nr++) {
		const Sluis& s = lijst[nr];
		const double langs = (p - s.a).dot(s.r), dwars = absf((p - s.a).dot(s.q));
		if (langs < -VOOR || langs > s.lang + VOOR || dwars > s.half + BREED[nr]) continue;
		hoogte = KADE[nr];
		return true;
	}
	return false;
}

Vector3 Sluizen::bolder(const Vector2& p) const {
	const int nr = std::max(0, gebied(p.x, p.y) - KOLK);
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const double n = std::round(s.lang / BOLDER_OM), stap = s.lang / (n + 0.44);      // zoals bolders() in gereedschap/sluis/kolk.py
	const double i = clampf(std::round((p - s.a).dot(s.r) / stap - 0.72), 0.0, n - 1.0);
	const Vector2 b = s.a + s.r * (stap * (i + 0.72)) + s.q * (signf((p - s.a).dot(s.q)) * (s.half + BOLDER_IN));
	return Vector3(b.x, KADE[nr] + BOLDER_HOOG, b.y);
}

void Sluizen::bolders_bij(const Vector2& p, double reik, std::vector<Vector3>& uit) const {
	const int nr = kolk(p);
	if (nr < 0) return;
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const double n = std::round(s.lang / BOLDER_OM), stap = s.lang / (n + 0.44);
	for (const double kant : {-1.0, 1.0}) for (double i = 0.0; i < n; i += 1.0) {
		const Vector2 q = s.a + s.r * (stap * (i + 0.72)) + s.q * (kant * (s.half + BOLDER_IN));
		if (q.distance_to(p) <= reik) uit.push_back(Vector3(q.x, KADE[nr] + BOLDER_HOOG, q.y));
	}
}

Vector3 Sluizen::over_rand(const Vector3& bolder) const {
	const Vector2 p(bolder.x, bolder.z);
	const int nr = p.distance_to(lijst[0].a) < p.distance_to(lijst[1].a) ? 0 : 1;      // de bolder staat zelf buiten de kolk
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const Vector2 d = p - s.a, q = s.a + s.r * d.dot(s.r) + s.q * (signf(d.dot(s.q)) * (s.half - RAND_VOOR));
	return Vector3(q.x, KADE[nr] + RAND_HOOG, q.y);
}

double Sluizen::deur_open(int nr, int kant, double t) const {
	const double f = t - stand[nr].toen;
	return kant == stand[nr].kant ? clampf((f - DICHT - VUL) / OPEN, 0.0, 1.0) : 1.0 - clampf(f / DICHT, 0.0, 1.0);
}

double Sluizen::bezig(int nr, double t) const { return maxf(0.0, stand[nr].toen + SCHUT - t); }

int Sluizen::knop_bij(const Vector2& p) const {
	if (p.x < BRUG_OOST + KNOP[0])
		for (size_t nr = 0; nr < lijst.size(); nr++) if (tot_lijn(p, lijst[nr].a, lijst[nr].b) < KNOP[nr]) return static_cast<int>(nr);
	return -1;
}

double Sluizen::ver(const Vector2& p) const {
	double beste = 1e9;
	for (const Sluis& s : lijst) beste = minf(beste, tot_lijn(p, s.a, s.b));
	return beste;
}

std::string Sluizen::schut(const Vector2& p, double t, const std::vector<Vector2>& boten, const std::vector<Vector2>& romp) {
	const int nr = knop_bij(p);
	if (nr < 0) return "Vaar of loop eerst naar de sluis";
	if (bezig(nr, t) > 0.0) return "De sluis is al bezig";
	const Sluis& s = lijst[static_cast<size_t>(nr)];
	const Vector2 d = stand[nr].kant == 0 ? s.a : s.b;
	for (const Vector2& b : boten)
		if (absf((b - d).dot(s.r)) < 3.2 && absf((b - d).dot(s.q)) < s.half + 0.5) return b.distance_to(p) < 0.5 ? "Je ligt tussen de deuren. Vaar eerst verder" : "Er ligt een boot tussen de deuren. Wacht even";
	for (const Vector2& b : romp) {      // een lang schip: steekt het in de draai van een deur?
		const double langs = (b - d).dot(s.r) * hoog_zijde(nr), opzij = absf((b - d).dot(s.q));
		if (langs > -0.4 && opzij < s.half + 0.3 && std::hypot(langs, s.half - opzij) < s.half / std::cos(HOEK) + DRAAI_VRIJ) return "Het schip steekt nog tussen de deuren. Vaar een stukje verder";
	}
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
	deuren_bij(x, z, t, dun, 0.0);      // ook in de opening: een draaiende deur duwt een boot rustig opzij, maar verdwijnt nooit
	const Vector2 p(x, z);
	const auto naast = [&](const Variant& d, Vector2& n) {      // m van de boot tot de lijn van dit blad; n wijst altijd van deur a naar b
		const Vector2 a = d["a"], b = d["b"], r = (b - a) / maxf(a.distance_to(b), 0.01);
		n = Vector2(r.y, -r.x);
		if (n.dot(lijst[static_cast<size_t>(a.distance_to(lijst[0].a) < 200.0 ? 0 : 1)].r) < 0.0) n = -n;
		return (p - a).dot(n);
	};
	for (int64_t i = 0; i + 1 < dun.size(); i += 2) {      // steeds twee bladen van een paar deuren
		const Vector2 punt[2] = {dun[i]["b"], dun[i + 1]["b"]}, scharnier[2] = {dun[i]["a"], dun[i + 1]["a"]};
		if (punt[0].distance_to(punt[1]) > KIER * scharnier[0].distance_to(scharnier[1])) {      // nog aan het draaien: dun, anders verspringt hij als de boot langs de punt gaat
			uit.append(dun[i]);
			uit.append(dun[i + 1]);
			continue;
		}
		const int bij = p.distance_to(scharnier[0]) < p.distance_to(scharnier[1]) ? 0 : 1;
		Vector2 n;
		const bool voorbij = naast(dun[i + bij], n) > 0.0;      // de boot ligt aan een kant van de V, en dus voor beide bladen aan dezelfde
		for (int k = 0; k < 2; k++) {
			const Variant& d = dun[i + k];
			naast(d, n);
			const Vector2 weg = n * (voorbij ? DEUR_R - DIK : DIK - DEUR_R);
			uit.append(Variant::boek({{"a", Vector2(d["a"]) + weg}, {"b", Vector2(d["b"]) + weg}, {"r", DIK}}));
		}
	}
}

}  // namespace route
