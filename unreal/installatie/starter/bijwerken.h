#pragma once
// Een versie van het spel klaarzetten en op zijn plek zetten. Zonder Windows te testen (test_bijwerken.cpp).
#include <functional>

#include "lijst.h"

// Waar de bestanden vandaan komen: internet (web.cpp) of een map, bijvoorbeeld een usb-stick.
struct Bron {
	using Naar = std::function<bool(const char*, size_t)>;      // false: ophouden
	virtual ~Bron() = default;
	virtual bool tekst(const std::string& naam, std::string& uit) = 0;
	virtual bool haal(const std::string& naam, uint64_t plek, uint64_t maat, const Naar& naar) = 0;
};

struct MapBron : Bron {
	explicit MapBron(std::filesystem::path m) : map(std::move(m)) {}
	bool tekst(const std::string& naam, std::string& uit) override;
	bool haal(const std::string& naam, uint64_t plek, uint64_t maat, const Naar& naar) override;
	std::filesystem::path map;
};

enum class Uitslag { GOED, GESTOPT, GEEN_RUIMTE, NIET_BINNEN, NIET_SCHRIJVEN };

struct Voortgang {
	std::function<void(uint64_t klaar, uint64_t totaal)> meld;      // bytes
	std::function<bool()> stop;
	std::function<void(int poging)> wacht;      // na een mislukte download, voor de volgende poging
	uint64_t gedownload = 0;
};

// Zet alles wat anders is in <map>/nieuw. Een afgebroken download gaat de volgende keer verder waar hij was.
Uitslag zet_klaar(const std::filesystem::path& map, const Lijst& nieuw, Bron& bron, Voortgang& v, bool alles_nakijken = false);
bool staat_klaar(const std::filesystem::path& map);
// Zet <map>/nieuw op zijn plek. Valt de stroom hierbij uit, dan maakt de volgende keer dit gewoon af.
bool plaats(const std::filesystem::path& map);
void verwijder(const std::filesystem::path& map);      // alleen wat in de lijst staat
bool lees_versie(const std::filesystem::path& map, Lijst& uit);      // wat er nu staat
