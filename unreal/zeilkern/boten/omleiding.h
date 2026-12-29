// Een lijn die om palen heen ligt: hij kan er niet doorheen en blijft erachter haken tot hij aan dezelfde kant weer vrijkomt. Geldt voor
// sleeplijnen, de landvasten van de Avontuur en de lijnen van je eigen boot. Gerekend in het platte vlak.
#pragma once
#include <vector>

#include "../bron/gd.h"

namespace boten {

using namespace zeil;

/// Alle losse palen van de kaart, een keer gevuld bij het laden.
struct Palen {
	struct Paal { double x, z, r, top = 1e9; };      // top: m op de kaart; een lijn die hoger loopt, gaat eroverheen
	std::vector<Paal> lijst;
	/// Een vorm om tegenaan te botsen, van a tot b en r dik; telt alleen mee als het een paal is.
	void erbij(const Vector2& a, const Vector2& b, double r);
	void erbij(double x, double z, double r, double top);
};

class Omleiding {
public:
	/// Hoe lang de lijn is, en welke kant hij aan elk eind op loopt.
	struct Pad {
		double lang = 0.0;                      // m, met de bochten om de palen en het hoogteverschil
		double vlak = 0.0;                      // m, zonder het hoogteverschil
		Vector3 bij_a, bij_b;                   // lengte 1: van a de lijn in, en van b de lijn in
	};

	/// Elke rekenstap: a en b zijn de einden van de lijn, op de kaart. Zonder palen is het gewoon de rechte lijn.
	Pad volg(const Palen* palen, const Vector3& a, const Vector3& b);
	/// Om hoeveel palen hij nu ligt.
	size_t haakt() const { return om.size(); }
	/// De lijn als n stukken (n + 1 punten) tussen deze einden, voor het beeld.
	std::vector<Vector3> punten(const Vector3& a, const Vector3& b, int n) const;
	std::vector<Vector3> andersom(const Vector3& b, const Vector3& a, int n) const;      // van b naar a
	int extra() const;                      // zoveel stukken meer heeft hij nodig om netjes rond de palen te gaan
	void vergeet() { *this = Omleiding(); }

private:
	struct Punt { double x = 0.0, z = 0.0; };
	/// Een paal waar hij omheen ligt. kant: aan welke zijde van de lijn de paal staat; hoek: rad die hij er samen omheen gaat, ook meer dan een slag.
	struct Bocht { Palen::Paal paal; double kant, hoek; };
	struct Stuk { Punt p, q; double koers = 0.0, lang = 0.0; };      // recht, van raakpunt tot raakpunt

	std::vector<Bocht> om;
	std::vector<Stuk> was;                  // een stap terug
	std::vector<Palen::Paal> dichtbij;      // zodat niet elke stap alle palen langsgaat
	Punt was_a, was_b, gezocht_a, gezocht_b;
	bool begonnen = false;

	static int stukken(const Bocht& h);
	static Stuk raak(const Bocht& van, const Bocht& naar);
	std::vector<Stuk> span(const Punt& a, const Punt& b) const;
	void zoek(const Palen& palen, const Punt& a, const Punt& b);
	bool laat_los(const std::vector<Stuk>& nu);
	bool haak(const std::vector<Stuk>& nu, const Vector3& a, const Vector3& b);
};

}  // namespace boten
