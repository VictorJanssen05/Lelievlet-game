// Het scherm van samen zeilen: je naam, de spellen die er zijn, zelf een spel openen, en tijdens het varen wie er meedoet en de wind
// (scripts/net/lobby_ui.gd). Wat de knoppen doen staat in samen_scherm.cpp,
// een spel ingaan en wat je ziet als dat mislukt in samen_poging.cpp, hoe het eruitziet in samen_kaarten.cpp en samen_namen.cpp.
#pragma once
#include <functional>
#include <map>
#include <string>
#include <vector>

#include "../net/klant.h"
#include "../net/zoeker.h"
#include "knoppen.h"

namespace vletspel {

/// Wat de speler de vorige keer koos; Unreal bewaart het.
struct SamenKeuze {
	std::string naam;                       // leeg: nog niet gekozen
	int gebied = 0, bft = 4, streek = 5;    // streek: achtste van de roos, 0 = noord
	bool race = false, zelf_start = true;
	int baan = 0, aftellen = 60;
	std::string regel() const;
	void lees(const std::string& r);
};

/// Een spel om in te gaan. gebied -1: nog niet bekend.
struct SamenDoel {
	std::string ip, sleutel;
	int poort = 0, gebied = -1;
};

/// Wat het scherm van het spel nodig heeft (samen.h vult het in).
class SamenSpel {
public:
	SamenKeuze keuze;
	std::string waarom;                     // waarom het ophield of niet lukte
	net::Klant klant;
	virtual ~SamenSpel() = default;
	virtual double nu() const = 0;
	virtual bool aan() const = 0;           // we doen mee
	virtual bool bezig() const = 0;         // we zijn aan het verbinden of een kaart aan het laden
	virtual bool hier_open() const = 0;     // het spel draait op deze computer
	virtual std::string keur(const std::string& naam) const = 0;      // wat er mis is met je naam, of leeg
	virtual uint32_t kleur_van(int boot) const = 0;
	virtual std::string boot_van(const net::Speler& s) const = 0;      // de naam van zijn eigen vlet, of die van de club
	virtual std::string waar_is(const net::Speler& s) const = 0;       // hoe ver en welke kant op vanaf jou, of leeg
	virtual void mee(const SamenDoel& d) = 0;
	virtual void weg(const std::string& zin) = 0;
	virtual std::string zet_open(net::Instellingen i) = 0;      // op deze computer; leeg als het lukt
	virtual void kies_wind(double bft, double van) = 0;
	bool beheerder() const { return klant.ik() && klant.ik()->beheerder; }
};

class SamenScherm {
public:
	explicit SamenScherm(SamenSpel& s) : spel(s) {}
	enum Wat { DICHT, LIJST, NIEUW, WACHTEN, MEEDOEN, NAMEN, MISLUKT, STOPPEN };
	Wat wat = DICHT;

	void open();                            // de lijst, of als je al meedoet het spel zelf
	void wacht(const SamenDoel& d);         // we komen net van een andere kaart en gaan een spel in
	void dicht() { naar(DICHT, -1); }
	/// Uit samen zeilen en dan verder met iets anders. Stopt het spel daarmee voor iedereen, dan komt eerst de vraag.
	void weg_en_dan(std::function<void()> verder);
	std::string openen(int plek);           // zet een spel open: plek 0 op deze computer, anders op een van servers(); leeg als het lukt
	/// Elk beeld, ook als het scherm dicht is.
	void werk();
	void ook(const std::string& adres, const std::string& naam) { zoeker.ook(adres, naam); }
	bool typt() const { return wat != DICHT && veld != NIETS; }
	const std::vector<MeterDing>& beeld(double breed, double dt, const SchermInvoer& in);

private:
	enum Knop { TERUG = 0, NAAM, ADRES, MAAK, MEER, OPENEN, VERDER, WEG, START, OPNIEUW, WIND_MIN, WIND_PLUS, WIND_OM, NAMEN_OPEN, NOG_EENS, TOCH_WEG, KEUS = 100, GEVONDEN = 200, MELD = 1000 };
	enum Keus { WAAR, SOORT, KAART, KRACHT, STREEK, BAAN, AFTELLEN, STARTEN, KEUZES };
	enum Veld { NIETS, NAAMVELD, ADRESVELD } veld = NIETS;
	struct Rij { net::Gevonden g; std::string plaats; };      // plaats: de naam van de server
	SamenSpel& spel;
	net::Zoeker zoeker;
	Knoppen knoppen;
	Doek doek;
	double t = 0.0, midden = 960.0;
	std::string adres, fout;                // wat je intypt; en wat er niet kan
	size_t eerste = 0;                      // welke van de lijst bovenaan staat
	int waar = 0;                           // 0 op deze wifi, dan de servers waar je een spel mag openen
	std::string maak_sleutel;               // van het spel dat we net op een server openden
	std::string thuis;                      // de adressen van deze computer op de wifi, of leeg
	double thuis_t = -1e9;                  // wanneer we dat opzochten

	void naar(Wat w, int eerste_knop);
	void doe(int id);
	void typ(const SchermInvoer& in);
	void klaar_met_typen();
	bool naam_mag();                        // zo niet, dan staat de reden in fout
	void draai(int keus);
	std::vector<Rij> rijen() const;
	std::vector<const net::Vindplaats*> servers() const;
	std::string keus_tekst(int keus) const;
	bool keus_er(int keus) const;
	void kies_eerste();                     // is er een spel, dan begin je daarop
	// samen_poging.cpp
	struct Poging {                         // wat je het laatst probeerde
		SamenDoel doel;
		std::string naam;                   // van het spel, leeg als je een adres typte
		int plek = -1;                      // een eigen spel openen: waar; anders -1
	} poging;
	void ga(const SamenDoel& d, const std::string& naam);
	void ga_naar_adres();
	bool kan_nog_eens() const;
	void nog_eens();
	void mislukt(const std::string& reden);
	const std::string& eigen_adres();
	void teken_wachten();
	void teken_mislukt();
	double teken_geen_spel(double y);
	// samen_stoppen.cpp
	bool stopt_voor_iedereen() const;
	void teken_stoppen();
	std::function<void()> daarna;           // wat je koos, en nog wacht op die vraag
	// samen_kaarten.cpp
	void teken();
	void teken_lijst();
	void teken_nieuw();
	void teken_spel();
	double let_op(double y);
	// samen_namen.cpp
	std::map<int, std::string> gemeld;      // speler, en de bootnaam die je meldde
	bool namen_er() const;
	void teken_namen();
	void meld_naam(int id);
};

}  // namespace vletspel
