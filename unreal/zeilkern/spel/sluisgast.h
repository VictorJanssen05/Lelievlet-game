// De vlet die met je mee de sluis in gaat. Hij ligt aan de wachtsteiger als je aankomt, vaart naar binnen zodra de deuren open zijn,
// legt vast en vaart aan de andere kant weer verder. Hij wrikt, met de zeilen omlaag.
// Hij is er alleen bij vrij zeilen met de instelling "Andere boten" aan, net als de boten in vrij.h.
#pragma once
#include "race_spel.h"
#include "uiterlijk.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::SluisGast {
	explicit SluisGast(Binnen& binnen) : b(binnen) {}

	int vloot = -1;                                         // welke van Binnen::vloot, -1: hij is er nu niet
	bool er() const { return vloot >= 0; }
	void verder();                                          // elk beeld: komt hij erbij, of kan hij weg?
	void stap();                                            // na elke rekenstap van de speler
	void hinder(Botser& bij) const;                         // zo doet hij mee met het botsen: hij wijkt niet, hij vaart zijn lijn
	void maak(AndereBoot& uit, double t, double dt) const;
	/// Waar hij ligt (boeg, midden, hek), voor de sluisdeuren.
	void punten(std::vector<Vector2>& uit) const;
	bool gaat_erin(int sluis_nr, int kant) const { return er() && nr == sluis_nr && van == kant && (doet == ERIN || doet == TERUG); }
	Vector2 snelheid() const { return boeg() * (doet == TERUG ? -vaart : vaart); }

private:
	enum Doet { WACHT, ERIN, LIGT, ERUIT, TERUG };           // TERUG: achteruit weer naar buiten, want jij ligt voor hem in de kolk
	Binnen& b;
	Doet doet = WACHT;
	int nr = 0, van = 0;                                    // welke sluis, en aan welke kant (deur 0 of 1) hij begon
	bool geweest = false;                                   // deze keer dat je bij de sluis bent is hij er al geweest
	double wrik = 0.0, plat = 0.0, muur = 0.0;              // rad; 0..1 mast omlaag; en aan welke muur hij ligt (-1 of 1)
	size_t deel = 1;                                        // naar welk punt van pad hij vaart; pad[0] is waar hij vertrok
	std::vector<Vector2> pad;
	BootStand vorig, nu;
	std::shared_ptr<Uiterlijk> spullen;                     // zijn stootwillen: buitenboord tot hij weer een eind van de sluis af is
	double vaart = 0.0, wacht_t = 0.0, klem_t = 0.0;        // klem_t: s stil tussen de deuren
	Vector2 laatst = Vector2(1e9, 1e9);

	const route::Sluis& sluis() const { return b.plas.route->sluizen.lijst[static_cast<size_t>(nr)]; }
	Vector2 plek(const Vector2& ld) const;                  // van langs en dwars (m) naar de kaart
	Vector2 boeg() const { return Vector2(std::cos(nu.yaw), -std::sin(nu.yaw)); }
	bool open(int kant) const;
	bool vrij_voor(const Vector2& p, const Vector2& r, double ver) const;
	bool kies_plek();
	void erbij(int sluis_nr, int kant);
	void vaar_uit();
	void volg_pad();
	void ga_terug();
};

}  // namespace vletspel
