// Wie moet er wijken op het water, en deed de speler het goed? (scripts/gameplay/bpr_referee.gd, de regels uit het BPR)
#pragma once
#include <map>
#include <string>
#include <vector>

#include "../bron/gd.h"

namespace wedstrijd {

using namespace zeil;

struct Vaartuig {
	std::string naam;
	Vector2 plek, vaart;                       // op de kaart, m en m/s
	double yaw = 0.0;
	enum Soort { MOTOR, SPIER, ZEIL } soort = ZEIL;      // op volgorde: wie eerder staat, wijkt
	double lengte = 4.9;
	Vector2 boeg() const { return Vector2(std::cos(yaw), -std::sin(yaw)); }
	Vector2 stuurboord() const { return Vector2(std::sin(yaw), std::cos(yaw)); }
};

/// Hoe dicht ze bij elkaar komen als ze zo doorvaren.
struct Nadering { double t, afstand, nu; bool nadert; };
Nadering nadering(const Vaartuig& a, const Vaartuig& b);

enum Wijkt { IK, ANDER, BEIDE };
enum Regel { GROOT, OPLOPEN, SOORT, BOEG, LOEF, KRUISEN, RECHT_OP };
struct Besluit { Wijkt wijkt; Regel regel; };
/// wind = waar de wind heen waait.
Besluit beslis(const Vaartuig& ik, const Vaartuig& ander, const Vector2& wind);
/// Een korte zin voor de speler: wat hij moet doen, en waarom.
std::string uitleg(const Besluit& b, const Vaartuig& ik, const Vector2& wind);

struct Oordeel {
	enum Soort { GOED, OVERTREDING, AANVARING } soort;
	std::string zin, met;
	double straf;                              // s
};

/// Kijkt mee terwijl je vaart.
class Scheidsrechter {
public:
	/// geraakt = namen van boten die je nu raakt. Geeft wat er net gebeurde.
	std::vector<Oordeel> kijk(const Vaartuig& ik, const std::vector<Vaartuig>& anderen, const Vector2& wind, const std::vector<std::string>& geraakt);
	void vergeet() { bezig.clear(); }
	std::string raad;                          // wat er nu te doen is, of leeg
	bool raad_wijken = false;

private:
	struct Ontmoeting { Besluit besluit; std::string zin; int kant; bool fout = false, geraakt = false; };
	std::map<std::string, Ontmoeting> bezig;
};

}  // namespace wedstrijd
