// Zoekt spellen op de wifi en op bekende servers, en vraagt een server om een eigen spel te openen.
#pragma once
#include <future>

#include "briefjes.h"

namespace net {

/// Een server die antwoordt, met zijn spellen.
struct Vindplaats {
	std::string ip, huis, bijnaam;         // huis: zijn eigen nummer; bijnaam: uit de lijst met internetservers, anders leeg
	int poort = 0;                         // van de briefjes
	bool mag_openen = false;
	double gezien = 0.0, reis = 0.0;       // s
	std::vector<Gevonden> spellen;
};

class Zoeker {
public:
	std::vector<Vindplaats> gevonden;

	void begin(double nu);
	void stop();
	bool bezig() const { return aan; }
	/// Een server op internet: een IP-adres of een naam.
	void ook(const std::string& adres, const std::string& bijnaam);
	void verder(double nu);
	/// VERSIE van een server die net antwoordde maar een andere versie heeft, of 0.
	int andere_versie(double nu) const { return nu - ander_t < 4.5 ? ander : 0; }
	double al(double nu) const { return nu - begonnen; }      // s aan het zoeken

	/// Vraag om een eigen spel; kijk daarna elk beeld naar opent().
	void open_spel(const Vindplaats& bij, const Instellingen& i, double nu);
	enum Opent { NIETS, WACHT, GELUKT, MIS };
	/// GELUKT en MIS komen een keer; dan staat het adres in ip en poort, of de reden in waarom.
	Opent opent(double nu, std::string& ip, int& poort, std::string& waarom);

private:
	struct Adres { std::string ip, bijnaam; std::future<std::string> zoekt; };
	struct Vraag { double t; int nr; };
	Roeper roeper;
	bool aan = false;
	double begonnen = 0.0, vraag_t = 0.0;
	int nr = 0, ander = 0;
	double ander_t = -1e9;
	std::vector<Adres> adressen;
	std::vector<Vraag> vragen;
	struct Openen {
		Opent stand = NIETS;
		Instellingen inst;
		std::string ip, waarom;
		int briefpoort = 0, poort = 0;
		double tot = 0.0, weer = 0.0;
	} openen;
};

}  // namespace net
