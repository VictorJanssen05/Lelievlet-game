#pragma once
// De lijst van een versie: welke bestanden erbij horen, en uit welke stukken elk bestand bestaat.
// Een stuk dat al op de computer staat, hoeft bij het bijwerken niet opnieuw gedownload te worden.
#include <cstdint>
#include <filesystem>
#include <string>
#include <vector>

constexpr uint32_t GROOTSTE_STUK = 2 * 1024 * 1024;

struct Stuk {
	uint64_t plek = 0;      // in het gegevensbestand op internet
	uint32_t maat = 0;
	std::string som;
};

struct Bestand {
	std::string pad;      // met / ertussen, vanaf de map van het spel
	uint64_t maat = 0;
	std::string som;
	std::vector<Stuk> stukken;
};

struct Lijst {
	std::string versie, start, gegevens;      // nummer, programma dat gestart wordt, naam van het gegevensbestand
	int64_t tijd = 0;
	std::vector<Bestand> bestanden;
	const Bestand* zoek(const std::string& pad) const;
};

// versie.txt: "<tijd> <nummer> <naam van de lijst> <som van de lijst>"
struct Uitgave {
	int64_t tijd = 0;
	std::string nummer, lijst, som;
};

bool veilig_pad(const std::string& pad);      // blijft binnen de map van het spel
bool lees_lijst(const std::string& tekst, Lijst& uit);
std::string schrijf_lijst(const Lijst& l);
bool lees_uitgave(const std::string& tekst, Uitgave& uit);
std::filesystem::path als_pad(const std::string& utf8);
bool lees_tekst(const std::filesystem::path& pad, std::string& uit);
bool schrijf_tekst(const std::filesystem::path& pad, const std::string& tekst);      // eerst ernaast, dan in één keer op zijn plek
