// De botenloods zonder jouw boot: de drie klussende scouts en de reservevlet.
//   test_loods <map van het spel>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <set>
#include <sstream>

#include "../helling/klussers.h"
#include "lees_los.h"
#include "stand3.h"
#include "test_duwers.h"
#include "test_klusser.h"

using namespace vletspel;
using namespace eigen;
using namespace klusproef;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s loods: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

/// Een half uur klussen met twee vletten binnen: waar lopen ze, en komt iedereen aan de beurt?
void half_uur(helling::Terrein t) {
	helling::Klussers k(t);
	helling::LoodsDrukte nu;
	nu.bezet[helling::RESERVE_PLEK] = nu.bezet[helling::VRIJE_PLEK] = true;
	for (int i = 0; i < 2; i++) t.los.push_back(helling::kiellijn(helling::LOODS_PLEK[i], helling::VLET));
	std::set<std::pair<int, int>> gedaan;
	int door_muur = 0, samen = 0, drie = 0, sprong = 0;
	std::vector<helling::Plek> was(3);
	for (int i = 0; i < 30 * 60 * 30; i++) {
		for (size_t j = 0; j < 3; j++) was[j] = k.wie[j].p;
		k.verder(1.0 / 30.0, nu);
		int boot = 0;
		for (size_t j = 0; j < 3; j++) {
			const helling::Klusser& w = k.wie[j];
			if (!k.loopbaar(w.p, 0.15)) door_muur++;
			if (helling::afstand(was[j], w.p) > 0.05) sprong++;
			if (w.werkt) gedaan.insert({w.werk.boot, w.werk.spul});
			if (w.werk.boot >= 0) boot++;
			for (size_t q = j + 1; q < 3; q++) if (w.pad.empty() && k.wie[q].pad.empty() && helling::afstand(w.p, k.wie[q].p) < 0.8) samen++;
		}
		if (boot > 2) drie++;
	}
	kijk(door_muur == 0 && sprong == 0, "ze lopen nergens doorheen en springen niet", door_muur, sprong);
	kijk(samen == 0 && drie == 0, "nooit twee op dezelfde plek, nooit alle drie aan de vletten", samen, drie);
	bool reserve = false, mijn = false;
	for (const auto& g : gedaan) reserve = reserve || g.first == helling::RESERVE_PLEK, mijn = mijn || g.first == helling::VRIJE_PLEK;
	kijk(reserve && mijn && gedaan.size() >= 6, "elk karwei komt aan de beurt, aan allebei de vletten", static_cast<double>(gedaan.size()));
	nu.kar = true;
	for (int i = 0; i < 30 * 15; i++) k.verder(1.0 / 30.0, nu);
	bool aan_de_kant = true;
	for (const helling::Klusser& w : k.wie) aan_de_kant = aan_de_kant && w.p.d < -19.0;
	kijk(aan_de_kant, "komt er een kar binnen, dan gaan ze aan de kant");
}

/// Hoe ver het schuurpapier of de kwast van iemand die klust van de romp of het hout af is; onder 0 steekt het erin. Zelf gemeten, los van spel/klusser_hand.cpp.
struct Raakproef {
	Romp romp, hout[HOUTSTUKKEN];
	double hoogst = 0.0, diepst = 0.0, los = 0.0;
	int beelden = 0, mis = 0;
	std::map<const Lijf*, double> bezig;      // s
	explicit Raakproef(const std::string& glb) {
		romp.lees_glb(glb);
		for (int i = 0; i < HOUTSTUKKEN; i++) hout[i].zet(LAK, hout_vorm(static_cast<HoutStuk>(i)));
	}
	void meet(const Speler& p, const AndereLoper& l) {
		const bool schuurt = l.lijf->doet() == LijfStand::SCHUUR;
		const bool werkt = !l.vast.empty() && (schuurt || l.lijf->doet() == LijfStand::KWAST);
		double& sinds = bezig[l.lijf];
		sinds = werkt ? sinds + 1.0 / 60.0 : 0.0;
		if (sinds < 0.5) return;      // zijn hand is er nog naar onderweg
		const Stand3 t = stand(l.hand);
		const double tot = schuurt ? 0.024 : 0.1, achter = 0.3;      // m van zijn hand tot het papier of de haren
		double best = 1e9;
		const auto langs = [&](const Romp& r, const Houding& h) {
			const Stand3 s = stand(h);
			const Basis om = s.basis.inverse();
			const Vector3 heen = (om * (t.basis.kolom(1) * -1.0)).normalized(), van = om * (t * Vector3(0.0, achter, 0.0) - s.plek);
			const Romp::Raak q = r.raak({van.x, van.y, van.z}, {heen.x, heen.y, heen.z}, 1.2);
			if (q.er) best = std::fmin(best, std::hypot(q.punt.x - van.x, q.punt.y - van.y, q.punt.z - van.z) - achter - tot);
		};
		langs(romp, p.s.tweede_boot().boot);
		langs(romp, p.s.boot());
		for (int i = 0; i < HOUTSTUKKEN; i++) langs(hout[i], p.s.klus().hout[i]);
		beelden++;
		if (best > 1e8) { mis++; return; }
		los += std::fabs(best);
		hoogst = std::fmax(hoogst, best);
		diepst = std::fmin(diepst, best);
	}
};
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	Speler p;
	const std::string fout = p.s.laad([&](const char* n) { return lees_los(map, n); }, 0);
	kijk(fout.empty(), "het spel laadt " + fout);
	kijk(p.s.helling().er && p.s.klus().er, "Unreal weet meteen dat er een helling en een loods zijn, nog voor het eerste beeld");
	std::ifstream g(map + "/unreal/LelievletUnreal/Bron/vlet_romp.glb", std::ios::binary);
	std::ostringstream ruw;
	ruw << g.rdbuf();
	kijk(p.s.zet_romp(ruw.str()), "de romp is te lezen");
	p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;      // zoals in motorboot_beeld.json
	p.t.langs[0] = -0.4132046, p.t.langs[1] = 0.9106383, p.t.uit[0] = 0.9106383, p.t.uit[1] = 0.4132046;
	half_uur(p.t);

	kijk(p.s.helling().bok[helling::RESERVE_PLEK].zichtbaar && p.s.helling().nummer[helling::VRIJE_PLEK].zichtbaar, "de reservevlet staat op plek 1, plek 2 is vrij");
	const Houding r = p.s.tweede_boot().boot;
	const helling::Plek boeg = p.t.naar_terrein(r.plek.x + r.x.x, r.plek.z + r.x.z), midden = p.t.naar_terrein(r.plek.x, r.plek.z);
	kijk(std::hypot(midden.a - 4.0, midden.d + 16.1) < 0.01 && boeg.d < midden.d - 0.99, "met zijn boeg naar achteren", boeg.a, boeg.d);
	kijk(!p.s.reserve_schade().punten.empty(), "er zitten oude schrammen op", static_cast<double>(p.s.reserve_schade().punten.size()));

	// je eigen vlet erbij, even naar buiten, en weer naar binnen
	DuwProef duwers(ruw.str());
	p.klok = [&] { duwers.meet(p.s); };
	kijk(naar_binnen(p, helling::VRIJE_PLEK, true) && p.s.helling().bok[helling::RESERVE_PLEK].zichtbaar, "jouw vlet staat ernaast");
	p.klok = nullptr;
	kijk(duwers.meest >= 4 && duwers.beelden > 500, "onderweg duwen er een paar mee (mensen, metingen)", duwers.meest, duwers.beelden);
	kijk(duwers.los * 50 < duwers.beelden && duwers.dichtst > 0.0 && duwers.verst < 0.10, "met hun handen tegen de boot (m van de huid)", duwers.dichtst, duwers.verst);
	kijk(duwers.sprong < 0.05, "en hun handen springen niet (m per beeld, keer los)", duwers.sprong, duwers.los);
	p.loop(12.5, -15.0);
	p.loop(15.5, -15.7);
	p.stap(600);
	p.loop(12.5, -15.0);
	bool begroet = false;
	for (const AndereLoper& l : p.s.klussers()) begroet = begroet || l.naam == "Hoi! Kom je ook klussen?";
	kijk(begroet, "ze groeten je");
	const bool binnen = p.loop(6.6, -14.4);
	int klussen = 0;      // de rest zit of loopt buiten
	for (const AndereLoper& l : p.s.klussers()) {
		const helling::Plek q = p.t.naar_terrein(l.plek.x, l.plek.z);
		klussen += q.a > helling::LOODS_A0 && q.a < helling::LOODS_A1 && q.d > helling::LOODS_D0 && q.d < helling::LOODS_D1;
	}
	kijk(binnen && klussen == 3 && p.s.klussers().size() > 9, "ze zijn er als jij binnenkomt", p.ik().a, p.ik().d);
	Raakproef proef(ruw.str());
	double ver = 0.0;
	int met = 0;
	for (int i = 0; i < 60 * 60; i++) {
		p.stap();
		for (const AndereLoper& l : p.s.klussers()) {
			if (l.vast.empty()) continue;
			proef.meet(p, l);
			met++;
			ver = std::fmax(ver, std::hypot(l.hand.plek.x - l.plek.x, l.hand.plek.z - l.plek.z));
		}
	}
	kijk(proef.beelden > 1000 && proef.mis == 0, "er is altijd iets om aan te werken (beelden, zonder)", proef.beelden, proef.mis);
	kijk(proef.hoogst < 0.02 && proef.diepst > -0.02, "hun gereedschap raakt de romp of het hout (verste ervandaan, erin, m)", proef.hoogst, proef.diepst);
	kijk(proef.los / std::fmax(1, proef.beelden) < 0.008, "en meestal precies (gemiddeld, m)", proef.los / std::fmax(1, proef.beelden));
	kijk(met > 1000 && ver > 0.3 && ver < 0.8, "met schuurpapier of een kwast in hun hand (verste hand, m)", ver, met);

	// klussen aan de reservevlet: van de loods uit gezien rechts, daar is ruimte
	p.loop(6.4, -12.9);
	p.loop(4.4, -12.6, 6.0);
	p.e();
	p.stap(30);
	const helling::Plek q = p.t.naar_terrein(p.s.klus().spul[K80].plek.x, p.s.klus().spul[K80].plek.z);
	p.loop(std::fmax(q.a, 3.1), -12.5, 3.0);
	kijk(p.neem(K80), "schuurpapier gepakt");
	p.loop(6.2, -12.9);
	p.loop(6.2, -15.3);
	kijk(p.s.klus().stand.uitleg.find("De reservevlet: nog") == 0, p.s.klus().stand.uitleg);
	const Houding h = p.s.tweede_boot().boot;
	const auto op_romp = [&](double x, double y, double z) { return Punt{h.plek.x + h.x.x * x + h.z.x * z, h.plek.y + y, h.plek.z + h.x.z * x + h.z.z * z}; };
	const double kant = p.t.naar_terrein(op_romp(0, 0, 1).x, op_romp(0, 0, 1).z).a > 4.0 ? 1.0 : -1.0;
	const std::vector<float>& punten = p.s.reserve_schade().punten;      // een plek aan deze kant
	Plaats plek;
	for (size_t i = 0; i < punten.size(); i += 3) if (punten[i + 2] * kant > 0.2 && std::fabs(punten[i]) < 1.3) plek = {punten[i], punten[i + 1], punten[i + 2]};
	const helling::Plek naast = p.t.naar_terrein(op_romp(plek.x, 0, kant * 1.75).x, op_romp(plek.x, 0, kant * 1.75).z);
	p.loop(naast.a, naast.d);
	std::string titel;
	const bool klaar = p.wrijf([&](double a, double b) { return op_romp(plek.x + 0.2 * a, plek.y + 0.2 * b, plek.z); }, [&] { return p.s.klus().stand.titel.find("Was stof") != std::string::npos; }, 90.0);
	kijk(klaar, "een oude schram geschuurd: " + p.s.klus().stand.tip, plek.x, kant);
	p.druk([](Invoer& i) { i.klus_draai = true; });
	p.stap(3);
	kijk(p.s.tweede_boot().boot.x.x * h.x.x + p.s.tweede_boot().boot.x.z * h.x.z < -0.99, "omgedraaid");
	kijk(p.s.profiel().vlet.plekken.empty(), "je eigen vlet merkt er niets van");
	std::printf("%d fout\n", mis);
	return mis ? 1 : 0;
}
