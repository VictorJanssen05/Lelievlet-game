// De losse server van samen zeilen, voor een computer die altijd aanstaat zoals die in het clubhuis: een vast spel, en spelers kunnen er zelf
// spellen bij openen. Zonder beeld en zonder Unreal. Bouwen: server.sh. Instellingen staan in server.txt naast het programma (keuzes.h).
//   lelievlet-server [map met server.txt, naamfilter/ en pagina/]
#include <algorithm>
#include <atomic>
#include <csignal>
#include <cstdio>

#include "beheer_web.h"

namespace {
std::atomic<bool> uit{false};
}

int main(int n, char** arg) {
	const std::filesystem::path map = n > 1 ? std::filesystem::path(arg[1]) : std::filesystem::absolute(arg[0]).parent_path();
	net::Huis huis;
	std::mutex slot;
	server::BeheerDaden daden(huis, map);
	if (!daden.begin(net::POORT, net::seconden())) {
		daden.noteer("De server kan niet starten: de poort is al in gebruik");
		return 1;
	}
	daden.noteer("De server staat aan: " + daden.keuzes.naam + ", poort " + std::to_string(huis.spellen.front()->inst.poort));
	server::BeheerWeb web(daden, slot, map / "pagina");
	const int poort = daden.keuzes.beheer_poort;
	const bool pagina = poort > 0 && web.begin(poort);
	if (poort > 0 && !pagina) daden.noteer("De beheerpagina werkt niet: poort " + std::to_string(poort) + " is al in gebruik");
	for (const std::string& a : net::eigen_adressen()) std::printf("Adres: %s%s\n", a.c_str(), pagina ? ("   beheerpagina: http://" + a + ":" + std::to_string(poort)).c_str() : "");
	if (pagina) std::printf("Code voor de beheerpagina: %s\n", web.code().c_str());      // alleen hier en in beheer.json, niet in het logboek
	std::fflush(stdout);

	std::signal(SIGINT, [](int) { uit = true; });
	std::signal(SIGTERM, [](int) { uit = true; });
	bool open = true;
	while (!uit && open) {
		bool leeg = true;
		{
			const std::lock_guard vast(slot);
			huis.verder(net::seconden());
			open = huis.open();
			for (const auto& s : huis.spellen) leeg = leeg && s->spelers.empty();
		}
		std::this_thread::sleep_for(std::chrono::milliseconds(leeg ? 20 : 4));
	}
	web.stop();
	daden.noteer("De server gaat uit");
	huis.stop();
	return 0;
}
