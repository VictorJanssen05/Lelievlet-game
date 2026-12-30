// Wat er in het spel tegen elkaar kan botsen: je eigen zeilboot, de motorboten, de computerboten, de boten van anderen en alles wat afgemeerd
// ligt. Na elke rekenstap gaan ze samen door boten::bots, met hun echte gewicht. Hoe dat rekent staat in boten/botsing.h.
#pragma once
#include <functional>
#include <map>

#include "../boten/botsing.h"
#include "../boten/schipper.h"
#include "../net/afspraken.h"
#include "race_spel.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Botser {
	explicit Botser(Binnen& binnen) : b(binnen) {}

	void onthoud();                        // voor de rekenstap: hier lag je zeilboot
	void reken();                          // erna

	/// Voor wie een boot aanmeldt (hinder in vrij.h, loods.h en zo verder).
	using Klaar = std::function<void(const boten::Lichaam&)>;      // wat hij ervan merkte
	void erbij(boten::Lichaam l, Klaar klaar = nullptr) { alle.push_back({std::move(l), std::move(klaar), -1}); }
	/// Een zeilboot die ergens afgemeerd ligt. klaar krijgt hoe ver hij opschoof; zonder klaar ligt hij muurvast.
	void afgemeerd(const Vector2& p, double yaw, bool schouw, Klaar klaar);
	/// Een lege zeilboot die een ander ergens heen sleept.
	void gesleept(const Vector2& p, double yaw, bool schouw, const Vector2& vaart);
	void computerboot(boten::Schipper& s, const BootStand& vorig, BootStand& nieuw);
	/// Een lichte boot; ligt hij aan de sleep of drijft hij, dan stuit hij ook op steigers en de oever. daarna krijgt waar hij nu ligt.
	void lichte_boot(boten::LichteBoot& boot, const BootStand& vorig, BootStand& nieuw, bool schouw, std::function<void(const BootStand&)> daarna = nullptr);
	/// Een zeilboot van de club die stilligt zonder dat hij ergens aan vastzit. Nee als er wal naast ligt en je alleen vaart: dan schuift hij in zijn landvasten.
	bool losse(int nr, const Vector2& p, double yaw, bool schouw);
	void kant_bij(boten::Lichaam& l) const;      // steigers, sluisdeuren en de oever waar hij op stuit
	void van_ander(int id) { alle.back().van_ander = id, alle.back().l.ander = true; }      // de laatste
	void telt(double& geduwd) { alle.back().geduwd = &geduwd; }      // van de laatste: s sinds iemand ertegenaan duwde
	const boten::Romprand& zeilromp(bool schouw);

	// afduwen (vlet_afduwen.cpp)
	double duw = 0.0, duw_stuur = 0.0;     // 0..1 zo hard duwt de bemanning dit beeld, en -1..1 welke kant de boeg op moet
	double knop(double hoeveel, double stuur, double dt);      // de knop die ook van een schoot is; geeft terug hoe hard er geduwd wordt
	bool duwt = false;                     // ze staan nu te duwen
	bool ligt_ergens() const { return stil_t > 3.0; }      // je motorboot ligt al even stil tegen iets aan

	// duwen bij samen zeilen (samen_duwen.cpp)
	void neem_duw();
	void zeg_duw(std::vector<net::Staat::Duw>& uit) const;

private:
	struct Duw { Vector2 f; double n = 0.0; };      // N op de kaart en Nm naar stuurboord, over een kwart seconde
	std::map<int, Duw> duwen;              // per boot van een ander (nummers van Slepen) wat mijn boten ertegen duwen
	void meet_duw(int id, const boten::Lichaam& q);
	struct Wie { boten::Lichaam l; Klaar klaar; int motor;
		bool zwerft = false;               // ligt stil zonder schipper, maar nergens aan vast
		int slot = -1;                     // samen zeilen: het Vaartuig dat niemand uitrekent; wie er het eerst tegenaan vaart doet dat
		double* geduwd = nullptr;
		int van_ander = -1; };             // nummer in Slepen, als een ander hem uitrekent en hij niet langszij mij ligt
	Binnen& b;
	std::vector<Wie> alle;
	boten::Romprand romp[2];
	Vector2 was;
	double was_koers = 0.0, los_t = 9.0;    // los_t: s sinds je zeilboot een andere boot raakte
	bool klaar_wacht = false;
	Variant klaar_met;                     // de boot die hij net hard raakte: die klap is nu af
	std::vector<Variant> eigen_muren;

	struct Kant { Vector2 punt, n; double ruimte = 0.0; int ander = -1; };      // waar je je tegen afduwt
	double stil_t = 0.0, wacht = 0.0;
	bool vastgehouden = false, afduwen = false;
	bool zoek_kant(size_t ik, double stuur, double reik, Kant& uit) const;
	void zet_af();
	void zeilboot();
	void motoren();
	bool aan_kant(const boten::Lichaam& l, double achter, double voor, double reik, const std::vector<Vorm>& rond) const;
	bool duwt_zelf(size_t i) const;
	bool gaat_mee(const Wie& w, const boten::Lichaam& q, bool door_mij);
	void muren_bij(boten::Lichaam& l, const std::vector<Vorm>& rond) const;
	void deuren_bij(boten::Lichaam& l) const;
	void oever_bij(boten::Lichaam& l) const;
	void voel(const boten::Raak& r, bool ik_eerst);
	Variant raakt(const Wie& w) const;
};

}  // namespace vletspel
