// Aan wal: de loopkaart naast vierduizend plekken uit Godot (plekken.json), en een rondje uitstappen, lopen, zwemmen en weer aan boord.
#include <array>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../bron/gd.h"
#include "../spel/lees_los.h"
#include "../spel/vlet_spel.h"
#include "stappen.h"

using namespace vletspel;

/// Tien tellen lopen of rennen: hoeveel stappen je hoort, hoe hard, en waarop.
static int stappen_test(const std::string& spel) {
	Loopkaart kaart;
	Lijf lijf;
	kaart.lees(lees_los(spel, "loopkaart.bin"));
	if (!lijf.lees(lees_los(spel, "te_voet.json"), lees_los(spel, "te_voet.bin")).empty()) return 1;
	int mis = 0;
	const auto proef = [&](const char* wat, bool ren, bool buk, bool kade, bool dek, int min, int max, double hard, Ondergrond op) {
		Loper l;
		Stappen s;
		l.zet(kaart, 0.0, 0.0, 0.0, 0.0);
		l.zwemt = false;
		l.op_dek = dek;
		l.vaart = ren ? 6.4 : buk ? 1.2 : 2.4;
		l.buk = buk ? 1.0 : 0.0;
		int n = 0;
		double luid = 0.0;
		for (int i = 0; i < 600; i++) {
			lijf.volg(1.0 / 60.0, l.stand());
			s.stap(l, lijf, kaart, kade);
			n += s.sterkte > 0.0;
			luid = std::fmax(luid, s.sterkte);
		}
		const bool goed = n >= min && n <= max && luid == hard && s.waarop == op;
		if (!goed) mis++;
		std::printf("%s voetstappen, %s: %d in tien tellen, %.2f hard\n", goed ? "[GOED]" : "[FOUT]", wat, n, luid);
	};
	proef("lopen op gras", false, false, false, false, 14, 40, 0.42, Ondergrond::GRAS);
	proef("rennen op een dek", true, false, false, true, 22, 60, 0.6, Ondergrond::HOUT);
	proef("sluipen", false, true, false, false, 8, 40, 0.25, Ondergrond::GRAS);
	Loper stil;
	Stappen s;
	stil.vaart = 0.0;
	int n = 0;
	for (int i = 0; i < 300; i++) {
		lijf.volg(1.0 / 60.0, stil.stand());
		s.stap(stil, lijf, kaart, false);
		n += s.sterkte > 0.0;
	}
	if (n > 0) mis++;
	std::printf("%s voetstappen, stilstaan: %d\n", n == 0 ? "[GOED]" : "[FOUT]", n);
	return mis;
}

static int kaart_test(const std::string& spel) {
	std::ifstream f(spel + "/unreal/zeilkern/wal/plekken.json", std::ios::binary);
	std::stringstream t;
	t << f.rdbuf();
	const zeil::Variant d = zeil::Variant::lees_json(t.str());
	Loopkaart kaart;
	if (!kaart.lees(lees_los(spel, "loopkaart.bin")) || !d.has("plekken")) { std::printf("[FOUT] loopkaart niet te lezen\n"); return 1; }
	int n = 0, hoogte = 0, water = 0, muur = 0;
	for (const zeil::Variant& q : d["plekken"]) {
		const double x = zeil::getal(q[0]), z = zeil::getal(q[1]);
		const Grond g = kaart.op(x, z);
		const bool nat = zeil::getal(q[3]) > 0.5;
		n++;
		if (g.water != nat) water++;
		else if (!nat && std::fabs(g.hoogte - zeil::getal(q[2])) > 0.05) hoogte++;
		if (kaart.muur(x, z) != (zeil::getal(q[4]) > 0.5)) muur++;
	}
	// vakjes van 25 cm: aan de rand van een steiger of muur mag het schelen
	const bool ok = n == 4000 && hoogte < 40 && water < 80 && muur < 80;
	std::printf("%s loopkaart: van %d plekken anders dan in Godot: hoogte %d, water %d, muur %d\n", ok ? "[GOED]" : "[FOUT]", n, hoogte, water, muur);
	return ok ? 0 : 1;
}

int test_wal(VletSpel& s, const std::string& spel) {
	int mis = kaart_test(spel) + stappen_test(spel), klonk[3] = {};
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s aan wal, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const auto tik = [&](const Invoer& in) {
		s.verder(1.0 / 60.0, in);
		if (s.meters().stap > 0.0) klonk[s.meters().stap_op]++;
	};
	Invoer niets, vast, strijk, wissel;
	vast.vastmaken = true;
	strijk.hijs_groot = strijk.hijs_fok = true;
	wissel.in_uit = true;
	const auto loop_naar = [&](double x, double z, double t, bool rennen) {      // geeft hoe ver het nog is
		double ver = 0.0;
		for (int i = 0; i < static_cast<int>(t * 60.0); i++) {
			const Punt p = s.loper();
			ver = std::hypot(x - p.x, z - p.z);
			if (ver < 0.25) break;
			Invoer in;
			in.lopen.vooruit = 1.0;
			in.lopen.rennen = rennen;
			in.lopen.kijk = std::atan2(z - p.z, -(x - p.x));
			tik(in);
		}
		return ver;
	};

	s.zet_start(-283.0, -351.0, 73.0);
	tik(wissel);
	meld(!s.te_voet() && !s.meters().kan_uit, "midden op de plas kun je niet uitstappen", 0.0, 0.0);
	s.zet_windkracht(3.0);
	s.zet_start(-541.3, -73.7, 138.4);
	tik(strijk);
	for (int i = 0; i < 1200 && (s.meters().vaart_kn > 0.9 || s.meters().kan_vast == 0); i++) tik(niets);
	tik(vast);
	for (int i = 0; i < 300; i++) tik(niets);
	const bool kon = s.meters().kan_uit;
	tik(wissel);
	const Punt op = s.loper();
	meld(kon && s.te_voet() && std::fabs(op.y - 0.69) < 0.03, "op de steiger stappen (hoogte)", op.y, 0.0);
	for (int i = 0; i < 240; i++) tik(niets);      // eerst helemaal over het boord
	double laag = 9.0, hoog = -9.0;
	for (size_t i = 1; i < s.lijf().punten().size(); i += 3) {
		laag = std::fmin(laag, s.lijf().punten()[i]);
		hoog = std::fmax(hoog, s.lijf().punten()[i]);
	}
	meld(std::fabs(laag) < 0.03 && hoog > 1.6 && hoog < 1.85, "staan: laagste en hoogste punt van zijn lijf", laag, hoog);

	// de wegwijzer: draai je tot een pijl recht vooruit wijst, dan sta je met je gezicht naar die plek
	const auto weg = [&](const char* naam) {
		for (const Wegwijs& w : s.meters().wegen) if (w.naam == naam) return w;
		return Wegwijs{"", -1.0, 9.0};
	};
	Invoer kijk;
	kijk.lopen.kijk = 1.0;
	tik(kijk);
	const Wegwijs eerst = weg("Botenloods");
	kijk.lopen.kijk -= eerst.hoek;
	tik(kijk);
	const double recht = weg("Botenloods").hoek;
	kijk.lopen.vooruit = 1.0;
	for (int i = 0; i < 60; i++) tik(kijk);
	meld(eerst.ver > 6.0 && std::fabs(recht) < 0.01 && weg("Botenloods").ver < eerst.ver - 0.4 && weg("Thor").ver > 0.0 && weg("Je boot").ver < 0.0, "de wegwijzer naar de loods (m eerst, m na een tel lopen)", eerst.ver, weg("Botenloods").ver);
	loop_naar(op.x, op.z, 5.0, false);

	// springen vanaf de steiger het water in, terugzwemmen, en weer op de steiger
	double top = 0.0;
	Invoer spring;
	spring.lopen.springen = true;
	tik(spring);
	for (int i = 0; i < 90; i++) {
		tik(niets);
		top = std::fmax(top, s.loper().y);
	}
	meld(top > 1.35 && top < 1.65 && std::fabs(s.loper().y - op.y) < 0.02, "springen (hoogste punt, daarna)", top, s.loper().y);
	const Punt boot = s.boot().plek;
	const double wx = op.x - boot.x, wz = op.z - boot.z, l = std::hypot(wx, wz);
	Punt nat{};
	bool zwom = false;
	for (int hoek = 0; hoek < 16 && !zwom; hoek++) {      // ergens is de rand
		const double a = hoek * 0.3927;
		loop_naar(op.x + std::cos(a) * 6.0, op.z + std::sin(a) * 6.0, 6.0, false);
		zwom = s.meters().zwemt;
		nat = s.loper();
	}
	meld(zwom && nat.y < -0.1 && nat.y > -0.6, "van de steiger in het water (hoogte)", nat.y, 0.0);
	loop_naar(boot.x, boot.z, 12.0, false);      // dwars door de boot kan niet
	const Punt bij = s.loper();
	meld(std::hypot(bij.x - boot.x, bij.z - boot.z) > 0.9 && s.meters().kan_in, "zwemmen: de romp houdt je tegen (m)", std::hypot(bij.x - boot.x, bij.z - boot.z), l);
	loop_naar(nat.x, nat.z, 20.0, false);      // om de boot heen terug naar waar hij erin viel
	loop_naar(op.x + wx / l * 0.5, op.z + wz / l * 0.5, 20.0, false);      // niet precies op de rand
	const double terug = std::hypot(s.loper().x - op.x, s.loper().z - op.z);
	meld(!s.meters().zwemt && std::fabs(s.loper().y - op.y) < 0.02, "terug op de steiger (m ernaast)", terug, s.loper().y);
	tik(wissel);
	meld(!s.te_voet() && s.meters().vast == 1, "weer aan boord, de boot ligt nog vast", s.meters().vast, 0.0);

	// dezelfde route als -walfoto in Unreal: een stukje zwemmen, de steiger op en naar het terrein
	tik(wissel);
	double rest_ver = 0.0;
	bool nat_geweest = false;
	for (const auto& p : {std::array<double, 3>{-526.0, -62.0, 0.0}, {-532.8, -61.0, 0.0}, {-531.5, -65.6, 0.0}, {-545.0, -72.2, 0.0}, {-558.0, -79.0, 1.0}, {-566.0, -78.0, 1.0}, {-576.0, -79.0, 0.0}}) {
		rest_ver = std::fmax(rest_ver, loop_naar(p[0], p[1], 14.0, p[2] > 0.5));
		nat_geweest = nat_geweest || s.meters().zwemt;
	}
	meld(rest_ver < 0.3 && nat_geweest && !s.meters().zwemt, "van de boot naar het terrein (m ernaast, hoogte)", rest_ver, s.loper().y);
	meld(klonk[0] > 0 && klonk[1] > 0, "stappen op hout en op steen", klonk[0], klonk[1]);
	s.zet_start(-541.3, -73.7, 138.4);
	tik(strijk);
	for (int i = 0; i < 1200 && (s.meters().vaart_kn > 0.9 || s.meters().kan_vast == 0); i++) tik(niets);
	tik(vast);
	for (int i = 0; i < 300; i++) tik(niets);

	// over de steiger naar de kade en tegen het clubhuis aan rennen
	tik(wissel);
	double ver = 0.0, snel = 0.0, sprong = 0.0;
	Punt was = s.loper();
	std::vector<float> lijf = s.lijf().punten();
	const Punt begin = was;
	for (int i = 0; i < 60 * 40; i++) {
		Invoer in;
		in.lopen.vooruit = 1.0;
		in.lopen.rennen = i > 600;
		in.lopen.kijk = i * 0.002;
		tik(in);
		const Punt p = s.loper();
		snel = std::fmax(snel, std::hypot(p.x - was.x, p.z - was.z) * 60.0);
		ver = std::fmax(ver, std::hypot(p.x - begin.x, p.z - begin.z));
		was = p;
		for (size_t k = 0; k < lijf.size(); k++) sprong = std::fmax(sprong, std::fabs(s.lijf().punten()[k] - lijf[k]));
		lijf = s.lijf().punten();
	}
	meld(ver > 5.0 && snel < 7.0, "rondrennen (m ver, m/s)", ver, snel);
	meld(sprong < 0.40, "zijn lijf beweegt zonder schokken (m per beeld)", sprong, 0.0);
	double scheef = 0.0;      // midden in een overgang moeten de botten haaks en even groot blijven, anders past het model met skelet niet
	Lijf half;
	half.lees(lees_los(spel, "te_voet.json"), lees_los(spel, "te_voet.bin"));
	const double maat = std::hypot(half.stand_nu()[0], half.stand_nu()[1], half.stand_nu()[2]);
	for (int k = 0; k < 90; k++) {
		half.volg(1.0 / 60.0, {k < 30 ? LijfStand::GANG : k < 60 ? LijfStand::ZWEM : LijfStand::TREK, 1.7, 0.5});
		for (size_t b = 0; b < half.stand_nu().size(); b += 12) for (size_t r = 0; r < 3; r++) {
			const float *u = &half.stand_nu()[b + r * 3], *v = &half.stand_nu()[b + (r + 1) % 3 * 3];
			scheef = std::fmax(scheef, std::fmax(std::fabs(std::hypot(u[0], u[1], u[2]) - maat), std::fabs(u[0] * v[0] + u[1] * v[1] + u[2] * v[2])));
		}
	}
	meld(scheef < 0.001, "botten blijven haaks tussen twee bewegingen", scheef, 0.0);
	double los = 0.0, sprongetje = 0.0;      // trekken: de handen achter elkaar aan zijn kant van het touw, en de armen worden niet langer of schokkerig
	for (const double kant : {1.0, -1.0}) {
		Greep was{};
		for (int k = 0; k < 240; k++) {
			const double kracht = std::clamp((k - 120) / 40.0, 0.0, 1.0);
			half.volg(1.0 / 60.0, {LijfStand::TREK, 0.8 * kracht, kracht});
			const Greep g = half.grijp(kant);
			if (k > 20) los = std::fmax(los, std::fmax(std::fabs(g.achter[2] - kant * 0.13), std::fabs(g.voor[2] - kant * 0.06)));
			if (g.voor[0] < g.achter[0] || g.achter[1] < 0.9 || g.voor[1] > 1.45) los = 9.0;
			if (k > 20) for (size_t i = 0; i < 3; i++) sprongetje = std::fmax(sprongetje, std::fabs(g.voor[i] - was.voor[i]));
			was = g;
		}
	}
	meld(los < 0.08 && sprongetje < 0.03, "allebei de handen op het touw (m ernaast, m per beeld)", los, sprongetje);
	s.zet_windkracht(4.0);
	s.zet_start(-283.0, -351.0, 73.0);
	meld(!s.te_voet(), "opnieuw beginnen is aan boord", 0.0, 0.0);
	return mis;
}
