// Hoe echte mensen staan, zitten, praten en zwaaien. Bron/gebaren.json en gebaren.bin komen uit gereedschap/mensen/opnames.py.
// Ieder kiest zelf wat hij doet en wanneer: Gewoonte.
#pragma once
#include <array>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace vletspel {

struct Gebaren {
	enum Groep { STAAN, GEBAAR, PRAAT, ZWAAI, JUICH, ZIT, ZITGEBAAR, GROEPEN };
	static constexpr int BOTTEN = 19;      // zonder vingers
	struct Klem {
		Groep groep = STAAN;
		bool anders = false;               // uit de tweede reeks opnames, van iemand anders
		int eerste = 0, beelden = 0;
		double duur = 1.0;                 // s
		std::string naam;
	};
	using P3 = std::array<double, 3>;
	using Draai = std::array<double, 4>;      // x y z w, ten opzichte van rust, in de assen van het model: x links, y omhoog, z voor
	struct Stand {
		std::array<Draai, BOTTEN> bot{};
		P3 heup{};                            // m
	};

	std::vector<Klem> klemmen;
	std::vector<P3> scharnier;                // waar elk van de 27 botten in rust draait
	/// Leeg als het lukte, anders welk bestand niet klopt.
	std::string lees(const std::string& json, const std::string& bin);
	/// De stand op t seconden in een opname; spiegel: links en rechts omgewisseld.
	Stand op(int klem, double t, bool spiegel) const;
	/// Een stand als 27 botten van twaalf getallen, zoals te_voet.bin (wal/lijf.h). vingers: een stand waaruit de vingers hun kromming halen.
	void botten(const Stand& s, const std::vector<float>& vingers, std::vector<float>& uit) const;
	static Stand meng(const Stand& a, const Stand& b, double f);
	/// Welke opnames bij deze groep horen. Van zitten zijn er twee reeksen, elk met hun eigen rusthouding.
	const std::vector<int>& van(Groep g, bool anders) const { return lijst[g][anders && !lijst[g][1].empty() ? 1 : 0]; }

private:
	std::vector<int16_t> getallen;
	std::array<P3, BOTTEN> gewricht{};
	std::vector<int> lijst[GROEPEN][2];
};

/// Wat iemand uit zichzelf doet. Elke opname begint en eindigt in dezelfde houding, dus ze passen zonder naad achter elkaar.
class Gewoonte {
public:
	enum Wil { RUST, PRATEN, ZWAAIEN, JUICHEN, ZITTEN, VAREN };      // VAREN: zitten in een boot, zonder languit te hangen
	/// Wie hij is; zaad 0: niemand, dan doet hij niets uit zichzelf.
	void word(uint32_t zaad);
	bool leeft() const { return zaad != 0; }
	/// Een beeld verder.
	const Gebaren::Stand& volg(double dt, const Gebaren& g, Wil wil);
	/// Zijn houding als hij niets doet, op dezelfde manier als volg.
	Gebaren::Stand gewoon(const Gebaren& g) const;
	/// Welke opname nu loopt, en -1 als er nog geen is.
	int klem() const { return nu; }

private:
	uint32_t zaad = 0, toeval = 0;
	bool anders = false, spiegel = false;
	double tempo = 1.0, krom = 0.0, scheef = 0.0, hoofd = 0.0, armen = 0.0, benen = 0.0;      // hoe hij altijd net anders staat, rad
	int nu = -1, vorige = -1;
	Wil doet = RUST;
	double t = 0.0, over = 1.0;
	Gebaren::Stand van, stand;
	double kans();
	int kies(const Gebaren& g, Wil wil);
	void eigen(Gebaren::Stand& s) const;
};

}  // namespace vletspel
