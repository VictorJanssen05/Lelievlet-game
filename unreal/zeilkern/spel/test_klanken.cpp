// Vaart, ligt stil, gijpt en zwemt, en kijkt of je dan hoort wat erbij hoort. test_spel ... klank
#include <chrono>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <string>

#include "lees_los.h"
#include "vlet_spel.h"
#include "../route/sluizen.h"
#include "zwanen.h"

using namespace vletspel;

int test_motorklank(VletSpel& s, const std::string& spel);

namespace {

struct Oren {
	VletSpel& s;
	int dag = 0;
	double som[LUSSEN] = {}, hoogst[LUSSEN] = {}, ms = 0.0, ergst = 0.0;
	std::map<std::string, int> keer;
	std::map<std::string, double> hard;
	int beelden = 0;
	bool goed = true;      // alle getallen zijn getallen, en elke opname bestaat
	const Punt* vast;      // het oor blijft hier
	explicit Oren(VletSpel& spel, int dagdeel = 0, const Punt* oor = nullptr) : s(spel), dag(dagdeel), vast(oor) {}

	void hoor(const Invoer& in) {
		s.verder(1.0 / 60.0, in);
		const Punt p = s.te_voet() ? s.loper() : s.vaartuig().plek;
		const Punt oor = vast ? *vast : s.te_voet() ? Punt{p.x, p.y + 1.6, p.z} : Punt{p.x - 8.0, p.y + 3.0, p.z};
		const auto toen = std::chrono::steady_clock::now();
		const Klanken& k = s.klanken(oor, dag);
		const double duur = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - toen).count();
		ms += duur;
		ergst = std::fmax(ergst, duur);
		beelden++;
		for (int i = 0; i < LUSSEN; i++) {
			const LusKlank& l = k.lus(i);
			goed = goed && l.sterkte >= 0.0 && l.sterkte <= 1.0 && l.kant >= 0.0 && l.kant <= 1.0 && l.toon >= 0.4 && l.toon <= 2.0 && std::isfinite(l.plek.x + l.plek.y + l.plek.z);
			som[i] += l.sterkte;
			hoogst[i] = std::fmax(hoogst[i], l.sterkte);
		}
		for (const EenKlank& e : k.los()) {
			goed = goed && e.sterkte > 0.0 && e.sterkte <= 1.0 && e.nr >= 1 && std::isfinite(e.plek.x + e.plek.y + e.plek.z);
			keer[e.naam]++;
			hard[e.naam] = std::fmax(hard[e.naam], e.sterkte);
		}
	}
	void seconden(double t, const Invoer& in = {}) {
		for (int i = 0; i < static_cast<int>(t * 60.0); i++) hoor(in);
	}
	double gem(int lus) const { return som[lus] / std::fmax(beelden, 1); }
	void toon(const char* wat) const {
		std::printf("       %s:", wat);
		for (int i = 0; i < LUSSEN; i++) if (hoogst[i] > 0.005) std::printf(" %s %.2f (%.2f)", LUS_OPNAME[i], gem(i), hoogst[i]);
		for (const auto& [naam, n] : keer) std::printf(", %dx %s %.2f", n, naam.c_str(), hard.at(naam));
		std::printf("\n");
	}
};

Invoer koers(double graden) {
	Invoer in;
	in.automaat = true;
	in.koers_doel = graden;
	return in;
}

/// Hijsen, wrikken, hozen, aanleggen met stootwillen, de sluis en de vogels die je ziet.
int test_aan_boord(VletSpel& s, const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s aan boord, %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const auto keer = [](const Oren& o, const char* naam) { return o.keer.count(naam) ? o.keer.at(naam) : 0; };
	s.zet_windkracht(3.0);
	s.zet_start(-250.0, -300.0, 53.0);
	Oren stil(s);
	stil.seconden(5.0, koers(53.0));
	Invoer strijk, hoos, wil, vast;
	strijk.hijs_groot = strijk.hijs_fok = true;
	hoos.hozen = true;
	wil.stootwillen = true;
	vast.vastmaken = true;
	Oren hijs(s);
	hijs.hoor(strijk);
	hijs.seconden(6.0);
	hijs.toon("strijken");
	meld(stil.hoogst[L_HIJS] < 0.01 && hijs.hoogst[L_HIJS] > 0.1, "de zeilen strijken hoor je, varen niet", hijs.hoogst[L_HIJS], stil.hoogst[L_HIJS]);
	Oren werk(s);
	werk.hoor(hoos);
	Invoer wrik;
	wrik.grootschoot = -1.0;
	werk.seconden(15.0, wrik);
	werk.toon("hozen en wrikken");
	meld(s.meters().hoost && keer(werk, "hoos") >= 4 && keer(werk, "hoos") <= 7, "hozen (keer in 15 s)", keer(werk, "hoos"));
	meld(werk.gem(L_WRIK) > 0.2, "wrikken", werk.gem(L_WRIK));
	s.verder(1.0 / 60.0, hoos);
	// de sluis: langs de kade in de kolk vastmaken, schutten en luisteren
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	const route::Sluis& sl = kaart.lijst[0];
	const zeil::Vector2 dicht = sl.r * -1.0, p = (sl.a + sl.b) * 0.5 - dicht * 6.0 + sl.q * (sl.half - 1.15);
	s.zet_start(p.x, p.y, std::atan2(dicht.x, -zeil::getal(dicht.y)) * 180.0 / 3.14159265);
	Oren kolk(s);
	kolk.hoor(strijk);
	if (!s.meters().stootwillen) kolk.hoor(wil);
	for (int i = 0; i < 60 * 20 && s.meters().kan_vast != 1; i++) kolk.hoor({});
	kolk.hoor(vast);
	kolk.seconden(20.0);
	kolk.toon("in de kolk");
	meld(s.meters().vast == 1 && keer(kolk, "touw") > 0 && keer(kolk, "stootwil") > 0, "vastmaken: touw en stootwillen (keer)", keer(kolk, "touw"), keer(kolk, "stootwil"));
	meld(kolk.gem(L_SLUIS_LEK) > 0.03 && kolk.hoogst[L_SLUIS_WATER] == 0.0, "dichte deuren lekken, de schuiven zijn nog dicht", kolk.gem(L_SLUIS_LEK), kolk.hoogst[L_SLUIS_WATER]);
	Invoer knop;
	knop.sluis = true;
	Oren schut(s);
	schut.hoor(knop);
	schut.seconden(45.0);
	schut.toon("schutten");
	meld(schut.hoogst[L_SLUIS_WATER] > 0.3 && schut.hoogst[L_SLUIS_DEUR] > 0.3, "schutten: het water en de deuren", schut.hoogst[L_SLUIS_WATER], schut.hoogst[L_SLUIS_DEUR]);
	meld(keer(schut, "sluis_klap") >= 1, "de deuren slaan dicht (keer)", keer(schut, "sluis_klap"));
	meld(stil.goed && hijs.goed && werk.goed && kolk.goed && schut.goed, "alle sterktes kloppen", 0.0);
	// de vogels die er zwemmen: alleen die roepen, van hun eigen plek, en eerder als ze schrikken
	const auto roept = [&](bool schrik, int soort, const char* naam) {
		Vogels v;
		std::vector<VogelRoep> uit;
		std::vector<Dier> dieren{{soort, {20.0, 0.5, 0.0}, false}};
		bool raak = true;
		int n = 0;
		for (int i = 0; i < 60 * 600; i++) {
			dieren[0].schrikt = schrik && i % 1800 < 240;      // elke halve minuut komt er een boot langs
			uit.clear();
			v.verder({0.0, 2.0, 0.0}, 0, false, 2.0, [](VogelPlek, double, double) { return false; }, dieren, 1.0 / 60.0, uit);
			for (const VogelRoep& r : uit) {
				n++;
				raak = raak && std::string(r.soort->naam) == naam && r.plek.x == 20.0;
			}
		}
		return raak ? n : -1;
	};
	for (const auto& [soort, naam] : std::map<int, const char*>{{WaterVogel::ZWAAN, "zwaan"}, {WaterVogel::EEND, "eend"}, {WaterVogel::GANS, "gans"}, {WaterVogel::REIGER, "reiger"}}) {
		const int rustig = roept(false, soort, naam), bang = roept(true, soort, naam);
		meld(rustig >= 0 && bang > rustig, (std::string(naam) + " roept vaker als hij schrikt (keer in 10 minuten)").c_str(), rustig, bang);
	}
	return mis;
}

}  // namespace

int test_klanken(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	// elke opname staat in assets/geluid
	int weg = 0;
	const auto er = [&](const std::string& naam) {
		if (std::ifstream(spel + "/assets/geluid/" + naam + ".ogg").good()) return;
		weg++;
		std::printf("       ontbreekt: %s\n", naam.c_str());
	};
	for (const char* naam : LUS_OPNAME) er(naam);
	for (const LosseKlank& l : LOSSE_KLANKEN) for (int i = 1; i <= l.aantal; i++) er(std::string(l.naam) + "_" + std::to_string(i));
	for (const VogelSoort& v : VOGELS) for (int i = 1; i <= v.aantal; i++) er(std::string(v.naam) + "_" + std::to_string(i));
	meld(weg == 0, "alle opnames zijn er (ontbreken)", weg);

	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
	if (!fout.empty()) { std::printf("niet gelezen: %s\n", fout.c_str()); return 1; }
	bool heel = true;
	double ms = 0.0, ergst = 0.0;
	/// Een stuk varen of kijken: wind, begin, sturen en waar het oor is (niets: bij de boot).
	const auto stuk = [&](const char* wat, double bft, double x, double z, double graden, double t, const Invoer& in, int dag = 0, const Punt* oor = nullptr) {
		s.zet_windkracht(bft);
		s.zet_start(x, z, graden);
		Oren o(s, dag, oor);
		o.seconden(t, in);
		o.toon(wat);
		heel = heel && o.goed;
		ms = std::fmax(ms, o.ms / o.beelden);
		ergst = std::fmax(ergst, o.ergst);
		return o;
	};
	// aan boord, midden op de plas (de wind komt uit 143 graden)
	const Oren ruim = stuk("ruime wind, 3 Bft", 3.0, -250.0, -300.0, 53.0, 25.0, koers(53.0)), hard = stuk("ruime wind, 6 Bft", 6.0, -250.0, -300.0, 53.0, 25.0, koers(53.0));
	const Oren in_wind = stuk("in de wind, 5 Bft", 5.0, -250.0, -300.0, 143.0, 25.0, koers(143.0));
	meld(ruim.gem(L_KLAPPER) < 0.02 && hard.gem(L_KLAPPER) < 0.05, "volle zeilen klapperen niet", ruim.gem(L_KLAPPER), hard.gem(L_KLAPPER));
	meld(in_wind.hoogst[L_KLAPPER] > 0.4 && in_wind.gem(L_RITSEL) > 0.2, "in de wind wel (hardst, rimpelen)", in_wind.hoogst[L_KLAPPER], in_wind.gem(L_RITSEL));
	meld(hard.gem(L_VAART) > 1.5 * ruim.gem(L_VAART) && ruim.gem(L_VAART) > 0.03, "harder varen ruist meer (3 en 6 Bft)", ruim.gem(L_VAART), hard.gem(L_VAART));
	meld(ruim.keer.count("golfklap") == 0 || ruim.hard.at("golfklap") < 0.2, "bij weinig wind slaat de boeg niet hard");
	meld(hard.keer.count("golfklap") > 0, "bij veel wind slaat de boeg in de golven");
	meld(ruim.hoogst[L_BUITENBOORD] == 0.0 && ruim.hoogst[L_SCHIP] == 0.0, "geen motor te horen als er geen draait");
	// een gijp: van bijna plat voor de wind naar de andere kant
	{
		s.zet_windkracht(4.0);
		s.zet_start(-250.0, -300.0, 300.0);
		Oren o(s);
		Invoer los = koers(300.0);
		los.grootschoot = 1.0;
		o.seconden(8.0, los);
		const int voor = o.keer.count("giek") ? o.keer.at("giek") : 0;
		Invoer aan = koers(50.0);      // de schoot half aan en dan met de kont door de wind
		aan.grootschoot = -1.0;
		o.seconden(2.0, aan);
		o.seconden(20.0, koers(50.0));
		o.toon("gijp");
		heel = heel && o.goed;
		meld(o.keer["giek"] > voor && o.keer["giek"] - voor <= 3, "een gijp hoor je (keer, hoe hard)", o.keer["giek"] - voor, o.hard["giek"]);
	}
	// de oever: een plek in het riet, tussen de masten en midden op de plas
	Punt riet;
	double veel = 0.0;
	for (int x = -900; x < 900; x += 10) {
		for (int z = -900; z < 900; z += 10) {
			double n = 0.0;
			for (int a = -5; a <= 5; a++) for (int b = -5; b <= 5; b++) n += s.groei().riet(x + 2 * a, z + 2 * b);
			if (n > veel) { veel = n; riet = {static_cast<double>(x), 1.5, static_cast<double>(z)}; }
		}
	}
	const Punt haven{-577.0, 2.0, 46.0}, midden{0.0, 2.0, 0.0};
	std::printf("       meeste riet bij %.0f, %.0f\n", riet.x, riet.z);
	const Oren riet_stil = stuk("riet, 1 Bft", 1.0, -250.0, -300.0, 53.0, 60.0, koers(53.0), 0, &riet), riet_waai = stuk("riet, 5 Bft", 5.0, -250.0, -300.0, 53.0, 20.0, koers(53.0), 0, &riet);
	const Oren masten = stuk("haven, 5 Bft", 5.0, -250.0, -300.0, 53.0, 20.0, koers(53.0), 0, &haven), masten_stil = stuk("haven, 1 Bft", 1.0, -250.0, -300.0, 53.0, 20.0, koers(53.0), 0, &haven);
	const Oren plas = stuk("midden op de plas, 5 Bft", 5.0, -250.0, -300.0, 53.0, 20.0, koers(53.0), 0, &midden), nacht = stuk("riet, nacht", 2.0, -250.0, -300.0, 53.0, 120.0, koers(53.0), 3, &riet);
	meld(riet_waai.gem(L_RIET) > 0.25 && riet_waai.gem(L_RIET) > 2.5 * riet_stil.gem(L_RIET), "riet ruist als het waait", riet_waai.gem(L_RIET), riet_stil.gem(L_RIET));
	meld(plas.gem(L_RIET) < 0.05 && plas.gem(L_BLAD) < 0.05 && plas.gem(L_VALLEN) < 0.05, "midden op de plas hoor je de oever niet", plas.gem(L_RIET), plas.gem(L_VALLEN));
	meld(masten.gem(L_VALLEN) > 0.2 && masten_stil.gem(L_VALLEN) < 0.02, "in de haven tikken de vallen als het waait", masten.gem(L_VALLEN), masten_stil.gem(L_VALLEN));
	int overdag = 0;
	for (const VogelSoort& v : VOGELS) overdag += riet_stil.keer.count(v.naam) ? riet_stil.keer.at(v.naam) : 0;
	meld(overdag >= 5 && overdag <= 60, "vogels langs het riet, in een minuut", overdag);
	meld(nacht.keer.count("koolmees") + nacht.keer.count("merel") + nacht.keer.count("kokmeeuw") == 0 && nacht.gem(L_KREKELS) > 0.1 && riet_stil.gem(L_KREKELS) == 0.0, "'s nachts geen dagvogels maar krekels", nacht.gem(L_KREKELS));
	// de motorboten: van binnenuit doet geluid.cpp het, van buitenaf hoor je ze hier
	s.neem_motorboot(0);
	Invoer gas;
	gas.gas = 1.0;
	Oren rib(s);
	rib.seconden(20.0, gas);
	rib.toon("RIB");
	meld(rib.hoogst[L_BUITENBOORD] == 0.0 && rib.hoogst[L_VAART] > 0.3, "in de RIB ruist het water en telt je eigen motor niet dubbel", rib.hoogst[L_BUITENBOORD], rib.hoogst[L_VAART]);
	mis += test_aan_boord(s, spel) + test_motorklank(s, spel);
	// laat je het stuur van de Avontuur los, dan slaat de motor af en hoor je dat vanaf het dek
	int schip = -1;
	for (size_t i = 0; i < s.motorboten().size(); i++) if (s.motorboten()[i].sleutel == "avontuur") schip = static_cast<int>(i);
	s.neem_motorboot(schip);
	Oren(s).seconden(5.0);
	Invoer eruit;
	eruit.in_uit = true;
	s.verder(1.0 / 60.0, eruit);
	Oren dek(s);
	dek.seconden(10.0);
	dek.toon("op het dek van de Avontuur");
	meld(s.te_voet() && dek.keer["uit_schip"] == 1 && dek.gem(L_SCHIP) < 0.05, "op het dek hoor je de motor van je eigen schip afslaan", dek.keer["uit_schip"], dek.gem(L_SCHIP));
	meld(heel && rib.goed && dek.goed, "alle sterktes, tonen en plekken kloppen");
	meld(ms < 0.1, "ms per beeld, gemiddeld en ergst", ms, ergst);
	return mis > 0;
}
