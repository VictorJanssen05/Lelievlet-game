// De kant van de speler: verbinden, de klok gelijk zetten met de server, je eigen stand sturen en die van de anderen onthouden.
#pragma once
#include <deque>
#include <map>

#include "verbinding.h"
#include "afspraken.h"
#include "pas.h"

namespace net {

/// Tussen twee standen in, deel 0 tot 1.
Staat meng(const Staat& a, const Staat& b, double deel);
/// Waar iets is dat doorvaart zoals het voer, zoveel seconden later.
void vaar_door(BootStaat& b, double s);
void vaar_door(MotorStaat& m, double s);

class Klant {
public:
	static constexpr double KIJK_ACHTER = 0.12;      // s: anderen laten we minstens zoveel later zien, dan bewegen ze vloeiend

	enum Stand { UIT, VERBINDEN, BINNEN } stand = UIT;
	std::string waarom;                 // waarom het niet lukte of ophield
	bool geweigerd = false;             // de server wilde ons niet hebben; opnieuw proberen heeft geen zin
	std::string opende;                 // wie het spel opende, ook als die net weg is; leeg op een server
	Welkom welkom;
	std::vector<Speler> spelers;
	std::vector<Vaartuig> vaartuigen;
	std::vector<Sluisstand> sluizen;
	Kar kar;
	SloepenStaat sloepen;               // zoals de eerste speler ze het laatst stuurde
	int sloepen_versie = 0;
	Wedloop wedloop;
	// gaan omhoog als er iets veranderde
	int spelers_versie = 0, wind_versie = 0, vaartuigen_versie = 0, wedloop_versie = 0, sluizen_versie = 0, kar_versie = 0;
	std::deque<std::string> meldingen;
	std::deque<std::pair<int, int>> geroepen;      // wie, en welke zin
	std::deque<Tros> trossen;           // wie er op het dek van een schip dat jij uitrekent een landvast legt of losgooit
	std::deque<Worp> worpen;            // bamischijven die een ander gooide
	std::deque<int> ankers;                        // op welk schip van jou iemand anders de ankerlier bedient
	std::deque<int> landvasten;                    // wie jouw zeilboot vanaf de kant vastmaakt of losgooit
	struct Uiterlijk { Pas pas; int versie = 0; };
	std::map<int, Uiterlijk> passen;    // hoe de vlet en de zeiler van een ander eruitzien; niets als we het nog niet weten

	bool verbind(const std::string& ip, int poort, const Hallo& h, double nu);
	void stop();
	void verder(double nu);
	void wens(const Wens& w);
	void sloepen_uit(const SloepenStaat& v);
	void tros(const Tros& t);           // aan wie dat schip uitrekent
	void gooi(const Worp& w);
	/// Mag elk beeld; gaat 20 keer per seconde de deur uit.
	void stuur(const Staat& s, double nu);

	/// Hoe je eigen vlet en zeiler eruitzien. Mag elk beeld; mijn() wordt hooguit een keer per seconde gevraagd en gaat alleen de deur uit als er iets veranderde.
	template <class F> void stuur_pas(F&& mijn, double nu) {
		if (stand != BINNEN || nu < pas_t) return;
		pas_t = nu + PAS_ELKE;
		if (Bytes b = pak_pas(PAS, 0, mijn()); b != pas_was) lijn.stuur(1, pas_was = std::move(b), true);
	}

	void pas_meteen() { pas_t = 0.0; }      // je stapte over: wacht geen seconde

	bool klok_klaar() const { return !peilingen.empty(); }
	/// De tijd op de server.
	double klok(double nu) const { return nu + verschil; }
	double reistijd() const { return rtt; }      // s heen en terug
	/// Hoe lang we niets hoorden (s).
	double stilte(double nu) const { return nu - laatst; }

	int poort() const { return poort_; }
	const Speler* ik() const { return zoek(welkom.id); }
	const Speler* zoek(int id) const;
	/// Hoe een ander er op tijd t bij lag, voor het beeld. Nee als we nog niets weten.
	bool toen(int id, double t, Staat& uit) const;
	/// Voor het beeld op tijd t van de server: zoveel terug als zijn wifi nodig heeft, en zonder schokken (klant_zicht.cpp).
	bool zien(int id, double t, Staat& uit) const;
	double achter(int id) const;        // s: zoveel terug
	/// Waar hij nu ongeveer is, om niet tegenaan te varen.
	bool nu(int id, double t, Staat& uit) const;
	/// Waar dit vaartuig in die stand ligt; niets als die speler het niet uitrekent.
	static const MotorStaat* van(const Staat& s, int nr);

private:
	struct Peiling { double heen, verschil; };
	Verbinding lijn;
	Hallo hallo;
	int poort_ = 0, pas_nr = 0;
	static constexpr double PAS_ELKE = 1.0;      // s
	double pas_t = 0.0;
	Bytes pas_was;                      // zoals de server hem heeft
	struct Zicht {
		std::deque<Staat> rij;
		std::deque<double> oud;         // s: hoe oud de laatste stand was toen de volgende kwam
		double achter = KIJK_ACHTER;
		double boot[4] = {}, loper[4] = {}, motor[4] = {}, mee[MEE_MEEST][4] = {};      // x, y, z en koers: zoveel staat hij in beeld nog naast de goede plek
	};
	std::map<int, Zicht> standen;
	std::deque<Peiling> peilingen;
	double verschil = 0.0, rtt = 0.0, begonnen = 0.0, laatst = 0.0, peil_t = 0.0, stuur_t = 0.0, vorig_nu = 0.0;
	void bericht(const Bytes& b, double nu);
	void op(const std::string& reden);
	void stel_klok(double dt);
	void neem_stand(int id, const Staat& s, double nu);
	void stel_zicht(double dt);
};

}  // namespace net
