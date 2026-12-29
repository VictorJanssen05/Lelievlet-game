// Wat de beheerder kan doen. Wat hij ziet staat in beheer_stand.cpp.
#include "beheer_daden.h"

#include <algorithm>
#include <cmath>
#include <iterator>
#include <sstream>

#include "../spel/gebied.h"
#include "beheer_lezen.h"

namespace server {

namespace {
constexpr int MAX_BLOK = 24 * 60;      // minuten
constexpr size_t WOORD_MIN = 3, WOORD_MAX = 30, BERICHT_MAX = 200;

/// Een wedstrijd ligt altijd op de plas, want daar zijn de banen.
int gebied_van(const Json& d, bool race) { return race ? 0 : static_cast<int>(getal(d, "gebied", 0, 0, std::size(vletspel::GEBIEDEN) - 1)); }
}

bool BeheerDaden::begin(int poort, double nu) {
	keuzes = Keuzes::laad(map);
	const std::string bewaard = lees_bestand(map / "beheer.json");
	gegevens = Json::parse(bewaard, nullptr, false);
	if (!gegevens.is_object()) gegevens = Json::object();
	laad_filter();
	huis.gedeeld.noteer = [this](const std::string& zin) { noteer(zin); };
	huis.vloot = [](int gebied) { return gebied >= 0 && gebied < static_cast<int>(std::size(vletspel::GEBIEDEN)) ? vletspel::GEBIEDEN[gebied].vloot->aantal : 1; };
	net::Instellingen i;
	i.naam = keuzes.naam;
	i.spelversie = net::SPELVERSIE;
	i.poort = poort;
	i.gebied = keuzes.gebied;
	i.boten = huis.vloot(i.gebied);
	i.hooguit = keuzes.spelers;
	i.wind = keuzes.wind;
	i.vast = true;
	if (!huis.begin(i, keuzes.eigen_spellen, nu)) return false;
	open_vaste(nu);
	return true;
}

void BeheerDaden::laad_filter() {
	const auto filter = std::make_shared<net::NaamFilter>();
	const std::string mist = filter->laad([&](const char* naam) { return lees_bestand(map / naam); }, lees_bestand(map / "eigen_woorden.txt"));
	if (!mist.empty()) noteer("Let op: " + mist + " ontbreekt, het namenfilter werkt niet goed");
	huis.gedeeld.neem(filter);
}

bool BeheerDaden::bewaar() {
	if (schrijf_bestand(map / "beheer.json", gegevens.dump(1, '\t', false, Json::error_handler_t::replace) + "\n")) return true;
	noteer("Let op: beheer.json kan niet worden opgeslagen");
	return false;
}

std::string BeheerDaden::doe(const Json& d, double nu) {
	if (!d.is_object()) return "Dat kan niet.";
	const std::string wat = tekst(d, "doe");
	if (wat == "server") return server_aan(d);
	if (wat == "woord_erbij" || wat == "woord_weg") return woord(tekst(d, "woord"), wat == "woord_erbij");
	if (wat == "nieuw_spel") {
		if (!open_spel(d, nu)) return "Er is geen plek voor nog een spel. Sluit er eerst een.";
		bewaar_vaste();
		return "";
	}
	if (wat == "toelaten") {
		huis.gedeeld.geblokkeerd.erase(tekst(d, "ip"));
		return "";
	}
	if (wat == "bericht" && !d.contains("spel")) {
		for (const auto& s : huis.spellen) met_spel(*s, wat, d, nu);
		return "";
	}
	const int poort = static_cast<int>(getal(d, "spel", -1, -1, 65535));
	const auto s = std::find_if(huis.spellen.begin(), huis.spellen.end(), [&](const auto& k) { return k->inst.poort == poort && k->open() && !k->gaat_dicht(); });
	if (s == huis.spellen.end()) return "Dat spel is er niet meer.";
	if (!d.contains("speler")) return met_spel(**s, wat, d, nu);
	const int id = static_cast<int>(getal(d, "speler", 0, 0, 255));
	if (std::none_of((*s)->spelers.begin(), (*s)->spelers.end(), [&](const net::Speler& p) { return p.id == id; })) return "Die speler is al weg.";
	return met_speler(**s, id, wat, d, nu);
}

std::string BeheerDaden::met_speler(net::Server& s, int id, const std::string& wat, const Json& d, double nu) {
	if (wat == "bericht") {
		const std::string zin = net::nette_tekst(tekst(d, "tekst"), BERICHT_MAX);
		if (zin.empty()) return "Vul een bericht in.";
		s.zeg(id, "Beheerder: " + zin);
	} else if (wat == "hernoem") {
		const std::string naam = net::nette_tekst(tekst(d, "naam"), net::NAAM_MAX);
		if (naam.empty()) return "Vul een naam in.";
		s.hernoem(id, naam);
	} else if (wat == "bootnaam_af") {
		if (!s.keur_bootnaam_af(id)) return "Die bootnaam is er niet meer.";
	} else if (wat == "weg") s.stuur_weg(id, getal(d, "minuten", 0, 0, MAX_BLOK), nu);
	else return "Dat kan niet.";
	return "";
}

std::string BeheerDaden::met_spel(net::Server& s, const std::string& wat, const Json& d, double nu) {
	const bool hoofd = &s == huis.spellen.front().get();
	if (wat == "bericht") return met_speler(s, 0, wat, d, nu);
	if (wat == "spel") return pas_aan(s, d);
	if (wat == "race") return race(s, d);
	if (wat == "motorboot") return s.naar_huis(static_cast<int>(getal(d, "nr", -1, -1, net::MOTORBOTEN - 1))) ? "" : "Er vaart nu iemand in die boot.";
	if (wat != "sluit") return "Dat kan niet.";
	if (hoofd) return "Het hoofdspel blijft altijd open.";
	s.sluit(nu);
	noteer(s.inst.naam + " is gesloten");
	bewaar_vaste();
	return "";
}

std::string BeheerDaden::pas_aan(net::Server& s, const Json& d) {
	const bool hoofd = &s == huis.spellen.front().get();
	const std::string naam = net::nette_tekst(tekst(d, "naam"), net::SPELNAAM_MAX);
	if (!naam.empty()) s.inst.naam = naam;
	s.inst.hooguit = static_cast<int>(getal(d, "max", s.inst.hooguit, 1, net::MAX_SPELERS));
	if (!hoofd) s.inst.stop_als_leeg = !ja(d, "blijft", !s.inst.stop_als_leeg);
	const net::Wind w{getal(d, "wind", s.wind().bft, 1.0, net::HARDSTE_WIND), getal(d, "wind_van", s.wind().van, 0.0, 360.0)};
	if (std::fabs(w.bft - s.wind().bft) > 0.01 || std::fabs(w.van - s.wind().van) > 0.01) s.zet_wind(w);
	if (!hoofd) {
		bewaar_vaste();
		return "";
	}
	keuzes.naam = s.inst.naam;
	keuzes.spelers = s.inst.hooguit;
	keuzes.wind = s.gewone_wind();
	return keuzes.bewaar(map) ? "" : "Het werkt nu wel, maar opslaan in server.txt lukt niet.";
}

std::string BeheerDaden::race(net::Server& s, const Json& d) {
	const net::Wedloop* w = s.wedstrijd();
	if (!w) return "Dit spel is geen wedstrijd.";
	if (ja(d, "opnieuw", false)) s.wens({net::Wens::RACE_OPNIEUW, 0, 0.0, 0.0, 0});
	else if (ja(d, "start", false)) s.wens({net::Wens::RACE_START, 0, 0.0, 0.0, 0});
	else {
		s.wens({net::Wens::RACE_KEUS, static_cast<int>(getal(d, "baan", w->soort, 0, net::WedloopLeider::BANEN - 1)), getal(d, "aftellen", w->aftellen, 10, 600), ja(d, "zelf_start", w->zelf_start) ? 1.0 : 0.0, 0});
		bewaar_vaste();
	}
	return "";
}

bool BeheerDaden::open_spel(const Json& d, double nu) {
	net::Instellingen i;
	i.race = ja(d, "race", false);
	i.naam = net::nette_tekst(tekst(d, "naam"), net::SPELNAAM_MAX);
	if (i.naam.empty()) i.naam = i.race ? "Wedstrijd" : "Vrij zeilen";
	i.spelversie = net::SPELVERSIE;
	i.gebied = gebied_van(d, i.race);
	i.hooguit = static_cast<int>(getal(d, "max", net::MAX_SPELERS, 1, net::MAX_SPELERS));
	i.wind = {getal(d, "wind", 3.0, 1.0, net::HARDSTE_WIND), getal(d, "wind_van", 225.0, 0.0, 360.0)};
	i.keus.soort = static_cast<int>(getal(d, "baan", 0, 0, net::WedloopLeider::BANEN - 1));
	i.keus.aftellen = static_cast<int>(getal(d, "aftellen", 60, 10, 600));
	i.keus.zelf_start = ja(d, "zelf_start", true);
	i.stop_als_leeg = !ja(d, "blijft", false);
	return huis.open_kamer(i, nu) != nullptr;
}

std::string BeheerDaden::server_aan(const Json& d) {
	keuzes.eigen_spellen = ja(d, "eigen_spellen", keuzes.eigen_spellen);
	huis.zet_kamers(keuzes.eigen_spellen);
	return keuzes.bewaar(map) ? "" : "Het werkt nu wel, maar opslaan in server.txt lukt niet.";
}

// ---- spellen die altijd open blijven: na een herstart van de server staan ze er weer ----

void BeheerDaden::open_vaste(double nu) {
	const Json lijst = gegevens.value("spellen", Json::array());
	for (const Json& d : lijst) if (d.is_object() && !open_spel(d, nu)) noteer("Let op: een vast spel kon niet open, alle poorten zijn bezet");
}

void BeheerDaden::bewaar_vaste() {
	Json lijst = Json::array();
	for (const auto& s : huis.spellen) {
		const net::Instellingen& i = s->inst;
		if (s == huis.spellen.front() || i.stop_als_leeg) continue;
		Json d = {{"naam", i.naam}, {"gebied", i.gebied}, {"race", i.race}, {"max", i.hooguit}, {"wind", s->gewone_wind().bft}, {"wind_van", s->gewone_wind().van}, {"blijft", true}};
		if (const net::Wedloop* w = s->wedstrijd()) d.update({{"baan", w->soort}, {"aftellen", w->aftellen}, {"zelf_start", w->zelf_start}});
		lijst.push_back(d);
	}
	if (gegevens.value("spellen", Json::array()) == lijst) return;
	gegevens["spellen"] = lijst;
	bewaar();
}

// ---- eigen verboden woorden: eigen_woorden.txt, een per regel ----

std::vector<std::string> BeheerDaden::woorden() const {
	std::vector<std::string> uit;
	std::istringstream in(lees_bestand(map / "eigen_woorden.txt"));
	for (std::string r; std::getline(in, r);) {
		r = net::nette_tekst(r, WOORD_MAX);
		if (!r.empty() && r[0] != '#') uit.push_back(r);
	}
	return uit;
}

std::string BeheerDaden::woord(const std::string& w, bool erbij) {
	std::string nieuw = net::nette_tekst(w, WOORD_MAX);
	std::erase_if(nieuw, [](char c) { return c == ';' || c == '#' || c == ' '; });      // die betekenen iets in het bestand
	if (erbij && nieuw.size() < WOORD_MIN) return "Een woord heeft minstens 3 letters.";
	std::vector<std::string> alle = woorden();
	std::erase(alle, erbij ? nieuw : w);
	if (erbij) alle.push_back(nieuw);
	std::string bestand = "# Woorden die op deze server niet in een naam mogen, een per regel.\n";
	for (const std::string& r : alle) bestand += r + "\n";
	if (!schrijf_bestand(map / "eigen_woorden.txt", bestand)) return "Opslaan lukt niet.";
	laad_filter();
	if (erbij) for (const auto& s : huis.spellen) s->keur_opnieuw();
	return "";
}

}  // namespace server
