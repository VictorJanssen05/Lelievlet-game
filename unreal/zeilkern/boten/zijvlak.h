// Verlijeren van de motorschepen, op dezelfde manier als bij de vlet: per stuk van de lengte de druk van het water tegen romp en vinnen,
// en die van de wind tegen wat boven water zit. Waar het lateraalpunt en het windpunt liggen, volgt daaruit. De maten komen uit het
// 3D-model (gereedschap/zijvlak.py, motorboten.json); de scheg en de loefbijter rekenen als het zwaard van de vlet.
#pragma once
#include <vector>
#include "../bron/env_state.h"

namespace boten {

using namespace zeil;

class Zijvlak {
public:
	struct Kracht { double x = 0.0, y = 0.0, n = 0.0; };      // N vooruit, N naar stuurboord en Nm met de klok mee
	struct Ondiep { double schuin = 1.0, dwars = 1.0; };       // zoveel keer meer in ondiep water
	double cd_romp = 0.8;                  // recht opzij; de vlet heeft ook 0,8 (bodem met een kim)
	void lees(const Variant& zijvlak);
	bool er() const { return !lucht.empty(); }
	/// u, v en r: vaart vooruit, naar stuurboord en draaien naar stuurboord, door het water.
	Kracht water(double u, double v, double r, const Ondiep& ondiep) const;
	/// wx, wy: de wind op 4 m hoogte (m/s), vooruit en naar stuurboord. hut: 1 = stuurhut omlaag.
	Kracht wind(double wx, double wy, double u, double v, double r, double hut) const;
	/// De wind op deze plek, voor een schip dat zo ligt; voor en zij zijn zijn richtingen vooruit en naar stuurboord.
	static Vector2 waait(EnvState& env, const Vector3& plek, const Vector3& voor, const Vector3& zij);
	/// Hier grijpt het water aan als hij scheef vooruit vaart, en hier de wind van opzij: m voor het midden.
	double lateraalpunt(double u, double v) const;
	double windpunt(double hut) const;

private:
	struct Stuk { double x, lang, diep; };
	struct Vin { double opp, slank, voor, achter; };
	struct Boven { double x, op, neer, wind; };             // wind: zoveel van de wind op 4 m waait er op deze hoogte
	std::vector<Stuk> romp;
	std::vector<Vin> vinnen;
	std::vector<Boven> lucht;
	double romp_opp = 0.0, romp_lang = 0.0, romp_mid = 0.0, romp_stijf = 0.0, lucht_lang = 0.0, voor_op = 0.0, voor_neer = 0.0, voor_wind = 1.0;
};

}  // namespace boten
