// Scouts aan wal: ze zitten, kletsen, zwaaien en lopen heen en weer. Roep je, dan komen ze helpen: ze lopen om gebouwen en water heen naar het touw of de kar en gaan na afloop terug
// (scripts/gameplay/helling_hulp.gd en scripts/world/shore_scouts.gd).
#pragma once
#include <functional>
#include <string>
#include <vector>

#include "../bron/gd.h"
#include "weg.h"

namespace helling {

using Plaatsen = std::function<Plek(int)>;                // plaats i aan het touw of om de kar

struct Helper {
	enum Fase { THUIS, HEEN, BEZIG, TERUG } fase = THUIS;
	enum Doet { STAAT, ZIT, LOOPT, ZWAAIT } doet = STAAT;      // zolang hij THUIS is
	Plek start, p;
	int plaats = 0;
	double kijk_a = 0.0, kijk_d = 1.0;                    // richting waar hij heen kijkt
	double vaart = 0.0;                                   // m/s, voor zijn benen
	bool juicht = false;
	std::string zegt;                                     // tekst boven zijn hoofd, leeg = niets
	std::vector<Plek> pad;
	double wacht = 0.0, zegt_t = 0.0;
	bool terug = false;                                   // wie heen en weer loopt: hij is op de terugweg
};

class Hulp {
public:
	explicit Hulp(const Terrein& t);
	std::vector<Helper> wie;                              // wie THUIS is, gaat zijn eigen gang

	/// Roep vanaf een plek: iedereen die het hoort komt, tot er hooguit zoveel zijn. Zegt hoeveel er komen.
	int roep(const Plek& van, const Plaatsen& plaats, int hooguit = 99);
	int bezig() const { return tel(Helper::BEZIG); }
	int onderweg() const { return tel(Helper::HEEN); }
	void naar_huis(bool juich);
	/// Een beeld verder. (kijk_a, kijk_d): waar ze heen kijken als ze helpen; v: hoe snel de kar gaat.
	void verder(double dt, const Plaatsen& plaats, double v, double kijk_a, double kijk_d);

private:
	Weg weg;
	zeil::RandomNumberGenerator toeval;
	double tijd = 0.0;
	int tel(Helper::Fase f) const;
	void leef(size_t nr, double dt);                      // wat hij doet als niemand roept
};

}  // namespace helling
