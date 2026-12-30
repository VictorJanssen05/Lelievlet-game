// De Baldur maakt langszij een ander schip vast, met een voorlijn, een spring en een achterlijn. Dan varen ze als een geheel: hij duwt, remt en
// draait het andere schip. De lijnen rekenen in boten/zijlijnen.cpp, de rompen drukken tegen elkaar in boten/botsing.cpp; allebei met het echte
// gewicht. Nummers van de boten zijn die van Slepen (slepen.h).
#pragma once
#include <map>

#include "../boten/zijlijnen.h"
#include "botser.h"
#include "slepen.h"

namespace vletspel {

struct VletSpel::Binnen::Langszij {
	explicit Langszij(Binnen& binnen) : b(binnen) {}

	struct Paar {
		int motor = -1, id = -1;                 // de motorboot die vastmaakte, en het schip waar hij aan ligt
		boten::Zijlijnen lijnen;
		// het schip rekent een ander uit: wij duwen tegen een schim met hetzelfde gewicht, die steeds naar de echte toe schuift
		bool schim = false;
		boten::Ligt2 was, nu;
		Vector2 vaart, stoot;                    // m/s; en N s van de laatste botsing
		double draait = 0.0, stoot_draai = 0.0, koers_echt = 0.0;
		boten::Massa massa;
		Vector2 kracht;                          // N en Nm op het schip, over een tiende seconde: dat sturen we aan wie het vaart
		double moment = 0.0;
	};

	/// Het schip waar deze motorboot nu langszij kan vastmaken, of -1.
	int zoek(int motor) const;
	std::string maak_vast(int motor, int id);
	const Paar* bij(int motor) const;            // wat deze motorboot langszij heeft, of niets
	int van(int id) const;                       // de motorboot die langszij dit schip ligt, of -1
	/// Hoort deze boot bij een paar, als wie vastmaakte of als het schip?
	bool vast(int id) const { return maat(id) >= 0; }
	std::string los(int id);                     // een van de twee gooit los; geeft terug wat er gebeurde
	std::string wissel(int motor);               // los, of anders vast; leeg als er niets kan
	void vergeet();                              // opnieuw beginnen: alles los
	void trek();                                 // voor elke rekenstap, na Slepen::trek
	void teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const;
	void vul(Meters& m) const;

	// samen zeilen (samen_langszij.cpp)
	/// Wat er naast deze boot vastligt, wie van de twee ook vastmaakte; -1 als er niets ligt.
	int maat(int id) const { const Paar* p = id >= Slepen::MOTOR && id < Slepen::VRIJ ? bij(id - Slepen::MOTOR) : nullptr; return p ? p->id : van(id) >= 0 ? Slepen::MOTOR + van(id) : -1; }
	int in_boot() const { return van(Slepen::EIGEN); }      // de motorboot langszij mijn zeilboot
	void volg_server();
	struct Vraag { int motor = -1; double tot = 0.0; };
	std::map<int, Vraag> open;                   // per schip: wat wij de server net vroegen, en tot wanneer we op antwoord wachten
	void zeg_duw(std::vector<net::Staat::Duw>& uit) const;
	/// Bij het botsen: het schip ligt waar de schim ligt. nee: dit schip heeft er geen.
	bool zet_schim(int id, boten::Lichaam& l, Botser::Klaar& klaar);
	/// De motorboot van een ander die aan mijn schip ligt: die rekent de hele botsing al uit.
	bool sla_over(int motor) const;

private:
	friend struct Slepen; friend struct Botser;
	Binnen& b;
	std::map<int, Paar> paren;                   // per motorboot
	bool ligt(int id, boten::Ligt2& uit, Vector3* vaart = nullptr) const;
	const boten::Romprand* romp(int id) const;
	double boordhoogte(int id, double x) const;
	bool past(int motor, int id, double& af) const;
	Paar maak(int motor, int id) const;
	void trek_aan(int id, const Vector2& oog, const Vector2& f);
	boten::LichteBoot* licht(int id) const;      // niets als hij nog vast aan de steiger ligt
	void draai_aan(int id, double moment);
	void rem_draaien();
	bool ligt_vast(int id) const;
	void vaar_weg(Paar& p);
	void volg_schim(Paar& p);
	void neem_duw(const Paar& p);
	boten::Massa massa_van(int id) const;
};

}  // namespace vletspel
