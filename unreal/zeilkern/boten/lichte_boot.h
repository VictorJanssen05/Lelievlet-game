// Een zeilboot die weinig rekent, voor de computerboten (scripts/physics4/): krachten op zeilen, zwaard, roer en romp, met
// vaart, verlijeren, draaien en hellen. Op en neer gaan volgt gewoon het water. Kompaskoers psi: 0 = noord, + = rechtsom.
#pragma once
#include <vector>

#include "../bron/env_state.h"
#include "../bron/lake_data.h"
#include "botsing.h"
#include "profiel.h"

namespace boten {

/// Een boot in de buurt die de wind verstoort.
struct Buur { double x, z, yaw; };

struct Bediening {
	double roer = 0.0;                         // -1..1, + = naar stuurboord
	double schoot = 0.45, fokkenschoot = 0.45; // 0 strak, 1 los
	bool bak = false;
	double zwaard = 1.0;
	double afduwen = NAN;                      // rad kompas: tegen de wal duwt de bemanning de boeg met de pikhaak deze kant op; NAN = niet
};

class LichteBoot {
public:
	void leg(double x, double z, double kompas);
	void stap(const Bediening& in, EnvState& env, const LakeData* plas, const std::vector<Buur>& buren, double dt);

	Vector2 plek() const { return Vector2(y, -x); }      // x en z op de kaart
	double yaw() const { return GD_PI * 0.5 - psi; }
	Vector2 snelheid() const;                  // m/s op de kaart
	Massa massa() const;
	void stoot(const Lichaam& l);              // wat een botsing met hem doet

	double x = 0.0, y = 0.0, psi = 0.0, phi = 0.0, u = 0.0, v = 0.0, p = 0.0, r = 0.0;      // x = noord, y = oost
	double giek = 0.0, giek_v = 0.0, fok = 0.0, fok_v = 0.0;      // rad, + = naar stuurboord
	double hoogte = 0.04, duik = 0.0;          // m, en rad met de boeg omhoog
	bool aan_land = false;
	// van de laatste stap
	double schijn = 0.0, schijn_hoek = GD_PI * 0.5;      // m/s en rad, 0 = van voren, + = van stuurboord
	double groot_kracht = 160.0, fok_kracht = 0.0, invalshoek = 0.3;
	double rekenstap = 1.0 / 30.0;             // s
	bool gestreken = false;                    // de zeilen zijn neer: ze vangen geen wind
	double romp_kg = 950.0;                    // zonder bemanning
	int mensen = 3;                            // 0 tot 3
	/// Een kracht van buiten in de volgende stap() (N, oost en zuid): een sleeplijn of een steiger. voor: m voor het midden waar hij aangrijpt.
	void duw(const Vector2& kracht, double voor);

private:
	struct Stand { double s[8]; };             // x y psi phi u v p r
	struct Druk;                               // alle krachten bij één stand
	struct Wind { double x, y; };
	double rest = 0.0, bemanning = 0.0, afduw_n = 0.0, duw_n = 0.0;
	Vector2 duw_f;                             // naar voren en naar stuurboord
	int bak_kant = 0;
	bool gevaren = false;
	void een_stap(double roer, double groot_max, double fok_max, double zwaard, const Wind& w, const Vector2& wal, const std::vector<Buur>& buren, double dt);
	Druk krachten(const Stand& s, double roer, double zwaard, const Wind& w, const Vector2& wal, const std::vector<Buur>& buren) const;
};

}  // namespace boten
