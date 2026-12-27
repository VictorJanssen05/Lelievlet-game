// Mag deze bijnaam? Draait op de computer van de speler bij het typen, en nog een keer op de server. Vertaald uit
// scripts/accounts/naam_filter.gd, waar staat hoe het zoeken gaat; de woorden staan in data/naamfilter/*.txt. Het zoeken staat in
// naam_filter.cpp, de woorden en tekens inlezen in naam_woorden.cpp.
#pragma once
#include <cstdint>
#include <functional>
#include <map>
#include <string>
#include <unordered_map>
#include <unordered_set>
#include <vector>

namespace net {

class NaamFilter {
public:
	/// lees(naam) geeft de tekst van een bestand, bijvoorbeeld "naamfilter/eigen_ernstig.txt". extra: eigen woorden van een
	/// serverbeheerder, één per regel. Geeft het bestand dat ontbreekt, of leeg als het lukte. Daarna verandert er niets meer, dus mogen
	/// meer draden tegelijk vragen stellen.
	std::string laad(const std::function<std::string(const char*)>& lees, const std::string& extra = "");
	/// Leeg als de bijnaam mag, anders wat je tegen de speler zegt. Bij een verboden woord altijd dezelfde zin: nooit welk woord.
	std::string oordeel(const std::string& naam) const;
	/// Staat er iets in dat niet kan? Ook voor de naam van een spel: elk teken mag erin zitten.
	bool ongepast(const std::string& naam) const;
	/// Getik zonder betekenis: "asdfgh", "aaaa".
	bool onzin(const std::string& naam) const;

private:
	using Tekst = std::u32string;
	using Woorden = std::vector<std::string>;      // alleen a-z en 0-9
	/// Per letter op welke plaatsen hij in het woord staat, een keer gewoon en een keer op klank.
	struct Patroon {
		uint64_t tabel[2][27] = {};
		int lang[2] = {};
	};
	/// De letters van een naam achter elkaar, met per letter: begint hier een woord, hoeveel letters nog in dit woord, mag dit woord gewoon.
	struct Rij {
		std::vector<int> letter, nog;
		std::vector<bool> begin, goed;
	};

	std::unordered_map<char32_t, std::string> teken;      // letters met een accent of uit een ander alfabet
	std::vector<Patroon> ernstig, samen;
	std::unordered_map<std::string, int> heel;            // 1 uit een bronlijst, 2 uit onze eigen lijst
	std::unordered_set<std::string> plat, goed;
	std::vector<std::string> tik, goed_begin;
	std::vector<Woorden> combi;

	void zet_ernstig(const std::string& w, bool met_tikfout);
	static Patroon patroon(const std::string& w);
	Woorden stukken(const Tekst& naam, bool letters, int keus = 0) const;
	std::vector<Woorden> lezingen(const Tekst& naam) const;
	Woorden vermomd(const Woorden& woorden, bool als_i) const;
	bool toegestaan(const std::string& w) const;
	bool lees_woorden(const Woorden& w) const;
	bool zoek_overal(const Woorden& w, bool ook_samen) const;
	static bool zoek(const Rij& r, const std::vector<Patroon>& lijst, int klank, bool overal);
	static bool telt(const Rij& r, int a, int b, int lang, bool overal);
	bool heel_woord(const std::string& s) const;
	bool tikfout(const std::string& s) const;
	bool combinatie(const Woorden& w) const;
	bool ongepast(const Tekst& naam) const;
	bool onzin(const Tekst& naam) const;
};

// naam_woorden.cpp
std::u32string van_utf8(const std::string& s);
char32_t kleine_letter(char32_t c);
/// Wat een cijfer of teken als letter kan zijn, of niets.
const char* als_letter(char32_t c);
std::string op_klank(std::string w);
std::string zonder_dubbele(const std::string& s);

}  // namespace net
