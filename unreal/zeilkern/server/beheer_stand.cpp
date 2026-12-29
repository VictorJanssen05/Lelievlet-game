// Wat de beheerder ziet: spellen, spelers, geblokkeerde spelers en wat er gebeurde.
#include <cstdio>
#include <ctime>
#include <fstream>

#include "../boten/vloot.h"
#include "../spel/gebied.h"
#include "beheer_daden.h"

namespace server {

namespace {
constexpr size_t LOGBOEK = 200;      // regels op de pagina
/// De motorboten per gebied, in de volgorde van motorboot_beeld.json (test_beheer.cpp kijkt dat na).
const std::vector<std::string> MOTORBOOT[] = {{"RIB", "Baldur", "Thor", "Avontuur", "Jeugdbestuur", "Aphrodite"}, {"RIB", "Baldur", "Whaly", "Animal"}};
constexpr const char* EXTRA = "RIB";      // wat erna komt zijn extra RIB's

int geheel(double v) { return static_cast<int>(std::lround(v)); }
}

const std::vector<std::string>& motorboten_van(int gebied) {
	static const std::vector<std::string> geen;
	return gebied >= 0 && gebied < static_cast<int>(std::size(MOTORBOOT)) ? MOTORBOOT[gebied] : geen;
}

void BeheerDaden::noteer(const std::string& zin) {
	const std::time_t t = std::time(nullptr);
	char klok[32];
	std::strftime(klok, sizeof klok, "%Y-%m-%d %H:%M:%S", std::localtime(&t));
	std::printf("%s  %s\n", klok, zin.c_str());
	std::fflush(stdout);
	std::ofstream(map / "logboek.txt", std::ios::app) << klok << "  " << zin << "\n";
	logboek.push_front({std::string(klok).substr(11, 5), zin});
	if (logboek.size() > LOGBOEK) logboek.pop_back();
}

Json BeheerDaden::stand(double nu) {
	Json spellen = Json::array(), blok = Json::array(), log = Json::array(), gebieden = Json::array();
	for (const auto& s : huis.spellen) if (s->open() && !s->gaat_dicht()) spellen.push_back(toon_spel(*s, nu));
	std::erase_if(huis.gedeeld.geblokkeerd, [&](const auto& b) { return b.second.tot <= nu; });
	for (const auto& [ip, b] : huis.gedeeld.geblokkeerd) blok.push_back({{"ip", ip}, {"naam", b.naam}, {"minuten", static_cast<int>(std::ceil((b.tot - nu) / 60.0))}});
	for (const Regel& r : logboek) log.push_back({r.klok, r.zin});
	for (const vletspel::Startplek& p : vletspel::STARTPLEKKEN)
		if (p.gebied == static_cast<int>(gebieden.size())) gebieden.push_back(p.naam);      // de eerste startplek heet naar het gebied
	return {{"server", {{"naam", keuzes.naam}, {"eigen_spellen", keuzes.eigen_spellen}}}, {"versie", net::SPELVERSIE}, {"spellen", spellen}, {"vol", huis.vol()}, {"blok", blok},
		{"log", log}, {"woorden", woorden()}, {"gebieden", gebieden}, {"max", net::MAX_SPELERS}, {"kamers", net::KAMERS}, {"naam_max", net::NAAM_MAX}, {"spelnaam_max", net::SPELNAAM_MAX}};
}

Json BeheerDaden::toon_spel(const net::Server& s, double nu) const {
	const net::Instellingen& i = s.inst;
	Json spelers = Json::array(), weg = Json::array();
	for (const net::Speler& p : s.spelers) spelers.push_back(toon_speler(s, p, nu));
	const auto& namen = motorboten_van(i.gebied);
	for (size_t n = 0; n < static_cast<size_t>(net::MOTORBOTEN); n++)
		if (s.motorboten()[n].bekend && s.motorboten()[n].rekent == 0) weg.push_back({{"nr", n}, {"naam", n < namen.size() ? namen[n] : EXTRA}});
	Json uit = {{"poort", i.poort}, {"hoofd", &s == huis.spellen.front().get()}, {"naam", i.naam}, {"gebied", i.gebied}, {"blijft", !i.stop_als_leeg}, {"max", i.hooguit},
		{"wind", geheel(i.wind.bft)}, {"wind_van", geheel(i.wind.van) % 360}, {"spelers", spelers}, {"motorboten_weg", weg}};
	if (const net::Wedloop* w = s.wedstrijd()) {
		Json uitslag = Json::array();
		if (w->fase == net::Wedloop::UITSLAG) for (const auto& v : w->vaarders) uitslag.push_back({{"naam", v.naam}, {"tijd", v.tijd}});
		uit["race"] = {{"fase", static_cast<int>(w->fase)}, {"baan", w->soort}, {"aftellen", w->aftellen}, {"zelf_start", w->zelf_start},
			{"klok", w->fase == net::Wedloop::WACHT ? 0 : geheel(s.tijd(nu) - w->start_t)}, {"uitslag", uitslag}};
	}
	return uit;
}

Json BeheerDaden::toon_speler(const net::Server& s, const net::Speler& p, double nu) const {
	std::string waar = "komt net binnen";
	if (const net::Staat* t = s.staat_van(p.id)) {
		const auto& namen = motorboten_van(s.inst.gebied);
		if (t->motor >= 0) waar = "vaart in de " + (t->motor < static_cast<int>(namen.size()) ? namen[static_cast<size_t>(t->motor)] : std::string(EXTRA));
		else if (t->te_voet) waar = "loopt rond";
		else waar = t->boot.vast ? "ligt vast" : "vaart";
	}
	const int gebied = s.inst.gebied < static_cast<int>(std::size(vletspel::GEBIEDEN)) ? s.inst.gebied : 0;      // een speler vraagt het gebied zelf aan
	const boten::Vloot& vloot = *vletspel::GEBIEDEN[gebied].vloot;
	const net::Server::Eigen* eigen = s.eigen_vlet(p.id);
	return {{"id", p.id}, {"naam", p.naam}, {"bootnaam", eigen ? eigen->naam : ""}, {"bootnaam_af", eigen && eigen->verborgen}, {"waar", waar}, {"host", p.beheerder}, {"minuten", static_cast<int>((nu - s.binnen_sinds(p.id)) / 60.0)},
		{"boot", p.boot >= 0 && p.boot < vloot.aantal ? vloot[p.boot].naam : ""}};
}

}  // namespace server
