// De pas van een speler: hoe zijn eigen vlet en zijn zeiler eruitzien, klein ingepakt (scripts/net/boot_pas.gd). Een vlet vol schade is
// ongeveer 1,5 kB. Alles wat binnenkomt wordt nagekeken, want iedereen kan alles sturen.
#pragma once
#include "../eigen/eigen_staat.h"
#include "afspraken.h"

namespace net {

struct Pas {
	eigen::EigenVlet vlet;                  // er: hij vaart nu in zijn eigen vlet. De plek, de uren en de afstand gaan niet mee
	eigen::Zeiler zeiler;                   // zonder naam
	int stoot = 0;                          // stootwillen: 0 opgeborgen, 1 buitenboord, 2 binnenboord
};

/// PAS van speler naar server (id telt dan niet), PAS_VAN van server naar speler.
Bytes pak_pas(Bericht soort, int id, const Pas& p);
/// Nee als er iets niet klopt. Of de naam mag, is hier nog niet bekeken.
bool lees_pas(const Bytes& b, int& id, Pas& p);
/// Zonder hoofdletters en spaties: zo onthouden we een afgekeurde naam.
std::string platte_naam(const std::string& naam);

}  // namespace net
