// Wat er op het scherm komt, als lijst van lijnen, vlakken, plaatjes en teksten. De meters en de lessen vullen hem, Unreal
// tekent hem (VletMeters.cpp). Het scherm is altijd 1080 hoog; x en y tellen vanaf linksboven.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace vletspel {

struct MeterDing {
	enum Soort { LIJN, VLAK, VAK, TEKST, PLAATJE, STROOK, VAKKEN } soort = LIJN;
	uint32_t kleur = 0xFFFFFFFF;      // 0xRRGGBBAA
	std::vector<float> punten;        // x, y, ...; VLAK is een waaier vanaf het eerste punt, STROOK een band met om en om een punt van de ene en de andere rand, VAK en PLAATJE zijn [x, y, breed, hoog], VAKKEN zijn er veel in een keer: steeds [links, boven, rechts, onder]
	float maat = 2.0f;                // dikte, ronding van de hoeken of hoogte van de letters
	int uitlijnen = -1;               // tekst: -1 begint bij x, 0 staat midden op x, 1 eindigt bij x
	std::string tekst;                // UTF-8, y is de bovenkant; bij PLAATJE de naam in Bron/menu
	std::vector<uint32_t> kleuren = {};      // alleen VAKKEN: van elk vak een
};

namespace kleur {
constexpr uint32_t ACHTER = 0x0C1C29B8, DICHT = 0x0C1C29F2, WIT = 0xFFF8ECFF, DIM = 0xA9C0CFFF, GEEL = 0xFFC24DFF, ROOD = 0xD8493AFF, GROEN = 0x5FBF72FF, BLAUW = 0x6FC3F0FF,
		LEEG = 0x2F5670FF, KNOP = 0x17364AFF, KNOP_AAN = 0x20485FFF, HOOFD = 0xC93D2EFF, HOOFD_AAN = 0xDB4A39FF;
}

struct Doek {
	std::vector<MeterDing> uit;
	void lijn(std::vector<float> p, uint32_t k, double dik);
	void vlak(std::vector<float> p, uint32_t k);
	void strook(std::vector<float> p, uint32_t k);
	void vak(double x, double y, double b, double h, uint32_t k, double rond = 16.0);
	void tekst(double x, double y, const std::string& t, uint32_t k, double maat, int kant = -1);
	void plaatje(double x, double y, double maat, const std::string& naam);
	/// Tekst in een vakje, midden op x.
	void pil(double x, double y, const std::string& t, uint32_t k, double maat);
	/// Afgebroken over regels van hooguit breed; geeft terug hoe hoog het werd.
	double blok(double x, double y, double breed, const std::string& t, uint32_t k, double maat, int kant = -1);
};

/// Hoe breed een tekst wordt. Unreal meet zijn eigen letters (meet_tekst): die worden bij kleine tekst tot ruim een tiende breder dan de tabel in letterbreedte.h.
double tekst_breed(const std::string& t, double maat);
using MeetTekst = double (*)(const std::string& t, double maat);      // minder dan 0: weet ik nu niet, neem de tabel
inline MeetTekst meet_tekst = nullptr;
/// Breekt af op spaties en op "\n".
std::vector<std::string> regels_van(const std::string& t, double maat, double breed);
constexpr double REGEL_HOOG = 1.24;      // keer de letterhoogte

/// Punt op een cirkel erbij; hoek in graden, 0 is boven, + is rechtsom.
void rond(std::vector<float>& p, double mx, double my, double r, double graden);
std::vector<float> boog(double mx, double my, double r, double van, double tot, int stukken);

}  // namespace vletspel
