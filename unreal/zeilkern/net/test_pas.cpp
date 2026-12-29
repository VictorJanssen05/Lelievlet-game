// De pas van een speler: inpakken, onzin weigeren, en wat de server met bootnamen doet.
//   test_pas
#include <cstdio>
#include <memory>
#include <thread>

#include "../eigen/ontvangst.h"
#include "huis.h"
#include "klant.h"

using namespace net;

namespace {
constexpr int POORT_HIER = 48980;
int fouten = 0;
double nu = 100.0;
void ok(bool goed, const std::string& wat) {
	printf("%s  pas: %s\n", goed ? "PASS" : "FAIL", wat.c_str());
	fouten += !goed;
}

Pas vol() {
	Pas p;
	p.stoot = 2;
	p.zeiler = {"Anna", 3, 2, 4, 1, true};
	eigen::EigenVlet& v = p.vlet;
	v.er = true;
	v.naam = "Zilver meeuw";
	v.nummer = "0071";
	v.beslag = 11;
	v.vuil = 0.62;
	v.id = "nooitdoorgeven";
	for (int i = 0; i < 40; i++) v.plekken.push_back({i + 1, static_cast<eigen::Zone>(i % 3), {0.1 * i - 2.0, 0.3, i % 2 ? 0.9 : -0.9}, {0.0, 0.0, i % 2 ? 1.0 : -1.0}, 0.2, 0.55, -0.4, 1000 + i, eigen::WASSEN, i == 7, eigen::KRAS, 1798329600});
	for (int i = 0; i < 14; i++) v.deuken.push_back({41 + i, {0.2 * i - 1.0, 0.4, 0.9}, {0.0, 0.0, 1.0}, 0.25, 0.031, 77 + i, 1798329600});
	return p;
}

void inpakken() {
	const Pas p = vol();
	const Bytes b = pak_pas(PAS, 0, p);
	Pas q;
	int id = -1;
	const bool heel = lees_pas(b, id, q);
	const eigen::EigenVlet& v = q.vlet;
	ok(heel && v.er && v.naam == p.vlet.naam && v.nummer == "0071" && v.beslag == 11 && std::fabs(v.vuil - 0.6) < 0.01 && q.stoot == 2 && q.zeiler.gekozen && q.zeiler.huid == 3 && q.zeiler.jas == 4 && q.zeiler.naam.empty(),
		"alles komt over (" + std::to_string(b.size()) + " bytes met 40 plekken en 14 deuken)");
	bool gelijk = v.plekken.size() == 40 && v.deuken.size() == 14;
	for (size_t i = 0; gelijk && i < 40; i++) {
		const eigen::SchadePlek &x = p.vlet.plekken[i], &y = v.plekken[i];
		gelijk = x.id == y.id && x.zone == y.zone && x.stap == y.stap && x.gaaf == y.gaaf && x.soort == y.soort && x.zaad == y.zaad && std::fabs(x.p.x - y.p.x) < 0.001 && std::fabs(x.n.z - y.n.z) < 0.001 && std::fabs(x.r - y.r) < 0.003 && std::fabs(x.ernst - y.ernst) < 0.006 && std::fabs(x.hoek - y.hoek) < 0.001;
	}
	for (size_t i = 0; gelijk && i < 14; i++) gelijk = std::fabs(p.vlet.deuken[i].diep - v.deuken[i].diep) < 1e-4 && p.vlet.deuken[i].id == v.deuken[i].id;
	ok(gelijk && b.size() < 2000 && static_cast<int>(b.size()) < MAX_BERICHT, "de schade is dezelfde");
	const std::string tekst(b.begin(), b.end());
	ok(tekst.find("nooitdoorgeven") == std::string::npos && tekst.find("Anna") == std::string::npos, "het id van je vlet gaat niet mee");
	bool stuk = true;
	for (size_t n = 0; n < b.size(); n++) stuk = stuk && !lees_pas(Bytes(b.begin(), b.begin() + static_cast<std::ptrdiff_t>(n)), id, q);
	ok(stuk, "een afgebroken pas wordt geweigerd");
	unsigned r = 1;
	bool netjes = true;
	for (int n = 0; n < 100000; n++) {      // een echte pas met een paar bytes onzin erin
		Bytes x = b;
		for (int k = 0; k < 3; k++) {
			r = r * 1103515245u + 12345u;
			x[(r >> 8) % x.size()] = static_cast<uint8_t>(r >> 24);
		}
		if (!lees_pas(x, id, q)) continue;
		netjes = netjes && q.vlet.beslag >= 0 && q.vlet.beslag < eigen::KLEUR_AANTAL && q.vlet.plekken.size() <= 40 && q.vlet.deuken.size() <= 14 && q.stoot <= 2;
		for (const eigen::Deuk& d : q.vlet.deuken) netjes = netjes && d.diep >= 0.0 && d.diep <= 0.051 && std::isfinite(d.n.x);
	}
	ok(netjes, "onzin levert nooit een onmogelijke vlet op");
}

struct Zeiler {
	Klant k;
	Pas p;
	Zeiler(const std::string& naam, const std::string& boot, const std::string& sleutel = "") {
		Hallo h;
		h.spelversie = "proef";
		h.naam = naam;
		h.sleutel = sleutel;
		p = vol();
		p.vlet.naam = boot;
		k.verbind("127.0.0.1", POORT_HIER, h, nu);
	}
	std::string ziet(const Zeiler& a) const {
		const auto i = k.passen.find(a.k.welkom.id);
		return i == k.passen.end() ? "niets" : i->second.pas.vlet.er ? i->second.pas.vlet.naam : "clubboot";
	}
	bool leest(const std::string& stuk) const {
		for (const std::string& m : k.meldingen) if (m.find(stuk) != std::string::npos) return true;
		return false;
	}
};

void server() {
	Server::Gedeeld d;
	bool streng = false;
	d.keur_boot = [&](const std::string& naam) { return naam == "Kwal" || (streng && naam == "Pier") ? std::string("nee") : std::string(); };
	Server s(d);
	Instellingen in;
	in.poort = POORT_HIER;
	in.spelversie = "proef";
	in.sleutel = "baas";
	in.hooguit = 8;
	std::vector<std::unique_ptr<Zeiler>> z;
	ok(s.begin(in, nu), "de server is open");
	const auto tot = [&](auto&& klaar, double duur = 4.0) {
		for (const double eind = nu + duur; nu < eind; std::this_thread::sleep_for(std::chrono::milliseconds(1))) {
			nu += 0.02;
			s.verder(nu);
			for (auto& i : z) {
				i->k.verder(nu);
				i->k.stuur_pas([&] { return i->p; }, nu);
			}
			if (klaar()) return true;
		}
		return false;
	};
	z.push_back(std::make_unique<Zeiler>("Anna", "Zilver meeuw", "baas"));
	z.push_back(std::make_unique<Zeiler>("Bram", "Kwal"));
	Zeiler &a = *z[0], &b = *z[1];
	ok(tot([&] { return b.ziet(a) == "Zilver meeuw" && a.ziet(b) == eigen::NEUTRAAL; }) && b.k.passen.begin()->second.pas.vlet.plekken.size() == 40, "Bram ziet de vlet van Anna, en zij ziet Naamloos in plaats van zijn verboden naam");
	ok(tot([&] { return b.leest("mag hier niet"); }) && !a.leest("mag hier niet"), "Bram hoort dat zijn bootnaam niet mag");
	const int versie = b.k.passen.begin()->second.versie;
	tot([] { return false; }, 3.0);
	ok(b.k.passen.begin()->second.versie == versie, "zolang er niets verandert, gaat er niets over de lijn");
	b.p.vlet.naam = "Pier";
	b.p.vlet.deuken.clear();
	ok(tot([&] { return a.ziet(b) == "Pier" && a.k.passen.begin()->second.pas.vlet.deuken.empty(); }), "een andere naam en een gerepareerde deuk komen door");
	z.push_back(std::make_unique<Zeiler>("Cas", "Snoek"));
	z.push_back(std::make_unique<Zeiler>("Dirk", "Baars"));
	z.push_back(std::make_unique<Zeiler>("Eef", "Voorn"));
	Zeiler &c = *z[2], &e = *z[4];
	ok(tot([&] { return e.ziet(a) == "Zilver meeuw" && e.ziet(b) == "Pier" && a.ziet(e) == "Voorn"; }), "wie later komt ziet alle eigen vletten");
	// melden
	const auto meld = [&](Zeiler& wie, const Zeiler& van) { wie.k.wens({Wens::MELD_NAAM, van.k.welkom.id, 0.0, 0.0, 0}); };
	meld(b, a), meld(b, a), meld(b, a), meld(c, a);
	ok(tot([&] { return a.leest("Cas meldt"); }) && !tot([&] { return b.ziet(a) != "Zilver meeuw"; }, 1.0), "een speler telt een keer, en wie het spel opende hoort het");
	meld(e, a);
	ok(tot([&] { return b.ziet(a) == eigen::NEUTRAAL && a.leest("afgekeurd"); }), "na drie melders is de naam weg");
	a.p.vlet.naam = "zilvermeeuw";
	ok(!tot([&] { return b.ziet(a) != eigen::NEUTRAAL; }, 2.5), "ook als je hem net iets anders schrijft");
	meld(a, c);
	ok(tot([&] { return b.ziet(c) == eigen::NEUTRAAL; }), "wie het spel opende keurt een naam meteen af");
	streng = true;
	s.keur_opnieuw();
	ok(tot([&] { return c.ziet(b) == eigen::NEUTRAAL; }), "een nieuw verboden woord geldt ook voor wie al vaart");
	// iedereen staat op de kant: een boot van de club mag je nemen, iemands eigen vlet niet
	const auto stuur = [&] {
		for (auto& i : z) {
			Staat q;
			q.t = i->k.klok(nu);
			q.te_voet = q.boot.onbemand = q.boot.vast = true;
			q.boot.nr = i->k.ik()->boot;
			q.boot.x = 10.0 * i->k.welkom.id;
			i->k.stuur(q, nu);
		}
		return false;
	};
	tot(stuur, 1.0);
	const int van_b = b.k.ik()->boot, van_c = c.k.ik()->boot;
	c.k.wens({Wens::BOOT, van_b, 0.0, 1.0, 0});
	ok(tot([&] { return stuur() || c.leest("eigen vlet van"); }) && b.k.ik()->boot == van_b && c.k.ik()->boot == van_c, "iemands eigen vlet blijft van hem");
	c.k.wens({Wens::LANDVAST, b.k.welkom.id, 0.0, 0.0, 0});
	ok(!tot([&] { return stuur() || !b.k.landvasten.empty(); }, 1.0), "en die gooit een ander niet los");
	b.p.vlet = {};
	ok(tot([&] { return c.ziet(b) == "clubboot"; }), "terug in een boot van de club");
	c.p.vlet = {};
	tot(stuur, 1.5);
	c.k.wens({Wens::BOOT, van_b, 0.0, 1.0, 0});
	ok(tot([&] { return stuur() || c.k.ik()->boot == van_b; }) && tot([&] { return stuur() || b.k.ik()->boot == van_c; }), "vaart hij in een boot van de club, dan ruilen ze");
	const Vaartuig& leeg = b.k.vaartuigen[static_cast<size_t>(MOTORBOTEN + van_c)];
	ok(leeg.bekend && leeg.staat.vast && std::fabs(leeg.staat.x - 10.0 * c.k.welkom.id) < 0.1, "en hij weet waar zijn nieuwe boot ligt");
	const int weg = b.k.welkom.id;
	b.k.stop();
	ok(tot([&] { return !c.k.zoek(weg); }, 8.0) && !c.k.passen.count(weg) && !s.eigen_vlet(weg), "wie weggaat neemt zijn vlet mee");
}
}

int main() {
	inpakken();
	server();
	printf("pas: %d fout\n", fouten);
	return fouten != 0;
}
