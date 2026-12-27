// Het lijf van de schipper als hij loopt, rent, springt, bukt of zwemt. Bron/te_voet.json en te_voet.bin komen uit gereedschap/export/te_voet.gd.
#pragma once
#include <array>
#include <cstdint>
#include <string>
#include <vector>

namespace vletspel {

struct LijfStand {
	enum Soort { GANG, SPRONG, LANDEN, ZWEM, TREK, DUW, SCHUUR, KWAST, ZIT, ZWAAI, LAATSTE = ZWAAI } soort = GANG;      // GANG: stilstaan, lopen en rennen, dat hangt van de vaart af. TREK aan een touw, DUW tegen de kar, ZIT op een bank
	double vaart = 0.0, buk = 0.0;      // bij TREK is buk hoe hard hij trekt, 0..1; bij SCHUUR en KWAST 1 = aan de werkbank, 0 = tegen een romp
};

/// Waar zijn handen een touw vasthouden, in zijn eigen assen.
struct Greep { std::array<double, 3> voor{}, achter{}; };

class Lijf {
public:
	struct Deel {
		std::string materiaal;
		int punten = 0, hoeken = 0;
	};
	std::vector<Deel> delen;

	/// Leeg als het lukte, anders welk bestand niet klopt.
	std::string lees(const std::string& json, const std::string& bin);
	/// Een beeld verder. Van de ene naar de andere soort beweging vloeit hij in 0,22 s over.
	void volg(double dt, const LijfStand& wil);

	/// In zijn eigen assen: x = waar hij heen kijkt, y omhoog, voeten op 0. x, y, z per punt.
	/// De huid wordt pas gemaakt als je erom vraagt: dat is verreweg het meeste werk, en niet iedereen is in beeld.
	const std::vector<float>& punten() const { if (oud) vorm(); return plek; }
	const std::vector<float>& normalen() const { if (oud) vorm(); return normaal; }
	/// Hoe elk bot staat ten opzichte van rust: per bot twaalf getallen, drie haakse assen en het nulpunt. Voor een model met skelet.
	const std::vector<float>& stand_nu() const { return nu; }
	const std::vector<float>& uv() const { return plaatje; }
	/// Waar zijn rechterhand iets vasthoudt, in dezelfde assen.
	std::array<double, 3> hand() const;
	/// Meteen na volg, bij TREK: allebei zijn handen op het touw dat aan zijn rechterkant (kant 1) of linkerkant (-1) langs hem loopt (lijf_greep.cpp).
	Greep grijp(double kant);
	/// Wat hij doet: LijfStand::Soort, of 10 als hij crawlt.
	int doet() const { return soort; }
	/// Hoe ver zijn benen in hun rondje zijn, 0..1.
	double rondje() const { return fase; }
	const std::vector<int32_t>& driehoeken() const { return hoeken; }      // per deel geteld vanaf 0, volgorde zoals Godot

private:
	enum Naam { STAAN, WANDEL, STAP, JOG, REN, CRAWL, TRAPPEL, IN_LUCHT, NEER, BUK, SLUIP, HANG, TREKT, STEUN, DUWT, SCHUUR_BANK, SCHUUR_BOOT, KWAST_BANK, KWAST_BOOT, ZITTEN, ZWAAIEN, KLEMMEN };
	struct Klem {
		int eerste = 0, beelden = 0;
		double duur = 1.0, meter = 0.0;      // s en m per rondje
	};
	using Botten = std::vector<float>;      // per bot twaalf getallen: drie assen en het nulpunt
	Klem klem[KLEMMEN];
	int botten = 0, palm_bot = 0;
	std::array<double, 3> palm{};
	std::vector<float> rust, rust_n, plaatje, midden;      // midden: per bot het midden van zijn huid in rust
	float maat = 1.0f;                      // hoe groot de standen de rusthouding maken
	mutable std::vector<float> plek, normaal;
	mutable bool oud = true;                // de botten zijn verder dan de huid
	std::vector<uint8_t> bot, gewicht;      // vier per punt
	std::vector<int32_t> hoeken;
	std::vector<float> standen;             // alle beeldjes achter elkaar
	Botten nu, van;
	double tijd = 0.0, fase = 0.0, over = 1.0;
	int soort = -1;

	void pak(Botten& uit, Naam k, double f) const;
	double gang(Botten& uit, double v) const;      // geeft hoeveel rondjes per meter
	static void meng(Botten& a, const Botten& b, double w);
	void recht();
	struct Arm {
		int hand = 0;                        // het bot; onderarm en bovenarm zitten er vlak voor, de vingers erachter
		bool er = false;
		std::array<double, 3> schouder{}, elleboog{}, pols{}, palm{};      // in rust
	} arm[2];                               // links, rechts
	std::array<double, 3> gewricht(int a, int c) const;
	void zoek_armen();
	std::array<double, 3> reik(int kant, const std::array<double, 3>& doel);
	void vorm() const;
};

}  // namespace vletspel
