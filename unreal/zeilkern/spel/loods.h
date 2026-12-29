// Wat er in de botenloods is, ook zonder jouw boot: drie scouts die klussen, en de reservevlet met zijn oude schrammen. Met die vlet kun je
// ook gaan varen. Je hebt dus altijd twee boten: waar je in vaart, en de tweede, die in de loods staat of ligt waar jij hem vastmaakte.
#pragma once
#include "../eigen/boot_schade.h"
#include "../helling/klussers.h"
#include "eigen.h"
#include "helling.h"
#include "uiterlijk.h"

namespace vletspel {

struct VletSpel::Binnen::Loods {
	explicit Loods(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	void begin();                          // na het laden, na de helling en het klussen
	void zet_boot();                       // de tweede boot in beeld; ook een keer na het laden (tweede_boot.cpp)
	void verder(double dt);                // een beeld verder, na het klussen
	std::vector<AndereLoper> scouts;       // om te tekenen; leeg als je ver weg bent

	// de tweede boot (tweede_boot.cpp); een van de twee is altijd de reservevlet
	struct Tweede {
		int nr = boten::RESERVE;
		int plek = helling::RESERVE_PLEK;      // van LOODS_PLEK, of -1: afgemeerd
		bool club = false;                     // zoals als_club
		bool boeg_achter = true;               // in de loods: de boeg wijst naar binnen
		// afgemeerd
		Vector2 p;
		double yaw = 0.0, diep = 0.0;          // diep: m, zijn hoogte boven het water
		int vast = 0;
		std::vector<Landvast> lijnen;
	} tweede;
	AndereBoot beeld;
	/// Hij ligt in het water, en telt nu mee: niet in een les, een wedstrijd of bij samen zeilen.
	bool ligt() const;
	double tot() const;                    // m van jou tot zijn hartlijn
	bool bij_boot() const;                 // je staat ernaast, en dichter bij dan bij een andere boot
	void stap_in();
	void wissel();                         // de tweede is nu jouw boot. Stond hij in de loods, dan zet de helling hem daarna op de kar
	void herstel();                        // de tweede is weer de reservevlet, in de loods
	void terug();                          // idem, en jij zit weer in een boot van de club
	int club_boot() const { return b.gekozen == boten::RESERVE ? tweede.nr : b.gekozen; }
	void maak_ruimte(double x, double z);      // hier begin je opnieuw
	int vrije_plek() const;                // -1: bij samen zeilen kan de loods vol zijn
	/// Gereedschap in de hand van iemand die klust; bank: aan de werkbank, anders tegen een romp.
	/// Werkt hij, dan komt zijn hand zo dat het gereedschap het vlak voor hem raakt (klusser_hand.cpp). werkhand: van het vorige beeld.
	void geef_in_hand(AndereLoper& wie, Lijf& lijf, int spul, bool bank, Werkhand& werkhand);
	void draai_om() { tweede.boeg_achter = !tweede.boeg_achter; zet_boot(); }
	void hinder(const Vector2& bij, Variant& uit) const;
	void romp(std::vector<Loper::Romp>& uit) const;
	const helling::Boot& maat() const { return (*b.vloot)[tweede.nr].schouw ? helling::SCHOUW : helling::VLET; }
	bool is_eigen(int nr) const { return b.eigen->p.vlet.er && b.vloot == &boten::DE_PLAS && nr == b.eigen->p.vlet.plek; }
	bool eigen_tweede() const { return is_eigen(tweede.nr) && !tweede.club; }
	std::string naam(int nr) const;        // zonder "de" ervoor

	// de schade aan de reservevlet, waar die ook is
	eigen::Schade staat;
	eigen::BootSchade schade{b.eigen->romp, b.eigen->huid};
	/// Van de tweede boot; leeg bij een gave boot van de club.
	eigen::BootSchade* schade_tweede() { return tweede.nr == boten::RESERVE ? &schade : eigen_tweede() ? &b.eigen->schade : nullptr; }
	void bewaar(eigen::Profiel& p) const;      // wat er aan de reservevlet en het houtwerk te doen is
	void neem_over(const eigen::Profiel& p);   // is daar niets meer te doen, dan blijven de verse oude schrammen

private:
	helling::Klussers klussers{b.helling->t};
	std::unique_ptr<Lijf> lijven[helling::Klussers::AANTAL];
	Werkhand gereedschap[helling::Klussers::AANTAL];
	struct Vlak { bool er = false; Vector3 punt, normaal; };      // in de assen van wie er werkt
	Vlak hout_voor(const Stand3& mens, const Vector3& hand) const;
	Vlak romp_voor(const Stand3& mens, double hoog, double opzij, int* zone = nullptr) const;
	double zoek_hoogte(const Stand3& mens, int spul) const;
	int getoond = -1;                      // welke boot beeld nu is
	Vector2 hartlijn() const;              // halve lengte, naar de boeg
	void schrammen(int zaad);
	void zet_scouts(double dt);
};

}  // namespace vletspel
