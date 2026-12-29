// Een parkoers varen in het echte spel: wind en boot klaarleggen, boeien neerleggen, de tijd en de sterren bijhouden.
#pragma once
#include <functional>
#include <map>
#include <memory>
#include <optional>

#include "../bron/boat_physics.h"
#include "../wedstrijd/baanloop.h"
#include "../wedstrijd/stuurautomaat.h"
#include "plas.h"
#include "race_spel.h"
#include "vlet_spel.h"

namespace vletspel {

constexpr int EIGEN_GROEP = 4;      // Baan::groep van een zelfgemaakt parkoers (eigen_banen.cpp)

class BaanSpel {
public:
	BaanSpel(zeil::BoatPhysics& boot, zeil::EnvState& weer, const zeil::Plas& water, zeil::Variant& invoer) : phys(boot), env(weer), plas(water), inp(invoer) {}
	std::function<void(double)> zet_wind;      // m/s
	std::function<void()> verplaatst;          // de boot ligt ineens ergens anders
	std::function<void()> gestopt;             // weer gewoon varen, vanaf het begin
	std::function<void()> losgelaten;          // weer gewoon varen, waar de boot nu is
	std::function<bool(const zeil::Vector2&)> bezet;      // ligt daar een steiger of paal? Voor de wedstrijdbanen

	/// Leest alle parkoersen; geeft de naam terug van een bestand dat niet klopt, of niets.
	std::string laad(const std::function<std::string(const char*)>& lees);
	std::vector<wedstrijd::Baan> banen;
	const char* plaatje(int nr) const;

	bool bezig() const { return loop != nullptr; }
	/// Zet boot, wind en boeien klaar. Meteen daarna kan er gevaren worden.
	void klaarzetten(int nr, bool voordoen = false);
	/// Een parkoers dat nog niet in de lijst staat: om uit te proberen terwijl je het maakt (bouw_scherm.cpp). De tijd telt niet mee.
	void klaarzetten_proef(const wedstrijd::Baan& b);
	void opnieuw();
	/// Een wedstrijd tegen andere spelers (samen_race.cpp): de baan volgt uit de wind van nu, de klok is die van de server.
	void klaarzetten_samen(const wedstrijd::Baan& b, const zeil::Vector2& plek);
	void stop();
	void laat_gaan();                          // stoppen, maar de boot vaart verder waar hij is
	bool vrij_verder = false;                  // dat is net gebeurd; tot het volgende parkoers
	bool afgelopen() const { return klaar_t == 0.0; }      // de uitslag mag in beeld
	int gehaald = 0;                           // keren over de finish, voor de bemanning (meeleven.h)
	const wedstrijd::Baan& baan() const { return eigen ? *eigen : banen[static_cast<size_t>(nr)]; }
	const zeil::Plas& water() const { return plas; }
	double wind_van() const { return env.wind_base_from; }      // rad
	const wedstrijd::BaanLoop& verloop() const { return *loop; }
	int nummer() const { return nr; }
	/// Liggen start en finish op dezelfde plek, dan is alleen de lijn te zien die nu telt.
	bool lijn_zichtbaar(size_t i) const;
	const RaceSpel* wedstrijd() const { return race.get(); }      // niets bij een gewoon parkoers
	RaceSpel* tegenpartij() { return race.get(); }
	/// Een regel van de stand, voor computerboten en voor spelers.
	struct Regel { std::string naam; uint32_t kleur = 0; double tijd = -1.0; bool jij = false, gestopt = false; };
	struct Stip { zeil::Vector2 plek; uint32_t kleur = 0; };
	struct Samen {
		enum Fase { WACHT, VAREN, UITSLAG } fase = WACHT;
		double start_t = 0.0;                  // env.sim_time van de toeter
		std::string wacht, raad;               // wat er staat zolang er nog niemand op start drukte; en wie er moet wijken
		bool raad_wijken = false;
		bool kijker = false;                   // te laat binnen: hij doet pas bij de volgende ronde mee
		std::vector<Regel> stand;
		std::vector<Stip> boten;
	};
	std::optional<Samen> samen;                // gevuld in een wedstrijd tegen andere spelers
	bool tegen() const { return race || samen; }
	bool gestart() const;
	double toon_klok() const;                  // s: tot de toeter, en daarna je eigen tijd
	double na_toeter() const;                  // s sinds de toeter, negatief ervoor; ver weg als er niet wordt afgeteld
	std::vector<Regel> stand() const;          // wie voor ligt staat bovenaan
	std::vector<Stip> stippen() const;         // de anderen, voor het kaartje
	const std::string& raad(bool& wijken) const;
	void zeg(const std::string& soort_, const std::string& zin_, double straf = 0.0);
	int tegenstanders = 2;                     // bij de volgende wedstrijd
	int voorsprong = 0;                        // minuten, bij de volgende wedstrijd; 0..2
	int mijn_boot = boten::DRAAK;              // boten::VLOOT; de tegenstanders krijgen een andere
	double klok() const;                       // s met straf; in een wedstrijd vanaf de toeter
	int sterren() const;                       // in een wedstrijd naar je plaats

	bool voordoen = false;                     // de computer vaart
	bool proef = false;                        // klaarzetten_proef
	/// Voor elke rekenstap, na de toetsen.
	void voor(double dt);
	/// Na elke rekenstap.
	void stap(double dt, bool klap);
	void verder(double dt);
	/// Waar de speler nu heen moet; nee als hij klaar is.
	bool doel(zeil::Vector2& waar) const;
	std::string aanwijzing() const;            // bij een steiger of drenkeling: wat je nu moet doen (baan_raad.cpp); leeg = niets
	zeil::Vector2 plek() const { return zeil::Vector2(phys.pos.x, phys.pos.z); }
	double koers() const { return phys.get_compass_heading(); }      // rad

	std::string zin, soort;                    // wat er net gebeurde: goed, let_op of hard
	double zin_t = 0.0;
	std::vector<Voorwerp> spullen;
	int spullen_versie = 0;

	struct Score { int sterren = 0; double tijd = 0.0; };
	Score score(const std::string& id) const;
	/// Bewaart de rit van nu als hij beter is. Geeft ja bij een nieuwe snelste tijd.
	bool bewaar();
	std::string voortgang() const;             // T1-01=3/202.6 T1-02=...
	void lees_voortgang(const std::string& regel);
	void vergeet_tijd(const std::string& id) { scores.erase(id); }      // het parkoers is veranderd

private:
	void ruim_op();
	zeil::BoatPhysics& phys;
	zeil::EnvState& env;
	const zeil::Plas& plas;
	zeil::Variant& inp;
	std::unique_ptr<wedstrijd::BaanLoop> loop;
	std::unique_ptr<RaceSpel> race;
	wedstrijd::Stuurautomaat automaat;
	std::map<std::string, Score> scores;
	std::optional<wedstrijd::Baan> eigen;      // de baan van samen of van een proef
	int nr = 0;
	double t = 0.0, klaar_t = -1.0, wind_was = 0.0;
	double dichtst = 1e9;                      // m: zo dicht kwam je bij de steiger waar je nu heen moet
	int dichtst_bij = -1;                      // welke steiger dat is
	void begin_baan(bool voordoen);
	void maak_klaar(const zeil::Vector2& plek);
	void leg_spullen();
	void meet_poging();
};

}  // namespace vletspel
