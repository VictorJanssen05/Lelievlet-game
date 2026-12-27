// Wat er groeit langs het water en op het land: riet, gras, bloemen, waterlelies, varens, struikjes en gazon, vak voor vak rond de camera.
#pragma once
#include <array>
#include <cstdint>
#include <string>
#include <vector>

#include "loopkaart.h"

namespace vletspel {

/// Van elke soort is er een model groei_<naam> (GROEI_NAAM).
namespace planten {
enum Soort {
	RIET, GRAS, PAARS, GEEL, WIT, LELIE,
	ADELAARSVAREN, WIJFJESVAREN, FLUITENKRUID, BOSKORTSTEEL, KROPAAR, KATTENSTAART, MARGRIET, LIS, HAZELAAR, VLIER,
	GAZON, MADELIEF, SOORTEN
};
}  // namespace planten
using GroeiSoort = planten::Soort;
inline constexpr int GROEI_SOORTEN = planten::SOORTEN;
extern const char* const GROEI_NAAM[GROEI_SOORTEN];

/// Drie lagen, elk met een eigen maat van de vakken en een eigen afstand.
enum GroeiLaag { OEVER, KRUIDEN, GRASVELD, GROEI_LAGEN };

/// Een plant: de voet, de draaiing (rad), hoe breed en hoog (keer het model) en hoe de grond daar helt.
struct Plant {
	float x, y, z, draai, breed, hoog, helling_x, helling_z;
};
using Vakplanten = std::array<std::vector<Plant>, GROEI_SOORTEN>;

/// Leest Bron/groeikaart.bin (gereedschap/export/groei.gd). Na lees verandert er niets meer: vak mag op elke draad.
class Groei {
public:
	bool lees(const std::string& bin, const Loopkaart& kaart);
	/// Alles in vak i, j van een laag; een vak begint op i * maat(laag) meter. Steeds hetzelfde voor hetzelfde vak.
	void vak(GroeiLaag laag, int i, int j, Vakplanten& uit) const;
	/// Groeit daar iets?
	bool iets(GroeiLaag laag, int i, int j) const;
	/// Het dichtstbijzijnde vak binnen ver meter waar iets groeit en dat er nog niet is.
	template <typename Al> bool volgende(GroeiLaag laag, double x, double z, double ver, const Al& al, int& i, int& j) const;
	static double maat(GroeiLaag laag);                                       // m
	static double afstand(GroeiLaag laag, int i, int j, double x, double z);  // m van een plek tot de rand van een vak

private:
	static constexpr int N = 2400, HALF = 1200;
	const Loopkaart* land = nullptr;
	std::vector<uint8_t> wat, hoogte, dicht, water;      // per m2
	std::array<std::vector<bool>, GROEI_LAGEN> vol;      // per vak
	size_t plek(int x, int z) const { return static_cast<size_t>(z) * N + static_cast<size_t>(x); }
};

template <typename Al> bool Groei::volgende(GroeiLaag laag, double x, double z, double ver, const Al& al, int& i, int& j) const {
	const double m = maat(laag);
	const int hx = static_cast<int>(x / m + 10000.0) - 10000, hz = static_cast<int>(z / m + 10000.0) - 10000, r = static_cast<int>(ver / m) + 1;
	double beste = ver;
	bool gevonden = false;
	for (int q = hz - r; q <= hz + r; q++) {
		for (int p = hx - r; p <= hx + r; p++) {
			const double d = afstand(laag, p, q, x, z);
			if (d >= beste || !iets(laag, p, q) || al(p, q)) continue;
			beste = d;
			gevonden = true;
			i = p;
			j = q;
		}
	}
	return gevonden;
}

}  // namespace vletspel
