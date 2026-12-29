// Slepen: elke motorboot kan elke andere boot aan de lijn nemen, ook een hele sleep achter elkaar, en een sleepboot van de computer sleept jou.
// De krachten staan in boten/sleep.cpp; daardoor telt van elke boot zijn echte gewicht.
#pragma once
#include <map>

#include "race_spel.h"
#include "vlet_binnen.h"
#include "../net/afspraken.h"

namespace vletspel {

struct VletSpel::Binnen::Slepen {
	explicit Slepen(Binnen& binnen) : b(binnen) {}

	/// Nummers van de boten in boten::Sleep: jouw zeilboot, dan de motorboten, de vletten die rondvaren (Vrij) die aan de steiger liggen (Ligplaatsen), en
	/// bij samen zeilen de zeilboot van een ander: die haakt zelf aan, dus hij staat nooit in de lijst.
	enum { EIGEN = 0, MOTOR = 1, VRIJ = 100, LIGGER = 200, SPELER = 300, ACHTER = 1000 };      // ACHTER erbij: aan zijn achterkant, voor een schip dat lang genoeg is om te kiezen (de Avontuur)
	/// Van dit nummer naar het Vaartuig van de server en terug; -1: een zeilboot met iemand erin.
	static int slot_van(int id) {
		id %= ACHTER;
		return id >= MOTOR && id < VRIJ ? id - MOTOR : id >= LIGGER && id < SPELER ? net::MOTORBOTEN + id - LIGGER : -1;
	}
	static int id_van(int slot) { return slot < net::MOTORBOTEN ? MOTOR + slot : LIGGER + slot - net::MOTORBOTEN; }
	/// Wie er sleept: het nummer van een motorboot, ZEIL is jouw zeilboot, en ZEIL + n bij samen zeilen die van speler n.
	static constexpr int ZEIL = net::MOTORBOTEN;
	static int nummer(int sleper) { return sleper < ZEIL ? MOTOR + sleper : sleper == ZEIL ? EIGEN : SPELER + sleper - ZEIL; }
	boten::Sleep& lijnen(int sleper) const;
	std::vector<int> slepers() const;
	/// De sleper waar deze achter hangt, of -1. voor: ook voor de zeilboot van een ander.
	int achter_wie(int id) const;
	int voor(int id) const;
	std::string kale_naam(int sleper) const;      // zonder "de"
	std::string naam(int id) const;        // "de Thor"
	std::string kant(int id) const;        // en bij de Avontuur aan welke kant de lijn zit of komt
	std::string sleept(int motor) const;   // namen van alles wat erachter hangt; leeg = niets
	/// De boot die deze motorboot nu aan zijn sleep kan hangen, of -1. ook_liggers: ook boten die op hun eigen plek vastliggen.
	int zoek(int motor, bool ook_liggers) const;
	/// De motorboot vlakbij waar deze boot, jouw zeilboot of een motorboot, achter kan gaan hangen, of -1.
	int zoek_sleper(int id, bool ook_liggers) const;
	/// Wat er vanuit deze motorboot vastgemaakt kan worden: een boot erachter, of hijzelf achter een ander. Wat het dichtst bij elkaar ligt; -1 = niets.
	struct Keus { int motor = -1, id = -1; };
	Keus kies(int motor, bool ook_liggers) const;
	/// Wat de speler doet; geven terug wat er gebeurde.
	std::string wissel(int motor, bool ook_liggers);      // los, of anders vast
	std::string haak(int motor, int id);
	std::string los(int motor);
	std::string los_van(int motor);        // van de boot die hem sleept
	void laat_los(int id);                 // deze, en alles wat erachter hangt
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
	/// Alle lijnen achter deze motorboot, behalve die van jouw zeilboot; in de assen van de motorboot.
	void maak_los(int id);                 // de landvasten van een boot die aan de sleep gaat, of die iemand wegduwt
	void stoot_ligger(int nr, const boten::Lichaam& q);      // een losse boot van de club die stil lag
	static constexpr double DUW_NA = 2.0;  // s na de laatste duw telt een boot nog als onderweg: wie een zware boot duwt krijgt hem anders nooit op gang
	void hinder(Botser& bij);              // zo doen de boten van de steiger die nu varen mee met het botsen
	void toon(double t);                   // de boten van de steiger die nu varen, tussen twee stappen in
	void teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const;
	/// De lijn naar een zeilboot die deze sleept, in de assen van deze: aan een zeilboot zelf hangt in beeld alleen zijn eigen lijn.
	void teken_zelf(int id, const Stand3& st, double t, std::vector<Houding>& uit) const;
	/// Waar de lijn aan de boot of de sleper ervoor vastzit, op de kaart.
	Vector3 haakpunt(int motor, size_t nr, double t) const;

	// samen zeilen (samen_sleep.cpp)
	void neem_over(int motor, const std::vector<net::Vaartuig>& server);
	void alleen_eigen();                   // alles los behalve jouw zeilboot, zonder het de server te zeggen
	net::MotorStaat ligger_staat(int nr) const;
	void zeg_trek(std::vector<net::Staat::Trek>& uit) const;
	bool leeg(int motor) const;            // er hangt niets achter, ook geen zeilboot van een ander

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
	mutable std::map<int, boten::Sleep> zeilers;      // de lijnen achter een zeilboot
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
	void zet_schaduw(int id, boten::Sleepling& s, const Vector3& v);
	void duw_schaduw(int id, const Vector3& f);
	void trek_lijn(int motor);
	void kort_in(int motor, size_t aantal);      // de rest is los; zeg het de server
	bool haal(int id, boten::Sleepling& s, Vector3& vaart) const;
	Stand3 stand_op(int id, double t) const;
	bool mag(int motor, int id) const;
	double af(int motor, int id) const;    // m van het haakpunt achter deze motorboot tot het oog van die boot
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
