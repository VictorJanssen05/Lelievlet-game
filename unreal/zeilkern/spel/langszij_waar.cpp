// Waar de Baldur langszij kan vastmaken, en waar zijn drie lijnen dan heen lopen: boorden, bolders en de vorm van de romp (langszij.h).
#include "langszij.h"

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

/// Waar de lijnen aan de Baldur vastzitten (z naar de kant van het schip): de neus, de bolder op zijn beting en de kikker achterop. wijst: zoveel
/// m gaat elke lijn langs het schip naar voren. Vooruit trekt hij aan de spring, achteruit aan de voorlijn; de achterlijn houdt zijn kont erbij.
struct Oog { Vector3 plek; double wijst; };
const Oog OGEN[Zijlijnen::AANTAL] = {{{2.25, 0.68, 0.05}, 0.9}, {{-0.41, 0.87, 0.36}, -1.6}, {{-1.45, 0.37, 0.48}, -0.4}};
const char* const WIE = "baldur";

/// Hoe hoog het boord is, achter en voor (m boven het nulpunt), en waar er bolders staan: x langs de boot, y hoogte, z van het midden af.
struct Boord { const char* sleutel; double achter, voor; std::vector<Vector3> bolders; };
const Boord BOORD[] = {
	{"rib", 0.31, 0.44, {}}, {"baldur", 0.37, 0.60, {}}, {"whaly", 0.44, 0.60, {}}, {"animal", 0.35, 0.55, {}},
	{"thor", 0.72, 1.05, {{-3.15, 0.72, 1.10}}}, {"avontuur", 1.34, 1.75, {{9.77, 1.75, 1.63}, {-10.20, 1.344, 1.45}}},
};
constexpr double VLET = 0.52, SCHOUW = 0.63;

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

double VletSpel::Binnen::Langszij::boordhoogte(int id, double x) const {
	const boten::Romprand* r = romp(id);
	if (id < Slepen::MOTOR || id >= Slepen::VRIJ) return r == &b.botser->zeilromp(true) ? SCHOUW : VLET;
	for (const Boord& q : BOORD) if (b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].sleutel == q.sleutel) return lerpf(q.achter, q.voor, clampf((x - eind(*r, -1.0)) / (eind(*r, 1.0) - eind(*r, -1.0)), 0.0, 1.0));
	return VLET;
}

/// Ligt dit schip naast de motorboot, ongeveer evenwijdig? af: m water ertussen.
bool VletSpel::Binnen::Langszij::past(int motor, int id, double& af) const {
	const int ik = Slepen::MOTOR + motor;
	boten::Ligt2 a, t;
	if (id == ik || vast(id) || b.slepen->achter_wie(id) == motor || (b.slepen->achter_wie(ik) >= 0 && Slepen::nummer(b.slepen->achter_wie(ik)) == id) || !ligt(ik, a) || !ligt(id, t)) return false;
	if (id < Slepen::VRIJ && id >= Slepen::MOTOR && b.slepen->stuurt(id - Slepen::MOTOR)) return false;
	if (absf(std::sin(a.koers - t.koers)) > SCHUIN) return false;
	const boten::Romprand* r = romp(id);
	const Vector2 q = t.in(a.plek);
	if (q.x > eind(*r, 1.0) || q.x < eind(*r, -1.0)) return false;
	af = absf(q.y) - half(*r, q.x, signf(q.y)) - b.motorboten[static_cast<size_t>(motor)].breed;
	return af > -ERIN && af < GOOI;
}

int VletSpel::Binnen::Langszij::zoek(int motor) const {
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	if (m.sleutel != WIE || m.weg || m.volgt || (m.boot->vast && m.thuis(1.0)) || vast(Slepen::MOTOR + motor) || b.bezig() || b.samen->race()) return -1;
	int beste = -1;
	double ver = GOOI;
	const auto kijk = [&](int id) {
		double af = 0.0;
		if (past(motor, id, af) && af < ver) ver = af, beste = id;
	};
	kijk(Slepen::EIGEN);
	for (size_t i = 0; i < b.motorboten.size(); i++) kijk(Slepen::MOTOR + static_cast<int>(i));
	for (size_t i = 0; i < b.vrij->boten.size(); i++) kijk(Slepen::VRIJ + static_cast<int>(i));
	for (int i = 0; b.ligplaatsen->kan() && i < b.ligplaatsen->aantal(); i++) kijk(Slepen::LIGGER + i);
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er) kijk(Slepen::SPELER + a.id);
	return beste;
}

/// De drie lijnen zoals ze nu liggen: van zijn eigen ogen naar het boord van het schip ernaast, of naar een bolder die daar staat.
VletSpel::Binnen::Langszij::Paar VletSpel::Binnen::Langszij::maak(int motor, int id) const {
	Paar p;
	p.motor = motor;
	p.id = id;
	boten::Ligt2 a, t;
	ligt(Slepen::MOTOR + motor, a);
	ligt(id, t);
	const boten::Romprand* r = romp(id);
	const double kant = signf(t.in(a.plek).y), mee = std::cos(a.koers - t.koers) < 0.0 ? -1.0 : 1.0, zij = -kant * mee;
	const double voor = maxf(eind(*r, 1.0) - RAND, 0.0), achter = minf(eind(*r, -1.0) + RAND, 0.0);
	for (int i = 0; i < Zijlijnen::AANTAL; i++) {
		Zijlijnen::Lijn& l = p.lijnen.lijn[i];
		l.a = Vector3(OGEN[i].plek.x, OGEN[i].plek.y, OGEN[i].plek.z * zij);
		const double recht = t.in(a.op(Vector2(l.a.x, l.a.z))).x, wijst = OGEN[i].wijst * mee, x = clampf(recht + wijst, achter, voor);
		l.b = Vector3(x, boordhoogte(id, x), kant * half(*r, x, kant));
		if (id < Slepen::MOTOR || id >= Slepen::VRIJ) continue;
		double af = KLAMP;
		for (const Boord& q : BOORD) if (b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].sleutel == q.sleutel) for (const Vector3& bolder : q.bolders) {
			if (absf(bolder.x - x) >= af || (bolder.x - recht) * wijst < 0.5 * wijst * wijst) continue;      // hij moet wel dezelfde kant op blijven wijzen
			af = absf(bolder.x - x);
			l.b = Vector3(bolder.x, bolder.y, bolder.z * kant);
		}
	}
	p.lijnen.leg(a, t);
	p.massa = massa_van(id);
	return p;
}

}  // namespace vletspel
