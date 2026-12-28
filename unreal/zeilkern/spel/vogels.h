// De vogels rond de plas: welke soort waar en wanneer roept. Elke vogel zoekt een plek om je heen die bij hem past, roept daar een paar keer en is dan weer stil.
#pragma once
#include <cstdint>
#include <functional>
#include <vector>

#include "uitleg.h"

namespace vletspel {

/// Waar een vogel zit.
enum VogelPlek { V_RIET, V_BOOM, V_WATER, V_LUCHT };

constexpr int BOERDERIJ = 100, KERK = 101;      // geen WaterVogel, maar de dieren van de kinderboerderij aan de plas, en een kerktoren
/// Een vogel die je kunt zien (zwanen.h): soort is WaterVogel. Alleen die roepen, van waar ze zijn.
struct Dier { int soort; Punt plek; bool schrikt; };

struct VogelSoort {
	const char* naam;            // opnames naam_1 tot en met naam_aantal
	int aantal;
	VogelPlek waar;
	double keer[4];              // zo vaak per minuut begint er een: overdag, avondzon, schemering, donker
	int roepen;                  // hooguit zoveel keer achter elkaar
	double van, tot;             // m van je vandaan
	double hard;                 // op 14 m
	bool stad;                   // alleen in Rotterdam
	int dier = -1;               // WaterVogel, -1: je ziet hem niet en waar zegt waar hij zit
};
extern const std::vector<VogelSoort> VOGELS;

struct VogelRoep { const VogelSoort* soort; int nr; double sterkte, toon; Punt plek; };

class Vogels {
public:
	using Waar = std::function<bool(VogelPlek, double, double)>;
	Vogels();
	/// Schrikt een vogel in de buurt van een boot, dan roept hij vaak meteen.
	/// De roepen van dit beeld erbij in uit. dag: 0 overdag .. 3 donker; wind: m/s, bij harde wind houden ze zich stil.
	void verder(const Punt& oor, int dag, bool stad, double wind, const Waar& waar, const std::vector<Dier>& dieren, double dt, std::vector<VogelRoep>& uit);

private:
	struct Een { double wacht = 0.0; int nog = 0, wie = -1; bool schrok = false; Punt plek; };
	std::vector<Een> lijst;
	uint32_t zaad = 4711;
	double r();
	double pauze(double keer);
	bool zoek(const VogelSoort& s, const Punt& oor, const Waar& waar, const std::vector<Dier>& dieren, Een& e);
};

}  // namespace vletspel
