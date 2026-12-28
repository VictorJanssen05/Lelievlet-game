// Wat er groeit langs het water en op het land: riet, gras, bloemen, waterlelies, varens, struikjes, gazon en de wei, vak voor vak rond de camera.
#pragma once
#include <array>
#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

#include "loopkaart.h"

namespace vletspel {

/// Van elke soort is er een model groei_<naam> (GROEI_NAAM).
namespace planten {
enum Soort {
	RIET, GRAS, PAARS, GEEL, WIT, LELIE,
	ADELAARSVAREN, WIJFJESVAREN, FLUITENKRUID, BOSKORTSTEEL, KROPAAR, KATTENSTAART, MARGRIET, LIS, HAZELAAR, VLIER,
	GAZON, MADELIEF, WEIDE, KORT, KORT_B, KORT_C, SOORTEN
};
}  // namespace planten
using GroeiSoort = planten::Soort;
inline constexpr int GROEI_SOORTEN = planten::SOORTEN;
extern const char* const GROEI_NAAM[GROEI_SOORTEN];

/// Vier lagen, elk met een eigen maat van de vakken en een eigen afstand. WEI is het gras dat je vanaf de boot ziet (WEIDE, en KORT waar gemaaid is), GRASVELD het korte gazon vlak om je heen.
enum GroeiLaag { OEVER, KRUIDEN, GRASVELD, WEI, GROEI_LAGEN };

/// Een plant: de voet, de draaiing (rad), hoe breed en hoog (keer het model) en hoe de grond daar helt.
struct Plant {
	float x, y, z, draai, breed, hoog, helling_x, helling_z;
};
using Vakplanten = std::array<std::vector<Plant>, GROEI_SOORTEN>;

/// Leest Bron/groeikaart.bin (gereedschap/export/groei.gd). Na lees verandert er niets meer: vak mag op elke draad.
class Groei {
public:
	bool lees(const std::string& bin, const Loopkaart& kaart);
	/// Leest Bron/graskaart.bin (gereedschap/grond/gras.py), na lees. Leeg mag: dan is er geen laag WEI.
	bool lees_gras(const std::string& bin);
	/// Leest Bron/grasstrook.bin (gereedschap/grond/groen_buiten.py): de laag WEI langs de vaarroute, voorbij de kaart. Leeg mag.
	bool lees_strook(const std::string& bin);
	/// Staat hier een rietkraag?
	bool riet(double x, double z) const;
	bool heeft_gras() const { return !gras.empty(); }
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
	std::vector<uint8_t> wat, hoogte, dicht, water, gras;      // per m2; gras: hoogte per 2 cm
	std::array<std::vector<bool>, GROEI_LAGEN> vol;      // per vak
	/// Een vak van WEI buiten de kaart, met zijn eigen hoogtes: de loopkaart komt daar niet.
	struct Strook {
		static constexpr int M = 40, P = M / 2 + 1;      // m, en punten om de 2 m
		std::array<int16_t, P * P> grond;                // cm
		std::array<uint8_t, M * M> gras;
		double land(double x, double z) const;           // m vanaf de hoek van het vak
	};
	std::unordered_map<int64_t, Strook> strook;
	static int64_t sleutel(int i, int j) { return static_cast<int64_t>(i) * 100000 + j; }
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
