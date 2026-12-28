// Een rustige schipper die de Avontuur door het Kralingseverlaat vaart: voor test_avontuursluis.cpp en voor de foto's (-avontuursluisfoto).
#pragma once
#include <memory>
#include <string>

#include "vlet_spel.h"

namespace route { struct Sluis; }

namespace vletspel {

class SluisSchipper {
public:
	enum Fase { ERIN, VASTMAKEN, SCHUTTEN, LOSMAKEN, ERUIT, KLAAR };      // vastmaken tot en met eruit alleen met lijnen
	static constexpr int NR = 3;                 // de Avontuur in motorboten()
	static constexpr double LANG = 23.47, BREED = 3.89, MIDDEN = 12.5;      // m; midden: vrij van de deuren aan de plas, die naar binnen draaien

	/// route: de tekst van route.json. heen: van de plas naar de Boezem. eruit: hij ligt al in de kolk en de deuren zijn open. lijnen: vastmaken tijdens het schutten.
	SluisSchipper(const std::string& route, bool heen, bool eruit = false, bool lijnen = false);
	~SluisSchipper();
	const route::Sluis& sluis() const;
	void begin(VletSpel& s);                     // legt het schip aan het begin neer, met jou aan het stuur
	Invoer stap(const VletSpel& s, double dt);   // wat hij dit beeld doet; geef dat aan verder(dt)

	Fase fase = ERIN;
	double sinds = 0.0;                          // s in deze fase
	double langs = 0.0, dwars = 0.0;             // m vanaf de deuren aan de plas, en naast het midden
	int geschut = 0;                             // zo vaak drukte hij op de knop

private:
	struct Binnen;
	std::unique_ptr<Binnen> b;
	void naar(Fase f);
	Invoer vaar(const VletSpel& s, double dt, double v, double koers, double draai);
};

}  // namespace vletspel
