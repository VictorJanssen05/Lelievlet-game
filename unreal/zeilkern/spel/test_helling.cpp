// De helling en de botenloods: de regels naast Godot (gereedschap/meet_helling.gd), en een hele rit: invaren, trekken, naar de loods duwen, parkeren,
// ophalen en weer te water.
#include <cmath>
#include <cstdio>
#include <fstream>
#include <functional>
#include <sstream>

#include "../bron/gd.h"
#include "../helling/erf.h"
#include "../helling/hulp.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
int mis = 0;
void meld(bool goed, const char* wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s helling, %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
}
double g(const zeil::Variant& v) { return zeil::getal(v); }

void naast_godot(const zeil::Variant& d) {
	using namespace helling;
	Terrein t;
	t.langs[1] = t.uit[0] = 1.0;
	double erg = 0.0;
	for (const zeil::Variant& r : d["kracht"]) {
		Kar k;
		k.vast = true;
		erg = std::fmax(erg, std::fabs(k.nodig(g(r[0]), VLET) - g(r[1])));
		k.vast = false;
		erg = std::fmax(erg, std::fabs(k.nodig(g(r[0]), VLET) - g(r[2])));
		erg = std::fmax(erg, 1000.0 * std::fabs(gelicht(g(r[0]), VLET) - g(r[3])));
	}
	meld(erg < 0.1, "trekkracht als in Godot (N verschil)", erg);
	int nr = 0, fout = 0;
	for (const bool open : {false, true}) {
		t.deur_open = open;
		for (int i = 0; i < 60; i++) for (int k = 0; k < 60; k++) for (int r = 0; r < 4; r++)
			fout += Erf::past(t, {2.0 + 28.0 * i / 59.0, -34.0 + 28.0 * k / 59.0, r * 0.7853981633974483 + 0.1}, VLET) != (zeil::geheel(d["past"][static_cast<int64_t>(nr++)]) == 1);
	}
	meld(fout == 0, "waar de kar past (verschillen, plekken)", fout, nr);
	fout = nr = 0;
	for (int i = 0; i < 120; i++) for (int k = 0; k < 120; k++) {
		const helling::Plek p = {-3.0 + 34.0 * i / 119.0, -51.0 + 51.0 * k / 119.0};
		const bool wil = zeil::geheel(d["muur"][static_cast<int64_t>(nr++)]) == 1;
		// precies op de rand rondt Godot anders af: dan telt een duizendste meter ernaast ook
		fout += t.geblokt(p, 0.35) != wil && t.geblokt(p, 0.349) != wil && t.geblokt(p, 0.351) != wil;
	}
	meld(fout == 0, "muren (verschillen, plekken)", fout, nr);
	for (const zeil::Variant& r : d["ritten"]) {
		Kar k;
		k.vast = k.trekt = true;
		erg = 0.0;
		for (int i = 0; i < 60 * r["kar"].size(); i++) {
			k.rij(1.0 / 60.0, 1.0, static_cast<int>(zeil::geheel(r["man"])), VLET);
			if (i % 60 == 59) erg = std::fmax(erg, std::fabs(k.d - g(r["kar"][static_cast<int64_t>(i / 60)])));
		}
		meld(erg < 1e-3, "omhoog getrokken (m verschil, man)", erg, g(r["man"]));
	}
	Erf e;
	e.vrij = true;
	t.deur_open = false;
	erg = 0.0;
	nr = 0;
	const double stuk[8][3] = {{-1, 0, 90}, {0, -1, 180}, {1, -1, 90}, {1, 0, 150}, {1, 1, 60}, {1, 0, 500}, {-1, 1, 200}, {1, -1, 300}};
	for (const auto& s : stuk) for (int i = 0; i < static_cast<int>(s[2]); i++) {
		e.rij(1.0 / 60.0, s[0], s[1], 0, t, VLET);
		if (i % 10 != 9) continue;
		const zeil::Variant& r = d["rit"][static_cast<int64_t>(nr++)];
		erg = std::fmax(erg, std::fabs(e.kar.a - g(r[0])) + std::fabs(e.kar.d - g(r[1])) + std::fabs(e.kar.hoek - g(r[2])) + (t.deur_open != (g(r[3]) > 0.5) ? 1.0 : 0.0));
	}
	meld(erg < 1e-3, "rit over het erf (m verschil, metingen)", erg, nr);
}
}  // namespace

int test_helling(VletSpel& s, const std::string& map) {
	mis = 0;
	std::ifstream f(map + "/helling_godot.json");
	std::stringstream tekst;
	tekst << f.rdbuf();
	bool goed = false;
	const zeil::Variant d = zeil::Variant::lees_json(tekst.str(), &goed);
	if (goed) naast_godot(d);
	else std::printf("       helling: geen meting van Godot, alleen de rit\n");

	helling::Terrein t;      // zoals in motorboot_beeld.json
	t.nul[0] = -566.6, t.nul[1] = -68.4;
	t.langs[0] = -0.4132046, t.langs[1] = 0.9106383, t.uit[0] = 0.9106383, t.uit[1] = 0.4132046;
	const auto plek = [&] { const Punt p = s.boot().plek; return t.naar_terrein(p.x, p.z); };
	const auto ik = [&] { return t.naar_terrein(s.loper().x, s.loper().z); };
	/// Speelt door tot het klaar is, of zoveel seconden.
	const auto speel = [&](double tijd, const Invoer& in, const std::function<bool()>& klaar) {
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			if (klaar && klaar()) return true;
			s.verder(1.0 / 60.0, in);
		}
		return klaar ? klaar() : true;
	};
	const auto tik = [&](bool Invoer::*wat) {
		Invoer in;
		in.*wat = true;
		s.verder(1.0 / 60.0, in);
	};
	const auto loop = [&](double a, double dd, double tijd) {
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			const helling::Plek p = ik();
			if (std::hypot(a - p.a, dd - p.d) < 0.15) return true;
			double x = 0.0, z = 0.0;
			t.naar_kaart({a, dd}, x, z);
			Invoer in;
			in.lopen.vooruit = 1.0;
			in.lopen.kijk = std::atan2(z - s.loper().z, -(x - s.loper().x));
			s.verder(1.0 / 60.0, in);
		}
		return false;
	};
	/// Draait de kar naar een hoek; hoever er nu nog moet, zoals het beeld het zegt (het sleepoog zit aan -x).
	const auto draai = [&](double hoek, Invoer& in) {
		const Houding& k = s.helling().kar;
		const double nu = std::atan2(-(k.x.x * t.langs[0] + k.x.z * t.langs[1]), k.x.x * t.uit[0] + k.x.z * t.uit[1]);
		const double fout = std::remainder(hoek - nu, 6.283185307179586);
		in.lopen.opzij = fout > 0.03 ? -1.0 : fout < -0.03 ? 1.0 : 0.0;
		return std::fabs(fout);
	};
	/// Duwt de kar naar een plek: eerst draaien, dan rijden.
	const auto duw = [&](double a, double dd, bool achteruit = false) {
		for (int i = 0; i < 60 * 60; i++) {
			const helling::Plek p = plek();
			double wa = a - p.a, wd = dd - p.d;
			if (std::hypot(wa, wd) < 0.25) return true;
			if (achteruit) wa = -wa, wd = -wd;
			Invoer in;
			if (draai(std::atan2(wa, -wd), in) < 0.12) in.lopen.vooruit = achteruit ? -1.0 : 1.0;
			s.verder(1.0 / 60.0, in);
		}
		return false;
	};
	const Invoer niets;
	Invoer trek, zak, wrik, hulp;
	trek.lopen.vooruit = 1.0;
	zak.lopen.vooruit = -1.0;
	wrik.grootschoot = -1.0;
	hulp.lopen.springen = true;

	double x = 0.0, z = 0.0;
	t.naar_kaart({20.9, 7.0}, x, z);
	s.zet_start(x, z, t.koers(0.0, -1.0) * 57.29577951308232);
	speel(0.2, niets, nullptr);
	const Punt rib = s.motorboten()[0].boot.plek;      // na de andere proeven kan hij ergens anders liggen
	const helling::Plek rib_plek = t.naar_terrein(rib.x, rib.z);
	meld(!s.motorboten()[0].zichtbaar || std::hypot(rib_plek.a - 20.9, rib_plek.d + 4.0) > 8.0, "de RIB ligt opzij als je aan komt varen", rib_plek.a, rib_plek.d);
	const std::string tip = s.meters().tip;
	meld(tip.find("gele paaltjes") != std::string::npos, tip.c_str());
	Invoer begin;
	begin.zwaard = begin.hijs_groot = begin.hijs_fok = true;
	s.verder(1.0 / 60.0, begin);
	const bool vast = speel(40.0, wrik, [&] { return s.meters().vast != 0; });
	meld(vast && std::fabs(plek().a - 20.9) < 0.8, "boven de kar gevaren (a, d)", plek().a, plek().d);
	speel(3.0, niets, nullptr);
	meld(std::hypot(plek().a - 20.9, plek().d + 2.0) < 0.15, "de kar houdt hem op zijn plek (a, d)", plek().a, plek().d);
	tik(&Invoer::in_uit);
	meld(s.te_voet(), "uitgestapt");
	loop(ik().a > 20.9 ? 23.6 : 17.4, -8.0, 12.0);
	loop(ik().a > 20.9 ? 23.6 : 17.4, -14.8, 12.0);
	const bool bij = loop(21.1, -15.0, 8.0);
	meld(bij && !s.meters().knoppen.empty(), s.meters().knoppen.empty() ? "niets te doen bij het touw" : s.meters().knoppen[0].wat.c_str(), ik().a, ik().d);
	tik(&Invoer::gebruiken);
	const double begin_d = plek().d;
	speel(4.0, trek, nullptr);
	const double alleen = begin_d - plek().d;
	// het losse eind van het touw: vlak achter hem hangt het nog, verderop ligt het op de grond
	double hangt = 0.0, ligt = 0.0;
	for (const Houding& h : s.helling().touw) {
		const helling::Plek p = t.naar_terrein(h.plek.x, h.plek.z);
		const double achter = ik().d - p.d, boven_grond = h.plek.y - helling::slip_h(p.d);
		if (achter > 0.75) ligt = std::fmax(ligt, boven_grond);
		if (achter > -0.1 && achter < 0.3) hangt = std::fmax(hangt, boven_grond);
	}
	meld(hangt > 0.4 && ligt > 0.0 && ligt < 0.06, "het losse eind hangt slap en ligt op de grond (m boven de grond, bij hem en verderop)", hangt, ligt);
	s.verder(1.0 / 60.0, hulp);
	const size_t komen = s.andere_lopers().size();
	speel(20.0, niets, [&] { return s.meters().tip.find("onderweg") == std::string::npos; });
	meld(komen >= 3, s.meters().tip.c_str(), static_cast<double>(komen));
	speel(4.0, trek, nullptr);
	meld(alleen > 0.3 && begin_d - alleen - plek().d > alleen, "met hulp gaat het sneller (m in 4 s, alleen en samen)", alleen, begin_d - alleen - plek().d);
	const bool boven = speel(90.0, trek, [&] { return plek().d < -16.85 && s.meters().bericht.empty(); });
	meld(boven && std::fabs(s.boot().plek.y - 0.70 - 0.62 - 0.336) < 0.03, "op de kant (d, hoogte)", plek().d, s.boot().plek.y);
	meld(!s.meters().kan_in, "in een boot op het droge stap je niet");

	loop(22.8, -17.5, 10.0);
	tik(&Invoer::gebruiken);
	speel(0.1, niets, nullptr);
	meld(!s.deel(MAST).zichtbaar && !s.zeil(0).zichtbaar && s.deel(ROMP).zichtbaar && !s.deel(ROER).zichtbaar, "de mast, de zeilen en het roer zijn eraf");
	s.verder(1.0 / 60.0, hulp);
	speel(20.0, niets, [&] { return s.andere_lopers().size() < 1; });
	const bool erf = duw(17.8, -15.7), binnen = duw(10.2, -15.7);
	meld(erf && binnen, "door de deuren de loods in geduwd (a, d)", plek().a, plek().d);
	tik(&Invoer::gebruiken);
	speel(10.0, niets, [&] { return s.helling().bok[helling::VRIJE_PLEK].zichtbaar; });
	speel(1.0, niets, nullptr);
	meld(s.helling().bok[helling::VRIJE_PLEK].zichtbaar && std::hypot(plek().a - 9.6, plek().d + 12.4) < 0.05, "geparkeerd op plek 2, naast de reservevlet (a, d)", plek().a, plek().d);
	const double kar_a = t.naar_terrein(s.helling().kar.plek.x, s.helling().kar.plek.z).a;
	meld(std::fabs(kar_a - 20.9) < 0.01 && s.motorboten()[0].zichtbaar, "de kar staat weer in de helling en de RIB ligt terug", kar_a);
	speel(35.0, niets, [&] { return s.andere_lopers().empty(); });
	meld(s.andere_lopers().empty(), "de helpers zijn naar huis");
	// de scouts aan wal: wie zit, zit op de bank, wie loopt, blijft op de kade of de steiger, en ze staan nooit in een muur
	std::vector<Punt> eerst;
	int zit = 0, nat = 0, muur = 0;
	double weg = 0.0;
	for (int i = 0; i < 60 * 60; i++) {
		s.verder(1.0 / 60.0, niets);
		std::vector<Punt> nu;
		for (const AndereLoper& l : s.klussers()) {
			if (l.plek.y > 1.2) continue;      // de praters op het balkon en de bewaker boven aan zijn paadje staan hoger dan de kade
			nu.push_back(l.plek);
			zit += l.lijf->doet() == LijfStand::ZIT;
			nat += l.plek.y < (l.lijf->doet() == LijfStand::ZIT ? 0.2 : 0.5) || l.plek.y > 1.0;
			muur += l.lijf->doet() == LijfStand::GANG && t.geblokt(t.naar_terrein(l.plek.x, l.plek.z), 0.15) && !(t.naar_terrein(l.plek.x, l.plek.z).d < helling::LOODS_D1 && t.naar_terrein(l.plek.x, l.plek.z).a > helling::LOODS_A0 && t.naar_terrein(l.plek.x, l.plek.z).a < helling::LOODS_A1);
		}
		if (eerst.empty()) eerst = nu;
		if (nu.size() == eerst.size()) for (size_t k = 0; k < nu.size(); k++) weg = std::fmax(weg, std::hypot(nu[k].x - eerst[k].x, nu[k].z - eerst[k].z));
	}
	meld(zit > 4.9 * 3600 && zit <= 5 * 3600, "vijf scouts zitten, wie net hielp gaat weer zitten (keer 3600)", zit / 3600.0);
	meld(weg > 8.0 && nat == 0 && muur == 0, "drie lopen heen en weer, niet door het water of een muur (m, fout)", weg, nat + muur);
	meld(!loop(9.6, -12.4, 4.0), "door de geparkeerde boot loop je niet heen (a, d)", ik().a, ik().d);
	const bool naar_deur = loop(12.7, -12.0, 3.0) && loop(12.65, -14.5, 6.0) && loop(12.0, -15.7, 6.0) && loop(15.0, -15.7, 6.0);
	meld(naar_deur, "door de open deuren naar buiten (a, d)", ik().a, ik().d);
	loop(14.4, -15.7, 3.0);
	tik(&Invoer::gebruiken);
	speel(2.0, niets, nullptr);
	meld(!loop(11.0, -15.7, 4.0), "met de deuren dicht kom je er niet in (a, d)", ik().a, ik().d);
	tik(&Invoer::gebruiken);
	loop(8.6, -15.7, 8.0);
	const bool dichtbij = loop(9.0, -14.0, 4.0) || !s.meters().knoppen.empty();
	meld(dichtbij && !s.meters().knoppen.empty(), s.meters().knoppen.empty() ? "niets te doen bij de boot" : s.meters().knoppen[0].wat.c_str(), ik().a, ik().d);
	tik(&Invoer::gebruiken);
	speel(8.0, niets, [&] { return s.meters().tip.empty() && !s.meters().knoppen.empty(); });
	const bool uit = duw(17.8, -15.7, true) && duw(20.9, -17.0, true);
	meld(uit, "achteruit de loods weer uit (a, d)", plek().a, plek().d);
	for (int i = 0; i < 1200; i++) {
		Invoer in;
		if (draai(0.0, in) < 0.05) break;
		s.verder(1.0 / 60.0, in);
	}
	tik(&Invoer::gebruiken);
	speel(9.0, niets, [&] { return s.deel(MAST).zichtbaar; });
	meld(s.deel(MAST).zichtbaar && std::hypot(plek().a - 20.9, plek().d + 16.9) < 0.1, "op de rails, met mast (a, d)", plek().a, plek().d);
	const helling::Plek w = ik();
	loop(23.6, w.d, 5.0);
	loop(23.6, -29.0, 9.0);
	loop(21.2, -28.0, 5.0);
	tik(&Invoer::gebruiken);
	const bool onder = speel(50.0, zak, [&] { return plek().d > -2.05; });      // hij deint nog een paar centimeter aan de kar
	speel(3.0, niets, nullptr);
	meld(onder && std::fabs(s.boot().plek.y) < 0.3, "weer te water (d, hoogte)", plek().d, s.boot().plek.y);
	meld(s.meters().vast != 0 && s.deel(ZWAARD).zichtbaar, "hij ligt nog aan de kar");
	loop(23.6, -14.8, 14.0);
	loop(23.6, -2.5, 10.0);
	tik(&Invoer::in_uit);
	meld(!s.te_voet(), "ingestapt");
	tik(&Invoer::vastmaken);
	speel(6.0, niets, nullptr);
	meld(s.meters().vast == 0 && plek().d > -0.5, "losgegooid: hij glijdt de helling af (d)", plek().d);
	s.zet_start(-283.0, -351.0, 73.0);
	speel(1.0, niets, nullptr);
	meld(s.motorboten()[0].zichtbaar && s.meters().vaart_kn > 0.3, "opnieuw op de plas: alles weer gewoon (knopen)", s.meters().vaart_kn);
	return mis;
}
