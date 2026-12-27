// De losse server van samen zeilen, voor een computer die altijd aanstaat zoals die in het clubhuis: een vast spel, en spelers kunnen er zelf
// spellen bij openen. Zonder beeld en zonder Unreal. Bouwen: zeilkern/net/server.sh. Instellingen staan in server.txt naast het programma.
//   lelievlet-server [map met server.txt en naamfilter/]
#include <algorithm>
#include <atomic>
#include <csignal>
#include <cstdio>
#include <cstdlib>
#include <ctime>
#include <filesystem>
#include <fstream>
#include <iterator>
#include <map>
#include <sstream>
#include <thread>

#include "../spel/gebied.h"
#include "huis.h"

namespace {
namespace fs = std::filesystem;
std::atomic<bool> stop{false};
constexpr const char* UITLEG =
		"# Instellingen van de server. Na een wijziging de server opnieuw starten.\n"
		"naam = Clubhuis\n"
		"# plas of harderhaven\n"
		"kaart = plas\n"
		"# windkracht 2 tot 6, en de graden waar de wind vandaan komt (225 is zuidwest)\n"
		"wind = 3\n"
		"richting = 225\n"
		"spelers = 8\n"
		"# mogen spelers zelf een spel openen op deze server: ja of nee\n"
		"eigen_spellen = ja\n";

std::string lees(const fs::path& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream t;
	t << f.rdbuf();
	return t.str();
}

/// naam = waarde per regel; # is commentaar.
std::map<std::string, std::string> lees_keuzes(const std::string& tekst) {
	std::map<std::string, std::string> uit;
	const auto kaal = [](const std::string& s) {
		const size_t a = s.find_first_not_of(" \t\r"), z = s.find_last_not_of(" \t\r");
		return a == std::string::npos ? std::string() : s.substr(a, z - a + 1);
	};
	std::istringstream in(tekst);
	for (std::string r; std::getline(in, r);) {
		const size_t is = r.find('=');
		if (is != std::string::npos && kaal(r)[0] != '#') uit[kaal(r.substr(0, is))] = kaal(r.substr(is + 1));
	}
	return uit;
}
}

int main(int n, char** arg) {
	const fs::path map = n > 1 ? fs::path(arg[1]) : fs::absolute(arg[0]).parent_path();
	if (!fs::exists(map / "server.txt")) std::ofstream(map / "server.txt", std::ios::binary) << UITLEG;
	auto keus = lees_keuzes(lees(map / "server.txt"));
	const auto getal = [&](const char* naam, double anders, double laag, double hoog) { return std::clamp(keus.count(naam) ? std::atof(keus[naam].c_str()) : anders, laag, hoog); };

	std::ofstream logboek(map / "logboek.txt", std::ios::app);
	const auto noteer = [&](const std::string& zin) {
		const std::time_t t = std::time(nullptr);
		char klok[32];
		std::strftime(klok, sizeof klok, "%Y-%m-%d %H:%M:%S", std::localtime(&t));
		std::printf("%s  %s\n", klok, zin.c_str());
		std::fflush(stdout);
		logboek << klok << "  " << zin << std::endl;
	};

	const auto filter = std::make_shared<net::NaamFilter>();
	const std::string mist = filter->laad([&](const char* naam) { return lees(map / naam); }, lees(map / "eigen_woorden.txt"));
	if (!mist.empty()) noteer("Let op: " + mist + " ontbreekt, het namenfilter werkt niet goed");

	net::Huis huis;
	huis.gedeeld.neem(filter);
	huis.gedeeld.noteer = noteer;
	huis.vloot = [](int gebied) { return gebied >= 0 && gebied < static_cast<int>(std::size(vletspel::GEBIEDEN)) ? vletspel::GEBIEDEN[gebied].vloot->aantal : 1; };
	net::Instellingen i;
	i.naam = keus.count("naam") && !keus["naam"].empty() ? keus["naam"] : "Clubhuis";
	i.spelversie = net::SPELVERSIE;
	i.gebied = keus["kaart"] == "harderhaven" ? 1 : 0;
	i.boten = huis.vloot(i.gebied);
	i.hooguit = static_cast<int>(getal("spelers", net::MAX_SPELERS, 1, net::MAX_SPELERS));
	i.wind = {getal("wind", 3.0, 1.0, 8.0), getal("richting", 225.0, 0.0, 360.0)};
	i.vast = true;
	if (!huis.begin(i, keus["eigen_spellen"] != "nee", net::seconden())) {
		noteer("De server kan niet starten: de poort is al in gebruik");
		return 1;
	}
	noteer("De server staat aan: " + i.naam + ", poort " + std::to_string(huis.spellen.front()->inst.poort));
	for (const std::string& a : net::eigen_adressen()) noteer("Adres: " + a);
	std::signal(SIGINT, [](int) { stop = true; });
	std::signal(SIGTERM, [](int) { stop = true; });
	while (!stop && huis.open()) {
		huis.verder(net::seconden());
		const bool leeg = std::all_of(huis.spellen.begin(), huis.spellen.end(), [](const auto& s) { return s->spelers.empty(); });
		std::this_thread::sleep_for(std::chrono::milliseconds(leeg ? 20 : 4));
	}
	noteer("De server gaat uit");
	huis.stop();
	return 0;
}
