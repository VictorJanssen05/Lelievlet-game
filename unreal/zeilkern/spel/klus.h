// Klussen aan je vlet in de botenloods, in first person (scripts/gameplay/klus_mode.gd): spullen uit de verfhoek pakken, schrammen schuren, wassen,
// spoelen en verven, deuken heet stoken en uitkloppen, vuil afwassen, en de giek en de riem lakken. Beginnen, invoer en beeld staan in vlet_klus.cpp,
// het werk zelf in klus_doen.cpp, waaraan in klus_waar.cpp, het scherm in klus_hud.cpp en je handen in klus_hand.cpp.
#pragma once
#include "../eigen/loods_hout.h"
#include "eigen.h"
#include "klus_hand.h"

namespace vletspel {

/// De leiding die de rest van een soort schade doet (klus_hulp.cpp).
struct KlusHulp {
	enum Soort { LAKWERK, DEUKEN, SOORTEN };
	bool zelf[2 + eigen::HOUTSTUKKEN][SOORTEN] = {};      // je hebt er zelf al een gedaan
	int laatst = LAKWERK, soort = LAKWERK;
	double t = 0.0;                        // s dat de week nog duurt
	bool klaar = false;
	std::string gedaan;
};

struct VletSpel::Binnen::Klus {
	explicit Klus(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	KlusBeeld beeld;
	bool bezig() const { return beeld.bezig; }
	void begin(const std::string& vlet_huid);      // na het laden
	/// De toets Gebruiken te voet. Nee: je staat niet bij de verfhoek.
	bool pak_op();
	/// Dezelfde toets bij de radio: aan of uit.
	bool raak_radio();
	void stop();
	/// Voor het rekenen: haalt de toetsen eruit die nu voor het klussen zijn, en zet de looprichting goed.
	void neem_invoer(Invoer& in);
	/// Hoe je erbij staat, voor de andere spelers; spul: wat je in je hand hebt.
	LijfStand mijn_stand(int& spul) const;
	/// Een beeld verder, als alles op zijn plek staat.
	void verder(double dt);

	/// Wat je aan de twee stukken hout kunt zien.
	struct Hout {
		eigen::Romp vorm;
		eigen::Schade staat;
		std::unique_ptr<eigen::BootSchade> schade;
		Stand3 plek;
	} hout[eigen::HOUTSTUKKEN];

private:
	enum Waar { GEEN = -1, BOOT, TWEEDE, EERSTE_HOUT };      // waar je mee vaart, de andere vlet in de loods, en daarna de stukken hout
	eigen::Huid huid;
	KlusHand handen;
	Stand3 hoek;                           // de verfhoek
	bool heb[eigen::SPULLEN] = {};
	int nu = eigen::NIETS_VAST, waar = GEEN, spul = eigen::NIETS_VAST;      // spul: onder het vizier
	double kijk_y = 0.0, kijk_p = 0.0;     // rad: kant zoals LoopInvoer::kijk, en omhoog
	double vol = 0.0, tip_t = 0.0, kras_t = 0.0, donker = 0.0;
	std::string tekst;                     // de laatste tip
	int slag = 0;
	// de toetsen van dit beeld
	struct { bool pak = false, stop = false, draai = false, hulp = false, werk = false; int kies = -1, volgende = 0, radio = 0; } in;
	bool werkte = false;
	double radio_t = 0.0;                  // s dat dit nummer al speelt
	KlusHulp hulp;
	Vector3 oog, kijk;
	eigen::BootSchade::Raak raak;          // de plek onder het vizier
	eigen::Romp::Raak gaaf;                // of goede verf

	helling::Plek mijn_plek() const;
	bool in_loods() const;
	Stand3 op_terrein(double a, double d, double hoog) const;
	Vector3 plek_van(int s) const;
	bool bij_hoek() const;
	int boot() const;                      // welke van de vloot; -1 bij hout
	bool aan_eigen() const;                // je eigen vlet
	bool is_hout() const { return waar >= EERSTE_HOUT; }
	Hout& stuk() { return hout[waar - EERSTE_HOUT]; }
	eigen::BootSchade* schade();           // van waar je aan klust, of niets
	eigen::Schade& staat();
	eigen::Romp& vorm();
	Stand3 stand_van();
	std::string naam() const;
	double vuil() const;                   // 0..1, van waar je aan klust; alleen je eigen vlet wordt vuil
	void bewaar();
	std::string wie() const;               // aan het begin van een zin: "De giek", of de naam van je vlet
	void maak_beeld(double dt, bool werkt);
	void maak_geluid(bool werkt);
	KlusHand::Doel hand_doel();
	// klus_waar.cpp
	void draai_om();
	void kies_waar();
	// klus_doen.cpp
	void tip(const std::string& wat, double duur = 2.5) { tekst = wat; tip_t = duur; }
	void ting(bool hoger);
	void toetsen();
	void pak();
	void kies(int s);
	void volgende(int kant);
	void doop();
	void zoek();
	std::string mag() const;               // waarom je hier niet kunt werken
	void waarom_niet();
	bool kan_werken() const;
	bool werk(double dt);                  // ja: je hand beweegt
	void doe_plek(double dt);
	bool doe_deuk(double dt);
	bool doe_gaaf(double dt);
	void zet_stand();
	// klus_radio.cpp
	void radio_begin();
	bool bij_radio() const;
	void radio_knop(int knop);
	void radio_volgende();
	void radio_verder(double dt);
	void radio_stand(KlusStand& s) const;
	// klus_hulp.cpp
	int te_doen(int soort);                // hoeveel er van die soort nog zijn
	bool* zelf_gedaan();
	void zelf_klaar(int soort);
	int aanbod();
	std::string aanbod_tekst();            // leeg = de leiding heeft nu niets te doen
	std::string over_tekst();              // wat er nog te repareren is; leeg = niets
	void roep_leiding();
	void leiding_doet();
	void week_verder(double dt);
	void week_stand(KlusStand& s);
};

}  // namespace vletspel
