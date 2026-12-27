// De instellingen van de losse server: server.txt naast het programma. Een mens kan het bestand zelf aanpassen, en de beheerpagina ook; de
// uitleg die erin staat blijft dan staan.
#pragma once
#include <filesystem>
#include <map>
#include <string>

#include "../net/afspraken.h"

namespace server {

std::string lees_bestand(const std::filesystem::path& pad);
/// Eerst ernaast en dan eroverheen, zodat er na stroomuitval nooit een half bestand staat. Nee als het niet lukt.
bool schrijf_bestand(const std::filesystem::path& pad, const std::string& tekst);

struct Keuzes {
	std::string naam = "Clubhuis";
	int gebied = 0, spelers = net::MAX_SPELERS;
	net::Wind wind{3.0, 225.0};
	bool eigen_spellen = true;        // spelers mogen er zelf spellen bij openen
	int beheer_poort = 48793;         // TCP, de beheerpagina; 0 is geen pagina

	/// Maakt het bestand met uitleg als het er nog niet is.
	static Keuzes laad(const std::filesystem::path& map);
	bool bewaar(const std::filesystem::path& map) const;
};

/// naam = waarde per regel; # is commentaar.
std::map<std::string, std::string> lees_regels(const std::string& tekst);
/// Dezelfde tekst met deze waarden erin; wat er nog niet stond komt onderaan.
std::string met_regels(const std::string& tekst, std::map<std::string, std::string> waarden);

}  // namespace server
