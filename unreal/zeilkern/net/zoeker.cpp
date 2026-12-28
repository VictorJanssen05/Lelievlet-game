// Elke seconde "wie is er?" roepen en de antwoorden bijhouden (scripts/net/net_zoeker.gd).
#include "zoeker.h"

namespace net {

namespace {
constexpr double ELKE = 1.0, WEG_NA = 4.5;      // s
}

void Zoeker::begin(double nu) {
	stop();
	aan = roeper.open(0);
	begonnen = nu;
	vraag_t = nu;
}

void Zoeker::stop() {
	roeper.sluit();
	aan = false;
	gevonden.clear();
	vragen.clear();
	openen = {};
	ander_t = -1e9;
}

void Zoeker::ook(const std::string& adres, const std::string& bijnaam) {
	for (const Adres& a : adressen) if (a.bijnaam == bijnaam) return;
	Adres a;
	a.bijnaam = bijnaam;
	std::string ip;
	int poort = 0;
	if (lees_adres(adres, ip, poort)) a.ip = ip;
	else a.zoekt = std::async(std::launch::async, [naam = adres.substr(0, adres.find(':'))] { return zoek_ip(naam); });
	adressen.push_back(std::move(a));
}

void Zoeker::verder(double nu) {
	if (!aan) return;
	for (Adres& a : adressen) if (a.zoekt.valid() && a.zoekt.wait_for(std::chrono::seconds(0)) == std::future_status::ready) a.ip = a.zoekt.get();
	if (nu >= vraag_t) {
		vraag_t = nu + ELKE;
		vragen.push_back({nu, ++nr});
		if (vragen.size() > 8) vragen.erase(vragen.begin());
		const std::string t = vraag_briefje(nr);
		std::vector<std::string> naar = {"255.255.255.255", "127.0.0.1"};
		// ook per netwerkkaart roepen: met een VPN erbij gaat 255.255.255.255 soms de verkeerde kant op
		for (const std::string& ip : eigen_adressen()) naar.push_back(ip.substr(0, ip.rfind('.')) + ".255");
		for (const Adres& a : adressen) if (!a.ip.empty()) naar.push_back(a.ip);
		for (const std::string& ip : naar) for (int p : ZOEK_POORTEN) roeper.stuur(ip, p, t);
	}
	Roeper::Post p;
	for (int n = 0; n < 200 && roeper.haal(p); n++) {
		int welke = 0;
		bool mag = false;
		std::string huis;
		std::vector<Gevonden> spellen;
		if (openen.stand == WACHT && p.ip == openen.ip && lees_geopend(p.tekst, openen.inst.sleutel, openen.poort, openen.waarom)) {
			openen.stand = openen.poort > 0 ? GELUKT : MIS;
			continue;
		}
		if (!lees_antwoord(p.tekst, welke, huis, mag, spellen)) {
			if (const int v = briefje_versie(p.tekst); v > 0 && v != VERSIE) {
				ander = v;
				ander_t = nu;
			}
			continue;
		}
		const auto vraag = std::find_if(vragen.begin(), vragen.end(), [&](const Vraag& v) { return v.nr == welke; });
		if (vraag == vragen.end()) continue;
		for (Gevonden& g : spellen) g.ip = p.ip;
		auto v = std::find_if(gevonden.begin(), gevonden.end(), [&](const Vindplaats& w) { return w.huis == huis; });
		if (v == gevonden.end()) v = gevonden.insert(v, Vindplaats());
		for (const Adres& a : adressen) if (a.ip == p.ip) v->bijnaam = a.bijnaam;
		// antwoordt hij op meer adressen, dan houden we het eerste; op deze computer zelf gaat 127.0.0.1 voor
		if (!v->ip.empty() && v->ip != p.ip && p.ip != "127.0.0.1") continue;
		v->ip = p.ip;
		v->huis = huis;
		v->poort = p.poort;
		v->mag_openen = mag;
		v->gezien = nu;
		v->reis = nu - vraag->t;
		v->spellen = spellen;
	}
	std::erase_if(gevonden, [&](const Vindplaats& v) { return nu - v.gezien > WEG_NA; });
}

void Zoeker::open_spel(const Vindplaats& bij, const Instellingen& i, double nu) {
	openen = {};
	openen.stand = WACHT;
	openen.inst = i;
	openen.ip = bij.ip;
	openen.briefpoort = bij.poort;
	openen.tot = nu + 5.0;
}

Zoeker::Opent Zoeker::opent(double nu, std::string& ip, int& poort, std::string& waarom) {
	if (openen.stand == WACHT) {
		if (nu > openen.tot) {
			openen.stand = MIS;
			openen.waarom = "De server geeft geen antwoord. Probeer het nog eens.";
		} else if (nu >= openen.weer) {
			openen.weer = nu + 0.5;      // een briefje kan kwijtraken
			roeper.stuur(openen.ip, openen.briefpoort, open_briefje(openen.inst));
		}
	}
	const Opent uit = openen.stand;
	ip = openen.ip;
	poort = openen.poort;
	waarom = openen.waarom;
	if (uit == GELUKT || uit == MIS) openen.stand = NIETS;
	return uit;
}

}  // namespace net
