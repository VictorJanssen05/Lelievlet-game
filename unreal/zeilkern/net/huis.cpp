// Het vaste spel, eigen spellen van spelers en gevonden worden (scripts/net/server_main.gd en net_zoeker.gd).
#include "huis.h"

#include "../eigen/ontvangst.h"

#include <chrono>

namespace net {

namespace {
constexpr int PER_IP = 3;                 // eigen spellen tegelijk vanaf een adres; op de wifi van het clubhuis delen ze er vaak een
constexpr int BRIEFJES_PER_S = 200;
}

double seconden() { return std::chrono::duration<double>(std::chrono::steady_clock::now().time_since_epoch()).count(); }

bool Huis::begin(const Instellingen& i, bool kamers, double nu) {
	stop();
	mag_kamers = kamers;
	versie = i.spelversie;
	nummer = maak_sleutel().substr(0, 12);
	Instellingen eerste = i;
	auto s = std::make_unique<Server>(gedeeld);
	for (int k = 0; k <= KAMERS && !s->open(); k++) {
		eerste.poort = i.poort + k;
		s->begin(eerste, nu);
	}
	if (!s->open()) return false;
	spellen.push_back(std::move(s));
	for (int p : ZOEK_POORTEN) if (roeper.open(p)) break;      // lukt dat niet, dan is het spel er nog via het adres
	return true;
}

void Huis::stop() {
	for (auto& s : spellen) s->stop();
	spellen.clear();
	eigenaars.clear();
	roeper.sluit();
}

std::vector<Gevonden> Huis::lijst() const {
	std::vector<Gevonden> uit;
	for (const auto& s : spellen) {
		const Instellingen& i = s->inst;
		uit.push_back({"", i.naam, i.spelversie, i.poort, static_cast<int>(s->spelers.size()), i.hooguit, i.gebied, i.race, i.vast, i.wind, i.race && s->wedstrijd()->fase >= net::Wedloop::BEZIG});
	}
	return uit;
}

void Server::Gedeeld::neem(std::shared_ptr<const NaamFilter> f) {
	if (!f) return;
	keur = [f](const std::string& naam) { return f->oordeel(naam); };
	keur_boot = [f](const std::string& naam) { return eigen::bootnaam_oordeel(f.get(), naam); };
	ongepast = [f](const std::string& naam) { return f->ongepast(naam); };
}

Server* Huis::open_kamer(Instellingen i, double nu) {
	if (!open() || vol()) return nullptr;
	i.boten = vloot ? vloot(i.gebied) : i.boten;
	for (int k = 1; k <= KAMERS; k++) {
		i.poort = spellen.front()->inst.poort + k;
		auto s = std::make_unique<Server>(gedeeld);
		if (!s->begin(i, nu)) continue;
		spellen.push_back(std::move(s));
		if (gedeeld.noteer) gedeeld.noteer("Nieuw spel: " + i.naam);
		return spellen.back().get();
	}
	return nullptr;
}

std::string Huis::maak_kamer(Instellingen i, const std::string& ip, double nu) {
	const std::string sleutel = i.sleutel;
	int van_hem = 0;
	for (const Eigenaar& e : eigenaars) {
		if (e.sleutel == sleutel) return geopend_briefje(sleutel, e.poort, "");
		van_hem += e.ip == ip;
	}
	const auto blok = gedeeld.geblokkeerd.find(ip);
	if (blok != gedeeld.geblokkeerd.end() && nu < blok->second.tot) return geopend_briefje(sleutel, 0, "De beheerder heeft je van deze server gehaald.");
	if (i.spelversie != versie) return geopend_briefje(sleutel, 0, versie_zin(i.spelversie, versie));
	if (vol() || van_hem >= PER_IP) return geopend_briefje(sleutel, 0, "Er zijn al genoeg spellen open. Doe met een daarvan mee.");
	if (i.naam.empty() || (gedeeld.ongepast && gedeeld.ongepast(i.naam))) i.naam = i.race ? "Wedstrijd" : "Vrij zeilen";
	i.stop_als_leeg = true;
	const Server* s = open_kamer(i, nu);
	if (!s) return geopend_briefje(sleutel, 0, "Er is geen plek voor nog een spel.");
	eigenaars.push_back({sleutel, ip, s->inst.poort});
	return geopend_briefje(sleutel, s->inst.poort, "");
}

void Huis::verder(double nu) {
	for (auto& s : spellen) s->verder(nu);
	if (!spellen.empty() && !spellen.front()->open()) return stop();
	std::erase_if(spellen, [&](const auto& s) {
		if (s->open()) return false;
		std::erase_if(eigenaars, [&](const Eigenaar& e) { return e.poort == s->inst.poort; });
		return true;
	});
	if (nu - roep_t > 1.0) {
		roep_t = nu;
		roepen = 0;
	}
	Roeper::Post p;
	while (roepen < BRIEFJES_PER_S && roeper.haal(p)) {
		roepen++;
		int nr = 0;
		Instellingen i;
		if (is_vraag(p.tekst, nr)) roeper.stuur(p.ip, p.poort, antwoord_briefje(nr, nummer, mag_kamers, lijst()));
		else if (mag_kamers && lees_open(p.tekst, i)) roeper.stuur(p.ip, p.poort, maak_kamer(i, p.ip, nu));
	}
}

bool Gastheer::start(const Instellingen& i, int& poort, std::shared_ptr<const NaamFilter> filter) {
	stop();
	huis.gedeeld = {};
	huis.gedeeld.neem(std::move(filter));
	if (!huis.begin(i, false, seconden())) return false;
	poort = huis.spellen.front()->inst.poort;
	klaar = false;
	loopt = true;
	draad = std::thread([this] {
		while (!klaar && huis.open()) {
			huis.verder(seconden());
			std::this_thread::sleep_for(std::chrono::milliseconds(4));
		}
		huis.stop();
		loopt = false;
	});
	return true;
}

void Gastheer::stop() {
	klaar = true;
	if (draad.joinable()) draad.join();
}

}  // namespace net
