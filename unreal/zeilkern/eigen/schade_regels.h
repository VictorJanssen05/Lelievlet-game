// Van botsing naar blijvende schade (scripts/gameplay/schade_systeem.gd): welke kras, kapotte lak of deuk een klap achterlaat, en waar. Zuivere
// spelregels zonder beeld.
#pragma once
#include <string>
#include <vector>

#include "eigen_staat.h"
#include "schade_meter.h"

namespace eigen {

constexpr int MAX_PLEKKEN = 40, MAX_DEUKEN = 14;
constexpr double DIEP_MAX = 0.05;                              // m

/// Punten op de buitenkant van de vlet, per onderdeel en per 10 cm (data/vlet_huid.json, uit tools/maak_vlet_huid.gd).
class Huid {
public:
	bool lees(const std::string& json);
	bool er() const { return stap > 0.0; }
	struct Punt { Plaats p, n; };
	/// x langs de boot, kant +1 = stuurboord, hoog 0..1. Nee: daar zit niets.
	bool op(Zone zone, double x, double kant, double hoog, Punt& uit) const;

private:
	double van = 0.0, stap = 0.0;
	std::vector<std::vector<Punt>> rijen[3];                   // ROOD, GEEL en BEIGE
};

/// Wat er aan de staat veranderde.
struct Wijziging { bool deuk = false; int id = 0; double ernst = 0.0, diep = 0.0; };

/// Verwerk een klap. zaad 0..99999 bepaalt de vorm; laat het weg, dan volgt het uit de klap zelf.
std::vector<Wijziging> verwerk(Schade& staat, const Klap& k, const Huid& huid, int64_t tijd, int zaad = -1);
/// Een kale plek zoals op de reservevlet in de loods. kant +1 = stuurboord; hard 0..1.
void oude_schram(Schade& staat, const Huid& huid, Zone zone, double x, double kant, double hard, int zaad);
/// 0 niets, 1 krasje, 2 lakschade, 3 tot 5 steeds diepere deuk.
int niveau(const std::vector<Wijziging>& w);
/// Wat ging er mis en hoe voorkom je het? stoottoets: hoe de toets voor de stootwillen heet.
std::string uitleg(const Klap& k, int niveau, const std::string& stoottoets);
/// De gasbrander op een deuk: de lak erboven verbrandt tot op het staal. Ja: er veranderde iets.
bool verbrand(Schade& staat, const Deuk& deuk, const Huid& huid, int64_t tijd);
/// Volgnummer binnen deze vlet.
int nieuw_id(Schade& staat);

}  // namespace eigen
