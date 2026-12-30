// Een spel op de server: wie er meedoet, de klok, de wind, wie welke motorboot heeft, en de wedstrijd. Kent geen beeld en rekent geen boten
// uit; het kan dus in het spel zelf draaien (openzetten op de wifi) en los op de computer van het clubhuis (server/server_main.cpp).
#pragma once
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <set>

#include "naam_filter.h"
#include "pas.h"
#include "verbinding.h"
#include "wedloop.h"

namespace net {

struct Instellingen {
	std::string naam = "Samen zeilen", sleutel, spelversie = "ontwikkel";      // sleutel: wie die meestuurt is de beheerder
	int poort = POORT, hooguit = MAX_SPELERS, gebied = 0, boten = 9;           // boten: hoeveel er in de vloot van dit gebied zijn
	Wind wind;
	bool race = false, vast = false;           // vast: altijd open, een van de servers in het menu
	bool stop_als_leeg = false;                // een eigen spel van een speler
	bool stop_zonder_beheerder = false;        // een spel op de wifi: weg als wie het opende weg is
	Wedloop keus;                              // baan, aftellen en zelf_start bij het begin
};

class Server {
public:
	/// Wat voor alle spellen op deze computer samen geldt.
	struct Gedeeld {
		struct Blok { double tot = 0.0; std::string naam; };   // tot wanneer (s)
		std::map<std::string, Blok> geblokkeerd;               // per ip
		std::function<std::string(const std::string&)> keur;   // wat er mis is met een bijnaam, of leeg
		std::function<std::string(const std::string&)> keur_boot;      // hetzelfde voor de naam van een eigen vlet
		std::set<std::string> afgekeurd;                       // bootnamen (platte_naam) die de beheerder niet wil; tot de server stopt
		std::function<bool(const std::string&)> ongepast;      // staat er iets in de naam van een spel dat niet kan
		void neem(std::shared_ptr<const NaamFilter> f);        // allebei met dit filter
		std::function<void(const std::string&)> noteer;        // logboek van de beheerder
	};
	Instellingen inst;
	std::vector<Speler> spelers;

	explicit Server(Gedeeld& d) : gedeeld(d) {}
	/// Nee als de poort bezet is. nu: seconden op een klok die alleen vooruit loopt.
	bool begin(const Instellingen& i, double nu);
	/// Zo vaak als kan, minstens 60 keer per seconde als er iemand is.
	void verder(double nu);
	void stop();
	bool open() const { return lijn.open(); }

	const Wind& wind() const { return inst.wind; }
	const Wind& gewone_wind() const { return wind_gewoon; }    // waar het spel mee begint, los van wat spelers kiezen
	const Wedloop* wedstrijd() const { return inst.race ? &leider.stand : nullptr; }
	double tijd(double nu) const { return nu - begin_t; }      // de klok van dit spel

	// beheer (server_beheer.cpp)
	void zet_wind(const Wind& w);
	void zeg(int id, const std::string& zin);                  // id 0: iedereen
	void hernoem(int id, const std::string& naam);
	void stuur_weg(int id, double minuten, double nu, const std::string& reden = "");      // minuten 0: hij mag meteen weer meedoen
	void sluit(double nu);                                     // iedereen eruit, en daarna dicht
	bool gaat_dicht() const { return sluit_t > 0.0; }
	void keur_opnieuw();                                       // de regels voor namen zijn veranderd
	bool naar_huis(int motorboot);                             // nee als er iemand in vaart
	const Kar& botenkar() const { return kar; }
	double binnen_sinds(int id) const;
	const Staat* staat_van(int id) const;                      // niets als we het nog niet weten
	const std::vector<Vaartuig>& motorboten() const { return vaartuigen; }
	// eigen vletten (server_pas.cpp)
	struct Eigen {
		Pas pas;                                               // zoals de anderen hem krijgen
		std::string naam;                                      // zoals de eigenaar hem noemt
		bool verborgen = false;                                // de naam mag niet
		std::set<int> melders;
	};
	const Eigen* eigen_vlet(int id) const;                     // niets als hij in een boot van de club vaart
	bool keur_bootnaam_af(int id);                             // nee als er geen eigen vlet is of de naam al weg was
	void wens(const Wens& w);                                  // zoals de beheerder in het spel

private:
	struct Klant {
		double sinds = 0.0, venster = 0.0, weg_t = 0.0;        // weg_t > 0: dan wordt hij opgehangen
		int berichten = 0, passen = 0;                         // in dit venster
		double roep_t = 0.0, gooi_t = 0.0;                     // vanaf dan mag hij weer roepen, en weer gooien
		bool binnen = false, heeft_staat = false;
		Staat staat;
		std::string ip, zelfde;                                // zelfde: uit zijn Hallo
	};
	Gedeeld& gedeeld;
	Verbinding lijn;
	std::map<int, Klant> klanten;                              // nummer van de verbinding
	std::map<int, int> verbinding_van;                         // nummer van de speler (1..255) -> verbinding
	std::map<int, Eigen> passen;                               // nummer van de speler
	std::vector<Vaartuig> vaartuigen;
	Kar kar;
	std::deque<Worp> worpen;                                   // oud is hier: de tijd van dit spel toen hij gooide
	Wind wind_gewoon;
	std::vector<Sluisstand> sluizen;                           // leeg zolang niemand op een knop drukte
	WedloopLeider leider;
	double begin_t = 0.0, stand_t = 0.0, leeg_sinds = 0.0, sluit_t = 0.0;      // sluit_t > 0: dan gaat het dicht
	bool ooit_iemand = false, ooit_beheerder = false;
	int volgend_nr = 1, beurt = 0;                             // beurt: de laatst uitgedeelde plek in de rij bij de pontons

	void bericht(int van, const Bytes& b, double nu);
	void hallo(int van, const Bytes& b, double nu);
	void staat(Klant& k, int id, const Bytes& b, double nu);
	void verzoek(Speler& s, const Wens& w, double nu);
	void weiger(int van, const std::string& reden, double nu);
	void weg(int van);
	void nieuwe_baas();
	void waai(const Speler& s, const Wind& w);
	void roep(int id, int nr, double nu);
	void gooi(int id, Worp w, double nu);
	void oude_worpen(int van, double nu);
	void allen(const Bytes& b, bool vast = true);
	void neem_pas(Klant& k, int id, const Bytes& b);
	void kijk_naam(Eigen& e);
	void stuur_pas(int id, const Eigen& e);
	void alle_passen(int van);
	void keur_bootnamen();
	void meld_bootnaam(const Speler& wie, int id);
	void rond();                                               // iedereens stand
	// server_boten.cpp
	void geef(int nr, int id);
	int baas(int nr) const;
	int erachter(int nr) const;
	int zeilboot(int id) const;
	void zeiler_erbij(int id);
	bool zeilt(const Speler& s, int nr) const;
	bool hangt(int nr, int behalve = -1) const;
	bool heeft_lijn(int nr) const;
	void lijn_los(int nr);
	void lijnen_los(int nr);
	void ruil(int a, int b);
	void zet_thuis(int nr);
	void neem_motor(Speler& s, const Wens& w);
	void van_boord(Vaartuig& v);
	void zonder(int id);
	void doe_lijn(Speler& s, const Wens& w);
	void doe_langs(Speler& s, const Wens& w);
	std::vector<int> buren(int nr) const;
	int buur_met_schipper(int nr) const;
	bool is_er(int nr) const;
	void geef_tros(const Speler& s, Tros t);
	void ligt_stil(int id, int nr);
	void weggeduwd(int id, int nr);
	void bij_anker(int id, int nr);
	void in_gebruik(int boot);
	// server_vloot.cpp
	bool boot_vrij(const Speler& s) const;
	void laat_boot(const Speler& s, bool blijft);
	bool laat_in_sleep(int id);
	void neem_boot(Speler& s, const Wens& w);
	void landvast(const Speler& s, int van);
	// server_spullen.cpp
	void neem_kar(int id, const Wens& w);
	void neem_sloepen(int id, const Bytes& b, double nu);
	void laat_motor(int id, bool thuis = false);      // thuis: hij ligt weer op zijn ligplaats
	std::string ruim_oude(const std::string& zelfde);
	bool stuur_vrij(int schipper, int motorboot) const;      // hij liet het stuur los en loopt over het dek
	std::string vrije_naam(const std::string& basis, int behalve) const;
	int vrije_boot(int wens, int behalve) const;
	Speler* zoek(int id);
	int id_van(int verbinding) const;
	void noteer(const std::string& zin) const { if (gedeeld.noteer) gedeeld.noteer(inst.naam + ": " + zin); }
};

}  // namespace net
