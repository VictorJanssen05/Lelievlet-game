// Een parkoers varen in het echte spel: wind en boot klaarleggen, boeien neerleggen, de tijd en de sterren bijhouden.
#pragma once
#include <functional>
#include <map>
#include <memory>

#include "../bron/boat_physics.h"
#include "../wedstrijd/baanloop.h"
#include "../wedstrijd/stuurautomaat.h"
#include "plas.h"
#include "race_spel.h"
#include "vlet_spel.h"

namespace vletspel {

class BaanSpel {
public:
	BaanSpel(zeil::BoatPhysics& boot, zeil::EnvState& weer, const zeil::Plas& water, zeil::Variant& invoer) : phys(boot), env(weer), plas(water), inp(invoer) {}
	std::function<void(double)> zet_wind;      // m/s
	std::function<void()> verplaatst;          // de boot ligt ineens ergens anders
	std::function<void()> gestopt;             // weer gewoon varen
	std::function<bool(const zeil::Vector2&)> bezet;      // ligt daar een steiger of paal? Voor de wedstrijdbanen

	/// Leest alle parkoersen; geeft de naam terug van een bestand dat niet klopt, of niets.
	std::string laad(const std::function<std::string(const char*)>& lees);
	std::vector<wedstrijd::Baan> banen;
	const char* plaatje(int nr) const;

	bool bezig() const { return loop != nullptr; }
	/// Zet boot, wind en boeien klaar. Meteen daarna kan er gevaren worden.
	void klaarzetten(int nr, bool voordoen = false);
	void opnieuw() { klaarzetten(nr); }
	void stop();
	bool afgelopen() const { return klaar_t == 0.0; }      // de uitslag mag in beeld
	const wedstrijd::Baan& baan() const { return banen[static_cast<size_t>(nr)]; }
	const wedstrijd::BaanLoop& verloop() const { return *loop; }
	int nummer() const { return nr; }
	/// Liggen start en finish op dezelfde plek, dan is alleen de lijn te zien die nu telt.
	bool lijn_zichtbaar(size_t i) const;
	const RaceSpel* wedstrijd() const { return race.get(); }      // niets bij een gewoon parkoers
	int tegenstanders = 2;                     // bij de volgende wedstrijd
	int mijn_boot = boten::DRAAK;              // boten::VLOOT; de tegenstanders krijgen een andere
	double klok() const;                       // s met straf; in een wedstrijd vanaf de toeter
	int sterren() const;                       // in een wedstrijd naar je plaats

	bool voordoen = false;                     // de computer vaart
	/// Voor elke rekenstap, na de toetsen.
	void voor(double dt);
	/// Na elke rekenstap.
	void stap(double dt, bool klap);
	void verder(double dt);
	/// Waar de speler nu heen moet; nee als hij klaar is.
	bool doel(zeil::Vector2& waar) const;
	zeil::Vector2 plek() const { return zeil::Vector2(phys.pos.x, phys.pos.z); }
	double koers() const { return phys.get_compass_heading(); }      // rad

	std::string zin, soort;                    // wat er net gebeurde: goed, let_op of hard
	double zin_t = 0.0;
	std::vector<Voorwerp> spullen;
	int spullen_versie = 0;

	struct Score { int sterren = 0; double tijd = 0.0; };
	Score score(const std::string& id) const;
	/// Bewaart de rit van nu als hij beter is. Geeft ja bij een nieuwe snelste tijd.
	bool bewaar();
	std::string voortgang() const;             // T1-01=3/202.6 T1-02=...
	void lees_voortgang(const std::string& regel);

private:
	zeil::BoatPhysics& phys;
	zeil::EnvState& env;
	const zeil::Plas& plas;
	zeil::Variant& inp;
	std::unique_ptr<wedstrijd::BaanLoop> loop;
	std::unique_ptr<RaceSpel> race;
	wedstrijd::Stuurautomaat automaat;
	std::map<std::string, Score> scores;
	int nr = 0;
	double t = 0.0, klaar_t = -1.0, wind_was = 0.0;
	void leg_spullen();
};

}  // namespace vletspel
