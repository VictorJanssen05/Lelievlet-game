// Meevaren in een motorboot: wie er naast de stuurman op de banken en drijvers zit. Dat zijn scouts die jij aan boord vroeg, andere spelers bij
// samen zeilen, en jij als een ander stuurt of als je op de Thor gaat zitten. Waar de plekken zijn staat in zitjes.cpp, hoe iemand daar beweegt in bemanning_mee.cpp.
#pragma once
#include <map>

#include "stand3.h"
#include "vlet_binnen.h"
#include "../net/afspraken.h"
#include "zitjes.h"

namespace vletspel {

struct VletSpel::Binnen::Meevaren {
	explicit Meevaren(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	int motor = -1, zitje = -1;            // in welke motorboot je meevaart en op welke plek; -1: je vaart niet mee
	bool zit() const { return motor >= 0; }
	void los() { motor = zitje = -1; }

	enum Wie { NIEMAND = 0, IK = -1, SCOUT = -10 };      // SCOUT en lager: de eerste scout, de tweede, enzovoort. Hoger dan 0: het nummer van een speler
	std::vector<int> bezet(int nr) const;  // per plek
	int op_plek(int nr, int wie) const;    // of -1
	bool iemand(int nr) const;
	int aan_boord(int nr) const;           // zonder de stuurman
	std::span<const Zitje> plekken(int nr) const { return zitjes(b.motorboten[static_cast<size_t>(nr)].sleutel); }

	void wissel();                         // een scout erbij in de boot waar je in vaart, na vol weer niemand
	bool stap_in(int nr);                  // bij wie er al vaart; nee als er niemand vaart of als je er niet kunt zitten
	int bij_bank() const;                  // op het dek van de Thor: de plek waar je kunt gaan zitten, of -1
	bool ga_zitten();
	void enter();                          // opstaan, het vrije stuur pakken of uitstappen
	void volg();                           // na draag: je gaat mee met de boot
	double oog() const;                    // m boven de vloer, zoals VletSpel::loper_oog
	void meters() const;
	net::LoperStaat mijn_staat() const;
	Variant lading(int nr) const;          // hun gewicht, zoals Motorboot::sleeplijn
	/// Iedereen op zijn plek. van_man: van de boot naar de assen waarin de mensen getekend worden.
	void teken(int nr, double dt, Bemanning& mensen, const Stand3& van_man, const Gevoel& g);
private:
	std::map<std::pair<std::string, int>, AanBoord::Stand> houding;      // per boot en plek, zodra hij nodig is
	int kies(int nr, const Vector3& bij) const;      // de dichtstbijzijnde vrije plek; een scout maakt plaats
};

}  // namespace vletspel
