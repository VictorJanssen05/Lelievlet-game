// Sloepen van andere mensen: af en toe komt er een over de Rotte, door het Kralingseverlaat, een rondje over de plas en weer terug.
// Ze varen rustig (5 km/u op de plas, 6 op de Rotte), houden stuurboordwal, wijken zoals het BPR zegt en bedienen zelf de sluis als er niemand
// is die hem nodig heeft. Waar hun lijn loopt staat in sloep_weg.h, wat de mensen aan boord roepen in sloep_praat.h.
// Ze zijn er alleen bij vrij zeilen met "Andere boten" aan. Bij samen zeilen rekent een speler ze uit voor iedereen (samen_sloepen.cpp). Verdeeld over vlet_sloepen.cpp (komen en gaan, en wat de rest van het spel van ze
// merkt), sloep_vaart.cpp (varen en uitwijken) en sloep_sluis.cpp (wachten, erin, schutten, eruit).
#pragma once
#include <random>

#include "../wedstrijd/voorrang.h"
#include "race_spel.h"
#include "../net/sloep_staat.h"
#include "sloep_beeld.h"
#include "sloep_praat.h"
#include "sloep_weg.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Sloepen {
	explicit Sloepen(Binnen& binnen) : b(binnen) {}

	static constexpr double LANG = 6.5, BREED = 2.50;                // m, zoals een Interboat Intender 650 (gereedschap/jachten/maak_sloepen.py)
	static constexpr double KG = 2000.0;                             // waterverplaatsing 1800 kg, en drie mensen
	static constexpr size_t MEEST = 2;                               // tegelijk
	enum Fase { VAART, WACHT, ERIN, LIGT, ERUIT, TERUG };            // TERUG: er ligt toch iemand voor hem, dus achteruit weer de sluis uit

	struct Sloep {
		int nr = 0;                        // de hoeveelste: zo ziet elke er anders uit
		std::shared_ptr<const SloepWeg> weg;
		int rondje = 0;
		double m = 0.0;                    // zo ver langs zijn weg
		BootStand vorig, nu;
		double vaart = 0.0, draait = 0.0;  // m/s en rad/s
		Vector2 duw;                       // m/s: iemand voer tegen hem aan
		Fase fase = VAART;
		int sluis = 0;                     // de hoeveelste keer door de sluis nu komt; 2: hij is er twee keer doorheen
		double lig = 0.0;                  // m langs zijn weg: hier ligt hij in de kolk
		double wijk = 0.0, hard = 1.0;     // rad naast zijn eigen koers om iemand vrij te laten, en welk deel van zijn vaart
		double wacht_t = 0.0, open_t = 0.0, stil_t = 0.0;      // s: in deze fase, sinds de deuren aan zijn kant open zijn, en zonder vooruit te komen
		bool eerst_eruit = false;          // er lagen boten in de kolk toen de deuren opengingen
		SloepPraat praat;
		std::shared_ptr<Bemanning> mensen = std::make_shared<Bemanning>();
		Vector2 boeg() const { return Vector2(std::cos(nu.yaw), -std::sin(nu.yaw)); }
	};
	std::vector<Sloep> lijst;

	/// Elk beeld, voor het rekenen: komt er een, of mag er een weg?
	void verder(double dt);
	void stap();                                                     // na elke rekenstap van de speler
	void hinder(Botser& bij);
	void punten(std::vector<Vector2>& uit) const;                    // boeg, midden en hek, voor de sluisdeuren
	void vaartuigen(std::vector<wedstrijd::Vaartuig>& uit) const;    // voor wie moet weten wie er voorrang heeft
	bool in_de_weg(const Vector2& p, double ver) const;              // ligt er een sloep binnen ver m van deze plek?
	void praten(double dt);
	/// Er vaart er meteen een, zo ver langs zijn weg; voor de tests en de foto's.
	Sloep& zet(int rondje, double m);
	void meld();                                                     // de anderen, bij samen zeilen
	// sloep_beeld.cpp
	AanBoord::Stand zit[SloepBeeld::MENSEN - 1];                     // hoe de gasten op de bank zitten
	std::vector<SloepBeeld> beeld;                                   // net zo geteld als lijst
	void teken(double t, double dt);
	void zog(double dt) const;
	void romp(Rompen& uit) const;
	void luister(KlankStand& uit) const;
	uint32_t zaad = 0;                                               // niet 0: elke keer hetzelfde, voor de tests

private:
	/// Iets waar een sloep niet tegenaan mag varen.
	struct Buur {
		wedstrijd::Vaartuig v;
		Vector2 a, b;                      // de lijn door zijn midden
		double r;                          // en zo ver eromheen, m
		bool voorrang;                     // hij telt mee in de regels; anders is het iets om heen te varen
		const Sloep* zelf = nullptr;
	};
	Binnen& b;
	std::vector<Buur> buren;
	std::shared_ptr<const SloepWeg> wegen[SLOEP_RONDJES];
	std::mt19937 lot;
	bool geschud = false;
	int geweest = 0;
	double volgende = -1.0, kijk_t = 0.0;      // s tot de volgende komt; onder 0: nog niet bedacht

	double kans() { return std::uniform_real_distribution<double>(0.0, 1.0)(lot); }
	std::shared_ptr<const SloepWeg> weg(int rondje);
	std::vector<Vector2> spelers() const;
	double tot_speler(const Vector2& p) const;
	bool mag() const;
	void zoek_buren();

	// samen_sloepen.cpp
	bool reken_ik() const;
	void neem();
	void volg(Sloep& s);
	net::SloepenStaat bericht;
	int gezien = 0;
	double stuur_t = 0.0;

	// sloep_vaart.cpp
	static void stuurwiel(Sloep& s);
	void kijk(Sloep& s);
	void vaar(Sloep& s);
	void achteruit(Sloep& s);
	void deint(Sloep& s) const;
	double vaart_hier(const Sloep& s) const;
	bool vrij_voor(const Sloep& s, double tot) const;      // geen boot op zijn weg, van zijn boeg tot zo ver langs de weg
	double water(const Vector2& p) const;

	// sloep_sluis.cpp
	const route::Sluis& kolk() const { return b.plas.route->sluizen.lijst[0]; }
	void schutten(Sloep& s, double dt);
	void bedien(Sloep& s);
	bool open(int kant) const;
	bool iemand_bij(int kant, double ver, const Sloep& ik) const;      // vaart er iemand op deze deuren af?
	bool in_kolk(const Sloep& ik) const;
	bool mag_erin(Sloep& s) const;
	bool kies_plek(Sloep& s) const;
	static constexpr double GEEN_BOOT = 0.35;          // m extra ruimte naast een andere boot in de kolk
	double rem_voor(const Sloep& s) const;             // m langs zijn weg waar hij stil moet liggen
};

}  // namespace vletspel
