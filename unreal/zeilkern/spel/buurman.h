// Jos, de boze buurman van Aeolus, de haven ten zuidwesten van Maasgroep 18. Vaar je tussen zijn boten of loop je op zijn steiger, dan komt hij aanrennen
// met een stootwil. Dit is alleen wat hij doet en hoe hij erbij staat; waar jij bent komt uit vlet_buurman.cpp.
#pragma once
#include <memory>
#include <string>
#include <vector>

#include "../helling/weg.h"
#include "../wal/lijf.h"
#include "stand3.h"

namespace vletspel {

class Buurman {
public:
	/// Waar hij op let.
	struct Ziet {
		helling::Plek jij;                 // het midden van je boot, of waar je loopt
		helling::Plek voor, achter;        // de lijn door het midden van je boot, van boeg tot hek; te voet allebei waar je loopt
		double half = 0.0;                 // m van die lijn tot het boord
		bool te_voet = false, zwemt = false;
		bool telt = true;                  // nee: je vaart een les of een wedstrijd, dan laat hij je met rust
		int klappen = 0, boot = -1;        // hoe vaak die boot al ergens tegenaan voer, en welke het is
	};
	enum Doet { WACHT, RENT, BOOS, HOUDT_AF, TERUG };      // WACHT: hij loopt uit voorzorg heen en weer over zijn steiger; BOOS: hij staat te zwaaien met zijn stootwil; HOUDT_AF: gehurkt aan de rand, stootwil tussen de steiger en jouw boot

	/// Een beeld verder; rekent alleen waar hij is en wat hij zegt.
	void stap(double dt, const helling::Terrein& t, const Ziet& z);
	/// Na stap: zijn lijf. dicht: een houding waarin zijn rechterhand dicht is. Geeft waar de stootwil hangt, op de kaart.
	Stand3 beweeg(double dt, const helling::Terrein& t, const Ziet& z, const std::vector<float>& dicht);

	Doet doet = WACHT;
	helling::Plek p;
	double kijk_a = 0.0, kijk_d = 1.0, hoog = 0.7, vaart = 0.0;      // waar hij heen kijkt, m boven het water, m/s
	std::string zegt;
	std::unique_ptr<Lijf> lijf;

	/// Vaar je zo zijn haven in? Dan komt hij alvast.
	bool komt_eraan(const Ziet& z) const;
	/// Is dit de haven van Aeolus?
	static bool bij_hem(const helling::Plek& p, bool te_voet);
	/// Kan hij hier lopen?
	static bool loopbaar(const helling::Terrein& t, const helling::Plek& p);

private:
	std::unique_ptr<helling::Weg> weg;
	std::vector<helling::Plek> plekken, pad;      // waar hij kan staan, en zijn route
	helling::Plek doel;
	bool er = false;
	helling::Plek was;                            // waar jij het vorige beeld was
	double va = 0.0, vd = 0.0, rust = 0.0;        // m/s: hoe hard je gaat; s dat hij op zijn ronde nog stilstaat
	int punt = 0;                                 // waar hij op zijn ronde heen loopt
	double zoek_t = 0.0, weg_t = 0.0, zegt_t = 0.0, stil_t = 0.0;      // s: tot hij opnieuw kijkt waar je bent, dat je weg bent, dat hij dit nog zegt, tot hij weer iets zegt
	int klappen = 0, beurt = 0, boot = -1;
	double zwaai = 0.0, hurkt = 0.0, slinger = 0.0, tijd = 0.0;      // 0..1 hoe ver zijn arm en zijn knieen zijn; rad, zijn stootwil

	void begin(const helling::Terrein& t);
	void loop(double dt, double snel);
	void draai(double da, double dd, double dt);
	void ga(const helling::Plek& naar);
	void roep(const char* const* zinnen, int aantal, double rust);
	const helling::Plek& dichtste(const Ziet& z, double sa, double sd) const;
};

}  // namespace vletspel
