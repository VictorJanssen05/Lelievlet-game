// Wat de boot nu doet, gezien vanuit het oefenveld van een WSA-les. Opdrachten, hulp, coach en robot lezen allemaal dit.
#pragma once
#include "../bron/boat_physics.h"

namespace lessen {

using namespace zeil;

/// Het stuk open water waar een les op gevaren wordt. Plekken in een les staan in meters ten opzichte van de wind: x = naar
/// rechts en y = de wind in, als je met je gezicht in de wind staat. Zo past dezelfde les bij elke windrichting en elke kaart.
struct Oefenveld {
	Vector2 midden;              // wereld-XZ
	double wind_van = 0.0;       // kompas (rad)
	double straal = 0.0;         // m open water rond het midden
	Vector2 op, rechts;          // wereldrichting de wind in, en naar rechts

	Oefenveld() : Oefenveld(Vector2(), 0.0, 0.0) {}
	Oefenveld(const Vector2& m, double wind, double r);
	/// Zoekt vanaf thuis het dichtstbijzijnde water waar een cirkel van r meter vrij is, of anders het ruimste stuk.
	static Oefenveld zoek(const LakeData& plas, const Vector2& thuis, double wind, double r);
	Vector2 naar_wereld(const Vector2& p) const { return midden + rechts * p.x + op * p.y; }
	Vector2 van_wereld(const Vector2& w) const;
	/// Koers ten opzichte van de wind (graden, met de klok mee) naar kompas (rad).
	double kompas(double rel_graden) const { return fposmod(wind_van + deg_to_rad(rel_graden), GD_TAU); }
};

struct LesStand {
	Vector2 p;                   // plek in het veld
	Vector2 boeg{0.0, -1.0};     // waar de punt heen wijst, in het veld
	double rel = 0.0;            // koers ten opzichte van de wind, graden, met de klok mee (-180..180)
	double hoek = 0.0;           // |rel|: 0 = in de wind, 90 = halve wind, 180 = voor de wind
	double u = 0.0, v = 0.0;     // m/s vooruit (negatief = achteruit), en de totale vaart
	double helling = 0.0;        // graden, altijd positief
	double schoot = 0.5, fok = 0.5;
	bool bak = false;
	double giek = 0.0;           // graden uit het midden, teken = kant
	double groot_op = 1.0, fok_op = 1.0;      // 1 = gehesen, 0 = gestreken
	bool anker = false, lijn_strak = false;      // ligt voor anker, en de ankerlijn staat (bijna) strak
	double t = 0.0;              // s sinds het begin van de les

	void lees(BoatPhysics& phys, const EnvState& env, const Oefenveld& veld, const Variant& inp);
	/// Koers (graden ten opzichte van de wind) van hier naar een punt in het veld.
	double peiling(const Vector2& naar) const;
	/// Hoe ver de schoot hoort te staan bij deze windhoek (0 = strak, 1 = helemaal los).
	static double goede_schoot(double windhoek);
};

inline Vector2 plek(const Variant& v) { return Vector2(getal(v[0]), getal(v[1])); }

}  // namespace lessen
