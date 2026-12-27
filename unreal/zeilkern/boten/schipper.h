// De schipper van een computerboot: stuurt naar het volgende punt, kruist, gaat overstag, trimt en blijft van de oever
// (scripts/ai/ai_skipper.gd). Hij doet alleen wat iemand aan het roer doet; de boot vaart op zijn eigen berekening.
#pragma once
#include "lichte_boot.h"

namespace boten {

class Schipper {
public:
	static constexpr double DOOD = 44.0, KRUIS = 50.0;      // graden van de wind: hoger kan hij niet, en zo hoog vaart hij

	void stap(EnvState& env, const LakeData* plas, const std::vector<Buur>& buren, double dt);
	/// Andere punten, in volgorde; na het laatste begint hij weer vooraan.
	void route(const std::vector<Vector2>& punten);

	LichteBoot boot;
	Bediening stand;                           // wat hij nu doet
	std::vector<Vector2> punten;
	size_t nu = 0;
	double rond = 18.0;                        // m, zo dichtbij is een punt gehaald
	double baan = 45.0;                        // m, zo ver mag hij opzij bij het kruisen
	double wijk_koers = NAN;                   // rad kompas, om voor een ander uit te wijken; NAN = niet nodig
	double stuurt = NAN;                       // rad kompas, waar hij nu heen stuurt
	double kijkt_uit = 0.0;                    // s dat hij wacht met overstag gaan, om te kijken of er ruimte is (uitwijken zet dan wijk_koers)
	double gewenst = 0.0;                      // rad kompas, waar hij anders heen zou sturen

private:
	double boeg = 1.0;                         // 1 = de wind over stuurboord, -1 = over bakboord
	bool haalt_vaart = false, wendt = false, nieuw = false;
	double wend_t = 0.0, aanloop = 0.0, wil_t = 0.0, vast_t = 0.0, duw = 0.0;
	Vector2 vorig;
	double doelkoers(const EnvState& env, const LakeData* plas, double dt);
	void trim(const EnvState& env, double doel);
};

}  // namespace boten
