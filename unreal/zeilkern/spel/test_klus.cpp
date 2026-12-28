// Klussen in de botenloods, van begin tot eind: spullen pakken, een plek opknappen, een deuk eruit, het vuil eraf, de giek lakken, en bewaren.
//   test_klus <map van het spel>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "lees_los.h"
#include "meterbeeld.h"
#include "test_klusser.h"

using namespace vletspel;
using namespace eigen;
using namespace klusproef;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s klussen: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	Speler p;
	const std::string fout = p.s.laad([&](const char* n) { return lees_los(map, n); }, 0);
	kijk(fout.empty(), "het spel laadt " + fout);
	std::ifstream g(map + "/unreal/LelievletUnreal/Bron/vlet_romp.glb", std::ios::binary);
	std::ostringstream ruw;
	ruw << g.rdbuf();
	kijk(p.s.zet_romp(ruw.str()), "de romp is te lezen");
	p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;      // zoals in motorboot_beeld.json
	p.t.langs[0] = -0.4132046, p.t.langs[1] = 0.9106383, p.t.uit[0] = 0.9106383, p.t.uit[1] = 0.4132046;
	Profiel eerst;
	eerst.vlet.er = true;
	eerst.vlet.naam = "Proef";
	eerst.vlet.nummer = "12";
	eerst.vlet.plek = p.s.boot_nr();
	eerst.vlet.vuil = 0.5;
	p.s.zet_profiel(profiel_tekst(eerst));
	const EigenVlet& v = p.s.profiel().vlet;
	kijk(naar_binnen(p), "de vlet staat in de loods", p.ik().a, p.ik().d);
	kijk(std::fabs(p.s.loper().y - helling::KADE - helling::LOODS_VLOER) < 0.005, "je staat op de vloer van de loods, niet erin (m boven het water)", p.s.loper().y);

	Klap k;      // een kras en een deuk aan de kant waar je erbij kunt
	k.stof = STAAL;
	k.nz = p.t.naar_terrein(p.op_boot({0.0, 0.0, 1.0}).x, p.op_boot({0.0, 0.0, 1.0}).z).d < -12.4 ? 1.0 : -1.0;
	k.z = 0.9 * k.nz;
	k.x = 0.9;
	k.e = 60.0;
	k.v = 0.8;
	p.s.doe_klap(k);
	k.x = -0.9;
	k.e = 500.0;
	k.v = 2.0;
	p.s.doe_klap(k);
	kijk(!v.plekken.empty() && v.deuken.size() == 1, "er is wat te doen: plekken en deuken", static_cast<double>(v.plekken.size()), static_cast<double>(v.deuken.size()));

	p.loop(12.5, -14.5);      // achter je boot langs, en tussen de twee vletten door
	p.loop(7.0, -14.5);
	const bool bij = p.loop(6.2, -12.7) && p.loop(4.4, -12.6, 6.0);
	kijk(bij && !p.s.meters().knoppen.empty() && p.s.meters().knoppen[0].wat == "Klussen: spullen pakken", "bij de verfhoek staat wat je kunt doen", p.ik().a, p.ik().d);
	p.e();
	p.stap(30);
	kijk(p.s.klus().bezig && p.s.meters().klus && !p.s.klus().stand.tip.empty(), p.s.klus().stand.tip);
	int gepakt = 0;
	for (int i = 0; i < SPULLEN; i++) {
		const helling::Plek q = p.t.naar_terrein(p.s.klus().spul[i].plek.x, p.s.klus().spul[i].plek.z);
		p.loop(std::fmax(q.a, 3.1), -12.5, 3.0);
		if (p.neem(i)) gepakt++;
		else std::printf("       niet te pakken: %s\n", SPUL[i].naam);
	}
	kijk(gepakt == SPULLEN, "alle spullen gepakt", gepakt);
	bool gelukt = false;
	kijk(!p.s.klus().spul[K80].zichtbaar && p.s.klus().spul[K80].plek.y > 1.4, "die liggen dan niet meer op de bank");
	kijk(p.s.klus().vast == "loods_hand_p240" || !p.s.klus().vast.empty(), "in je hand: " + p.s.klus().vast);

	// een plek
	const auto welke = [&](bool deuk) {
		for (const SchadePlek& q : v.plekken) if ((q.p.x < 0.0) == deuk) return q;
		return SchadePlek();
	};
	SchadePlek plek = welke(false);
	const int nummer = plek.id;
	p.loop(6.2, -12.9);
	p.loop(7.0, -14.4);
	naast(p, plek.p);
	const auto vlak = [&](const SchadePlek& q) {
		return [&p, q](double a, double b) { return p.op_boot({q.p.x + q.r * 0.9 * a, q.p.y + q.r * 0.9 * b, q.p.z}); };
	};
	const auto staat = [&](const char* titel) { return [&p, titel] { return p.s.klus().stand.titel.find(titel) != std::string::npos; }; };
	p.mik(p.op_boot(plek.p));
	p.stap();
	kijk(!p.s.klus().stand.titel.empty(), "onder het vizier: " + p.s.klus().stand.titel, p.s.klus().stand.boog);
	p.kies(VERF_ROOD);
	p.in.klus_werk = true;
	p.stap(2);
	p.in.klus_werk = false;
	kijk(p.s.klus().stand.tip.find("Eerst schuren") != std::string::npos, "verven op losse verf kan niet: " + p.s.klus().stand.tip);
	p.stap();
	p.kies(K80);
	size_t stofjes = 0;
	gelukt = p.wrijf(vlak(plek), [&] { stofjes = std::max(stofjes, p.s.klus().stof.size()); return staat("Was stof")(); }, 60.0);
	kijk(gelukt, "geschuurd, met stof: " + p.s.klus().stand.tip, static_cast<double>(stofjes));
	kijk(p.s.klus().geluid.bel == 1, "een belletje als een stap af is");
	p.kies(AMMONIA);
	int dopen = 0;
	gelukt = p.wrijf(vlak(plek), staat("Spoel na"), 60.0);
	kijk(gelukt, "gewassen: " + p.s.klus().stand.tip);
	kijk(p.s.klus().schuim && p.s.klus().pot == "loods_spul_water" && p.s.klus().hand[1].zichtbaar, "met een emmer sop in je linkerhand");
	p.kies(WATER);
	gelukt = p.wrijf(vlak(plek), staat("Even wachten"), 60.0);
	kijk(gelukt, "gespoeld: " + p.s.klus().stand.tip);
	p.mik(p.op_boot(plek.p));
	for (int i = 0; i < 1200 && !staat("Blank staal")() && !staat("Verf eroverheen")(); i++) p.stap();
	const bool grond = staat("Blank staal")();
	if (grond) {
		p.kies(GRONDVERF);
		p.wrijf(vlak(plek), staat("Verf eroverheen"), 60.0);
	}
	p.kies(int{VERF_ROOD} + plek.zone);
	gelukt = p.wrijf(vlak(plek), [&] {
		if (p.s.klus().geluid.lus[0] == 0) dopen++;
		return staat("Zo goed als nieuw")(); }, 90.0);
	kijk(gelukt, "geverfd: " + p.s.klus().stand.tip, grond);
	bool weg = true;
	for (const SchadePlek& q : v.plekken) weg = weg && q.id != nummer;
	kijk(weg, "de plek is uit het profiel", static_cast<double>(v.plekken.size()));
	p.stap(400);
	kijk(v.reparaties >= 1, "en telt als reparatie", v.reparaties);

	// de deuk
	const Deuk deuk = v.deuken[0];
	naast(p, deuk.p);
	const auto deuken = [&](double a, double b) { return p.op_boot({deuk.p.x + 0.05 * a, deuk.p.y + 0.05 * b, deuk.p.z}); };
	p.kies(HAMER);
	p.wrijf(deuken, [] { return false; }, 0.5);
	kijk(p.s.klus().stand.tip.find("te koud") != std::string::npos, "koud kloppen: " + p.s.klus().stand.tip);
	const size_t plekken = v.plekken.size();
	bool vlam = false;
	for (int beurt = 0; beurt < 12 && !v.deuken.empty(); beurt++) {
		p.kies(BRANDER);
		p.wrijf(deuken, [&] { vlam = vlam || p.s.klus().vlam.zichtbaar; return p.s.klus().stand.balk >= 0.999; }, 6.0);
		p.kies(HAMER);
		p.wrijf(deuken, [&] { return v.deuken.empty() || p.s.klus().stand.balk < 0.36; }, 14.0);
	}
	kijk(vlam && v.deuken.empty() && p.s.klus().geluid.hamer > 5, "heet gestookt en uitgeklopt (klappen): " + p.s.klus().stand.tip, p.s.klus().geluid.hamer);
	kijk(v.plekken.size() >= plekken && !v.plekken.empty(), "de verf eromheen is verbrand", static_cast<double>(v.plekken.size()));

	// het vuil, op een schoon stuk romp
	const double vuil = v.vuil;
	p.kies(WATER);
	Plaats schoon{0.0, 0.3, deuk.p.z};
	naast(p, schoon);
	const bool schoongemaakt = p.wrijf([&](double a, double b) { return p.op_boot({0.25 + 0.06 * a, 0.36 + 0.04 * b, schoon.z}); }, [&] { return v.vuil <= 0.0; }, 40.0);
	kijk(schoongemaakt, "het vuil eraf: " + p.s.klus().stand.tip, vuil, v.vuil);

	// omdraaien
	const Punt boeg = p.op_boot({1.0, 0.0, 0.0});
	p.druk([](Invoer& i) { i.klus_draai = true; });
	p.stap(3);
	const Punt boeg2 = p.op_boot({1.0, 0.0, 0.0});
	kijk(std::hypot(boeg.x - boeg2.x, boeg.z - boeg2.z) > 1.9 && p.s.klus().stand.donker > 0.5, "omgedraaid", std::hypot(boeg.x - boeg2.x, boeg.z - boeg2.z));

	// de giek op de schragen
	p.in = {};
	p.stap(60);
	p.loop(8.6, -14.6);
	p.loop(9.8, -19.2);
	const Houding giek = p.s.klus().hout[HOUT_GIEK];
	const auto op_giek = [&](double a, double b) { return Punt{giek.plek.x + giek.x.x * 0.13 * a + giek.z.x * 0.04, giek.plek.y + 0.03 + 0.03 * b, giek.plek.z + giek.x.z * 0.13 * a + giek.z.z * 0.04}; };
	p.mik(op_giek(0.0, 0.0));
	p.stap(3);
	kijk(p.s.klus().stand.uitleg.find("De giek") != std::string::npos && !p.s.hout_schade(HOUT_GIEK).punten.empty(), p.s.klus().stand.uitleg, p.ik().a, p.ik().d);
	p.kies(K80);
	p.wrijf(op_giek, [&] { return p.s.klus().stand.tip.find("krassen in het hout") != std::string::npos; }, 5.0);
	kijk(p.s.klus().stand.tip.find("te grof") != std::string::npos, p.s.klus().stand.tip);
	p.kies(K150);
	const bool glad = p.wrijf(op_giek, staat("Neem het stof"), 90.0);
	p.kies(WATER);
	const bool af = p.wrijf(op_giek, staat("Even wachten"), 60.0);
	p.mik(op_giek(0.0, 0.0));
	for (int i = 0; i < 1200 && !staat("blanke lak")(); i++) p.stap();
	p.kies(LAKVERF);
	gelukt = glad && af && p.wrijf(op_giek, staat("Zo goed als nieuw"), 60.0);
	kijk(gelukt, "de giek gelakt: " + p.s.klus().stand.tip, glad, af);

	kijk(p.vreemd == 0, "de handen blijven bij je (vreemde standen)", p.vreemd);
	MeterVraag vraag;
	const std::vector<MeterDing> scherm = meterbeeld(p.s.meters(), vraag);
	bool netjes = scherm.size() > 40;
	for (const MeterDing& d : scherm) for (size_t i = 0; i + 1 < d.punten.size() && d.soort != MeterDing::VAK; i += 2) netjes = netjes && d.punten[i] > -1.0f && d.punten[i] < 1921.0f && d.punten[i + 1] > -1.0f && d.punten[i + 1] < 1081.0f;
	kijk(netjes, "het scherm past", static_cast<double>(scherm.size()));
	p.druk([](Invoer& i) { i.in_uit = true; });
	kijk(!p.s.klus().bezig && !p.s.meters().klus && p.s.te_voet(), "gestopt met Enter, je staat er nog");
	Profiel terug;
	kijk(lees_profiel(p.s.profiel_tekst(), terug) && terug.vlet.plekken.size() == v.plekken.size() && terug.vlet.deuken.empty() && terug.vlet.vuil == 0.0, "alles is bewaard", static_cast<double>(terug.vlet.plekken.size()));
	p.loop(12.0, -15.7);
	p.loop(15.5, -15.7);
	kijk(p.s.klus().spul[K80].zichtbaar && p.s.klus().spul[HAMER].zichtbaar, "buiten: alles ligt weer in de verfhoek", p.ik().a);
	std::printf("%d fout\n", mis);
	return mis ? 1 : 0;
}
