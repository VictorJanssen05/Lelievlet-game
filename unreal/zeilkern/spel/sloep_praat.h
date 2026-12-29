// Wat de mensen in een sloep tegen scouts zeggen: ze vinden dat die een zwemvest aan moeten. Alleen de woorden en het ritme; wie er in de buurt is
// komt uit vlet_sloepen.cpp.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace vletspel {

class SloepPraat {
public:
	/// Wat ze zien.
	struct Ziet {
		bool scouts = false;               // een boot met scouts, dichtbij genoeg om iets te roepen
		bool zwemt = false;                // er ligt iemand in het water
		bool sluis = false;                // ze liggen in of voor de sluis
	};
	void begin(uint32_t zaad) { lot = zaad * 2654435761u + 1u; }
	void stap(double dt, const Ziet& z, int mensen);
	const std::string& zegt() const { return zin; }      // leeg: niemand zegt iets
	/// Het nummer van deze zin (0: niets), om hem door te geven; en een zin die een ander doorgeeft.
	int nummer() const { return zin.empty() ? 0 : nr; }
	void zet(int nummer, int wie);
	int wie() const { return spreker; }                  // de hoeveelste aan boord
	static constexpr int PER_KEER = 3;                   // zinnen tegen dezelfde scouts, dan is het klaar

private:
	std::string zin;
	int spreker = 0, gezegd = 0, nr = 0;
	double tijd = 0.0, rust = 0.0;                       // s dat deze zin er nog is, en tot de volgende
	uint32_t lot = 1;
	std::vector<int> net;                                // de laatste zinnen: die komen niet meteen weer
	uint32_t gooi(uint32_t n);
	void kies(const std::vector<const char*>& uit, int begin);
};

}  // namespace vletspel
