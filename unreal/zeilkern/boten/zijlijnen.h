// Twee boten langszij met een voorlijn en een achterlijn, en soms een spring ertussen. Elke lijn is een echt touw: hij trekt alleen, rekt een beetje en dempt.
// Eerst haalt de bemanning ze in tot de boten tegen elkaar liggen, daarna worden ze belegd en blijven ze zo lang als ze zijn. Dat de boten
// niet door elkaar gaan regelt boten/botsing.h. Gerekend in het platte vlak: x naar het oosten, y naar het zuiden.
#pragma once
#include "../bron/gd.h"

namespace boten {

using namespace zeil;

/// Waar een boot ligt; koers in rad op de kaart, 0 = boeg naar het oosten, + = naar stuurboord.
struct Ligt2 {
	Vector2 plek;
	double koers = 0.0;
	Vector2 op(const Vector2& p) const {      // een punt van de boot (naar voren, naar stuurboord) op de kaart
		const double c = std::cos(koers), s = std::sin(koers);
		return plek + Vector2(p.x * c - p.y * s, p.x * s + p.y * c);
	}
	Vector2 in(const Vector2& q) const {      // en terug
		const Vector2 d = q - plek;
		const double c = std::cos(koers), s = std::sin(koers);
		return Vector2(d.x * c + d.y * s, d.y * c - d.x * s);
	}
};

class Zijlijnen {
public:
	enum { VOOR, ACHTER, SPRING, AANTAL };
	enum { NIET, GANGBOORD, BOLDER };
	struct Lijn {
		Vector3 a, b;                    // waar hij aan de ene en aan de andere boot vastzit, in de assen van die boot
		int over = NIET;                 // b ligt op de rand van de verschansing: daaroverheen loopt hij naar binnen, naar dek
		Vector3 dek;                     // de bolder, of waar hij aan het gangboord vastzit; alleen voor het beeld
		double lang = 0.0, d = 0.0, f = 0.0;      // m touw, m tussen de einden, en N
		Vector2 trekt;                   // N op de kaart, zo hard trekt hij aan de eerste boot; aan de andere precies andersom
	};
	Lijn lijn[AANTAL];
	int aantal = AANTAL;                 // 2: zonder spring
	bool belegd = false;

	/// Vastmaken zoals ze nu liggen; a en b van elke lijn zijn dan al ingevuld.
	void leg(const Ligt2& a, const Ligt2& b);
	/// Een rekenstap. nee: een van de boten is ergens anders neergezet.
	bool stap(const Ligt2& a, const Ligt2& b, double dt);

private:
	double strak_t = 0.0, haal_t = 0.0;      // s dat ze allemaal strak staan, en s dat er al ingehaald wordt
	static double tussen(const Lijn& l, const Ligt2& a, const Ligt2& b, Vector2& vlak);
};

}  // namespace boten
