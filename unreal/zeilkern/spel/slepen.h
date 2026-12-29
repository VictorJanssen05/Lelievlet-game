// Slepen: elke motorboot kan elke andere boot aan de lijn nemen, ook een hele sleep achter elkaar, en een sleepboot van de computer sleept jou.
// De krachten staan in boten/sleep.cpp; daardoor telt van elke boot zijn echte gewicht.
#pragma once
#include <map>

#include "race_spel.h"
#include "vlet_binnen.h"
#include "../net/afspraken.h"

namespace vletspel {

struct VletSpel::Binnen::Slepen {
	friend struct Langszij;
	explicit Slepen(Binnen& binnen) : b(binnen) {}

	/// Nummers van de boten: jouw zeilboot, dan de motorboten, de vletten die rondvaren (Vrij), die aan de steiger liggen (Ligplaatsen), en
	/// bij samen zeilen de zeilboot van een ander. Elke boot kan slepen en gesleept worden.
	enum { EIGEN = 0, MOTOR = 1, VRIJ = 100, LIGGER = 200, SPELER = 300, ACHTER = 1000 };      // ACHTER erbij: aan zijn achterkant, voor een schip dat lang genoeg is om te kiezen (de Avontuur)
	static constexpr int KETEN = 13;       // zoveel boten hooguit in een sleep, de voorste meegeteld

	/// Een sleep is een ketting: elke boot hangt met een lijn aan de boot er direct voor, en heeft er zelf hooguit een achter zich.
	boten::Sleep& lijn(int id) const;      // die achter deze boot
	int achter_wie(int id) const;          // de boot er direct voor, of -1
	int erachter(int id) const;            // de boot er direct achter, of -1
	int kop(int id) const;                 // de voorste van zijn sleep, en
	int staart(int id) const;              // de achterste; zelf als er niets aan hangt
	bool leeg(int id) const { return erachter(id) < 0; }

	std::string naam(int id) const;        // "de Thor"
	std::string kale_naam(int id) const;   // zonder "de"
	std::string kant(int id) const;        // en bij de Avontuur aan welke kant de lijn zit of komt
	std::string sleept(int id) const;      // namen van alles wat erachter hangt; leeg = niets
	/// De boot die aan het eind van de sleep van deze boot kan, of -1. ook_liggers: ook boten die op hun eigen plek vastliggen.
	int zoek(int id, bool ook_liggers) const;
	/// De achterste boot van een sleep vlakbij waar deze boot achter kan gaan hangen, of -1.
	int zoek_sleper(int id, bool ook_liggers) const;
	/// Wat er vanuit deze boot vastgemaakt kan worden: een boot achter zijn sleep, of hijzelf achter een ander. Wat het dichtst bij ligt; -1 = niets.
	struct Keus { int voor = -1, id = -1; };
	Keus kies(int id, bool ook_liggers) const;
	/// Wat de speler doet; geven terug wat er gebeurde.
	std::string wissel(int motor, bool ook_liggers);      // los, of anders vast
	std::string haak(int voor, int id);    // achter de laatste van de sleep van voor
	std::string los(int id);               // alles wat erachter hangt; waar een ander in vaart houdt zijn eigen sleep
	std::string los_achterste(int id);
	std::string los_van(int id);           // van de boot die hem sleept
	void laat_los(int id);                 // zijn lijn naar voren; wat achter hem hangt blijft aan hem vast
	bool drijft(int ligger) const { return zwervers.count(ligger) > 0; }      // een boot van de steiger
	void alles_los();
	void vergeet();                        // opnieuw beginnen: ook de boten die nog ronddrijven
	void bedien();                         // de knop Invoer::slepen
	void wiel(int wat);                    // Invoer::sleep, in je zeilboot
	/// Voor elke rekenstap, na de landvasten: wat elke lijn trekt.
	void trek();
	/// Na elke rekenstap: de boten van de steiger die nu niet vastliggen, en de sleepboot van de computer.
	void stap();
	/// Een vlet van de computer aan de lijn: het roer naar de sleper.
	void volg(int id, boten::LichteBoot& boot, double& roer, double dt);
	void maak_los(int id);                 // de landvasten van een boot die aan de sleep gaat, of die iemand wegduwt
	void stoot_ligger(int nr, const boten::Lichaam& q);      // een losse boot van de club die stil lag
	static constexpr double DUW_NA = 2.0;  // s na de laatste duw telt een boot nog als onderweg: wie een zware boot duwt krijgt hem anders nooit op gang
	void hinder(Botser& bij);              // zo doen de boten van de steiger die nu varen mee met het botsen
	void toon(double t);                   // de boten van de steiger die nu varen, tussen twee stappen in
	/// De lijn achter deze motorboot, in zijn assen; die naar een zeilboot met een speler erin hoort bij die zeilboot.
	void teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const;
	/// De lijn naar voren, in de assen van deze boot. Doet niets achter een motorboot, want daar tekent teken hem.
	void teken_zelf(int id, const Stand3& st, double t, std::vector<Houding>& uit) const;
	Vector3 haakpunt(int id, double t) const;      // waar de lijn achter deze boot aan vastzit, op de kaart

	// samen zeilen (samen_sleep.cpp)
	void neem_over(const std::vector<net::Vaartuig>& server);
	void alleen_eigen();                   // alles los behalve jouw zeilboot, zonder het de server te zeggen
	net::MotorStaat ligger_staat(int nr) const;
	void zeg_trek(std::vector<net::Staat::Trek>& uit) const;

	// de sleepboot van de computer (sleep_hulp.cpp)
	struct Hulp {
		enum Doet { WEG, KOMT, SLEEPT, GAAT } doet = WEG;
		int motor = -1;
		std::vector<Vector2> route;        // op de kaart; vanaf rond gaat hij steeds rond
		size_t nu = 0, rond = 0;
		Vector2 langs;                     // de kant die hij jou op gaat slepen
		double som = 0.0, tijd = 0.0, koers = 0.0;      // van de regelaar van het gas; s dat hij dit al doet; waar zijn boeg heen wees
		boten::MotorInvoer in;
	} hulp;
	std::string roep_hulp();               // komen, of weer weg
	void stop_hulp();                      // meteen terug op zijn ligplaats
	const boten::MotorInvoer* stuurt(int motor) const { return hulp.doet != Hulp::WEG && hulp.motor == motor ? &hulp.in : nullptr; }
	std::string hulp_tip() const;

private:
	Binnen& b;
	mutable std::map<int, boten::Sleep> zeilers;      // de lijn achter een zeilboot; die van een motorboot staat in Motorplek
	struct Zwerver {
		boten::LichteBoot boot;
		BootStand vorig, nieuw;
		double roer = 0.0, geduwd = 0.0;      // geduwd: zoals Motorplek
	};
	unsigned andersom = 0;                 // een bit per motorboot: hangt met zijn achterkant aan de lijn
	bool aan_achter(int id) const { return id >= ACHTER || (id >= MOTOR && id < VRIJ && (andersom >> id & 1u) != 0 && achter_wie(id) >= 0); }
	std::map<int, Zwerver> zwervers;       // nummer in Ligplaatsen
	struct Schaduw { Vector2 p, v, f; };      // waar het oog van zijn lijn zou zijn, m/s, en N in de lijn
	std::map<int, Schaduw> schaduw;
	std::map<int, double> klem;                       // s dat een boot midden in een sleep vastzit achter een paal; onder nul hangt zijn lijn er even overheen
	void til_over(int id, const Vector3& v, boten::Sleep& nu);
	void zet_schaduw(int id, boten::Sleepling& s, const Vector3& v);
	void duw_schaduw(int id, const Vector3& f);
	void trek_lijn(int voor);
	void duw(int id, const Vector3& oog, const Vector3& f);      // N op de kaart, in dit punt van de boot
	void ontkoppel(int id);                // alleen hier; laat_los zegt het ook de server
	void koppel(int voor, int id, bool andersom_, double afstand);
	double kg(int id) const;               // van deze boot, met wat erachter hangt
	bool haal(int id, boten::Sleepling& s, Vector3& vaart) const;
	Stand3 stand_op(int id, double t) const;
	int telt(int id) const;                // boten in zijn sleep, vanaf hemzelf
	bool mag(int voor, int id) const;
	bool zeilt(int id) const;              // een ander is ermee aan het zeilen: die haak je niet zomaar aan
	/// m van dit oog tot de sleep waar achterste het eind van is, of 1e9 als het te ver is om een lijn te gooien. Naast de sleep mag ook: dan komt de
	/// boot achteraan te hangen.
	double af(int achterste, const Vector3& oog) const;
	bool ligt_thuis(int id) const;
	void stap_zwervers();
	void stap_hulp();
	void vaar_hulp(double koers, double hard);      // rad kompas, en m/s
	void volg_route(double hard);
	bool zoek_begin(const Motorplek& m, const Vector2& boeg, const Vector2& verder, Vector2& uit) const;
	int vrije_hulp() const;
	/// Een weg over open water van p naar q, langs steigers en de kant; leeg als die er niet is (sleep_koers.cpp).
	std::vector<Vector2> vaarweg(const Vector2& p, const Vector2& q) const;
};

}  // namespace vletspel
