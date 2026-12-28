// Een zeilles in het echte spel: zoekt open water, legt boeien en steiger neer en laat de hulp of de robot meesturen.
#pragma once
#include <functional>
#include <memory>

#include "../lessen/leerlijn.h"
#include "../lessen/les_coach.h"
#include "../lessen/les_loop.h"
#include "../lessen/les_robot.h"
#include "plas.h"
#include "vlet_spel.h"

namespace vletspel {

class LesSpel {
public:
	LesSpel(zeil::BoatPhysics& boot, zeil::EnvState& weer, const zeil::Plas& water, zeil::Variant& invoer) : phys(boot), env(weer), plas(water), inp(invoer) {}
	std::function<void(double)> zet_wind;      // m/s
	std::function<void()> verplaatst;          // de boot ligt ineens ergens anders
	std::function<void()> gestopt;             // weer gewoon varen
	zeil::Vector2 thuis;                       // rond deze plek zoekt hij open water
	lessen::Leerlijn lijn;

	bool bezig() const { return loop != nullptr; }
	/// Zet boot, wind en spullen klaar, maar vaart nog niet.
	void klaarzetten(const zeil::Variant& les);
	void begin(bool robot);
	/// De opdracht van nu opnieuw.
	void opnieuw();
	void stop();
	const zeil::Variant& les() const { return de_les; }
	const lessen::LesLoop& verloop() const { return *loop; }
	bool voordoen = false, telt_mee = false;      // telt_mee: de robot vaart, maar de uitslag is voor de speler (voor tests)
	bool afgelopen() const { return klaar_t == 0.0; }      // de uitslag mag in beeld

	void voor() { loop->hulp.voor(inp); }
	/// Na de toetsen, voor de rekenstappen. kr = wat de speler stuurt.
	void na(double kr, double dt);
	/// Na elke rekenstap; klap = m/s van een nieuwe botsing, of 0. Geeft nee als de boot verplaatst is.
	bool stap(double dt, double klap);
	void verder(double dt);

	std::string zin, geroepen;                 // van de instructeur, en even groot in beeld
	double geroepen_t = 0.0;
	int gelukt = 0, gehaald = 0;               // opdrachten en hele lessen, voor de bemanning (meeleven.h)
	std::vector<Voorwerp> spullen;
	int spullen_versie = 0;

private:
	zeil::BoatPhysics& phys;
	zeil::EnvState& env;
	const zeil::Plas& plas;
	zeil::Variant& inp;
	zeil::Variant de_les;
	std::unique_ptr<lessen::LesLoop> loop;
	lessen::Oefenveld veld;
	lessen::LesCoach coach;
	lessen::LesRobot robot;
	double klaar_t = -1.0, waarom_t = 0.0;
	std::string waarom;                        // na een mislukte poging: wat je nu anders doet
	void leg_klaar();
	void roep(const std::string& tekst);
	void leg_spullen();
};

}  // namespace vletspel
