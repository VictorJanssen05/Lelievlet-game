// De regels voor naam en nummer van je eigen vlet, en wat er op zijn paspoort staat.
#include "ontvangst.h"

#include <algorithm>
#include <chrono>
#include <ctime>

namespace eigen {

const char* const NEUTRAAL = "Naamloos";

namespace {
const char* const AFGEKEURD = "Deze bootnaam is niet toegestaan. Kies een andere naam voor je vlet.";
const char* const TEKENS = "Gebruik alleen gewone letters, cijfers en spaties.";

void vervang(std::string& s, const std::string& van, const std::string& naar) {
	for (size_t i = s.find(van); i != std::string::npos; i = s.find(van, i)) s.replace(i, van.size(), naar);
}
bool goed_beslag(int b) { return b >= 0 && b < KLEUR_AANTAL; }
}

std::string nette_bootnaam(const std::string& naam) {
	std::string s = naam;
	for (const char* teken : {"\xE2\x80\x99", "\xE2\x80\x98", "`"}) vervang(s, teken, "'");
	while (!s.empty() && static_cast<unsigned char>(s.back()) <= 32) s.pop_back();
	while (!s.empty() && static_cast<unsigned char>(s.front()) <= 32) s.erase(0, 1);
	vervang(s, "  ", " ");
	return s;
}

std::string bootnaam_oordeel(const net::NaamFilter* filter, const std::string& naam) {
	const std::string s = nette_bootnaam(naam);
	const size_t lang = net::van_utf8(s).size();
	if (!filter) return lang >= 2 && lang <= NAAM_LANG ? "" : "Een naam heeft 2 tot 24 letters.";
	// het filter kent de regels voor een bijnaam; daarin mogen ook een punt en een laag streepje
	if (lang >= 2 && lang <= NAAM_LANG && s.find_first_of("._") != std::string::npos) return filter->ongepast(s) ? AFGEKEURD : TEKENS;
	const std::string o = filter->oordeel(s);
	return o.rfind("Deze bijnaam", 0) == 0 ? AFGEKEURD : o;
}

bool nummer_mag(const std::string& nummer) {
	return !nummer.empty() && nummer.size() <= 4 && std::all_of(nummer.begin(), nummer.end(), [](char c) { return c >= '0' && c <= '9'; });
}

bool ontvang(Profiel& p, const net::NaamFilter* filter, const std::string& naam, const std::string& nummer, int beslag, int plek) {
	if (p.vlet.er || !bootnaam_oordeel(filter, naam).empty() || !nummer_mag(nummer) || !goed_beslag(beslag)) return false;
	const Schade oud = p.vlet;
	p.vlet = EigenVlet();
	static_cast<Schade&>(p.vlet) = oud;
	p.vlet.er = true;
	p.vlet.naam = nette_bootnaam(naam);
	p.vlet.nummer = nummer;
	p.vlet.beslag = beslag;
	p.vlet.plek = std::clamp(plek, 0, 5);
	p.vlet.gemaakt = std::time(nullptr);
	geef_id(p);
	return true;
}

bool wijzig(Profiel& p, const net::NaamFilter* filter, const std::string& naam, const std::string& nummer, int beslag) {
	if (!p.vlet.er || !bootnaam_oordeel(filter, naam).empty() || !nummer_mag(nummer) || !goed_beslag(beslag)) return false;
	p.vlet.naam = nette_bootnaam(naam);
	p.vlet.nummer = nummer;
	p.vlet.beslag = beslag;
	p.vlet.versie++;
	return true;
}

bool naam_goed(const EigenVlet& v, const net::NaamFilter* filter) { return v.er && bootnaam_oordeel(filter, v.naam).empty(); }
std::string toon_naam(const EigenVlet& v, const net::NaamFilter* filter) { return naam_goed(v, filter) ? v.naam : NEUTRAAL; }

std::string dag_tekst(int64_t tijd) {
	const std::chrono::year_month_day d{std::chrono::floor<std::chrono::days>(std::chrono::sys_seconds{std::chrono::seconds{tijd}})};
	return std::to_string(static_cast<unsigned>(d.day())) + "-" + std::to_string(static_cast<unsigned>(d.month())) + "-" + std::to_string(static_cast<int>(d.year()));
}

std::string uren_tekst(double uren) {
	const int m = static_cast<int>(uren * 60.0);
	return m < 60 ? std::to_string(m) + " min" : std::to_string(m / 60) + " uur " + std::to_string(m % 60) + " min";
}

std::string te_doen(const EigenVlet& v) {
	std::string uit;
	const auto erbij = [&](const std::string& t) { uit += (uit.empty() ? "" : ", ") + t; };
	const size_t d = v.deuken.size(), p = v.plekken.size();
	if (d) erbij(std::to_string(d) + (d == 1 ? " deuk" : " deuken"));
	if (p) erbij(std::to_string(p) + (p == 1 ? " plek" : " plekken") + " in de lak");
	if (v.vuil > 0.35) erbij("wassen");
	return uit.empty() ? "niets" : uit;
}

}  // namespace eigen
