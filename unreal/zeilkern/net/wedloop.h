// De server houdt een wedstrijd tussen spelers bij: klaarliggen, aftellen, varen, uitslag en opnieuw (scripts/net/net_race.gd). Waar de boeien
// liggen en of iemand er goed langs vaart rekent elke speler zelf uit, net als in een wedstrijd alleen.
#pragma once
#include <map>

#include "afspraken.h"

namespace net {

class WedloopLeider {
public:
	static constexpr double UITSLAG_S = 25.0;      // s de uitslag laten zien, dan de volgende ronde
	static constexpr double MAX_DUUR = 1200.0;     // s na de toeter: wie dan niet binnen is, telt niet mee
	static constexpr double NA_EERSTE = 300.0;     // s na de eerste binnenkomst: zo lang wachten we nog op de rest
	static constexpr double NAKOMER = 60.0;        // s na de toeter: wie dan nog binnenkomt mag nog mee
	static constexpr int BANEN = 3;                // wedstrijd::RaceSoort

	Wedloop stand;
	bool anders = true;                            // rondsturen
	std::string zin;                               // iets om tegen iedereen te zeggen

	/// Nieuwe ronde: iedereen in het startvak.
	void opnieuw(const std::vector<Speler>& spelers);
	void erbij(const Speler& s, double t);
	void weg(int id);
	void hernoem(int id, const std::string& naam);
	/// Wat een speler meldt over zijn eigen vaart.
	void voortgang(int id, const Wens& w);
	/// Alleen van de beheerder: baan, aftellen, start of opnieuw.
	void wens(const Wens& w, const std::vector<Speler>& spelers);
	void stap(double t, const std::vector<Speler>& spelers);

private:
	double eind_t = 0.0, eerste_t = -1.0;          // eerste_t: toen de eerste binnenkwam, of -1
	bool start_nu = false;
	std::map<int, double> nog;                     // m tot het volgende doel
	Wedloop::Vaarder* zoek(int id);
	void sorteer();
};

}  // namespace net
