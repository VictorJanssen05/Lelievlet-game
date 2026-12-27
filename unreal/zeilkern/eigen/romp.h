// De vorm van de vletromp uit het 3D-model (Bron/vlet_romp.glb): om schade op te tekenen, om op te mikken bij het klussen, en om deuken in te slaan.
// De buitenkant ligt klaar per vak van 25 cm langs de boot, zodat zoeken snel gaat (scripts/render/schade_vel.gd: lees_romp).
#pragma once
#include <string>
#include <vector>

#include "eigen_staat.h"
#include "romp_vorm.h"

namespace eigen {

/// Een stuk van het model met één materiaal.
struct RompDeel {
	std::string stof;                  // naam van het materiaal, ook in Unreal
	Mesh mesh;
	bool fijn = true;                  // nee: beslag, dat schuift met een deuk mee zonder fijner verdeeld te worden
};

class Romp {
public:
	/// De inhoud van vlet_romp.glb; nee als die ontbreekt of niet klopt.
	bool lees_glb(const std::string& ruw);
	/// Iets anders om aan te klussen, zoals de giek: losse driehoeken die allemaal bij deze zone horen.
	void zet(Zone zone, const Vel& vel);
	bool er() const { return !leeg; }
	const std::vector<RompDeel>& delen() const { return stukken; }

	/// De buitenkant van de gave romp onder een plek.
	Vel onder(Zone zone, const Plaats& p, const Plaats& n, double r) const;
	struct Raak { bool er = false; Zone zone = ROOD; Plaats punt, normaal; };
	/// Waar raakt een kijklijn de buitenkant, binnen zoveel m?
	Raak raak(const Plaats& van, const Plaats& richting, double ver) const;
	/// Alle buitenkant boven water van een onderdeel, voor het vuil.
	Vel buitenkant(Zone zone) const;

private:
	static constexpr int VAKKEN = 24;
	static constexpr double VAK = 0.25;      // m
	bool leeg = true;
	std::vector<RompDeel> stukken;
	Vel vak[ZONES][VAKKEN];
	static int welk(double x);
	void lees_buiten(Zone zone, const Mesh& m);
};

}  // namespace eigen
