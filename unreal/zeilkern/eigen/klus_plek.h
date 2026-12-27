// Eén beschadigde plek op de vlet of op houtwerk, en wat je eraan kunt klussen (scripts/gameplay/klus_plek.gd). Zuivere spelregels op een raster
// van N x N vakjes. Op staal: schuren, ontvetten met ammonia, naspoelen, laten drogen, zo nodig gronden, verven. Op hout (zone LAK): schuren, stof
// afnemen, laten drogen, lakken. Elke stap maakt zichzelf af als vrijwel alles gedaan is.
#pragma once
#include <string>
#include <vector>

#include "eigen_staat.h"
#include "klus_spullen.h"

namespace eigen {

class KlusPlek {
public:
	static constexpr int N = 64;
	static constexpr double DROOG_T = 12.0;                    // s
	enum Uitkomst { BEZIG, STAP_KLAAR, KRASSEN, DOET_NIETS };  // KRASSEN: te grof papier op hout

	explicit KlusPlek(const SchadePlek& van);
	SchadePlek d;                                              // zoals in het profiel; d.n is recht van opzij bij berghout en dolboord
	Plaats t, b;                                               // langs de boot, en dwars daarop in het vlak van de plek
	double droog_t = 0.0, klaar_t = 0.0;                       // s nat, en s sinds de verf erop zit
	bool veranderd = true;                                     // het beeld moet opnieuw

	/// Plaats in het raster (0..1) van een punt in de assen van de boot.
	void uv(const Plaats& q, double& u, double& v) const;
	/// De vorm van de schade. romp: per vakje 1 als daar echt romp zit; leeg = overal. vorm: alleen voor de tests, anders volgt hij uit soort, hoek en zaad.
	void vul(const std::vector<uint8_t>& romp = {}, const std::vector<float>& vorm = {});
	int grootte() const { return static_cast<int>(doet_mee.size()); }

	bool hout() const { return d.zone == LAK; }
	bool open() const { return d.stap != KLAAR; }
	/// Hoe een stap hier heet; leeg = die sla je over.
	const char* naam(int stap) const;
	std::string opdracht() const;
	/// Kun je dit nu gebruiken? Een van de goede is genoeg.
	bool nodig(int spul) const;
	/// Waarom dit gereedschap hier nu niets doet; leeg = het werkt.
	std::string bezwaar(int spul) const;
	/// Werk dt seconden met dit gereedschap rond (u, v).
	Uitkomst werk(int spul, double u, double v, double dt);
	/// Tijd die vanzelf verstrijkt. Ja: het is net droog geworden.
	bool wacht(double dt);
	double voortgang() const;                                  // van deze stap, 0..1
	double erbij() const;                                      // hoeveel goede verf er mee afging: 1 = nog eens zoveel als de schade
	double krassen() const;                                    // in het hout, 0..1
	bool onaangeraakt() const;                                 // zelf begonnen, maar nog nauwelijks geschuurd
	double vorm_op(double u, double v) const;                  // hoe erg het hier is, 0 = hoort er niet bij
	/// Vakje i als acht getallen 0..255: schade, fijn, vuil, sop, nat, verf, zichtbaar, 0.
	void beeld(int i, uint8_t uit[8]) const;

private:
	std::vector<float> vorm, schade, fijn, vuil, sop, nat, verf;
	std::vector<int> doet_mee;
	std::vector<uint8_t> kan;                                  // 1 = hier zit echt romp of hout onder
	double begin = 1.0;                                        // schade bij het begin, opgeteld

	void naar_stap(Stap s);
	void slijt(int i, int x, int y, const double* korrel, double k);
	bool rond_af();
	double gemiddeld(const std::vector<float>& a) const;
	template <class F> double deel(F goed) const;
	void zet(std::vector<float>& a, double w) { for (const int i : doet_mee) a[static_cast<size_t>(i)] = static_cast<float>(w); }
};

/// Hoe erg elk vakje is (0..1). Hangt alleen af van soort, hoek en zaad: elke computer tekent dezelfde kras.
std::vector<float> vorm_van(Soort soort, double hoek, int zaad);

}  // namespace eigen
