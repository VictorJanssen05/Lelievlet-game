// Uitleg over het zeilen, aan en uit te zetten: krachtpijlen, zeilpunten, luchtstroom, druk op het zeil, wolletjes, meetgegevens en grafieken.
// Wat er te zien is maakt VletSpel (vlet_uitleg.cpp, vlet_lucht.cpp, vlet_meting.cpp); tekenen doen uitleg_beeld.cpp en meetpaneel.cpp.
#pragma once
#include <cstdint>
#include <functional>
#include <string>
#include <vector>

#include "tekenlijst.h"

namespace vletspel {

struct Punt {
	double x = 0.0, y = 0.0, z = 0.0;
};

/// Wat er aan kan staan; op te tellen.
enum Toon : uint32_t { TOON_PIJLEN = 1, TOON_PUNTEN = 2, TOON_DRUK = 4, TOON_STROOM = 8, TOON_METEN = 16, TOON_GRAFIEKEN = 32 };

/// Iets om op een plek van de kaart te tekenen, dwars door alles heen.
struct Merk {
	enum Soort { PIJL, LIJN, STIP } soort = LIJN;
	std::vector<Punt> punten;      // een pijl wijst naar het laatste punt
	uint32_t kleur = 0xFFFFFFFF;
	double dik = 0.0;              // m: straal van de stip of de pijl; een lijn krijgt altijd dezelfde dikte op het scherm
	std::string tekst;             // regels met \n ertussen
	Punt bij;                      // daar komt de tekst
};

/// De getallen achter het meetpaneel en de grafieken.
struct Meting {
	struct Regel { std::string naam, waarde; };      // zonder waarde is het een kopje
	std::vector<Regel> regels;
	double wind_ms = 0.0, wind_hoek = 0.0, vaart_kn = 0.0, vmg_kn = 0.0;      // vmg: hoe hard recht tegen de wind in
	std::vector<double> druk;      // Pa over het grootzeil, van voorlijk naar achterlijk
	double los = 1.0;              // vanaf dit deel van het zeil laat de lucht los; 1 = nergens
	struct Arm { double graden, meter; };
	std::vector<Arm> armen;        // oprichtende arm per helling
	double helling = 0.0, arm = 0.0, kenterhoek = 90.0, gm = 0.0;      // kenterhoek: dan komt het boord onder water
};

struct Uitleg {
	uint32_t toon = 0;
	std::vector<Merk> merken;
	Meting meting;
	std::vector<std::vector<Punt>> wol[2];      // wolletjes in de assen van de boot: rood op de bakboordkant, groen op stuurboord
};

/// Hoe de camera kijkt: waar een plek op het scherm komt (nee als hij achter de camera ligt), en een stap van 1 m naar rechts in beeld.
struct Oog {
	std::function<bool(const Punt&, double&, double&)> op_scherm;
	Punt rechts{0.0, 0.0, 1.0};
};

std::vector<MeterDing> uitlegbeeld(const Uitleg& u, const Oog& oog);
/// Het paneel rechts in beeld: de meetgegevens of de grafieken.
std::vector<MeterDing> meetpaneel(const Uitleg& u, double breed);
/// Naam van een onderdeel, voor het bericht en het actiewiel.
const char* toon_naam(Toon t);

}  // namespace vletspel
