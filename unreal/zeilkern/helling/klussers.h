// Drie scouts die altijd in de botenloods klussen: schuren aan de werkbank, lakken op de schragen, spullen zoeken in de verfhoek, en schuren of verven
// aan de vletten die binnen staan. Na een tijdje loopt iedereen naar een ander karwei (scripts/gameplay/loods_klussers.gd).
#pragma once
#include <string>
#include <vector>

#include "../bron/gd.h"
#include "../eigen/klus_spullen.h"
#include "weg.h"

namespace helling {

struct Karwei {
	Plek sta, hand;                                       // waar je staat, en waar je handen zijn
	int spul = eigen::NIETS_VAST;                         // wat je daar in je hand hebt
	int boot = -1;                                        // aan de vlet op deze plek in de loods, -1 = iets anders
};

/// Wat er om ze heen gebeurt.
struct LoodsDrukte {
	bool bezet[PLEKKEN] = {};                             // hier staat een vlet
	bool kar = false;                                     // er komt een kar binnen: aan de kant
	bool te_voet = false, klust = false;                  // jij loopt, en bent zelf aan het klussen
	Plek jij;
};

struct Klusser {
	Plek p;
	double hoek = 0.0;                                    // kijkrichting: atan2(naar d, naar a)
	double vaart = 0.0;                                   // m/s
	Karwei werk;
	std::vector<Plek> pad;                                // leeg = hij is er
	std::string zegt;                                     // boven zijn hoofd, leeg = niets
	double nog = 0.0, zegt_t = 0.0, maat = 0.0;
	bool werkt = false;                                   // nee: hij loopt, of kijkt even rechtop hoe het wordt
};

class Klussers {
public:
	static constexpr int AANTAL = 3;
	explicit Klussers(const Terrein& terrein);
	std::vector<Klusser> wie;

	void verder(double dt, const LoodsDrukte& nu);
	/// Alles wat er nu te doen is.
	std::vector<Karwei> karweien(const LoodsDrukte& nu) const;
	bool loopbaar(const Plek& p, double ruim = 0.22) const;

private:
	const Terrein& t;
	Weg weg;
	zeil::RandomNumberGenerator toeval;
	double tijd = 0.0, praat = 4.0;
	bool was_binnen = false;
	double tussen(double van, double tot) { return van + (tot - van) * toeval.randf(); }
	size_t een_van(size_t n) { return toeval.rand() % n; }
	void kies(Klusser& w, const LoodsDrukte& nu);
	void zeg(Klusser& w, const std::string& wat);
	void loop(Klusser& w, double dt, double v);
	void aan_het_werk(Klusser& w, double dt, const LoodsDrukte& nu);
};

}  // namespace helling
