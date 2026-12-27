// Scouts aan wal die komen helpen als je roept: ze lopen om gebouwen en water heen naar het touw of de kar en gaan na afloop terug
// (scripts/gameplay/helling_hulp.gd en scripts/world/shore_scouts.gd).
#pragma once
#include <functional>
#include <string>
#include <vector>

#include "../bron/gd.h"
#include "terrein.h"

namespace helling {

using Plaatsen = std::function<Plek(int)>;                // plaats i aan het touw of om de kar

struct Helper {
	enum Fase { THUIS, HEEN, BEZIG, TERUG } fase = THUIS;
	Plek start, p;
	int plaats = 0;
	double kijk_a = 0.0, kijk_d = 1.0;                    // richting waar hij heen kijkt
	double vaart = 0.0;                                   // m/s, voor zijn benen
	bool juicht = false;
	std::string zegt;                                     // tekst boven zijn hoofd, leeg = niets
	std::vector<Plek> pad;
	double wacht = 0.0, zegt_t = 0.0;
};

class Hulp {
public:
	explicit Hulp(const Terrein& terrein);
	std::vector<Helper> wie;                              // wie THUIS is, hoeft niet getekend te worden

	/// Roep vanaf een plek: iedereen die het hoort komt, tot er hooguit zoveel zijn. Zegt hoeveel er komen.
	int roep(const Plek& van, const Plaatsen& plaats, int hooguit = 99);
	int bezig() const { return tel(Helper::BEZIG); }
	int onderweg() const { return tel(Helper::HEEN); }
	void naar_huis(bool juich);
	/// Een beeld verder. (kijk_a, kijk_d): waar ze heen kijken als ze helpen; v: hoe snel de kar gaat.
	void verder(double dt, const Plaatsen& plaats, double v, double kijk_a, double kijk_d);
	/// Looproute zonder onnodige knikken; roep eerst rooster().
	std::vector<Plek> pad(const Plek& van, const Plek& naar) const;
	void rooster();

private:
	static constexpr int A0 = -2, D0 = -50, NA = 32, ND = 90;      // vakjes van 1 m
	const Terrein& t;
	std::vector<bool> dicht;
	zeil::RandomNumberGenerator toeval;
	int tel(Helper::Fase f) const;
	bool loopbaar(const Plek& p) const { return t.vloer(p) && !t.geblokt(p, 0.35); }
	bool vrij(int a, int d) const { return a >= 0 && a < NA && d >= 0 && d < ND && !dicht[static_cast<size_t>(d * NA + a)]; }
	int vakje(const Plek& p) const;
	bool vrij_zicht(const Plek& p, const Plek& q) const;
};

}  // namespace helling
