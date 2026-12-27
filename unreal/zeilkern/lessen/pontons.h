// De drie oefenpontons van de zeilschool in Harderhaven (scripts/world/harderhaven/pontons.gd). Ze liggen dwars op de wind en
// draaien mee als je de wind draait: de ene lange kant is altijd hogerwal (daar leg je tegen de wind in aan), de andere lagerwal.
// Hier staan de maten, de botsing en de les die erbij hoort; het oefenen zelf is spel/ponton_spel.cpp.
#pragma once
#include <functional>
#include <vector>

#include "leerlijn.h"

namespace lessen {

struct Ponton {
	const char* model;           // naam in Bron
	const char* naam;
	double x, z;                 // midden, op de kaart
	double lang, breed, dek;     // m; dek = hoogte boven het water
	double licht[3];             // het toplicht in de mast, in zijn eigen assen: langs, omhoog, van de wind af
	Vector2 plek() const { return Vector2(x, z); }
};

class Pontons {
public:
	static constexpr int AANTAL = 3;
	static const Ponton LIJST[AANTAL];
	struct Vorm { Vector2 a, b; double r; };

	/// Legt ze dwars op deze wind (kompas, rad). Geeft ja als ze daardoor anders liggen.
	bool zet_wind(double van);
	double wind = NAN;
	std::vector<Vorm> vormen;    // waar je tegenaan kunt varen
	/// De lange kant op.
	static Vector2 langs(double van);
	static double yaw(double van);
	/// Het dichtstbijzijnde ponton binnen bereik, of -1.
	static int welke(const Vector2& p, double bereik);
};

/// Oefening o (data/leerlijn/ponton.json) bij ponton nr als les, met de hulp en de tips van WSA n. pas: zie passend().
Variant als_les(const Variant& o, const Leerlijn& lijn, int n, int nr, const Vector2& pas);
/// Niet elke boei past bij elke wind. Dan liggen ze in spiegelbeeld of dichter bij het ponton: dit geeft de schaal (x, y)
/// waarmee ze genoeg ruimte hebben. vrij(p) = m water rond een plek op de kaart.
Vector2 passend(const Variant& o, const Oefenveld& veld, const std::function<double(const Vector2&)>& vrij);
/// Zoveel meter ligt de krapste boei vrij.
double ruimte(const Variant& o, const Oefenveld& veld, const std::function<double(const Vector2&)>& vrij, const Vector2& pas);

}  // namespace lessen
