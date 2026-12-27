// Kijkt hoe goed je aanlegt of een drenkeling oppikt (scripts/gameplay/dock_checker.gd).
#pragma once
#include <functional>

#include "baan.h"

namespace wedstrijd {

/// Wat er net gebeurde: soort (zie BaanLoop) en een zin voor de speler.
using Melding = std::function<void(const std::string& soort, const std::string& zin)>;

class AanlegKeuring {
public:
	static constexpr double GROEN = 0.4, GEEL = 0.8;      // m/s
	static constexpr double HALF_LANG = 2.2, HALF_BREED = 0.8;
	explicit AanlegKeuring(const Poort& p) : vak(p) {}

	void volg(const Vector2& plek, const Vector2& boeg, double t, const Melding& meld);
	/// Klap tegen de steiger van dit vak.
	void klap(double hard, const Melding& meld);
	bool is_van_mij(const std::string& waartegen, const Vector2& punt) const;
	bool klaar() const { return fase == KLAAR; }
	int sterren() const;
	std::string tip() const;

	enum Fase { ONDERWEG, IN_VAK, KLAAR } fase = ONDERWEG;
	Poort vak;
	double vaart = 0.0, stil_t = 0.0, scheef = 0.0, klaar_t = 0.0;
	bool binnen = false;

private:
	Vector2 vorige;
	double vorige_t = 0.0, aankomst = -1.0, raak = -1.0, hardste = 0.0, stil_vaart = 0.0;
	int harde = 0;
	bool begonnen = false, gezegd = false;
	void aanleg(const Vector2& plek, const Vector2& boeg, double dt, double t, const Melding& meld);
	void drenkeling(const Vector2& plek, const Vector2& boeg, double t, const Melding& meld);
	void af(double t, double v);
};

}  // namespace wedstrijd
