// De beheerpagina zonder browser: inloggen, kijken en elke opdracht, met twee spelers op de server.
//   test_beheer <map van server.sh> <map van het spel> [kijken]      kijken: laat hem een kwartier staan op http://127.0.0.1:48993
#include <atomic>
#include <cstdio>
#include <httplib/httplib.h>

#include "../net/klant.h"
#include "../spel/gebied.h"
#include "beheer_web.h"

using namespace server;

namespace {
constexpr int SPEL = 48910, WEB = 48993;
int fouten = 0;
void ok(bool goed, const std::string& wat) {
	std::printf("%s  %s\n", goed ? "PASS" : "FAIL", wat.c_str());
	fouten += !goed;
}

/// De server op zijn eigen draad, zoals in server_main.cpp.
struct Proef {
	net::Huis huis;
	std::mutex slot;
	BeheerDaden daden;
	BeheerWeb web;
	std::atomic<bool> klaar{false};
	std::thread draad;
	bool goed = false;
	std::filesystem::path map;
	explicit Proef(const std::filesystem::path& m) : daden(huis, m), web(daden, slot, m / "pagina"), map(m) {
		goed = daden.begin(SPEL, net::seconden()) && web.begin(WEB);
		draad = std::thread([this] {
			while (!klaar) {
				{
					const std::lock_guard vast(slot);
					huis.verder(net::seconden());
				}
				std::this_thread::sleep_for(std::chrono::milliseconds(4));
			}
		});
	}
	~Proef() {
		klaar = true;
		draad.join();
		web.stop();
		huis.stop();
	}
};

/// Een ingelogde browser.
struct Browser {
	httplib::Client lijn{"127.0.0.1", WEB};
	httplib::Headers kop{{"X-Lelievlet", "beheer"}};
	int status = 0;
	Json post(const char* pad, const Json& d) {
		const auto r = lijn.Post(pad, kop, d.dump(), "application/json");
		status = r ? r->status : 0;
		if (r && r->has_header("Set-Cookie")) {
			const std::string k = r->get_header_value("Set-Cookie");
			kop.erase("Cookie");
			kop.emplace("Cookie", k.substr(0, k.find(';')));
		}
		return r ? Json::parse(r->body, nullptr, false) : Json();
	}
	Json stand() {
		const auto r = lijn.Get("/api/stand", kop);
		status = r ? r->status : 0;
		return r ? Json::parse(r->body, nullptr, false) : Json();
	}
	/// Leeg als het lukte, anders wat de pagina laat zien.
	std::string doe(const Json& d) {
		const Json a = post("/api/doe", d);
		return a.is_object() ? tekst_van(a) : "geen antwoord";
	}
	static std::string tekst_van(const Json& a) { return a.value("fout", std::string()); }
};

struct Zeiler {
	net::Klant k;
	double x;
	std::vector<std::string> zinnen;
	bool te_voet = false;
	net::Pas pas;
	Zeiler(const std::string& naam, int boot, int poort, double waar) : x(waar) {
		net::Hallo h;
		h.spelversie = net::SPELVERSIE;
		h.naam = naam;
		h.boot = boot;
		k.verbind("127.0.0.1", poort, h, net::seconden());
	}
	void stap() {
		const double nu = net::seconden();
		k.verder(nu);
		if (!k.klok_klaar()) return;
		net::Staat s;
		s.t = k.klok(nu);
		s.boot.x = x;
		s.te_voet = te_voet;
		k.stuur(s, nu);
		k.stuur_pas([this] { return pas; }, nu);
	}
};

/// Laat de zeilers varen tot het waar is.
template <class F> bool tot(std::vector<std::unique_ptr<Zeiler>>& z, F&& klaar, double s = 4.0) {
	for (const double eind = net::seconden() + s; net::seconden() < eind; std::this_thread::sleep_for(std::chrono::milliseconds(3))) {
		for (auto& i : z) i->stap();
		if (klaar()) return true;
	}
	return false;
}

void adressen() {
	bool goed = true;
	for (const char* a : {"127.0.0.1", "10.1.2.3", "192.168.1.5", "172.16.0.1", "172.31.9.9", "100.100.1.1", "169.254.1.1", "::ffff:192.168.1.5"}) goed = goed && eigen_netwerk(a);
	for (const char* a : {"8.8.8.8", "172.32.0.1", "100.63.0.1", "100.128.0.1", "192.169.0.1", "", "::1.2", "10.1.2", "10.1.2.3.4", "300.1.1.1"}) goed = goed && !eigen_netwerk(a);
	ok(goed, "alleen adressen van het eigen netwerk mogen erbij");
}

void motorboten(const std::string& spel) {
	bool goed = true;
	for (const vletspel::Gebied& g : vletspel::GEBIEDEN) {
		const Json j = Json::parse(lees_bestand(spel + "/unreal/LelievletUnreal/Bron/" + vletspel::gebied_pad(g, "motorboot_beeld.json")), nullptr, false);
		std::vector<std::string> namen;
		if (j.is_object()) for (const Json& b : j["boten"]) namen.push_back(b.value("naam", ""));
		goed = goed && namen == motorboten_van(static_cast<int>(&g - vletspel::GEBIEDEN));
	}
	ok(goed, "de motorboten heten zoals in het spel");
}

void inloggen(Proef& p, Browser& b) {
	const auto blad = b.lijn.Get("/");
	ok(blad && blad->status == 200 && blad->body.find("beheer.js") != std::string::npos && blad->has_header("Content-Security-Policy"), "de pagina komt");
	ok(b.lijn.Get("/beheer.js")->status == 200 && b.lijn.Get("/beheer.css")->status == 200 && b.lijn.Get("/../beheer.json")->status == 404, "met alles erbij, en verder niets");
	b.stand();
	ok(b.status == 401, "zonder code zie je niets");
	b.doe({{"doe", "nieuw_spel"}});
	ok(b.status == 401, "en kun je niets");
	httplib::Client vreemd("127.0.0.1", WEB);
	ok(vreemd.Post("/api/in", Json{{"code", p.web.code()}}.dump(), "application/json")->status == 404, "een andere website kan geen opdracht sturen");
	b.post("/api/in", {{"code", "fout"}});
	ok(b.status == 403, "een foute code werkt niet");
	std::string met_streepjes = p.web.code();
	met_streepjes.insert(4, " - ");
	b.post("/api/in", {{"code", met_streepjes}});
	ok(b.status == 200 && b.stand().contains("spellen") && b.status == 200, "de goede code wel, ook met spaties");
	ok(b.lijn.Post("/api/doe", b.kop, std::string(20000, 'x'), "application/json")->status == 413, "een te grote opdracht wordt geweigerd");
	b.lijn.Post("/api/doe", b.kop, "{kapot", "application/json");
	ok(b.stand()["spellen"].size() == 1, "een kapotte opdracht doet niets");
}

void beheren(Proef& p, Browser& b, std::vector<std::unique_ptr<Zeiler>>& z) {
	z.push_back(std::make_unique<Zeiler>("Anna", 3, SPEL, 0.0));
	z.push_back(std::make_unique<Zeiler>("Bram", 1, SPEL, 30.0));
	z[1]->te_voet = true;
	Json s;
	const auto kijk = [&](auto&& klopt) { return tot(z, [&] { s = b.stand(); return klopt(); }); };
	ok(kijk([&] { return s["spellen"][0]["spelers"].size() == 2 && s["spellen"][0]["spelers"][0]["waar"] == "vaart" && s["spellen"][0]["spelers"][1]["waar"] == "loopt rond"; }), "Anna vaart en Bram loopt");
	ok(s["spellen"][0]["spelers"][0]["boot"] == "Draak" && s["spellen"][0]["naam"] == "Clubhuis", "in de goede boot en het goede spel");
	z[0]->pas.vlet.er = true;
	z[0]->pas.vlet.naam = "Zilver meeuw";
	z[0]->pas.vlet.nummer = "71";
	ok(kijk([&] { return s["spellen"][0]["spelers"][0]["bootnaam"] == "Zilver meeuw"; }) && s["spellen"][0]["spelers"][1]["bootnaam"] == "", "de naam van Anna's eigen vlet staat erbij");
	const int anna = s["spellen"][0]["spelers"][0]["id"], bram = s["spellen"][0]["spelers"][1]["id"];
	ok(b.doe({{"doe", "hernoem"}, {"spel", SPEL}, {"speler", bram}, {"naam", "Kees"}}).empty() && kijk([&] { return s["spellen"][0]["spelers"][1]["naam"] == "Kees"; }), "Bram heet nu Kees");
	ok(b.doe({{"doe", "bootnaam_af"}, {"spel", SPEL}, {"speler", anna}}).empty() && kijk([&] { return s["spellen"][0]["spelers"][0]["bootnaam_af"] == true && z[1]->k.passen[anna].pas.vlet.naam == "Naamloos"; }) && b.doe({{"doe", "bootnaam_af"}, {"spel", SPEL}, {"speler", bram}}) != "", "een bootnaam afkeuren: Bram ziet Naamloos");
	ok(b.doe({{"doe", "bericht"}, {"tekst", "Kom binnen!"}}).empty() && b.doe({{"doe", "bericht"}, {"spel", SPEL}, {"speler", anna}, {"tekst", ""}}) == "Vul een bericht in.", "een bericht aan iedereen, maar geen leeg bericht");
	ok(b.doe({{"doe", "woord_erbij"}, {"woord", "kees"}}).empty() && kijk([&] { return s["spellen"][0]["spelers"][1]["naam"] == "Zeiler" && s["woorden"] == Json{"kees"}; }), "een verboden woord geldt meteen");
	ok(b.doe({{"doe", "woord_weg"}, {"woord", "kees"}}).empty() && b.stand()["woorden"].empty() && b.doe({{"doe", "woord_erbij"}, {"woord", "ab"}}) != "", "en mag weer weg; twee letters is te kort");
	ok(b.doe({{"doe", "spel"}, {"spel", SPEL}, {"naam", "Zomerkamp"}, {"wind", 5}, {"wind_van", 90}, {"max", 6}}).empty() && tot(z, [&] { return std::fabs(z[0]->k.welkom.wind.van - 90.0) < 0.1; }), "de wind draait voor de spelers");
	const Keuzes k = Keuzes::laad(std::filesystem::path(p.map));
	ok(k.naam == "Zomerkamp" && k.spelers == 6 && k.wind.bft == 5.0 && lees_bestand(p.map / "server.txt").find("# windkracht") != std::string::npos, "dat staat ook in server.txt, met de uitleg er nog in");
	ok(b.doe({{"doe", "sluit"}, {"spel", SPEL}}) != "", "het hoofdspel kan niet dicht");
	ok(b.doe({{"doe", "weg"}, {"spel", SPEL}, {"speler", bram}, {"minuten", 10}}).empty() && kijk([&] { return z[1]->k.stand != net::Klant::BINNEN && s["blok"].size() == 1 && s["blok"][0]["minuten"] == 10; }), "wegsturen voor tien minuten");
	z[1] = std::make_unique<Zeiler>("Bram", 1, SPEL, 30.0);
	ok(tot(z, [&] { return z[1]->k.stand != net::Klant::VERBINDEN; }) && z[1]->k.stand != net::Klant::BINNEN, "hij komt er niet meer in");
	ok(b.doe({{"doe", "toelaten"}, {"ip", s["blok"][0]["ip"]}}).empty() && b.stand()["blok"].empty(), "weer toelaten");
	z[1] = std::make_unique<Zeiler>("Bram", 1, SPEL, 30.0);
	ok(tot(z, [&] { return z[1]->k.stand == net::Klant::BINNEN; }), "en daar is hij weer");
}

void spellen(Browser& b, std::vector<std::unique_ptr<Zeiler>>& z) {
	ok(b.doe({{"doe", "nieuw_spel"}, {"race", true}, {"naam", "Avondrace"}, {"baan", 1}, {"aftellen", 30}, {"zelf_start", true}, {"blijft", true}, {"gebied", 1}}).empty(), "een wedstrijd openen");
	Json s = b.stand()["spellen"][1];
	const int poort = s["poort"];
	ok(s["naam"] == "Avondrace" && s["race"]["baan"] == 1 && s["gebied"] == 0 && s["blijft"] == true, "met de gekozen baan, op de plas");
	z.push_back(std::make_unique<Zeiler>("Cas", 2, poort, 0.0));
	tot(z, [&] { return z[2]->k.stand == net::Klant::BINNEN; });
	ok(b.doe({{"doe", "race"}, {"spel", poort}, {"start", true}}).empty() && tot(z, [&] { s = b.stand()["spellen"][1]; return s["race"]["fase"] == 1; }) && s["race"]["klok"] < -20, "het aftellen begint");
	ok(b.doe({{"doe", "race"}, {"spel", poort}, {"opnieuw", true}}).empty() && b.stand()["spellen"][1]["race"]["fase"] == 0, "opnieuw klaarliggen");
	ok(b.doe({{"doe", "nieuw_spel"}, {"naam", "Even"}, {"gebied", 1}, {"blijft", false}}).empty() && b.stand()["spellen"][2]["gebied"] == 1, "een spel in Harderhaven");
	for (int n = 0; n < 6; n++) b.doe({{"doe", "nieuw_spel"}});
	ok(b.stand()["vol"] == true && b.doe({{"doe", "nieuw_spel"}}) != "", "negen spellen is vol");
	const Json open = b.stand()["spellen"];
	for (const Json& e : open) if (e["hoofd"] == false && e["naam"] != "Avondrace") b.doe({{"doe", "sluit"}, {"spel", e["poort"]}});
	ok(b.stand()["spellen"].size() == 2 && b.doe({{"doe", "sluit"}, {"spel", 1}}) == "Dat spel is er niet meer.", "en weer sluiten");
	ok(b.doe({{"doe", "server"}, {"eigen_spellen", false}}).empty() && b.stand()["server"]["eigen_spellen"] == false, "spelers mogen zelf geen spel meer openen");
}

void code(Proef& p, Browser& b) {
	Browser ander;
	ander.post("/api/in", {{"code", p.web.code()}});
	const std::string oud = p.web.code();
	const Json a = b.post("/api/code", Json::object());
	ander.stand();
	ok(a.value("code", "") == p.web.code() && oud != p.web.code() && ander.status == 401, "een nieuwe code logt de anderen uit");
	b.stand();
	ok(b.status == 200, "maar jezelf niet");
	b.post("/api/uit", Json::object());
	b.stand();
	ok(b.status == 401, "uitloggen");
	for (int n = 0; n < 5; n++) ander.post("/api/in", {{"code", "raden"}});
	ander.post("/api/in", {{"code", p.web.code()}});
	ok(ander.status == 429, "na vijf keer raden moet je wachten");
}
}

int main(int n, char** arg) {
	if (n < 3) return 2;
	const std::filesystem::path bron = arg[1], map = bron / "proef";
	std::filesystem::remove_all(map);
	std::filesystem::create_directories(map);
	for (const char* m : {"naamfilter", "pagina"}) std::filesystem::copy(bron / m, map / m);
	adressen();
	motorboten(arg[2]);
	std::vector<std::unique_ptr<Zeiler>> z;
	{
		Proef p(map);
		ok(p.goed, "de server en de pagina gaan open");
		if (!p.goed) return 1;
		Browser b;
		inloggen(p, b);
		beheren(p, b, z);
		spellen(b, z);
		if (n > 3) {
			std::printf("Open http://127.0.0.1:%d met code %s\n", WEB, p.web.code().c_str());
			std::fflush(stdout);
			tot(z, [] { return false; }, 900.0);
		}
		code(p, b);
		z.clear();
	}
	Proef p(map);
	const std::lock_guard vast(p.slot);
	ok(p.goed && p.huis.spellen.size() == 2 && p.huis.spellen[0]->inst.naam == "Zomerkamp" && p.huis.spellen[1]->inst.naam == "Avondrace" && p.huis.spellen[1]->inst.race, "na een herstart staat alles er weer");
	std::printf("%d fouten\n", fouten);
	return fouten ? 1 : 0;
}
