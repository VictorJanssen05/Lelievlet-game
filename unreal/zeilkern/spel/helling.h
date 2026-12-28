// De botenhelling en de botenloods in het spel: de kar, het touw, wie er helpt, en de deuren. De regels staan in helling/. Wat er met de boot gebeurt
// staat in vlet_helling.cpp, wat de speler doet in helling_doen.cpp, wat je ziet in helling_beeld.cpp.
#pragma once
#include <array>
#include <map>

#include "../helling/erf.h"
#include "../helling/hulp.h"
#include "helling_beeld.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Helling {
	explicit Helling(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	bool er = false;                       // alleen op de plas
	helling::Terrein t;
	helling::Kar kar;
	helling::Erf erf;
	helling::Hulp hulp{t};
	HellingBeeld beeld;
	std::vector<AndereLoper> helpers;      // wie er nu komt of helpt, om te tekenen

	// samen zeilen (samen_kar.cpp vult dit in)
	/// De kar terwijl een andere speler hem heeft.
	struct Ander {
		bool er = false;
		bool vrij = false, vol = false;    // los van de rails; met een boot erop
		bool trekt = false, duwt = false;
		helling::Stand kar;
		double gereden = 0.0, vaart = 0.0;
		int helpers = 0;
		std::string naam;
	} ander;
	/// De boot van een andere speler in de loods.
	struct Buur { int plek; bool boeg_achter, schouw; std::string naam; };
	std::vector<Buur> buren;
	const Buur* buur(int plek) const { for (const Buur& q : buren) if (q.plek == plek) return &q; return nullptr; }
	LijfStand mijn_stand;                  // hoe je erbij staat met het touw of de kar vast
	/// Jij hebt de kar: het touw vast, je boot erop, of allebei.
	bool heeft_kar() const { return er && (kar.vast || kar.trekt || erf.vrij); }
	void zet_kar(double d);                // de kar op de rails staat hier
	bool deuren_op_een_kier() const { return deur > 0.0 || t.deur_open; }
	void te_laat();                        // een ander had de kar net eerder: alles terug zoals het was
	void los();                            // de boot van de kar en uit de loods: je begint ergens opnieuw
	void alleen();                         // na het samen zeilen: de kar en de loods zijn weer van jou

	// voor de rest van het spel
	/// Na het laden. gegevens: motorboot_beeld.json, met waar het terrein ligt.
	void begin(const Variant& gegevens);
	/// Jij hebt het touw of de kar vast: de toetsen zijn daarvoor.
	bool bezig() const { return kar.trekt || erf.duwt; }
	bool droog() const { return er && kar.droog; }
	/// De boot staat droog, op de kar of in de loods: je kunt eraan klussen.
	bool klusbaar() const { return droog() && !bezig(); }
	/// Mast, zeilen, roer en zwaard zijn eraf.
	bool kaal() const { return er && (erf.vrij || erf.plek >= 0); }
	/// Een rekenstap. Ja: de boot staat droog en rekent niet mee.
	bool stap(double dt);
	/// Een beeld te voet terwijl je bezig bent.
	void bedien(const Invoer& in);
	/// De toets Gebruiken als je niet bezig bent. Nee: hier is niets van de helling of de loods.
	bool gebruik();
	/// Een stand op het terrein: hoogte boven het water, hoek om de y-as.
	Stand3 stel(const helling::Plek& p, double hoogte, double hoek) const;
	/// Zet de boot die nu de jouwe is op de kar; hij stond op deze plek in de loods.
	void op_de_kar(int plek, bool boeg_achter);
	void zet_droog(bool ja);
	void draai_om();                       // de boot in de loods met de boeg de andere kant op
	bool enter();                          // Enter: loslaten. Nee: je had niets vast
	/// Na de rekenstappen: helpers, deuren, waar jij staat, en de regels boven in beeld.
	void maak_beeld(double t_, double dt);
	/// Wie van de scouts aan wal zijn eigen gang gaat (scouts_aan_wal.cpp); na maak_beeld.
	void zet_thuis(double dt, std::vector<AndereLoper>& uit);
	void kijk_rond(double dt);             // waar ze naar kunnen kijken, en of je aanlegt; voor maak_beeld
	void kleed(Beeld& uit) const;          // verbergt wat eraf is

private:
	enum Doen { NIETS, PAK_TOUW, PAK_KAR, HAAL, DEUREN };
	struct Toen { double kar_d = helling::D_ONDER, gereden = 0.0; helling::Stand los; } vorig, nu;
	double wil_rij = 0.0, wil_stuur = 0.0, roep_t = 0.0, deur = 0.0, touw_kracht = 0.0;
	bool mag_vast = true, was_aan_boord = false;
	int uit_loods = -1;                    // daar kwam de boot op de kar vandaan
	int rib = -1;                          // deze motorboot ligt opzij, want hij lag op de helling
	std::vector<std::unique_ptr<Lijf>> lijven;
	struct Zag { Vector2 p; double v = 0.0; bool nu = false; };
	std::map<int, Zag> zag;                // de boten en mensen die ze zien, voor hoe hard die gaan
	double lijn_t = 0.0;                   // s tot we weer kijken of je aanlegt
	bool lijn_mag = true;                  // pas weer als je een eind van de kant bent geweest
	void vraag_lijn(double dt);
	std::vector<Vector3> handen;           // waar het touw in dit beeld vastgehouden wordt

	const helling::Boot& boot() const { return b.schouw ? helling::SCHOUW : helling::VLET; }
	helling::Plek boot_plek() const { return t.naar_terrein(b.vlet.pos.x, b.vlet.pos.z); }
	helling::Plek mijn_plek() const { return t.naar_terrein(b.loper.x, b.loper.z); }
	double recht() const;
	void zeg(const std::string& wat) { b.meters.bericht = wat; }
	// vlet_helling.cpp
	void laat_vrij();
	void probeer_vast();
	void stap_rails(double dt);
	void stap_erf(double dt);
	void draag(double dt);
	void zet_boot(double k);
	double kar_op(const helling::Stand& s) const;      // m boven het water: waar de wielen van de losse kar op staan
	void werk_los();
	void ruim_rib();
	bool bij_helling(const helling::Plek& p) const { return std::fabs(p.a - helling::SLIP_A) < 4.5 && p.d < 16.0 && p.d > -8.5; }
	void rib_terug();
	// helling_doen.cpp
	Doen wat_kan() const;
	int haal_plek() const;                 // van de boot waar je in de loods naast staat, of -1
	helling::Plek plaats(int i) const { return erf.vrij ? erf.duwplek(i) : helling::trekplek(i, kar.d); }
	void roep();
	void laat_los(bool juich = false);
	void pak_touw();
	void pak_kar();
	void haal();
	void kijk(double richting, double hoogte, double afstand);
	void tips();
	// helling_beeld.cpp
	void pak_vast(Lijf& l, int plaats, const Vector3& voeten, double koers);
	struct Tegen { double f = 0.0; std::array<double, 3> hand[2]{}; };      // hoe ver zijn handen er zijn, en waar
	std::map<const Lijf*, Tegen> tegen;
	struct Hout { bool gezocht = false, er = false; Vector3 hand[2]; };      // waar de handen van iemand op deze plaats komen, in de assen van de boot
	std::array<Hout, helling::DUWERS + 1> hout;
	bool zocht = false;
	void zoek_hout(int plaats, const Stand3& boot_stand);
	void duw_vast(double dt, Lijf& l, int plaats, const Vector3& voeten, double koers, const Stand3& boot_stand);      // duwers.cpp
	void maak_touw(const Stand3& kar_stand, double kar_d);
	void zet_mij(double dt, const Toen& mix);
	Lijf& lijf_van(size_t i);              // scout i, elk met zijn eigen tempo
	void zet_helpers(double dt);
	void zet_hun_helpers(double dt);
};

}  // namespace vletspel
