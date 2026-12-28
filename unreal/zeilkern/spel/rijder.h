// De handen van wie een motorboot vaart: aan het stuurwiel (overpakken als het verder draait), aan de helmstok van de motor, en aan de gashendel.
#pragma once
#include <string>
#include <vector>

#include "../wal/lijf.h"
#include "plek3.h"

namespace vletspel {

/// Waar het stuur en de hendel zijn, in de assen van de stuurman.
struct Stuurwerk {
	enum Soort { GEEN, STOK, WIEL } soort = GEEN;
	Stand3 rust, nu;                       // het wiel, of de motor met zijn helmstok: recht vooruit, en zoals hij staat. Bij een wiel is nu zonder de draai
	Vector3 as;                            // van het wiel, in zijn eigen assen
	double hoek = 0.0;                     // rad, zover is het wiel gedraaid
	bool hendel = false;                   // er is een gashendel
	bool hendel_vast = false;              // zijn rechterhand is daar altijd; anders alleen als hij gas geeft of mindert
	Vector3 knop;                          // van de hendel, zoals die staat
	Vector3 opzij;                         // m die hij opzij stapt om erbij te kunnen
	double draai = 0.0;                    // rad naar links, met zijn rechterschouder naar de hendel toe
	double gas = 0.0;                      // -1..1
	double hoog = 0.0;                     // m, de boot op en neer
	double helling = 0.0;                  // rad naar stuurboord
};

/// De gashendel van een motorboot: welk deel van motorboot_beeld.json het is, en waar je hand erop ligt in zijn eigen assen.
struct Hendel { const char* boot; const char* deel; Vector3 knop, opzij; double draai; bool vast; };      // opzij en draai: m en rad die hij ervoor opzij stapt; vast: zijn rechterhand is daar altijd
const Hendel* hendel_van(const std::string& boot);      // nullptr: gas geven doe je met de helmstok

class Rijder {
public:
	/// Een beeld verder; geeft zijn stand. basis: hoe hij zit of staat met alles recht.
	const std::vector<float>& volg(double dt, Lijf& lijf, const std::vector<float>& basis, const Stuurwerk& w);
	/// Deze hand (0 links, 1 rechts) houdt iets vast.
	bool houdt(int kant) const { return vast[kant]; }
	const std::vector<float>& nu() const { return stand; }
	/// Hoe ver zijn hand los is van het stuur, 0..1.
	double los(int kant) const { return pak[kant].t < 1.0 ? 1.0 : kant == 1 ? aan_hendel : 0.0; }

private:
	struct Hand {
		double greep = 0.0;                // hoek van het wiel waarbij deze hand op zijn rustplek zou zijn
		double t = 1.0, van = 0.0, naar = 0.0;      // overpakken: hoe ver, en van en naar welke hoek ernaast
	} pak[2];
	bool begonnen = false, vast[2] = {true, true};
	double ruil[2] = {};                   // rad: in de houding van de Avontuur staan zijn armen gekruist; zo ver schuiven zijn handen dan over het wiel
	double hoek_was = 0.0, stil = 0.0;     // s dat het wiel stilstaat
	double gas_was = 0.0, gas_t = 0.0, aan_hendel = 0.0;
	double traag = 0.0, zak = 0.0;         // m
	double elleboog[2][3] = {};
	std::vector<float> stand, greep[2];

	void pak_over(double dt, const Stuurwerk& w);
	void draai_hand(const Lijf& lijf, const std::vector<float>& basis, int kant, const Basis& om);
};

}  // namespace vletspel
