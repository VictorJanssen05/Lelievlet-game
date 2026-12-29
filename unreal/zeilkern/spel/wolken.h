// Spraakwolken: wat iemand zegt, in een wolkje boven zijn hoofd. Nooit meer dan twee tegelijk, want Victor wil het scherm rustig (meldingen staan in melding.cpp).
#pragma once
#include <string>
#include <vector>

#include "../bron/gd.h"
#include "beeld.h"
#include "tekenlijst.h"

namespace vletspel {

/// Een wolk om te tekenen.
struct Wolk {
	const void* wie = nullptr;      // steeds hetzelfde voor dezelfde spreker
	Punt plek;                      // op de kaart, net boven zijn hoofd; mag elk beeld ergens anders zijn
	std::string tekst;              // "Jos: Wegwezen!": wat voor de eerste dubbele punt staat, is zijn naam
	double zicht = 1.0;             // 0..1, hij komt en gaat vloeiend
};

class Wolken {
public:
	/// Elk beeld opnieuw, zolang hij praat. bereik: m vanaf jou, van verder weg hoor je het niet.
	void zeg(const void* wie, const Punt& plek, const std::string& tekst, double bereik);
	/// Aan het eind van het beeld: kiest wie er een wolk krijgt. Wie er al een heeft, mag uitpraten; daarna gaat de dichtstbijzijnde voor.
	void verder(double dt, const zeil::Vector2& ik);
	const std::vector<Wolk>& nu() const { return toont; }

	static constexpr size_t HOOGSTENS = 2;
	static constexpr double HOOFD = 1.95;      // m boven de voeten van iemand die staat

private:
	struct Vraag { Wolk w; double bereik; };
	std::vector<Vraag> vragen;
	std::vector<Wolk> toont;
};

/// Een wolk op het scherm: x, y is de punt van zijn staartje.
struct WolkPlek { std::string tekst; double x = 0.0, y = 0.0, zicht = 1.0; };
/// Tekent ze zo dat ze elkaar niet bedekken en binnen het scherm blijven (1080 hoog).
std::vector<MeterDing> spraakwolken(const std::vector<WolkPlek>& wie, double breed);

}  // namespace vletspel
