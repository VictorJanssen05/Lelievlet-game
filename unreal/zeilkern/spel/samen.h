// Samen zeilen in het spel. Ieder rekent zijn eigen boot uit, precies zoals alleen; hier komt erbij waar de anderen zijn, dezelfde klok en
// dezelfde wind. Het netwerk staat in net/. Verdeeld over vlet_samen.cpp (meedoen, klok, wind, je eigen stand), samen_anderen.cpp (boten,
// lopers, motorboten en sluizen van anderen), samen_pas.cpp (eigen vlet en
// zeiler), samen_kar.cpp (je eigen stand en de botenkar), samen_ponton.cpp (om de beurt oefenen), samen_race.cpp (de wedstrijd) en samen_scherm.cpp (kiezen en meedoen).
#pragma once
#include <optional>
#include <set>

#include "uiterlijk.h"
#include "../net/huis.h"
#include "../net/klant.h"
#include "../wedstrijd/voorrang.h"
#include "roepen.h"
#include "samen_scherm.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Samen : SamenSpel {
	explicit Samen(Binnen& binnen) : b(binnen), scherm(*this) {}
	~Samen() override;                     // hangt alleen op; het spel gaat dicht, dus er hoeft niets meer klaar te liggen

	Binnen& b;
	int gebied = 0;                        // de kaart die nu geladen is
	std::shared_ptr<const net::NaamFilter> filter;
	std::function<double()> klok;          // voor de tests; anders de klok van de computer
	enum Stand { UIT, VERBINDEN, AAN, TERUG } stand = UIT;      // TERUG: de verbinding viel weg en we proberen er weer in te komen
	/// Dit spel is op een andere kaart: die moet eerst geladen worden.
	using Doel = SamenDoel;
	std::optional<Doel> reis;
	SamenScherm scherm;

	double nu() const override { return klok ? klok() : net::seconden(); }
	bool aan() const override { return stand == AAN; }
	bool doet_mee() const { return stand == AAN || stand == TERUG; }      // de haven blijft zoals bij samen zeilen, ook als de anderen even weg zijn
	bool bezig() const override { return stand == VERBINDEN || reis; }
	bool hier_open() const override;
	std::string keur(const std::string& naam) const override { return filter && !naam.empty() ? filter->oordeel(naam) : ""; }
	uint32_t kleur_van(int boot) const override { return boot < b.vloot->aantal ? (*b.vloot)[boot].scherm : kleur::WIT; }
	std::string boot_van(const net::Speler& s) const override;
	bool race() const { return aan() && klant.welkom.race; }

	// vlet_samen.cpp
	void mee(const Doel& d) override;
	void verbind(const Doel& d);
	/// Een spel openzetten op deze computer en erin gaan. Leeg als het lukt.
	std::string zet_open(net::Instellingen i) override;
	void weg(const std::string& zin) override;
	/// Voor de rekenstappen van dit beeld.
	void voor(double dt);
	/// Hoeveel de klok van het spel deze rekenstap vooruit gaat; achter: wat er dit beeld nog te rekenen valt.
	double tik(double achter);
	void na(double dt);
	void kies_wind(double bft, double van) override;
	void ligplek();

	// samen_terug.cpp
	bool viel_weg() const;
	void begin_terug();
	void probeer_terug();
	void weer_binnen();

	// samen_anderen.cpp
	struct Ander {
		int id = 0;
		bool er = false;                   // we weten waar hij is
		net::Staat toen, nu;               // toen: voor het beeld, een tel geleden; nu: om niet tegenaan te varen
		double hijs[2] = {1.0, 1.0};
		std::unique_ptr<Lijf> lijf;
		double tros = 0.0;                 // hoe ver zijn handen al om de tros zitten
		Werkhand gereedschap;              // hoe hij het vasthoudt bij het klussen
		std::shared_ptr<Uiterlijk> uiterlijk;      // leeg zolang we het nog niet weten
		Overboord over;                    // hij stapt in of uit (samen_overstap.cpp)
		int over_boot = -1, motor_was = -1;      // de motorboot daarbij, en die hij het vorige beeld voer; -1 zijn eigen boot
		int boot_nr = -1;                  // zijn boot in de lijst van dit beeld
		bool liep = false, stond = false, zwom = false, gezien = false;       // het vorige beeld: te voet, niet aan dek, in het water
		Stand3 wal;                        // waar hij het laatst stond
		std::string roept;                 // wat hij net riep, leeg = niets
		double roept_tot = 0.0;
		std::vector<float> zat;            // en hoe hij het laatst in zijn boot zat
	};
	std::vector<Ander> anderen;
	static int vaart_mee(const Ander& a);  // de motorboot waar hij op een bank zit, of -1 (samen_lopers.cpp)
	const net::Speler* schipper(int nr) const;      // de andere speler die nu deze motorboot vaart, of niets
	std::vector<AndereLoper> lopers;
	void kijk(double dt);
	/// Wie er loopt, nadat de schepen op hun plek voor dit beeld liggen (samen_lopers.cpp).
	void maak_lopers();
	net::LoperStaat mijn_loper() const;
	void teken_overstap(double dt);        // na maak_lopers: wie er in of uit een boot stapt
	std::string op_plank() const;          // wie er op een sluisdeur in de buurt staat, of leeg
	int vloot_nr(const net::BootStaat& s) const;      // waarin hij vaart: bij een wedstrijd is dat altijd een vlet, net als bij hemzelf
	int vloot_nr(const net::Speler& s) const { net::BootStaat q; q.nr = s.boot; return vloot_nr(q); }
	void maak_boten(std::vector<AndereBoot>& uit, double dt);
	void hinder(Botser& bij) const;
	bool plek_vrij(const Vector2& p) const; Vector2 naast(const Vector2& s, double koers, int over) const;
	/// Mag ik in deze motorboot? Vraagt hem aan de server; blijkt hij net bezet, dan sta je weer waar je stond.
	bool vraag_motor(int nr);
	/// De RIB die je kunt oproepen: liefst een die nergens in gebruik is. -1 als iedereen er al een heeft.
	int vrije_rib() const;
	/// Naar de boot van een speler die gesleept wordt.
	void maak_sleeplijn(AndereBoot& uit, const Ander& a, const Tuig& t) const;
	void volg_motorboten();
	void zet_volgboot(int nr);             // voor elke rekenstap
	void druk_sluis();
	void neem_sluizen();
	void nieuwe_sluizen();
	std::vector<wedstrijd::Vaartuig> vaartuigen() const;

	// samen_sleep.cpp
	void duw_weg(int slot);                // ik vaar tegen een lege boot die niemand uitrekent: dat doe ik nu
	std::set<int> gevraagd;                // boten zonder schipper die ik net aan de lijn nam; de server moet het nog zeggen
	const net::Vaartuig* vaartuig(int slot) const;
	bool van_mij(int slot) const;
	bool van_ander(int slot) const;
	bool reken_ik(int id) const;
	bool vaart_daar(int slot, net::MotorStaat& uit) const;      // zoals wie hem uitrekent hem nu stuurt
	bool stand_van(int slot, net::MotorStaat& uit) const;
	void vraag_langs(int id, int motor);      // samen_langszij.cpp; motor -1: los
	bool ligt_op(int slot, net::MotorStaat& uit) const { const net::Vaartuig* v = vaartuig(slot); return v && v->bekend && (uit = v->staat, true); }      // zoals de server hem kent
	int slot_van(int id) const;
	int id_van(int slot) const;
	bool van_niemand(int id) const;        // niemand rekent hem uit: hij ligt stil
	bool iemand_in(int id) const;          // een ander vaart hem
	struct LijnVraag { int id; double tot; };
	std::map<int, LijnVraag> lijn_open;    // per boot die trekt, met zijn nummer in Slepen: wat wij net vroegen, en tot wanneer we op antwoord wachten
	void vraag_lijn(int voor, int id, bool achterkant, double lang);      // id -1: los
	void volg_lijnen();
	void bij_lier(int nr);                 // vlet_anker.cpp: iemand op het voordek drukt op de knop van de ankerlier
	void volg_ankers();
	void meld_stil();
	void mijn_sleep(net::Staat& s) const;
	/// Zo hard trekt de lijn achter deze boot, die een ander uitrekent, aan een boot die ik uitreken.
	Vector3 trekt_aan(int voor) const;

	// samen_tros.cpp
	void lijnen_van(int nr, const net::MotorStaat& s);      // de landvasten van dit schip zoals wie het uitrekent ze stuurt
	/// Reken ik de lijnen van dit schip uit? Is het van niemand, dan neem ik het. Nee: vraag het met vraag_tros.
	bool neem_lijnen(int nr);
	void vraag_tros(const net::Tros& t) { klant.tros(t); }
	void volg_trossen();

	// samen_roepen.cpp
	RoepKeuze roep_keus;
	void roep(double dt, const Invoer& in);

	// samen_waar.cpp
	std::optional<Vector2> waar(int id) const;      // waar een ander echt is: te voet, in een motorboot of in zijn vlet
	std::string waar_is(const net::Speler& s) const override;

	// samen_kar.cpp
	void volg_kar();
	void meld_kar();

	// samen_pas.cpp
	bool in_eigen() const;                 // je vaart nu in je eigen vlet
	int eigen_plek() const;
	void kies_boot(int nr, bool stapt = false);
	void passen();
	void eigen_terug();

	// samen_boten.cpp
	bool leeg(const Ander& a) const;
	int boot_bij_lijn() const;
	bool wissel_ander();                   // vanaf de kant de boot van een ander vastmaken of losgooien
	void volg_landvasten();

	// samen_ponton.cpp
	void meld_oefening();
	std::vector<OefenPlek> oefen_rij() const;
	std::string wie_oefent(int ponton, int oefening) const;

	// samen_race.cpp
	void race_beeld();
	void race_stap(bool klap);
	void race_opnieuw();

	void meld(const std::string& zin) { melding = zin; }
private:
	double begonnen = 0.0, beeld_nu = 0.0, wind_was = 0.0, kracht_was = 4.0;
	int boot_server = -1;                  // die de server je gaf; -1: nog niets gehoord
	double boot_vraag_tot = 0.0;           // tot dan kan het antwoord op je eigen vraag komen
	struct { int id = 0; bool was = false; double tot = 0.0; } vast_vraag;      // van wie je de boot wilde vastmaken, en of hij vastlag
	int boot_was = 0, wind_gezien = 0, motor_gezien = 0, sluis_gezien = 0, spelers_gezien = 0;
	bool geplaatst = false, was_te_voet = false;
	bool met_eigen = false, had_vlet = false;      // je koos voor je eigen vlet; je had er al een
	std::string zelfde = net::maak_sleutel();      // zie net::Hallo
	double terug_tot = 0.0, probeer_t = 0.0;
	std::string melding;                   // komt aan het eind van dit beeld onderin te staan
	Doel doel;
	int lijn_vraag = -1;                   // vaartuigen_versie toen ik voor het laatst iets over een lijn vroeg
	std::map<int, int> stil_gemeld;        // per vaartuig, de versie waarbij ik zei dat het stilligt
	int mijn_motor = -1;                   // die ik van de server heb of vroeg
	double houd_tot = 0.0;                 // zo lang houd ik een schip dat stilligt, omdat ik er net aan de lijnen zat
	int motor_vraag = -1;                  // vaartuigen_versie toen ik hem vroeg
	bool mijn_kar = false;                 // ik heb de botenkar, of vroeg hem net
	int kar_vraag = 0, kar_gezien = -1;
	void welkom();
	void neem_wind();
	void neem_boot();                      // samen_boten.cpp
	net::Pas mijn_pas() const;
	net::Staat mijn() const;
	void laat_motor();
	// wedstrijd
	int race_ronde = -1, race_soort = -1, race_gezien = 0, gemeld = -1;
	double race_van = -1.0, race_bft = -1.0, kijk_t = 0.0, meld_t = 0.0;
	bool getoeterd = false, gebotst = false, was_baas = false;
	Vector2 plek_was;
	wedstrijd::Scheidsrechter scheids;
	void leg_race();
	void meld();
};

/// Een motorboot die van niemand is, of die iemand anders vaart.
net::MotorStaat motor_staat(const boten::Motorboot& m);
void lijnen_naar(const boten::Trossen& t, net::MotorStaat& uit);
/// Het anker van een Avontuur zoals een ander hem uitrekent; bij andere boten gebeurt er niets.
void neem_anker(boten::Wachtschip* w, const net::AnkerStaat& a);
BootStand boot_stand(const net::MotorStaat& s);

}  // namespace vletspel
