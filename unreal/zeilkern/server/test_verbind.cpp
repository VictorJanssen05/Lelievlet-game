// Proef: verbindt met een echte server zoals het spel dat doet.  verbind <ip> <poort> [zoek]
#include <cstdio>
#include <cstdlib>
#include <string>
#include <thread>
#include "net/huis.h"
#include "net/klant.h"
#include "net/zoeker.h"
using namespace net;
int fouten = 0;
void ok(bool g, const std::string& w) { std::printf("%s  %s\n", g ? "PASS" : "FAIL", w.c_str()); std::fflush(stdout); fouten += !g; }
int main(int n, char** a) {
	if (n < 3) return 2;
	const std::string ip = a[1]; const int poort = std::atoi(a[2]);
	if (n > 3) {
		Zoeker z; z.begin(seconden()); if (std::string(a[3]) == "ook") z.ook(ip, "Clubhuis via internet"); bool er = false;
		for (double e = seconden() + 8; seconden() < e && !er; std::this_thread::sleep_for(std::chrono::milliseconds(5))) {
			z.verder(seconden());
			for (auto& v : z.gevonden) for (auto& g : v.spellen) { if (std::string(a[3]) == "ook" && v.ip != ip) continue; std::printf("gevonden: %s, %s (%s)\n", v.ip.c_str(), g.naam.c_str(), v.bijnaam.c_str()); er = true; }
		}
		ok(er, "zoeken op het netwerk vindt de server"); z.stop();
	}
	Klant k[2];
	for (int i = 0; i < 2; i++) { Hallo h; h.spelversie = SPELVERSIE; h.naam = i ? "Proef B" : "Proef A"; h.boot = i; h.sleutel = i ? "proef-b" : "proef-a"; ok(k[i].verbind(ip, poort, h, seconden()), "verbinden begint"); }
	double e = seconden() + 10;
	auto stap = [&] { const double nu = seconden(); for (auto& c : k) { c.verder(nu); if (c.stand == Klant::BINNEN && c.klok_klaar()) { Staat s; s.t = c.klok(nu); s.boot.x = &c == k ? 10 : 20; s.boot.z = 5; c.stuur(s, nu); } } std::this_thread::sleep_for(std::chrono::milliseconds(4)); };
	while (seconden() < e && !(k[0].stand == Klant::BINNEN && k[1].stand == Klant::BINNEN)) stap();
	for (auto& c : k) ok(c.stand == Klant::BINNEN, "speler is binnen " + c.waarom);
	bool ziet = false; Staat s;
	for (e = seconden() + 6; seconden() < e && !ziet;) { stap(); if (k[1].ik()) ziet = k[0].toen(k[1].ik()->id, k[0].klok(seconden()) - 0.15, s) && s.boot.x > 19 && s.boot.x < 21; }
	ok(ziet, "speler A ziet de boot van speler B op de goede plek");
	for (auto& c : k) c.stop();
	return fouten ? 1 : 0;
}
