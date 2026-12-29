// server.txt lezen en bijwerken.
#include "keuzes.h"

#include <algorithm>
#include <cmath>
#include <cstdlib>
#include <fstream>
#include <sstream>

namespace server {

namespace {
namespace fs = std::filesystem;
constexpr const char* UITLEG =
		"# Instellingen van de server. Na een wijziging in dit bestand de server opnieuw starten.\n"
		"naam = Clubhuis\n"
		"# plas of harderhaven\n"
		"kaart = plas\n"
		"# windkracht 2 tot 6, en de graden waar de wind vandaan komt (225 is zuidwest)\n"
		"wind = 3\n"
		"richting = 225\n"
		"spelers = 8\n"
		"# mogen spelers zelf een spel openen op deze server: ja of nee\n"
		"eigen_spellen = ja\n"
		"# de beheerpagina, alleen te openen op het eigen netwerk; 0 is geen pagina\n"
		"beheer_poort = 48793\n";

std::string kaal(const std::string& s) {
	const size_t a = s.find_first_not_of(" \t\r"), z = s.find_last_not_of(" \t\r");
	return a == std::string::npos ? std::string() : s.substr(a, z - a + 1);
}

/// De naam voor het is-teken, of leeg bij commentaar en lege regels.
std::string sleutel_van(const std::string& regel) {
	const size_t is = regel.find('=');
	const std::string k = is == std::string::npos ? "" : kaal(regel.substr(0, is));
	return !k.empty() && k[0] == '#' ? "" : k;
}

std::string getal(double v) {
	std::ostringstream t;
	t << v;
	return t.str();
}
}

std::string lees_bestand(const fs::path& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream t;
	t << f.rdbuf();
	return t.str();
}

bool schrijf_bestand(const fs::path& pad, const std::string& tekst) {
	fs::path naast = pad;
	naast += ".nieuw";
	{
		std::ofstream f(naast, std::ios::binary | std::ios::trunc);
		std::error_code mag;
		fs::permissions(naast, fs::perms::owner_read | fs::perms::owner_write, mag);      // in beheer.json staat de code
		f << tekst;
		f.close();
		if (!f) return false;
	}
	std::error_code fout;
	fs::rename(naast, pad, fout);
	return !fout;
}

std::map<std::string, std::string> lees_regels(const std::string& tekst) {
	std::map<std::string, std::string> uit;
	std::istringstream in(tekst);
	for (std::string r; std::getline(in, r);) {
		const std::string k = sleutel_van(r);
		if (!k.empty()) uit[k] = kaal(r.substr(r.find('=') + 1));
	}
	return uit;
}

std::string met_regels(const std::string& tekst, std::map<std::string, std::string> waarden) {
	std::string uit;
	std::istringstream in(tekst);
	for (std::string r; std::getline(in, r);) {
		const auto w = waarden.find(sleutel_van(r));
		if (w != waarden.end()) {
			r = w->first + " = " + w->second;
			waarden.erase(w);
		}
		uit += r + "\n";
	}
	for (const auto& [k, v] : waarden) uit += k + " = " + v + "\n";
	return uit;
}

Keuzes Keuzes::laad(const fs::path& map) {
	if (!fs::exists(map / "server.txt")) schrijf_bestand(map / "server.txt", UITLEG);
	const auto r = lees_regels(lees_bestand(map / "server.txt"));
	const auto getal_van = [&](const char* k, double anders, double laag, double hoog) {
		const auto i = r.find(k);
		const double v = i == r.end() || i->second.empty() ? anders : std::atof(i->second.c_str());
		return std::isfinite(v) ? std::clamp(v, laag, hoog) : anders;
	};
	const auto tekst_van = [&](const char* k) {
		const auto i = r.find(k);
		return i == r.end() ? std::string() : i->second;
	};
	Keuzes k;
	const std::string naam = net::nette_tekst(tekst_van("naam"), net::SPELNAAM_MAX);
	if (!naam.empty()) k.naam = naam;
	k.gebied = tekst_van("kaart") == "harderhaven" ? 1 : 0;
	k.spelers = static_cast<int>(getal_van("spelers", k.spelers, 1, net::MAX_SPELERS));
	k.wind = {getal_van("wind", k.wind.bft, 1.0, net::HARDSTE_WIND), getal_van("richting", k.wind.van, 0.0, 360.0)};
	k.eigen_spellen = tekst_van("eigen_spellen") != "nee";
	k.beheer_poort = static_cast<int>(getal_van("beheer_poort", k.beheer_poort, 0, 65535));
	return k;
}

bool Keuzes::bewaar(const fs::path& map) const {
	return schrijf_bestand(map / "server.txt", met_regels(lees_bestand(map / "server.txt"), {
		{"naam", naam}, {"spelers", std::to_string(spelers)}, {"wind", getal(wind.bft)}, {"richting", getal(wind.van)}, {"eigen_spellen", eigen_spellen ? "ja" : "nee"}}));
}

}  // namespace server
