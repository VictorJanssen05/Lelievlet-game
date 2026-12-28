// Waar de rand van een zeil vastzit, opgemeten aan de modellen in Bron: de onderkant van de gaffel en de voorstag.
// Alleen voor het beeld; de zeilberekening houdt haar eigen randen.
#pragma once
#include <cmath>
#include <cstddef>
#include "stand3.h"

namespace vletspel::doekrand {

constexpr double STRAK = 0.003;      // m: zo ver zit de rand van het grootzeil tegen de ronding van de gaffel aan
constexpr double ACHTER_STAG = 0.020;  // m, haaks gemeten: hier zit het voorlijk van de fok, met een leuver ertussen

struct Stag {
	double bij_nul, helling;      // m: x van de stag op hoogte 0, en hoeveel hij per meter omhoog naar achteren loopt
	int leuvers;                  // evenveel als er ogen in het voorlijk zitten (LEUVER in gereedschap/zeildoek.py)
};
constexpr Stag STAG[2] = {{3.082, 0.402, 8}, {4.464, 0.5224, 9}};      // vlet, schouw

/// De onderkant van de gaffel, in zijn eigen assen (y langs de gaffel, x erbovenuit), op y = 0,1 en dan elke STAP.
constexpr double STAP[2] = {0.44, 0.0967};
constexpr double GAFFEL[2][14] = {
	{-0.0567, -0.0496, -0.0420, -0.0338, -0.0256, -0.0174, -0.0087, -0.0007, 0.0073, 0.0153, 0.0233, 0.0313, 0.0393, 0.0473},
	{-0.0431, -0.0479, -0.0409, -0.0219, 0.0069, 0.0363, 0.0657, 0.0951, 0.1245, 0.1350, 0.1303, 0.1103, 0.0726, 0.0135}};

inline double onder_gaffel(bool schouw, double y) {
	const double* g = GAFFEL[schouw ? 1 : 0];
	const double f = std::fmin(std::fmax((y - 0.1) / STAP[schouw ? 1 : 0], 0.0), 12.9999);
	const size_t i = static_cast<size_t>(f);
	return g[i] + (g[i + 1] - g[i]) * (f - static_cast<double>(i)) + STRAK;
}

inline double op_de_stag(bool schouw, double y) { return STAG[schouw ? 1 : 0].bij_nul - STAG[schouw ? 1 : 0].helling * y; }

/// Waar het voorlijk van de fok op hoogte y hoort: overal even ver achter de stag.
inline double voorlijk(bool schouw, double y) { return op_de_stag(schouw, y) - ACHTER_STAG * std::hypot(1.0, STAG[schouw ? 1 : 0].helling); }

/// Hoeveel een punt van de fok met zijn voorlijk meeschuift: u loopt van 0 aan het voorlijk tot 1 aan het achterlijk.
inline double mee(double u) { return (1.0 - u) * (1.0 - u); }

/// De lijn waarmee het voorlijk van het grootzeil aan de mast zit (gereedschap/bindsels.py). Hij ligt strak om de mast, dus hij draait om het hart
/// van de mast, met zijn ogen naar het voorlijk. zwaai: hoe ver de giek uit staat, met de halve draai van de gaffel erbij, want hogerop waait het zeil verder uit.
constexpr double MAST_HART[2] = {-0.0088, 0.0}, OOG_ACHTER = 0.123;      // m: x van het hart van de mast bij de giek, en waar de ogen zitten
inline Houding rijglijn(bool schouw, const Vector3& giek, double zwaai, double kort) {
	const Vector3 hart(MAST_HART[schouw ? 1 : 0], 0.0, 0.0);
	const Vector3 oog = draai_y(zwaai) * Vector3(-OOG_ACHTER, 0.0, 0.0) - hart;
	return houding(Stand3{draai_y(std::atan2(oog.z, -oog.x)) * Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, kort, 0.0), Vector3(0.0, 0.0, 1.0)), giek + hart});
}

}  // namespace vletspel::doekrand
