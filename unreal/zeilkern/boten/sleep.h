// De sleep achter een motorboot: welke boten eraan hangen en hoe hard elke lijn trekt (scripts/physics/sleep.gd). Puur natuurkunde.
#pragma once
#include <vector>

#include "../bron/gd.h"
#include "omleiding.h"

namespace boten {

using namespace zeil;

/// Een boot in de sleep: waar hij is, en waar de lijn aan zijn boeg en aan zijn spiegel vastzit.
struct Sleepling {
	Basis stand;
	Vector3 plek, boeg{2.72, 0.66, 0.0}, hek{-2.68, 0.55, 0.0};
};

class Sleep {
public:
	struct Link { int id; double lang, d, f; Omleiding om{}; };      // lengte en vorige afstand (m), kracht (N), en de palen waar hij omheen ligt
	struct Kracht { Vector3 boeg, hek; };                            // op een boot in de sleep, N, in de assen van de kaart

	// per sleper anders; dit zijn die van de Thor
	Vector3 beting{-2.10, 1.14, 0.0};
	double hek_x = -3.77;                   // m, zijn achterkant
	double ea = 2.7e5;                      // N, rekstijfheid
	double slip = 0.0;                      // N: harder trekt de voorste lijn niet, dan slippen de slagen om de beting (0 = nooit)
	int hoogstens = 8;
	double demp = 1500.0;                   // N per m/s, nooit meer dan de veerkracht zelf
	double ver = 1.3;                       // maal de lengte: dan is een boot teruggezet; breken doet de lijn niet
	const Palen* palen = nullptr;           // waar de lijnen achter kunnen blijven haken

	std::vector<Link> links;                // op volgorde achter de sleper

	/// Zijn deel van motorboten.json: {beting, hek_x, ea, slip, hoogstens}.
	void lees(const Variant& d);
	/// Ligt de boeg dicht genoeg bij het haakpunt, en varen ze ongeveer even hard?
	static bool kan(const Vector3& haakpunt, const Vector3& boeg, const Vector3& verschil, double hoogstens = 1.5);
	void haak(int id, double afstand);
	/// Maakt deze boot los, en alles wat erachter hing.
	void los(int id);
	int plek(int id) const;
	/// Een rekenstap. boten: even lang als links, zelfde volgorde. Geeft de kracht op de beting; op de boten staat in uit.
	/// Schiet een boot ver weg (teruggezet), dan is hij uit links verdwenen.
	Vector3 stap(const Basis& stand, const Vector3& waar, const std::vector<Sleepling>& boten, std::vector<Kracht>& uit, double dt);

private:
	double rust(size_t nr) const;
	bool kan_slippen(double lang) const;
};

}  // namespace boten
