// Wat de beheerder op de beheerpagina ziet (stand) en kan doen (doe). Weet niets van het web; dat doet beheer_web.cpp. Een spel wordt
// aangewezen met zijn poort, een speler met zijn nummer in dat spel. Vertaald naar deze server uit scripts/net/beheer_daden.gd.
#pragma once
#include <deque>
#include <memory>

#include "../net/huis.h"
#include <nlohmann/json.hpp>
#include "keuzes.h"

namespace server {

using Json = nlohmann::json;

/// Namen van de motorboten in een vaargebied, op nummer.
const std::vector<std::string>& motorboten_van(int gebied);

class BeheerDaden {
public:
	Keuzes keuzes;
	Json gegevens = Json::object();      // beheer.json: hier "spellen" (wat altijd open blijft), en van beheer_web.cpp "code"

	BeheerDaden(net::Huis& h, std::filesystem::path m) : huis(h), map(std::move(m)) {}
	/// Leest keuzes, bewaarde gegevens en verboden woorden, en opent het hoofdspel en de spellen die altijd open blijven.
	bool begin(int poort, double nu);
	/// Alles voor de pagina.
	Json stand(double nu);
	/// Voert een opdracht van de pagina uit. Geeft leeg, of waarom het niet kan.
	std::string doe(const Json& d, double nu);
	/// Schrijft een regel op het scherm en in logboek.txt, en bewaart de laatste voor de pagina.
	void noteer(const std::string& zin);
	bool bewaar();

private:
	struct Regel { std::string klok, zin; };
	net::Huis& huis;
	std::filesystem::path map;
	std::deque<Regel> logboek;

	Json toon_spel(const net::Server& s, double nu) const;
	Json toon_speler(const net::Server& s, const net::Speler& p, double nu) const;
	std::string met_spel(net::Server& s, const std::string& wat, const Json& d, double nu);
	std::string met_speler(net::Server& s, int id, const std::string& wat, const Json& d, double nu);
	std::string pas_aan(net::Server& s, const Json& d);
	std::string race(net::Server& s, const Json& d);
	bool open_spel(const Json& d, double nu);
	std::string server_aan(const Json& d);
	std::string woord(const std::string& w, bool erbij);
	std::vector<std::string> woorden() const;
	void laad_filter();
	void open_vaste(double nu);
	void bewaar_vaste();
};

}  // namespace server
