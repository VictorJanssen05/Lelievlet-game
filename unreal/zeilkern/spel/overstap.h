// Hoe iemand aan boord van bakboord naar stuurboord gaat en terug: van zijn bank af, bukken voor de giek, voeten over de vloer, en onderweg de helmstok
// of de schoot overpakken. In een vlaag gaat hij op het boord zitten. Naar scripts/render/mens_zit.gd.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"

namespace vletspel {

/// Wat er in de boot om hem heen gebeurt, in de assen van de boot.
struct Omgeving {
	double helling = 0.0;                             // rad naar stuurboord
	double giek[4] = {};                              // x en y van de mast bij de giek, rad naar stuurboord, en m lang; 0 lang: geen zeil op
	double schoot[2] = {};                            // hoe ver de grootschoot en de fokkenschoot staan, 0..1
	std::array<double, 3> roer{}, roer_as{};          // waar het roer draait en om welke as; geen as: de helmstok staat zoals in de houding
	double roer_hoek = 0.0;                           // rad
	double op[2] = {1.0, 1.0};                        // hoe ver het grootzeil en de fok gehesen zijn, 0..1
	bool kast = true;                                 // er staat een zwaardkast midden in de boot
	double rif[2] = {0.0, 0.034};                     // m doek om de giek, en m van het hart van de giek tot de buitenkant daarvan
};

/// Wie hij is en waar hij zit.
/// Waar je de helmstok vast kunt pakken met het roer recht, vanaf de as van het roer: naar voren van begin tot eind, en hoe hoog dat is.
struct Helmstok {
	double begin = 0.30, eind = 0.58, hoog = 0.589, helt = 0.21;      // m, m, m bij het begin, en m omhoog per m naar voren
	std::array<double, 3> punt(double x) const { return {x, hoog + helt * (x - begin), 0.0}; }
};

struct Zitplaats {
	using Stand = std::vector<float>;
	const Stand* aan[2] = {};                         // zijn houding aan bakboord en aan stuurboord
	bool buiten[2] = {true, true};                    // zit hij daar tegen het boord aan, of midden op de bank
	double boord[3] = {};                             // m van zijn bank naar het boord: naar voren, omhoog en naar buiten; nul: hij hangt niet uit
	double achter_mast = 0.17;                        // m: daar staat hij als hij een zeil hijst, tussen de banken
	double voorbij = 0.0;                             // m dat hij halverwege naar voren gaat, om de helmstok of de mast heen
	double dieper = 0.0;                    // rad die hij extra bukt
	bool stuurt = false, fok = false;                 // hij heeft de helmstok en de grootschoot, of de fokkenschoot
	bool thuis = true;                                // dit is zijn eigen bank: vanaf daar hijst en reeft hij
	int hand[2] = {-1, -1};                           // met welke hand hij aan elke kant de helmstok of de fokkenschoot vasthoudt
	const Stand* greep[2] = {};                       // in welke houding die hand dat doet
	std::array<double, 3> vrij[2]{};                  // waar hij aan elke kant de grootschoot vasthoudt
	std::array<double, 3> stok[2]{};                  // en de helmstok
	Helmstok helm;                                     // van zijn boot
};

class Overstap {
public:
	/// Een beeld verder; geeft zijn houding. naar: 0 bakboord, 1 stuurboord, of ertussenin. wacht: s voor hij in beweging komt.
	const std::vector<float>& volg(double dt, Lijf& lijf, const Zitplaats& z, double naar, double wacht, const Omgeving& om);
	/// 0 aan bakboord, 1 aan stuurboord; ertussen is hij onderweg, of hij zit daar.
	double waar() const { return plek; }
	/// Hij steekt over, of hij is niet op zijn eigen bank: dan heeft hij geen tijd voor iets anders.
	bool onderweg() const { return steekt_over || elders; }
	/// Hij zit nu op een andere bank, aan de kant waar hij toch al zat of aan deze kant.
	void verhuis(double kant) { plek = doel = kant, snel = hang = rust = 0.0, steekt_over = false, neer = true; }
	bool steekt() const { return steekt_over; }
	void ben_elders(bool ja) { elders = ja; }
	/// Zijn houding van het vorige beeld.
	const std::vector<float>& stand() const { return nu; }
	/// 1 als hij midden in de oversteek zit, vloeiend naar 0 aan elke kant.
	double midden() const;
	/// 1 als hij bij de mast staat om een zeil te hijsen of te strijken, of om te reven.
	static constexpr double VAL = 0.06;               // m: zo ver achter en naast het hart van de mast lopen de vallen
	double bij_mast() const { return staat; }
	/// 1 als hij daar de giek rolt, 0 als hij aan een val trekt.
	double reeft() const { return rolt; }
	/// Hoe ver hij buigt voor de giek, en hoe ver hij op het boord hangt, 0..1.
	double duikt() const { return buk; }
	double hangt() const { return hang; }
	/// Houden zijn handen iets vast of zijn ze ermee bezig?
	bool bezig(int kant) const { return vast[kant]; }
	/// 1 als hij zo gaat of op het boord zit: dan krabt of wijst hij niet.
	double rustig() const { return staat > 0.0 || rust > 0.0 || onderweg() ? 1.0 : hang > 0.1 ? 1.0 : hang * 10.0; }
	/// Waar het eind van zijn schoot is, en of hij die nu vasthoudt.
	const std::array<double, 3>& schoot() const { return eind; }
	bool houdt_schoot() const { return heeft_schoot; }

private:
	std::vector<float> nu;
	double plek = -1.0, snel = 0.0, rust = 0.0;       // rust: s tot hij gaat
	double doel = -1.0;
	bool steekt_over = false, elders = false, neer = false;      // neer: zijn voeten staan meteen goed
	double gaat = 1.0;                                // 0 als hij ergens tussen de kanten rustig zit
	double buk = 0.0, hang = 0.0, giek_was = 0.0, giek_snel = 0.0;
	double voet[2][3] = {}, voet_van[2][3] = {}, voet_naar[2][3] = {}, stap[2] = {1.0, 1.0};
	double pak[2] = {};                               // 0..1: hoe ver elke hand aan de helmstok of de fokkenschoot zit
	double elleboog[2][3] = {};
	double rechts = 0.0;                              // 1: de schoot zit in zijn rechterhand
	double trek = 0.0, schoot_was = -1.0, klok = 0.0;
	bool vast[2] = {}, heeft_schoot = false;
	std::array<double, 3> eind{}, stok_nu{}, langs{1.0, 0.0, 0.0};      // waar hij de helmstok vastpakt, en waar die heen wijst
	double achteruit = 0.0;                           // m dat hij naar achteren schuift omdat de helmstok dwars staat
	double op_was[2] = {-1.0, -1.0}, hijst_nog = 0.0, staat = 0.0, haal = 0.0;      // s dat er nog iets te hijsen is; 0..1: hij staat bij de mast
	bool omhoog = true, reven = false;                // reven: het laatste wat er bewoog was het rif
	double rif_was = -1.0, rolt = 0.0;
	void kijk_zeil(double dt, bool meteen, const Omgeving& om);      // overstap_hijs.cpp
	void ga_staan(const Zitplaats& z, const std::vector<float>& basis, std::array<double, 3>& heup, double (&wil)[2][3], double kant, const Omgeving& om, Verzet& v) const;
	void trek_val(const Lijf& lijf, const Zitplaats& z, const std::array<double, 3>& heup, double kant, const Omgeving& om, Verzet& v);
	struct Greep { std::array<double, 3> plek, duim; };
	Greep aan_giek(int k, double deel, double los, double kant, const Omgeving& om) const;
	std::vector<float> vuist[2];                      // hoe zijn handen om de val of de giek zitten
	void ga(double dt, double ver, double naar, double wacht);
	void zet_voeten(double dt, bool meteen, const double (&wil)[2][3], const Omgeving& om);
	void kijk_giek(double dt, bool meteen, const std::array<double, 3>& heup, const std::array<double, 3>& hoofd, double opzij, bool stuurt, const Omgeving& om);
	void pak_stok(const Zitplaats& z, const std::array<double, 3>& heup, const Omgeving& om);
	void stuurhanden(double dt, bool meteen, const Zitplaats& z, Verzet& v);
	void fokhanden(double dt, bool meteen, const Lijf& lijf, const Zitplaats& z, const std::array<double, 3>& heup, Verzet& v);
};

}  // namespace vletspel
