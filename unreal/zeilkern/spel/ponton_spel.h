// Oefenen bij de pontons van de zeilschool (scripts/academy/wsa/ponton_oefening.gd). Vaar je bij een ponton, dan kies je een
// oefening (ponton_scherm.h). De opdrachten, de hulp, de tips en de sterren zijn die van de zeillessen. Anders dan in een les
// blijft de boot gewoon varen waar hij vaart: er wordt niets neergezet of stilgezet.
#pragma once
#include <functional>
#include <memory>

#include "../lessen/les_coach.h"
#include "../lessen/les_loop.h"
#include "../lessen/les_robot.h"
#include "../lessen/pontons.h"
#include "beeld.h"

namespace vletspel {

/// Wie er bij samen zeilen aan dezelfde kant van het ponton oefenen, op volgorde.
struct OefenPlek {
	std::string naam;
	bool jij = false;
};

class PontonSpel {
public:
	PontonSpel(zeil::BoatPhysics& boot, zeil::EnvState& weer, zeil::Variant& invoer, lessen::Leerlijn& leerlijn) : lijn(leerlijn), phys(boot), env(weer), inp(invoer) {}
	std::function<double(const zeil::Vector2&)> vrij;      // m water rond een plek op de kaart
	// bij samen zeilen (samen_ponton.cpp); alleen gebeurt er niets
	std::function<void()> meld;                // hij begint, begint een nieuwe ronde of stopt: dan schuift de rij op
	std::function<std::vector<OefenPlek>()> rij;
	std::function<std::string(int, int)> wie;  // de namen van de anderen bij dit ponton en deze oefening
	std::function<void()> anker_om;            // het anker uit, of weer op
	zeil::Variant oefeningen;                  // uit data/leerlijn/ponton.json; leeg: hier liggen geen pontons
	lessen::Leerlijn& lijn;

	bool bezig() const { return loop != nullptr; }
	int bij = -1;                              // het ponton waar je nu in de buurt vaart
	int ponton = -1;                           // waar je oefent
	const zeil::Variant& oefening() const { return de_oefening; }
	int oefening_nr() const;                   // welke van oefeningen, of -1
	const lessen::LesLoop& verloop() const { return *loop; }
	/// robot: de computer vaart hem voor, alleen voor de tests en de foto's.
	void kies(int nr, const std::string& id, bool robot = false);
	/// De boot vaart gewoon verder.
	void stop(const std::string& tekst = "");
	/// Een nieuwe ronde, vanaf waar de boot nu is.
	void opnieuw();
	/// Welke WSA voor de hulp en de tips; zonder keuze die waar je mee bezig bent.
	int niveau() const { return gekozen > 0 ? gekozen : lijn.bezig_met(); }
	void zet_niveau(int n);
	int sterren(const std::string& id) const { return lijn.sterren("ponton-" + id); }
	/// Mag het anker nu uit? Alleen bij het ankeren.
	bool wil_anker() const { return bezig() && !loop->af && loop->opdracht().soort == "anker"; }

	void voor() { loop->hulp.voor(inp); }
	/// Na de toetsen, voor de rekenstappen. kr = wat de speler stuurt; vast: hij ligt aan een lijn.
	void na(double kr, double dt, bool vast);
	/// Na elke rekenstap; klap = m/s van een nieuwe botsing, of 0.
	void stap(double dt, double klap);
	/// Elk beeld, ook als je niet oefent. aan_boord: je vaart je eigen zeilboot.
	void verder(double dt, bool aan_boord);

	std::string kop, uitslag, zin;             // bovenin; uitslag alleen vlak na de laatste opdracht
	std::string geroepen;                      // even groot in beeld
	double geroepen_t = 0.0;
	std::string bericht;                       // voor gewoon in beeld, als hij gestopt is
	void roep(const std::string& tekst);
	std::vector<Voorwerp> spullen;
	int spullen_versie = 0;

private:
	zeil::BoatPhysics& phys;
	zeil::EnvState& env;
	zeil::Variant& inp;
	zeil::Variant de_oefening, de_les;
	std::unique_ptr<lessen::LesLoop> loop;
	lessen::Oefenveld veld;
	lessen::LesCoach coach;
	lessen::LesRobot robot;
	bool voordoen = false;
	zeil::Vector2 pas;                         // zie lessen::passend
	int gekozen = 0;
	bool was_beurt = true;
	/// De kop met de volgorde, en de naam van wie er voor jou is.
	std::string beurt();
	double uitslag_t = -1.0, waarom_t = 0.0, van_boord = 0.0;
	std::string waarom;                        // na een mislukte poging: wat je nu anders doet
	double laat_robot(double dt);
	void leg_veld();
	void ronde();
	void mislukt();
	void klaar();
	std::string wat_nu(double dt);
	void leg_spullen();
};

}  // namespace vletspel
