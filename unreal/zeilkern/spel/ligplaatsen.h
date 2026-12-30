// De steiger van Maasgroep 18, zoals in Godot (scripts/world/maasgroep_site.gd): de zes vletten, je eigen vlet en de drie lelieschouwen liggen er
// afgemeerd, behalve de boot waar je in vaart. In Harderhaven zijn het de negen Bootjes en de schouwen aan de steiger van de zeilschool. Je begint op de steiger naast je boot, en van de steiger stap je zo in een andere.
#pragma once
#include <array>

#include "../boten/vloot.h"
#include "deining.h"
#include "loods.h"
#include "race_spel.h"

namespace vletspel {

struct VletSpel::Binnen::Ligplaatsen {
	explicit Ligplaatsen(Binnen& binnen) : b(binnen) {}

	static constexpr int EIGEN = 9, AANTAL = 12;      // op de plas 0 tot en met 8: de boten van de club, met hun nummer in de vloot; daarna je eigen vlet. In Harderhaven de hele vloot
	struct Ligt {
		Vector2 p;
		double yaw = 0.0, diep = 0.0;      // diep: m, zijn hoogte boven het water
		std::vector<Landvast> lijnen;
		int vast = 1;                      // zoals Binnen::vast; 0: jij liet hem los achter
		Vector2 vaart = Vector2();         // m/s
	};

	Binnen& b;
	bool mag = false;                      // Unreal zet hem aan; in de tests is de steiger anders leeg
	void vul(bool aan) { mag = aan; if (!aan) ziet = was = {}; }      // uit: ze zijn meteen weg
	bool kan() const;                      // mag, en deze kaart is ingelezen
	bool plas() const { return b.vloot == &boten::DE_PLAS; }
	int aantal() const { return plas() ? EIGEN + 1 : b.vloot->aantal; }
	bool is_eigen(int nr) const { return plas() && nr == EIGEN; }
	const helling::Terrein& grond() const;      // de steiger loopt langs a = 12, in allebei de havens
	/// Voor begin(): je boot in zijn box en alles weer op zijn plek. Zet start, en geeft waar de lijnen heen gaan.
	Ligt leg_klaar();
	void naar_steiger();                   // na begin(): jij staat ernaast
	void verder(double dt);                // elk beeld, voor de toetsen
	void deinen(const Vector3& oog, const Deining::Hoogte& water, const Deining::Hoogte& hek, double dt);
	bool te_zien(int nr) const { return ziet[static_cast<size_t>(nr)]; }
	const AndereBoot& boot(int nr) const { return beeld[static_cast<size_t>(nr)]; }
	int bij_boot() const;                  // de boot waar je nu in kunt stappen, of -1
	void stap_in(int nr);
	bool stapt_over() const { return wil >= 0; }
	Vector2 vaart_van(int nr) const { return vaart[static_cast<size_t>(nr)]; }
	/// Aan de ene kant van de steiger liggen de vletten, aan de andere de Avontuur: wie je aankijkt gaat voor. ver: m tot de hartlijn van de zeilboot op p.
	bool liever_motor(int motor, double ver, const Vector2& p) const;
	std::string naam(int nr) const;
	void hinder(Botser& bij);
	// aan de sleep of drijvend (sleep_zwerf.cpp)
	const Tuig& tuig_van(int nr) const;
	BootStand stand_nu(int nr) const;
	void drijf(int nr, const BootStand& s);
	void toon(int nr, const BootStand& s, double t = 1.0);
	void lig_stil(int nr);
	/// Samen zeilen: de server zegt dat je nu een andere boot hebt (samen_boten.cpp).
	bool wacht_op(int nr) const { return wil == nr; }
	void krijg(int nr);
	void volg_server();                    // samen_sleep.cpp
	void schuif(int nr, const BootStand& s);
	bool schouw(int nr) const { return is_schouw(nr); }
	void in_de_weg(const Vector2& bij, Variant& uit) const;      // voor wie zijn weg zoekt (sleep_hulp.cpp)
	void romp(std::vector<Loper::Romp>& uit) const;
	double vrij_zicht(double afstand) const;      // voor schuin_achter
	bool in_box() const;                   // je boot ligt vast in zijn eigen box
	/// Kun je nu in je eigen box beginnen? Bij samen zeilen kan er iemand liggen.
	bool plek_voor_mij() const { return !b.samen_mee() || ((!plas() || b.boot_nr < EIGEN) && vrij_voor(b.boot_nr)); }
	bool vrij_voor(int nr) const;          // samen zeilen: niemand anders ligt in deze box

private:
	std::array<AndereBoot, AANTAL> beeld;
	std::array<Ligt, AANTAL> ligt;
	std::array<bool, AANTAL> ziet{}, was{}, opzij{}, elders{};      // was: hoort er te liggen; opzij: wacht tot jij weg bent van zijn plek; elders: jij maakte hem ergens anders vast
	std::array<bool, AANTAL> los{};        // drijft of wordt gesleept
	std::array<Vector2, AANTAL> vaart{};   // m/s
	Deining deining;
	bool gelegd = false, oud = true;       // oud: deining kent de plekken nog niet
	int wil = -1, wil_oud = -1;            // samen zeilen: naar deze boot stap je over zodra de server het goed vindt; en uit deze
	double wil_t = 0.0;
	Ligt wil_ligt;                         // en daar ligt hij
	bool is_schouw(int nr) const { return !is_eigen(nr) && (*b.vloot)[nr].schouw; }
	const Tuig& tuig(int nr) const { return b.tuigen[is_schouw(nr) ? 1 : 0]; }
	Vector2 half(int nr, double yaw) const;
	Vector2 half(int nr) const { return half(nr, ligt[static_cast<size_t>(nr)].yaw); }
	double tot(int nr) const { return tot(nr, ligt[static_cast<size_t>(nr)]); }
	double tot(int nr, const Ligt& l) const;
	/// Waar deze boot nu ligt, als er niemand in zit: aan de steiger, of waar een ander hem achterliet.
	bool leeg(int nr, Ligt& uit) const;
	int mijn() const;                      // waar je nu in vaart, of -1: de reservevlet
	int tweede() const;                    // idem voor de boot die je liet staan (loods.h)
	bool hoort_er(int nr) const;
	bool onder_mij(int nr) const;
	Ligt box(int nr) const;
	void teken(int nr);
	void lijnen(int nr);
	void neem(int nr);
	void laat(int nr, const Ligt& waar);   // je stapte eruit: daar ligt hij nu, of vaart hij nog door
	void zet_neer(const Ligt& daar);
	Ligt van_server(int nr, const BootStand& s, bool vast_) const;
	void leg_neer(int nr, const Ligt& waar);
};

}  // namespace vletspel
