// De losse briefjes over de wifi en het internet, voordat je ergens aan meedoet: "wie is er?", het antwoord met alle spellen, en "open een
// spel voor mij". Gewone tekst: een regel per ding, met tabs ertussen.
#pragma once
#include "server.h"

namespace net {

/// Een spel waar je aan mee kunt doen, zoals het in de lijst staat.
struct Gevonden {
	std::string ip, naam, spelversie;
	int poort = 0, spelers = 0, hooguit = 0, gebied = 0;
	bool race = false, vast = false;
	Wind wind;
	bool bezig = false;                    // de toeter van de wedstrijd is al gegaan
	bool vol() const { return spelers >= hooguit; }
};

/// De VERSIE van wie dit briefje schreef; 0 als het geen briefje van dit spel is.
int briefje_versie(const std::string& t);
std::string vraag_briefje(int nr);
/// Ook van een andere versie. Aan ons antwoord ziet die dat er een spel is waar hij niet bij kan.
bool is_vraag(const std::string& t, int& nr);
/// huis: een eigen nummer per server. Zo herken je hem als hij op twee adressen antwoordt, bijvoorbeeld op de wifi en via internet.
std::string antwoord_briefje(int nr, const std::string& huis, bool mag_openen, const std::vector<Gevonden>& spellen);
bool lees_antwoord(const std::string& t, int& nr, std::string& huis, bool& mag_openen, std::vector<Gevonden>& spellen);

/// Vraag aan de server om een eigen spel. De sleutel erin maakt jou de beheerder; twee keer vragen geeft hetzelfde spel.
std::string open_briefje(const Instellingen& i);
bool lees_open(const std::string& t, Instellingen& i);
/// poort 0: het kan niet, met de reden.
std::string geopend_briefje(const std::string& sleutel, int poort, const std::string& reden);
bool lees_geopend(const std::string& t, const std::string& sleutel, int& poort, std::string& reden);

}  // namespace net
