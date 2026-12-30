// Welke toets wat doet, en veranderen zonder dat twee dingen op dezelfde toets komen.
#include "toetsen.h"

#include <algorithm>
#include <sstream>

#include "pad_namen.h"

namespace vletspel {

namespace {

enum : unsigned { ZEILEN = 1, WAL = 2, MOTORBOOT = 4, OVERAL = 7 };

struct Soort {
	const char* id;          // zo wordt hij bewaard
	int groep;
	const char* naam;
	const char* toets;       // de standaard
	const char* ook = "";    // werkt ook
};

const Soort SOORT[ACTIES] = {
	{"roer_bb", GROEP_ZEILEN, "Roer naar bakboord", "A", "Left"},
	{"roer_sb", GROEP_ZEILEN, "Roer naar stuurboord", "D", "Right"},
	{"roer_midden", GROEP_ZEILEN, "Roer recht", "Zero"},
	{"groot_aan", GROEP_ZEILEN, "Grootschoot aantrekken", "W", "Up"},
	{"groot_vier", GROEP_ZEILEN, "Grootschoot vieren, of afduwen", "S", "Down"},
	{"fok_aan", GROEP_ZEILEN, "Fokkenschoot aantrekken", "Q"},
	{"fok_vier", GROEP_ZEILEN, "Fokkenschoot vieren", "E"},
	{"fok_over", GROEP_ZEILEN, "Fok over", "F"},
	{"zwaard", GROEP_ZEILEN, "Zwaard op en neer", "Z"},
	{"hijs_groot", GROEP_ZEILEN, "Grootzeil strijken of hijsen", "Seven"},
	{"hijs_fok", GROEP_ZEILEN, "Fok strijken of hijsen", "Eight"},
	{"reven", GROEP_ZEILEN, "Reven", "Period"},
	{"stormfok", GROEP_ZEILEN, "Stormfok of gewone fok", "Slash"},
	{"stootwillen", GROEP_ZEILEN, "Stootwillen buiten of binnen", "Comma"},
	{"hozen", GROEP_ZEILEN, "Water hozen", "L"},
	{"wrikken", GROEP_ZEILEN, "Wrikken, of weer sturen", "Apostrophe"},
	{"roeien", GROEP_ZEILEN, "Roeien", "Semicolon"},
	{"scouts", GROEP_ZEILEN, "Scouts aan boord", "B"},
	{"oefenen", GROEP_ZEILEN, "Oefening kiezen bij een ponton", "SpaceBar"},
	{"uitzit_auto", GROEP_TRIM, "Vanzelf uitzitten", "U"},
	{"uitzit_bb", GROEP_TRIM, "Uitzitten naar bakboord", "N"},
	{"uitzit_sb", GROEP_TRIM, "Uitzitten naar stuurboord", "M"},
	{"bem_voor", GROEP_TRIM, "Bemanning naar voren", "I"},
	{"bem_achter", GROEP_TRIM, "Bemanning naar achteren", "J"},
	{"piekeval_min", GROEP_TRIM, "Piekeval losser", "One"},
	{"piekeval_plus", GROEP_TRIM, "Piekeval strakker", "Two"},
	{"onderlijk_min", GROEP_TRIM, "Onderlijk losser", "Three"},
	{"onderlijk_plus", GROEP_TRIM, "Onderlijk strakker", "Four"},
	{"leioog_min", GROEP_TRIM, "Leioog fok naar voren", "Five"},
	{"leioog_plus", GROEP_TRIM, "Leioog fok naar achteren", "Six"},
	{"pijlen", GROEP_UITLEG, "Krachtpijlen", "X"},
	{"druk", GROEP_UITLEG, "Druk op het zeil", "P"},
	{"stroom", GROEP_UITLEG, "Luchtstroom", "O"},
	{"punten", GROEP_UITLEG, "Zeilpunt en zwaartepunt", "K"},
	{"meten", GROEP_UITLEG, "Meetgegevens", "T"},
	{"grafiek", GROEP_UITLEG, "Grafieken", "G"},
	{"loop_voor", GROEP_WAL, "Vooruit lopen", "W", "Up"},
	{"loop_achter", GROEP_WAL, "Achteruit lopen", "S", "Down"},
	{"loop_links", GROEP_WAL, "Naar links lopen", "A", "Left"},
	{"loop_rechts", GROEP_WAL, "Naar rechts lopen", "D", "Right"},
	{"rennen", GROEP_WAL, "Rennen", "LeftShift", "RightShift"},
	{"bukken", GROEP_WAL, "Bukken", "LeftControl", "RightControl"},
	{"springen", GROEP_WAL, "Springen", "SpaceBar"},
	{"gebruiken", GROEP_WAL, "Deur openen of iets gebruiken", "E"},
	{"kies_vorige", GROEP_WAL, "Vorige paal of bolder", "One"},
	{"kies_volgende", GROEP_WAL, "Volgende paal of bolder", "Two"},
	{"lijn_strak", GROEP_WAL, "Lijn strakker", "Three"},
	{"lijn_los", GROEP_WAL, "Lijn losser", "Four"},
	{"gas_vooruit", GROEP_MOTOR, "Gas vooruit", "W", "Up"},
	{"gas_achteruit", GROEP_MOTOR, "Gas achteruit", "S", "Down"},
	{"stuur_bb", GROEP_MOTOR, "Naar bakboord sturen", "A", "Left"},
	{"stuur_sb", GROEP_MOTOR, "Naar stuurboord sturen", "D", "Right"},
	{"motor_in", GROEP_MOTOR, "Motor rechtop, of gas in het midden", "Q"},
	{"motor_uit", GROEP_MOTOR, "Motor schuin", "E"},
	{"hoorn", GROEP_MOTOR, "Scheepshoorn", "SpaceBar"},
	{"stuurhut", GROEP_MOTOR, "Stuurhut Avontuur omlaag", "U"},
	{"landvast_1", GROEP_MOTOR, "Koplijn", "One"},
	{"landvast_2", GROEP_MOTOR, "Voorspring", "Two"},
	{"landvast_3", GROEP_MOTOR, "Achterspring", "Three"},
	{"landvast_4", GROEP_MOTOR, "Achterlandvast", "Four"},
	{"afduwen", GROEP_MOTOR, "Afduwen van de kant", "F"},
	{"anker", GROEP_MOTOR, "Anker Avontuur zakken of ophalen", "K"},
	{"ketting", GROEP_MOTOR, "Meer ankerketting", "L"},
	{"in_uit", GROEP_ALTIJD, "In- en uitstappen", "Enter"},
	{"vastmaken", GROEP_ALTIJD, "Vastmaken of losgooien", "Nine"},
	{"slepen", GROEP_ALTIJD, "Boot erbij slepen, of sleepboot roepen", "LeftBracket"},
	{"opnieuw", GROEP_ALTIJD, "Opnieuw beginnen", "R"},
	{"sluis", GROEP_ALTIJD, "Sluis laten werken", "G"},
	{"rib", GROEP_ALTIJD, "Naar de RIB en terug", "F6"},
	{"wind_meer", GROEP_ALTIJD, "Meer wind", "Equals", "Add"},
	{"wind_minder", GROEP_ALTIJD, "Minder wind", "Hyphen", "Subtract"},
	{"wind_draai", GROEP_ALTIJD, "Wind draaien", "V"},
	{"camera", GROEP_ALTIJD, "Andere camera", "C"},
	{"kaart", GROEP_ALTIJD, "Kaartje groot, uit of klein", "Tab"},
	{"wiel", GROEP_ALTIJD, "Wiel met alle knoppen (vasthouden)", "Tab"},      // samen met het kaartje: dat is een korte tik (wiel_muis.cpp)
	{"hulp", GROEP_ALTIJD, "Toetsen in beeld", "H"},
	{"stil", GROEP_ALTIJD, "Geluid aan of uit", "F7"},
	{"dagdeel", GROEP_ALTIJD, "Ander moment van de dag", "F8"},
	{"roepen", GROEP_ALTIJD, "Roepen bij samen zeilen", "Y"},
};

const char* const NAMEN[][2] = {
	{"SpaceBar", "Spatie"}, {"Left", "Links"}, {"Right", "Rechts"}, {"Up", "Omhoog"}, {"Down", "Omlaag"}, {"Equals", "+"}, {"Hyphen", "-"},
	{"LeftShift", "Shift"}, {"RightShift", "Shift rechts"}, {"LeftControl", "Ctrl"}, {"RightControl", "Ctrl rechts"}, {"LeftAlt", "Alt"}, {"RightAlt", "Alt rechts"},
	{"BackSpace", "Backspace"}, {"CapsLock", "Caps Lock"}, {"Add", "Num +"}, {"Subtract", "Num -"}, {"Multiply", "Num *"}, {"Divide", "Num /"}, {"Decimal", "Num ."},
	{"Comma", ","}, {"Period", "."}, {"Slash", "/"}, {"Semicolon", ";"}, {"LeftBracket", "["}, {"RightBracket", "]"}, {"Backslash", "\\"}, {"Apostrophe", "'"}, {"Tilde", "`"},
	{"Zero", "0"}, {"One", "1"}, {"Two", "2"}, {"Three", "3"}, {"Four", "4"}, {"Five", "5"}, {"Six", "6"}, {"Seven", "7"}, {"Eight", "8"}, {"Nine", "9"},
	{"NumPadZero", "Num 0"}, {"NumPadOne", "Num 1"}, {"NumPadTwo", "Num 2"}, {"NumPadThree", "Num 3"}, {"NumPadFour", "Num 4"}, {"NumPadFive", "Num 5"},
	{"NumPadSix", "Num 6"}, {"NumPadSeven", "Num 7"}, {"NumPadEight", "Num 8"}, {"NumPadNine", "Num 9"},
};

/// Wat de speler nu heeft; er is maar een speler.
std::vector<std::string>& nu() {
	static std::vector<std::string> lijst = [] {
		std::vector<std::string> l;
		for (const Soort& s : SOORT) l.push_back(s.toets);
		return l;
	}();
	return lijst;
}
int versie = 0;

/// Kunnen deze twee niet op dezelfde toets? De grafieken en de sluis wel: bij de sluis gaat die voor. Het kaartje en het wiel ook: tikken of vasthouden.
bool botst(int a, int b) {
	if (a == b) return false;
	const auto paar = [&](int p, int q) { return (a == p && b == q) || (a == q && b == p); };
	return (TOETSGROEP[SOORT[a].groep].plek & TOETSGROEP[SOORT[b].groep].plek) != 0 && !paar(SLUIS_TOETS, UITLEG_GRAFIEKEN) && !paar(KAART_TOETS, WIEL_TOETS);
}

/// Alle andere acties die deze toets hebben en er last van krijgen.
std::vector<Actie> bezet(int a, const std::string& toets) {
	std::vector<Actie> uit;
	for (int b = 0; b < ACTIES; b++) if (botst(a, b) && nu()[static_cast<size_t>(b)] == toets) uit.push_back(static_cast<Actie>(b));
	return uit;
}

}  // namespace

const ToetsGroep TOETSGROEP[TOETSGROEPEN] = {{"Zeilen", ZEILEN}, {"Afstellen", ZEILEN}, {"Uitleg", ZEILEN}, {"Aan wal", WAL}, {"Motorboot", MOTORBOOT}, {"Altijd", OVERAL}};

int groep_van(Actie a) { return SOORT[a].groep; }
std::string actie_naam(Actie a) { return SOORT[a].naam; }
const std::string& toets_van(Actie a) { return nu()[a]; }
std::string toets_naam(Actie a) { return toets_naam(toets_van(a)); }
int toetsen_versie() { return versie; }

std::string toets_naam(const std::string& toets) {
	if (toets.empty()) return "Geen";
	for (const auto& n : NAMEN) if (toets == n[0]) return n[1];
	return toets;
}

std::vector<std::string> toetsen_van(Actie a) {
	std::vector<std::string> uit;
	if (!toets_van(a).empty()) uit.push_back(toets_van(a));
	const std::string ook = SOORT[a].ook;
	if (!ook.empty() && ook != toets_van(a) && bezet(a, ook).empty()) uit.push_back(ook);
	return uit;
}

std::vector<Actie> zet_toets(Actie a, const std::string& toets) {
	const std::string oud = toets_van(a);
	if (toets == oud || toets.empty() || toets == "Escape" || toets.find_first_of(" =") != std::string::npos) return {};
	const std::vector<Actie> anderen = bezet(a, toets);
	nu()[a] = toets;
	for (const Actie b : anderen) nu()[b] = bezet(b, oud).empty() ? oud : "";
	versie++;
	return anderen;
}

void herstel_toetsen() {
	for (size_t i = 0; i < ACTIES; i++) nu()[i] = SOORT[i].toets;
	versie++;
}

std::string toetsen_regel() {
	std::string uit;
	for (size_t i = 0; i < ACTIES; i++) if (nu()[i] != SOORT[i].toets) uit += (uit.empty() ? "" : " ") + std::string(SOORT[i].id) + "=" + nu()[i];
	return uit;
}

void lees_toetsen(const std::string& regel) {
	herstel_toetsen();
	std::istringstream woorden(regel);
	for (std::string w; woorden >> w;) {
		const size_t is = w.find('=');
		for (size_t i = 0; is != std::string::npos && i < ACTIES; i++) if (w.compare(0, is, SOORT[i].id) == 0 && w.substr(is + 1) != "Escape") nu()[i] = w.substr(is + 1);
	}
	if (!bezet(WIEL_TOETS, toets_van(WIEL_TOETS)).empty()) nu()[WIEL_TOETS] = "";      // bewaard voordat het wiel een toets had, en Tab was al voor iets anders
}

std::string met_toetsen(std::string zin, bool controller) {
	static const struct { const char* wat; Actie a; const char* pad; } LIJST[] = {{"{schoot_aan}", GROOT_AAN, "RT"}, {"{schoot_los}", GROOT_VIER, "RB"}, {"{fok_aan}", FOK_AAN, "LT"}, {"{fok_los}", FOK_VIER, "LB"},
			{"{fok_over}", FOK_OVER, "A"}, {"{opnieuw}", OPNIEUW_TOETS, "X"}, {"{groot_strijk}", HIJS_GROOT, "L3"}, {"{fok_strijk}", HIJS_FOK, "L3"},
			{"{anker}", VASTMAKEN, "L3"}, {"{oefenen}", OEFENEN, "L3"}, {"{oefen_opnieuw}", OPNIEUW_TOETS, "L3"}};
	const auto vervang = [&](const std::string& wat, const std::string& door) {
		for (size_t i = 0; (i = zin.find(wat, i)) != std::string::npos; i += door.size()) zin.replace(i, wat.size(), door);
	};
	vervang("{sturen}", controller ? "de linker stick" : toets_naam(ROER_BB) + " en " + toets_naam(ROER_SB));
	for (const auto& n : LIJST) {
		const bool wiel = std::string(n.pad) == "L3";      // strijken zit in het actiewiel
		vervang(n.wat, !controller ? toets_naam(n.a) : wiel ? "houd " + pad_naam(PAD_L3) + " vast" : pad_tekst(n.pad));
	}
	return zin;
}

}  // namespace vletspel
