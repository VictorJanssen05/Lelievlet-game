// Een boot legt langszij een ander schip aan. De Baldur maakt met drie lijnen elk schip vast en duwt, remt en draait het dan; elke andere motorboot en
// je zeilboot leggen met een voorlijn en een achterlijn op de Avontuur aan, met hoeveel tegelijk je wilt. De lijnen rekenen in boten/zijlijnen.cpp,
// de rompen drukken tegen elkaar in boten/botsing.cpp; allebei met het echte gewicht. Nummers van de boten zijn die van Slepen (slepen.h).
#pragma once
#include <map>

#include "../boten/zijlijnen.h"
#include "botser.h"
#include "slepen.h"

namespace vletspel {

struct VletSpel::Binnen::Langszij {
	explicit Langszij(Binnen& binnen) : b(binnen) {}

	struct Paar {
		int wie = -1, id = -1;                   // de boot die aanlegde, en het schip waar hij aan ligt
		boten::Zijlijnen lijnen;
	};
	/// Een schip dat een ander uitrekent, met een boot van mij eraan: wij duwen tegen een schim met hetzelfde gewicht, die steeds naar de echte toe schuift.
	struct Schim {
		boten::Ligt2 was, nu;
		Vector2 vaart, stoot;                    // m/s; en N s van de laatste botsing
		double draait = 0.0, stoot_draai = 0.0, koers_echt = 0.0;
		boten::Massa massa;
		Vector2 f, kracht;                       // N deze stap, en over een tiende seconde: dat sturen we aan wie het vaart
		double n = 0.0, moment = 0.0;            // Nm, net zo
	};

	/// Het schip waar deze boot nu langszij kan vastmaken, of -1.
	int zoek(int ik) const;
	std::string maak_vast(int ik, int id);
	const Paar* bij(int ik) const;               // waar deze boot aan ligt, of niets
	int naast(int id) const;                     // een boot die langszij dit schip ligt, of -1
	/// Hoort deze boot bij een paar, als wie aanlegde of als het schip?
	bool vast(int id) const { return bij(id) || naast(id) >= 0; }
	bool in_sleep(int id, int kop) const;        // hoort iets waar deze boot aan vastligt bij de sleep van deze voorste boot?
	std::string los(int id);                     // gooit een boot los: hemzelf, of anders een die langszij hem ligt; geeft terug wat er gebeurde
	void maak_vrij(int id);                      // alles los wat aan deze boot vastligt
	std::string wissel(int motor);               // de knop: los, of anders vast; leeg als er niets kan
	std::string wiel(int ik);                    // uit het keuzewiel
	void vergeet();                              // opnieuw beginnen: alles los
	void trek();                                 // voor elke rekenstap, na Slepen::trek
	void teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const;
	void vul(Meters& m) const;

	// samen zeilen (samen_langszij.cpp)
	void volg_server();
	struct Vraag { int schip = -1; double tot = 0.0; };
	std::map<int, Vraag> open;                   // per boot die aanlegt: wat wij de server net vroegen, en tot wanneer we op antwoord wachten
	void zeg_duw(std::vector<net::Staat::Duw>& uit) const;
	/// Bij het botsen: het schip ligt waar de schim ligt. nee: dit schip heeft er geen.
	bool zet_schim(int id, boten::Lichaam& l, Botser::Klaar& klaar);
	/// De boot van een ander die aan mijn schip ligt: die rekent de hele botsing al uit.
	bool sla_over(int id) const;

private:
	friend struct Slepen; friend struct Botser;
	Binnen& b;
	std::map<int, Paar> paren;                   // per boot die aanlegde
	std::map<int, Schim> schimmen;               // per schip
	bool ligt(int id, boten::Ligt2& uit, Vector3* vaart = nullptr) const;
	const boten::Romprand* romp(int id) const;
	double boordhoogte(int id, double x) const;
	bool past(int ik, int id, double& af) const;
	bool hangt_aan(int ik, int id) const;        // ligt ik langszij id, of langszij iets dat daar weer aan ligt?
	bool is_avontuur(int id) const;
	Paar maak(int ik, int id) const;
	std::vector<int> buren(int id) const;
	void trek_aan(int id, const Vector2& oog, const Vector2& f);
	boten::LichteBoot* licht(int id) const;      // niets als hij nog vast aan de steiger ligt
	void draai_aan(int id, double moment);
	void rem_draaien();
	bool ligt_vast(int id) const;
	void vaar_weg(const Paar& p);
	void volg_schim(int id);
	void stap_schim(Schim& s);
	void neem_duw(int id);
	boten::Massa massa_van(int id) const;
};

}  // namespace vletspel
