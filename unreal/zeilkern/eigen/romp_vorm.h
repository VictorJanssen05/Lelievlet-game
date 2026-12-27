// Deuken in een romp (scripts/render/romp_vorm.gd). Een deuk is een vloeiende kuil: hoeveel een punt opschuift hangt alleen af van waar het zit,
// dus romp, berghout en binnenkant blijven op elkaar aansluiten. Rond een deuk worden grote platen fijner verdeeld.
#pragma once
#include <cstdint>
#include <vector>

#include "eigen_staat.h"

namespace eigen {

struct Kuil { Plaats p, n; double r = 0.2, diep = 0.0; };

/// Een klap maakt geen zuivere kom: elke deuk wordt een grote kuil met twee kleinere erin.
std::vector<Kuil> kuilen(const std::vector<Deuk>& deuken);
/// Verschuift een punt van de gave romp en draait zijn normaal mee.
void duw(Plaats& q, Plaats& n, const std::vector<Kuil>& kuil);

/// Losse driehoeken: elke drie punten zijn er een.
struct Vel { std::vector<Plaats> p, n; };
struct VelOpRomp : Vel { std::vector<Plaats> gaaf; };      // gaaf: waar elk punt op de romp zonder deuken zit
/// Verdeel driehoeken precies zoals de romp eronder en buig ze mee, til m erboven.
VelOpRomp op_huid(const Vel& vel, const std::vector<Kuil>& kuil, double til);

/// Een onderdeel van het model met gedeelde hoekpunten, zoals het in een glb staat.
struct Mesh {
	std::vector<float> p, n, raak, uv;                     // 3, 3, 4 en 2 per punt; raak: richting van het reliëf
	std::vector<uint32_t> hoek;                            // 3 per driehoek
	size_t punten() const { return p.size() / 3; }
};
/// Dezelfde mesh met deuken. Nee: hier zit er geen, uit is dan niet ingevuld. fijn: ook fijner verdelen, niet voor beslag.
bool vervorm(const Mesh& bron, const std::vector<Kuil>& kuil, bool fijn, Mesh& uit);

/// Welke stukken overblijven als deze randen doormidden gaan (bit 0-2: rand 0-1, 1-2, 2-0). 0-2 = hoeken, 3-5 = midden van die randen.
const std::vector<std::vector<int>>& patroon(int randen);

}  // namespace eigen
