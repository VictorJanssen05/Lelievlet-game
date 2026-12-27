// Het scherm Mijn Vlet: je eigen vlet in ontvangst nemen, zijn paspoort, en naam, nummer en beslag veranderen (scripts/ui/mijn_vlet.gd,
// vlet_formulier.gd, vlet_paspoort.gd en loods_vlet.gd). Links een kolom, rechts ligt je boot. Hoe het eruitziet staat in vlet_kaarten.cpp.
#pragma once
#include <functional>
#include <string>
#include <vector>

#include "../eigen/ontvangst.h"
#include "beeld.h"
#include "tikveld.h"

namespace vletspel {

/// Wat de schermen Mijn Vlet en Jouw zeiler van het spel nodig hebben (eigen.h vult het in).
struct EigenSpel {
	eigen::Profiel p;
	int versie = 1;                                          // gaat omhoog als er iets aan het profiel veranderde: dan bewaart Unreal het
	std::function<bool()> in_loods;                          // staat je vlet in de loods? Dan kan hij een onderhoudsbeurt krijgen
	std::function<void()> beurt;                             // alles in een keer opknappen; leeg = alleen de schade wissen
	virtual ~EigenSpel() = default;
	virtual const net::NaamFilter* filter() const = 0;
	virtual eigen::EigenVlet voorstel() const = 0;           // nummer, beslag en plek van de boot die je nu gekozen hebt
	virtual std::vector<std::string> lessen() const = 0;     // hoe ver je bent, een regel per niveau
	virtual std::string diplomas() const = 0;                // de speldiploma's die je hebt: "WSA 1, 2"
	void veranderd() { versie++; }
};

class VletScherm {
public:
	explicit VletScherm(EigenSpel& s) : spel(s) {}
	enum Wat { DICHT, ONTVANGST, PASPOORT, WIJZIGEN };
	Wat wat = DICHT;

	void open();
	bool typt() const { return wat != DICHT && veld != GEEN; }
	const std::vector<MeterDing>& beeld(double breed, double dt, const SchermInvoer& in);
	EigenBeeld uiterlijk() const;

private:
	enum Knop { TERUG = 0, KLAAR, VERANDER, BEURT, NAAMVELD, NUMMERVELD, KLEUR = 20 };
	enum Veld { GEEN, NAAM, NUMMER } veld = GEEN;
	EigenSpel& spel;
	Knoppen knoppen;
	Doek doek;
	Tikveld naam, nummer;
	int beslag = 0;
	std::string goede_naam, fout_naam, fout_nummer, melding;
	EigenBeeld::Kijk kijk = EigenBeeld::BOOT;
	double t = 0.0, wacht = -1.0;                            // wacht: s tot de naam nagekeken wordt, na de laatste toets

	void naar(Wat w);
	void formulier(const eigen::EigenVlet& v);
	void doe(int id);
	void typ(const SchermInvoer& in);
	void begin_typen(Veld v);
	void klaar_met_typen();
	bool keur_naam();
	bool klopt();
	bool kan_beurt() const { return spel.in_loods && spel.in_loods(); }
	// vlet_kaarten.cpp
	void teken();
	void teken_formulier(double y);
	void teken_paspoort();
};

}  // namespace vletspel
