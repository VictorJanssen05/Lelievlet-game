// Waar een boot langszij kan aanleggen, en waar zijn lijnen dan heen lopen: boorden, bolders en de vorm van de romp (langszij.h).
#include "langszij.h"

#include <iterator>

#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "vrij.h"

namespace vletspel {

namespace {
using boten::Zijlijnen;
constexpr double GOOI = 1.5, ERIN = 0.4;         // m water tussen de boorden: zo ver geef je een lijn over; en zoveel mogen ze al tegen elkaar gedrukt liggen
constexpr double SCHUIN = 0.5;               // sinus van de hoek ertussen
constexpr double RAND = 0.3;                     // m van het eind van het schip
constexpr double KLAMP = 1.5;                    // m: staat er zo dichtbij een bolder op het schip, dan gaat de lijn daarheen
// Op de Avontuur aanleggen: daar staat bemanning aan dek die een lijn aanpakt. Dus mag er meer water tussen, en je mag schuiner aankomen.
constexpr double GOOI_DEK = 2.5, SCHUIN_DEK = 0.71, KLAMP_DEK = 4.0;

/// Waar de lijnen aan de Baldur vastzitten (z naar de kant van het schip): de neus, de bolder op zijn beting en de kikker achterop. wijst: zoveel
/// m gaat elke lijn langs het schip naar voren. Vooruit trekt hij aan de spring, achteruit aan de voorlijn; de achterlijn houdt zijn kont erbij.
struct Lijnoog { Vector3 plek; double wijst; };
const Lijnoog OGEN[Zijlijnen::AANTAL] = {{{2.25, 0.68, 0.05}, 0.9}, {{-1.45, 0.37, 0.48}, -0.4}, {{-0.41, 0.87, 0.36}, -1.6}};      // voorlijn, achterlijn, spring
const char* const WIE = "baldur";
constexpr double WIJST = 1.5;                    // m naar voren en naar achteren, voor wie met twee lijnen aanlegt
struct Eind { const char* sleutel; Vector3 voor, achter; };      // waar die twee aan de boot vastzitten, als OGEN in meerlijnen.cpp
const Eind EINDEN[] = {
	{"rib", {1.55, 0.44, 0.10}, {-0.80, 0.31, 0.66}}, {"thor", {3.61, 1.10, 0.0}, {-3.15, 0.72, 1.10}},
	{"whaly", {2.75, 0.65, 0.20}, {-1.00, 0.44, 0.78}}, {"animal", {3.48, 0.58, 0.40}, {-1.00, 0.35, 0.70}},
	{"jeugd", {1.83, 0.43, 0.05}, {-1.06, 0.39, 0.55}}, {"aphrodite", {2.30, 1.04, 1.17}, {-3.14, 0.73, 0.815}},
};

/// Hoe hoog het boord is, achter en voor (m boven het nulpunt), en waar er bolders staan: x langs de boot, y hoogte, z van het midden af.
struct Boord { const char* sleutel; double achter, voor; std::vector<Vector3> bolders; };
const Boord BOORD[] = {
	{"rib", 0.31, 0.44, {}}, {"baldur", 0.37, 0.60, {}}, {"whaly", 0.44, 0.60, {}}, {"animal", 0.35, 0.55, {}},
	{"thor", 0.72, 1.05, {{-3.15, 0.72, 1.10}}}, {"jeugd", 0.39, 0.45, {}}, {"aphrodite", 0.73, 1.10, {{2.30, 1.04, 1.17}, {-3.14, 0.73, 0.815}}},
};
// De Avontuur, uit het model (gereedschap/avontuur/dekspullen.py en vorm.json): al zijn bolders, met z naar stuurboord, en hoe hoog de reling is op x.
const Vector3 BOLDERS[] = {{9.97, 1.783, -1.62}, {9.58, 1.715, -1.62}, {9.97, 1.783, 1.64}, {9.58, 1.715, 1.64}, {-6.82, 1.035, -1.66}, {-6.82, 1.035, 1.66}, {-10.20, 1.344, -1.45}, {-10.20, 1.344, 1.45}, {-11.22, 1.426, 1.05}};
const double RELING[][3] = {      // x, hoe hoog de reling is, en hoe ver uit het midden
	{-11.4, 1.345, 0.990}, {-11.2, 1.342, 1.197}, {-11.0, 1.335, 1.327}, {-10.6, 1.308, 1.472}, {-10.2, 1.254, 1.545}, {-9.6, 1.141, 1.612}, {-9.0, 1.056, 1.629}, {-8.0, 0.975, 1.692}, {-7.0, 0.949, 1.745},
	{-5.5, 0.918, 1.813}, {-4.0, 0.906, 1.874}, {-1.0, 0.948, 1.939}, {2.0, 1.011, 1.953}, {5.0, 1.127, 1.945}, {6.5, 1.232, 1.922}, {7.5, 1.322, 1.890}, {8.2, 1.398, 1.856}, {8.9, 1.489, 1.826},
	{9.6, 1.599, 1.784}, {10.0, 1.668, 1.749}, {10.4, 1.736, 1.668}, {10.7, 1.782, 1.546}, {11.0, 1.827, 1.330}, {11.2, 1.861, 1.038}, {11.4, 1.900, 0.000},
};
constexpr double REL_VOOR = 10.4, REL_ACHTER = -10.6;      // verder naar de punten loopt de reling te schuin weg
constexpr double BLOKKEN[] = {2.70, 4.45}, BLOK_BREED = 0.09, BLOK_DIK = 0.112;      // m: haar houten stootblokken, aan allebei de kanten (losse_delen.py)
constexpr double VRIJ_VAN = 0.03, IN_BOORD = 0.10;                                   // m: zo ver loopt een lijn buiten de reling, en zo ver erbinnen gaat hij naar beneden
constexpr double VLET = 0.52, SCHOUW = 0.63;

/// De reling van de Avontuur op x: hoogte, en uit het midden.
Vector2 reling(double x) {
	size_t i = 1;
	while (i + 1 < std::size(RELING) && x > RELING[i][0]) i++;
	const double *p = RELING[i - 1], *q = RELING[i], t = clampf((x - p[0]) / (q[0] - p[0]), 0.0, 1.0);
	return Vector2(lerpf(p[1], q[1], t), lerpf(p[2], q[2], t));
}

/// Loopt een lijn van de reling op x naar dit oog (langs haar, en uit het midden) vrij van de stootblokken?
bool vrij_van_blok(double x, const Vector2& oog) {
	for (const double blok : BLOKKEN) for (const double k : {-BLOK_BREED, BLOK_BREED}) {
		const double t = (blok + k - x) / (absf(oog.x - x) < 1e-6 ? 1e-6 : oog.x - x);
		if (absf(blok - x) < BLOK_BREED + 0.06) return false;
		if (t > 0.0 && t < 1.0 && lerpf(reling(x).y, oog.y, t) < reling(blok).y + BLOK_DIK + VRIJ_VAN) return false;
	}
	return true;
}

/// Legt een lijn over de reling van de Avontuur. bolder: of l.b nu een bolder is, en anders het gangboord. oog: waar hij heen gaat.
void leg_over(boten::Zijlijnen::Lijn& l, bool bolder, const Vector2& oog, double kant) {
	double x = l.b.x;
	if (bolder) {      // recht van de bolder naar het oog: waar gaat dat over de reling?
		l.over = boten::Zijlijnen::BOLDER;
		l.dek = l.b;
		double in = 0.0, uit = 1.0;
		for (int i = 0; i < 30; i++) {
			const double t = 0.5 * (in + uit);
			(lerpf(absf(l.b.z), oog.y, t) < reling(lerpf(l.b.x, oog.x, t)).y + VRIJ_VAN ? in : uit) = t;
		}
		x = lerpf(l.b.x, oog.x, uit);
	} else {
		l.over = boten::Zijlijnen::GANGBOORD;
		const double kort = 0.2 * absf(x - oog.x);      // hij blijft wel dezelfde kant op wijzen
		for (int i = 0; i < 40; i++) {
			const double q = l.b.x + (i % 2 ? 0.05 : -0.05) * (i + 1);
			if (i == 0 && vrij_van_blok(x, oog)) break;
			if ((q - oog.x) * signf(l.b.x - oog.x) < kort || q > REL_VOOR || q < REL_ACHTER || !vrij_van_blok(q, oog)) continue;
			x = q;
			break;
		}
		l.dek = Vector3(x, reling(x).x + 0.02, (reling(x).y - IN_BOORD) * kant);
	}
	l.b = Vector3(x, reling(x).x + VRIJ_VAN, (reling(x).y + VRIJ_VAN) * kant);
}

/// Van en tot langs de romp, en hoe breed hij op x is aan deze kant.
double eind(const boten::Romprand& r, double kant) {
	double uit = -GD_INF;
	for (const Vector2& p : r.punten) uit = maxf(uit, p.x * kant);
	return (uit + r.rond) * kant;
}
double half(const boten::Romprand& r, double x, double kant) {
	const size_t n = r.punten.size();
	x = clampf(x, eind(r, -1.0) + r.rond, eind(r, 1.0) - r.rond);
	double uit = 0.0;
	for (size_t i = 0; i < n; i++) {
		const Vector2 &p = r.punten[i], &q = r.punten[(i + 1) % n];
		if (x < minf(p.x, q.x) - 1e-6 || x > maxf(p.x, q.x) + 1e-6) continue;
		const double t = absf(q.x - p.x) < 1e-6 ? 0.0 : (x - p.x) / (q.x - p.x);
		uit = maxf(uit, kant * lerpf(p.y, q.y, t));
	}
	return uit + r.rond;
}
}

bool VletSpel::Binnen::Langszij::ligt(int id, boten::Ligt2& uit, Vector3* vaart) const {
	boten::Sleepling s;
	Vector3 v;
	if (!b.slepen->haal(id, s, v)) return false;
	const Vector3 x = s.stand.kolom(0);
	uit = {Vector2(s.plek.x, s.plek.z), std::atan2(getal(x.z), getal(x.x))};
	if (vaart) *vaart = v;
	return true;
}

const boten::Romprand* VletSpel::Binnen::Langszij::romp(int id) const {
	if (id >= Slepen::MOTOR && id < Slepen::VRIJ) {
		const Motorplek& m = b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)];
		return (m.volgt ? m.echt : m.boot)->lichaam().rand;
	}
	bool schouw = id == Slepen::EIGEN && b.schouw;
	if (id >= Slepen::SPELER) {
		const net::Speler* s = b.samen->klant.zoek(id - Slepen::SPELER);
		schouw = s && s->boot < b.vloot->aantal && (*b.vloot)[b.samen->vloot_nr(*s)].schouw;
	} else if (id >= Slepen::LIGGER) schouw = b.ligplaatsen->schouw(id - Slepen::LIGGER);
	return &b.botser->zeilromp(schouw);
}

bool VletSpel::Binnen::Langszij::is_avontuur(int id) const { return id >= Slepen::MOTOR && id < Slepen::VRIJ && b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].sleutel == "avontuur"; }

double VletSpel::Binnen::Langszij::boordhoogte(int id, double x) const {
	if (is_avontuur(id)) return reling(x).x;
	const boten::Romprand* r = romp(id);
	if (id < Slepen::MOTOR || id >= Slepen::VRIJ) return r == &b.botser->zeilromp(true) ? SCHOUW : VLET;
	for (const Boord& q : BOORD) if (b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].sleutel == q.sleutel) return lerpf(q.achter, q.voor, clampf((x - eind(*r, -1.0)) / (eind(*r, 1.0) - eind(*r, -1.0)), 0.0, 1.0));
	return VLET;
}

/// Ligt dit schip naast deze boot, ongeveer evenwijdig? af: m water ertussen.
bool VletSpel::Binnen::Langszij::past(int ik, int id, double& af) const {
	const bool dek = is_avontuur(id);
	boten::Ligt2 a, t;
	if (id == ik || hangt_aan(id, ik) || hangt_aan(ik, id) || b.slepen->kop(id) == b.slepen->kop(ik) || !ligt(ik, a) || !ligt(id, t)) return false;
	if (id < Slepen::VRIJ && id >= Slepen::MOTOR && b.slepen->stuurt(id - Slepen::MOTOR)) return false;
	if (absf(std::sin(a.koers - t.koers)) > (dek ? SCHUIN_DEK : SCHUIN)) return false;
	const boten::Romprand* r = romp(id);
	const Vector2 q = t.in(a.plek);
	if (q.x > eind(*r, 1.0) || q.x < eind(*r, -1.0)) return false;
	af = absf(q.y) - half(*r, q.x, signf(q.y)) - (ik == Slepen::EIGEN ? half(*romp(ik), 0.0, 1.0) : b.motorboten[static_cast<size_t>(ik - Slepen::MOTOR)].breed);
	return af > -ERIN && af < (dek ? GOOI_DEK : GOOI);
}

int VletSpel::Binnen::Langszij::zoek(int ik) const {
	if (bij(ik) || b.bezig() || b.samen->race()) return -1;
	bool baldur = false;
	if (ik == Slepen::EIGEN) {
		if (b.vast != 0 || b.sleper >= 0 || b.helling->droog()) return -1;
	} else {
		const Motorplek& m = b.motorboten[static_cast<size_t>(ik - Slepen::MOTOR)];
		if (is_avontuur(ik) || m.weg || m.volgt || (m.boot->vast && m.thuis(1.0))) return -1;
		baldur = m.sleutel == WIE;
	}
	int beste = -1;
	double ver = GOOI_DEK;
	const auto kijk = [&](int id) {
		double af = 0.0;
		if (past(ik, id, af) && af < ver) ver = af, beste = id;
	};
	for (size_t i = 0; i < b.motorboten.size(); i++) if (const int id = Slepen::MOTOR + static_cast<int>(i); baldur || is_avontuur(id)) kijk(id);
	if (!baldur) return beste;
	kijk(Slepen::EIGEN);
	for (size_t i = 0; i < b.vrij->boten.size(); i++) kijk(Slepen::VRIJ + static_cast<int>(i));
	for (int i = 0; b.ligplaatsen->kan() && i < b.ligplaatsen->aantal(); i++) kijk(Slepen::LIGGER + i);
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er) kijk(Slepen::SPELER + a.id);
	return beste;
}

/// De lijnen zoals ze nu liggen: van zijn eigen ogen naar een bolder die goed staat, en anders over het boord van het schip ernaast.
VletSpel::Binnen::Langszij::Paar VletSpel::Binnen::Langszij::maak(int ik, int id) const {
	Paar p;
	p.wie = ik;
	p.id = id;
	boten::Ligt2 a, t;
	ligt(ik, a);
	ligt(id, t);
	const boten::Romprand *r = romp(id), *eigen = romp(ik);
	const std::string soort = ik >= Slepen::MOTOR && ik < Slepen::VRIJ ? b.motorboten[static_cast<size_t>(ik - Slepen::MOTOR)].sleutel : "";
	const bool dek = is_avontuur(id);
	Lijnoog ogen[Zijlijnen::AANTAL] = {OGEN[0], OGEN[1], OGEN[2]};
	if (soort != WIE) {
		p.lijnen.aantal = 2;
		const double x[2] = {eind(*eigen, 1.0) - RAND, eind(*eigen, -1.0) + RAND};
		ogen[Zijlijnen::VOOR] = {Vector3(x[0], boordhoogte(ik, x[0]), 0.0), WIJST};
		ogen[Zijlijnen::ACHTER] = {Vector3(x[1], boordhoogte(ik, x[1]), 0.8 * half(*eigen, x[1], 1.0)), -WIJST};
		for (const Eind& q : EINDEN) if (soort == q.sleutel) ogen[Zijlijnen::VOOR].plek = q.voor, ogen[Zijlijnen::ACHTER].plek = q.achter;
	}
	const double kant = signf(t.in(a.plek).y), mee = std::cos(a.koers - t.koers) < 0.0 ? -1.0 : 1.0, zij = -kant * mee;
	const double voor = dek ? REL_VOOR : maxf(eind(*r, 1.0) - RAND, 0.0), achter = dek ? REL_ACHTER : minf(eind(*r, -1.0) + RAND, 0.0);
	for (int i = 0; i < p.lijnen.aantal; i++) {
		Zijlijnen::Lijn& l = p.lijnen.lijn[i];
		l.a = Vector3(ogen[i].plek.x, ogen[i].plek.y, ogen[i].plek.z * zij);
		const double recht = t.in(a.op(Vector2(l.a.x, l.a.z))).x, wijst = ogen[i].wijst * mee, x = clampf(recht + wijst, achter, voor);
		l.b = Vector3(x, boordhoogte(id, x), kant * half(*r, x, kant));
		double af = dek ? KLAMP_DEK : KLAMP;
		bool aan_bolder = false, krap = false;
		const auto bolder = [&](const Vector3& q) {
			if (absf(q.x - x) >= af || (!krap && ((q.x - recht) * wijst < 0.0 || absf(q.x - recht) < 0.5 * absf(wijst)))) return;      // hij moet wel dezelfde kant op blijven wijzen
			af = absf(q.x - x);
			l.b = q;
			aan_bolder = true;
		};
		if (dek) {
			for (const Vector3& q : BOLDERS) if (q.z * kant > 0.0) bolder(q);
			krap = !aan_bolder && absf(x - recht) < 0.75 * absf(wijst);      // voorbij het eind van het schip: dan de dichtste bolder, waar hij ook heen wijst
			for (const Vector3& q : BOLDERS) if (krap && q.z * kant > 0.0) bolder(q);
			const double tegen = reling(recht).y + half(*eigen, 0.0, signf(zij)) - l.a.z * signf(zij);      // zo ligt het oog straks, als de lijnen ingehaald zijn
			leg_over(l, aan_bolder, Vector2(recht, maxf(minf(absf(t.in(a.op(Vector2(l.a.x, l.a.z))).y), tegen), reling(recht).y + 2.0 * VRIJ_VAN)), kant);
		} else if (id >= Slepen::MOTOR && id < Slepen::VRIJ) {
			for (const Boord& q : BOORD) if (b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].sleutel == q.sleutel) for (const Vector3& v : q.bolders) bolder(Vector3(v.x, v.y, v.z * kant));
		}
	}
	p.lijnen.leg(a, t);
	return p;
}

}  // namespace vletspel
