// De parkoersen die de speler zelf maakte: inlezen, bewaren en in de lijst zetten. Unreal zet ze op de schijf (VletBouw.cpp).
#pragma once
#include <map>
#include <string>

#include "../wedstrijd/ontwerp.h"
#include "baan_spel.h"

namespace vletspel {

class EigenBanen {
public:
	explicit EigenBanen(BaanSpel& s) : spel(s) {}
	std::map<std::string, std::string> teksten;      // bestandsnaam ("eigen_01.json") en de inhoud
	int versie = 0;                                  // omhoog bij elke wijziging door de speler

	void lees(const std::map<std::string, std::string>& nieuw);
	/// Erbij, of in plaats van dat met dezelfde id. Alleen als er geen parkoers gevaren wordt.
	void bewaar(const wedstrijd::Ontwerp& o);
	/// Weg uit de lijst, met je tijd erbij. Unreal legt het bestand apart.
	void gooi_weg(const std::string& id);
	std::string vrije_id() const;                    // EIGEN-01 en zo verder

private:
	BaanSpel& spel;
	void zet_in_lijst();
};

}  // namespace vletspel
