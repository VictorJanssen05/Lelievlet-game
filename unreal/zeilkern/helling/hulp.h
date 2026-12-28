// Scouts aan wal: ze zitten, kletsen, kijken naar boten en lopen heen en weer (thuis.cpp), en pakken je lijn aan als je aanlegt (lijn_aan.cpp). Roep je, dan komen ze helpen: ze lopen om gebouwen en water heen naar het touw of de kar en gaan na afloop terug
// (scripts/gameplay/helling_hulp.gd en scripts/world/shore_scouts.gd).
#pragma once
#include <functional>
#include <string>
#include <vector>

#include "../bron/gd.h"
#include "weg.h"

namespace helling {

using Plaatsen = std::function<Plek(int)>;                // plaats i aan het touw of om de kar

/// Iets waar ze naar kunnen kijken: een varende boot, of jij te voet.
struct Ziet {
	int id = 0;                                           // steeds hetzelfde voor dezelfde boot
	Plek p;
	double vaart = 0.0, hoog = 1.0;                       // m/s, en m boven de kade
	bool boot = true;                                     // nee: iemand te voet
};

struct Helper {
	enum Fase { THUIS, HEEN, BEZIG, TERUG, LIJN_HEEN, LIJN, LIJN_TERUG } fase = THUIS;      // LIJN: hij pakt de lijn van een boot aan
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
	bool praat = false;                                   // hij is nu aan het woord
	double kop = 0.0, op = 0.0;                           // rad, zijn hoofd naar links en omhoog
	double zit = 0.0, laag = 0.0;                         // 0 staat, 1 zit; laag: m die zijn zitplaats lager is dan een bank, dus op de rand van de kade
	double buk = 0.0;                                     // 1: gehurkt, met de lijn in zijn handen
	/// Gaat hij zijn eigen gang, of helpt hij met de botenkar?
	bool helpt() const { return fase == HEEN || fase == BEZIG || fase == TERUG; }

	// waar hij op let (thuis.cpp)
	int let_op = 0;                                       // 0 niets, 1 en hoger: scout nr + 1, lager: Ziet -id - 1
	double let_t = 0.0, kop_v = 0.0, op_v = 0.0, rust = 0.0;
	double om_t = 0.0;                                    // s tot hij weer een andere weg mag zoeken
	double groet_over = -1.0, groet_t = 0.0, groet_rust = 0.0;      // s tot hij zwaait, dat hij nog zwaait, en tot hij weer iemand groet
};

class Hulp {
public:
	explicit Hulp(const Terrein& t);
	std::vector<Helper> wie;                              // wie THUIS is, gaat zijn eigen gang
	std::vector<Ziet> ziet;                               // zet dit voor verder

	/// Roep vanaf een plek: iedereen die het hoort komt, tot er hooguit zoveel zijn. Zegt hoeveel er komen.
	int roep(const Plek& van, const Plaatsen& plaats, int hooguit = 99);
	int bezig() const { return tel(Helper::BEZIG); }
	int onderweg() const { return tel(Helper::HEEN); }
	/// Wie helpt houdt op, of alleen wie op een plaats staat waar wie ja op zegt.
	void naar_huis(bool juich, const std::function<bool(int)>& wie_dan = nullptr);
	/// Een beeld verder. kijk: welke richting elke plaats op kijkt als hij helpt; v: hoe snel de kar gaat.
	void verder(double dt, const Plaatsen& plaats, double v, const Plaatsen& kijk);

	// lijn_aan.cpp
	/// Een boot komt hier langs de kant: wie dichtbij is, loopt erheen om de lijn aan te pakken. rand: waar de lijn vastkomt; hij: waar hij gaat staan. Nee: niemand kan er komen.
	bool pak_lijn(const Plek& rand, const Plek& hij);
	/// De lijn ligt vast (ja) of de boot is weer weg (nee).
	void lijn_klaar(bool vast);
	/// Wie de lijn aanpakt, of niets.
	const Helper* aan_lijn() const { return lijn_nr < 0 ? nullptr : &wie[static_cast<size_t>(lijn_nr)]; }
	const Plek& lijn_plek() const { return lijn_rand; }

private:
	const Terrein& terrein;
	Weg weg;
	zeil::RandomNumberGenerator toeval, gril;             // gril: voor wat ze uit zichzelf doen
	struct Gesprek { int spreekt = -1; double over = 0.0; } gesprek[3];
	int lijn_nr = -1;
	Plek lijn_rand;
	double lijn_t = -1.0;                                 // s sinds de lijn vastligt, onder 0: nog niet
	int tel(Helper::Fase f) const;
	void begin();
	void klets(double dt);                                // wie is er in elk groepje aan het woord
	void leef(size_t nr, double dt);                      // wat hij doet als niemand roept
	void let_op(size_t nr, double dt);                    // waar hij naar kijkt
	bool waar(size_t nr, Plek& p, double& hoog) const;    // en waar dat is
	/// Loopt hij hier tegen de boot die geduwd wordt aan?
	bool in_de_weg(const Plek& p, const Plek& naar) const;
	/// Komt de boot op hem af, dan stapt hij opzij. Ja: dat doet hij nu.
	bool opzij(Helper& h, double dt) const;
	void hand_aan_lijn(Helper& h, double dt);
	static bool hoort(size_t nr);
	/// Draait hem rustig naar deze kant, en geeft hoeveel hij nog moet (rad).
	static double draai(Helper& h, double da, double dd, double snel, double dt);
};

}  // namespace helling
