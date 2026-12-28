// Sturen met de muis: schuiven voor roer en schoten (voorkeur MUIS_STUREN), en in de ontwikkelmodus ook alle trim en een rij knoppen
// (scripts/ui/hud_controller.gd en ontwikkel_paneel.gd). Unreal geeft de muis door (VletInvoer.cpp) en tekent de lijst (VletMeters.cpp).
#pragma once
#include "tekenlijst.h"
#include "toetsen.h"
#include "vlet_spel.h"

namespace vletspel {

class BedienPaneel {
public:
	struct Muis {
		double x = -1.0, y = -1.0;      // in de maten van de tekenlijst
		bool klik = false, vast = false;      // de linkerknop: net ingedrukt, en nog ingedrukt
	};
	/// Elk beeld, voor het besturen. tonen: er staat geen ander scherm overheen.
	void werk(double breed, bool tonen, const Muis& muis, const Meters& m);
	bool aan() const { return open; }
	/// De speler sleept aan een schuif: dan draait de camera niet mee.
	bool pakt() const { return vast >= 0 || op_knop; }
	/// Staat deze knop van het paneel nu op zijn toets? Alleen in het beeld van de klik.
	bool drukt(Actie a) const { return knop == a; }
	/// Wat er dit beeld verschoven is, voor Invoer::zet.
	const std::vector<Zet>& verschoven() const { return zetten; }
	std::vector<MeterDing> beeld(const Meters& m) const;
	/// Staat links de trim van de ontwikkelmodus, dan gaan de meldingen die beginnen bij nummer van ernaast staan.
	static void maak_ruimte(std::vector<MeterDing>& uit, size_t van, const Meters& m, double breed);
	static bool met_trim(const Meters& m);

private:
	struct Schuif {
		int wat;                        // Zet::Wat
		double x, y, lang;              // het begin: links, of boven bij een staande
		bool staand;
		double min, max;
		bool links;                     // hoort bij het blok links, anders rechts onder
	};
	struct Knop { Actie actie; double x, y; };
	bool open = false, trim = false, op_knop = false;
	int vast = -1;                      // welke schuif de speler beet heeft
	Actie knop = ACTIES;
	double breed = 1920.0;
	std::vector<Schuif> schuiven;
	std::vector<Knop> knoppen;
	std::vector<Zet> zetten;
	void leg(int minst);      // minst: zoveel scouts zijn er zeker aan boord
	double maat(bool links) const;
	Muis naar(const Muis& m, bool links) const;      // de muis in de maten van zo'n blok
};

}  // namespace vletspel
