// Schade aan je eigen vlet: klappen, regels, klussen en deuken naast Godot leggen, en in het spel ergens tegenaan varen.
//   test_schade <map van het spel> <map met schade_godot.txt van gereedschap/meet_schade.gd>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

#include "../eigen/boot_schade.h"
#include "../eigen/plaats.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace eigen;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s schade: %s (%.4f, %.4f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

struct Regel { std::string naam; std::vector<double> w; };
Plaats drie(const std::vector<double>& w, size_t i) { return {w[i], w[i + 1], w[i + 2]}; }
struct Ergst { double wat = 0.0; void met(double a, double b) { wat = std::max(wat, std::fabs(a - b)); } };

void meter(const std::vector<Regel>& r, size_t& i) {
	static Ergst af;
	static int proeven = 0, scheef = 0;
	SchadeMeter m;
	const Stof stof = static_cast<Stof>(static_cast<int>(r[i].w[0]));
	std::vector<Klap> uit;
	size_t nr = 0;
	for (i++; r[i].naam != "einde"; i++) {
		const std::vector<double>& w = r[i].w;
		if (r[i].naam == "klap") {
			if (uit.empty()) uit = m.haal();
			if (nr >= uit.size()) { scheef++; continue; }
			const Klap& k = uit[nr++];
			if (k.schuur != (w[0] > 0.5)) scheef++;
			const double mijn[9] = {k.x, k.z, k.nx, k.nz, k.e, k.v, k.vt, k.druk, k.weg};
			for (size_t j = 0; j < 9; j++) af.met(mijn[j] / std::max(1.0, std::fabs(w[j + 1])), w[j + 1] / std::max(1.0, std::fabs(w[j + 1])));
			continue;
		}
		if (r[i].naam == "c") m.contact(1, stof, w[0], w[1], w[2], w[3], w[4], w[5], w[6], 0.5, 1.0 / 60.0);
		m.stap(1.0 / 60.0);
	}
	if (++proeven == 40) kijk(scheef == 0 && af.wat < 1e-4, "klappen en schuursporen als in Godot", af.wat, scheef);
}

void regels(const std::vector<Regel>& r, size_t& i, const Huid& huid) {
	static Ergst af;
	static int proeven = 0, scheef = 0;
	Schade s;
	size_t p = 0, d = 0;
	bool gebrand = false;
	const auto brand = [&] { if (!gebrand && !s.deuken.empty()) verbrand(s, Deuk(s.deuken[0]), huid, 99); gebrand = true; };
	for (i++; r[i].naam != "einde"; i++) {
		const std::vector<double>& w = r[i].w;
		if (r[i].naam == "doe") {
			Klap k;
			k.schuur = w[0] > 0.5;
			k.stof = static_cast<Stof>(static_cast<int>(w[1]));
			k.x = w[2], k.z = w[3], k.nx = w[4], k.nz = w[5], k.stoot = w[6] > 0.5, k.wal = w[7] > 0.5, k.e = w[8], k.v = w[9], k.vt = w[10], k.druk = w[11], k.weg = w[12];
			if (niveau(verwerk(s, k, huid, static_cast<int64_t>(w[13]), static_cast<int>(w[14]))) != static_cast<int>(w[15])) scheef++;
			continue;
		}
		brand();
		if (r[i].naam == "plek") {
			if (p >= s.plekken.size()) { scheef++; continue; }
			const SchadePlek& q = s.plekken[p++];
			if (q.id != w[0] || q.zone != static_cast<int>(w[1]) || q.soort != static_cast<int>(w[2]) || q.zaad != w[3]) scheef++;
			af.met(q.r, w[4]), af.met(q.ernst, w[5]), af.met(q.hoek, w[6]), af.met(ver(q.p, drie(w, 7)), 0.0), af.met(ver(q.n, drie(w, 10)), 0.0);
		} else {
			if (d >= s.deuken.size()) { scheef++; continue; }
			const Deuk& q = s.deuken[d++];
			if (q.id != w[0] || q.zaad != w[1]) scheef++;
			af.met(q.r, w[2]), af.met(q.diep, w[3]), af.met(ver(q.p, drie(w, 4)), 0.0), af.met(ver(q.n, drie(w, 7)), 0.0);
		}
	}
	if (p != s.plekken.size() || d != s.deuken.size()) scheef++;
	if (++proeven == 12) kijk(scheef == 0 && af.wat < 0.0025, "720 klappen geven dezelfde krassen en deuken", af.wat, scheef);
}

void klussen(const std::vector<Regel>& r, size_t& i) {
	static Ergst af;
	static int proef = 0, scheef = 0;
	const std::vector<double>& k0 = r[i].w;
	SchadePlek p;
	p.zone = static_cast<Zone>(static_cast<int>(k0[0]));
	p.soort = static_cast<Soort>(static_cast<int>(k0[1]));
	p.gaaf = k0[2] > 0.5;
	p.ernst = k0[3];
	p.r = k0[4];
	p.zaad = static_cast<int>(k0[5]);
	p.p = {0.4, 0.42, 0.8};
	p.n = {0.05, 0.1, 1.0};
	KlusPlek k(p);
	const std::vector<double>& v = r[++i].w;
	k.vul({}, std::vector<float>(v.begin(), v.end()));
	if (k.grootte() != static_cast<int>(k0[6])) scheef++;
	const int keuze = p.zone == LAK && proef > 6 ? K120 : proef % 2 == 0 ? K80 : K150;
	int stap = 0;
	i++;
	while (k.d.stap != KLAAR && stap < 6000) {
		stap++;
		int spul = keuze;
		if (k.d.stap == SCHUREN && p.zone == LAK && stap > 900) spul = K240;
		if (k.d.stap != SCHUREN) {
			spul = WATER;
			for (int q = SPULLEN; q-- > 0;) if (k.nodig(q)) spul = q;
		}
		const KlusPlek::Uitkomst u = k.werk(spul, 0.5 + 0.46 * std::sin(stap * 0.11), 0.5 + 0.46 * std::sin(stap * 0.073), 1.0 / 60.0);
		k.wacht(1.0 / 60.0);
		if (stap % 50 != 0 && u != KlusPlek::STAP_KLAAR) continue;
		const std::vector<double>& w = r[i].w;
		if (r[i].naam != "w") { scheef++; continue; }
		i++;
		if (static_cast<int>(w[0]) != stap || static_cast<int>(w[1]) != k.d.stap || std::fabs(w[2] - k.grootte()) > 2) scheef++;
		af.met(w[3], k.voortgang()), af.met(w[4], k.erbij()), af.met(w[5], k.krassen());
	}
	while (r[i].naam != "einde") scheef++, i++;
	if (++proef == 12) kijk(scheef == 0 && af.wat < 0.01, "twaalf plekken opknappen gaat stap voor stap gelijk", af.wat, scheef);
}

Schade alles_stuk(const Huid& huid) {
	Schade s;
	for (int i = 0; i < 26; i++) {
		Klap k;
		k.stof = STAAL;
		k.x = -2.3 + (i % 13) * 0.38;
		k.z = i < 13 ? 0.9 : -0.9;
		k.nz = i < 13 ? 1.0 : -1.0;
		k.e = 60.0 + 95.0 * (i % 11);
		k.v = 1.0;
		k.vt = i % 3 == 0 ? 1.5 : 0.0;
		verwerk(s, k, huid, 1);
	}
	return s;
}

void in_het_spel(const std::string& map, const std::string& glb) {
	vletspel::VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return vletspel::lees_los(map, n); }, 0);
	kijk(fout.empty(), "het spel laadt " + fout);
	kijk(s.zet_romp(glb), "de romp is te lezen");
	Profiel p;
	p.vlet.er = true;
	p.vlet.naam = "Proef";
	p.vlet.nummer = "12";
	p.vlet.plek = s.boot_nr();
	s.zet_profiel(profiel_tekst(p));
	vletspel::Invoer in;
	in.automaat = true;
	for (int i = 0; i < 1200; i++) s.verder(1.0 / 60.0, in);
	const EigenVlet& v = s.profiel().vlet;
	kijk(v.uren > 0.004 && v.meters > 10.0 && v.vuil > 0.0 && v.plekken.empty(), "varen telt uren, meters en vuil, zonder schade", v.meters, v.vuil);
	in = {};
	in.grootschoot = -1.0;
	std::string bericht;
	for (int koers = 0; koers < 8 && v.plekken.empty(); koers++) {      // recht op de kant af tot er iets geraakt is
		s.zet_start(-541.0, -115.0, koers * 45.0);
		in.automaat = true;
		in.koers_doel = koers * 45.0;
		for (int i = 0; i < 3600 && bericht.empty(); i++) {
			s.verder(1.0 / 60.0, in);
			if (s.meters().bericht.find("lak") != std::string::npos || s.meters().bericht.find("omp") != std::string::npos) bericht = s.meters().bericht;
		}
	}
	kijk(!v.plekken.empty() && v.botsingen > 0 && !bericht.empty(), "ergens tegenaan varen geeft schade: " + bericht, static_cast<double>(v.plekken.size()), v.botsingen);
	Profiel terug;
	kijk(lees_profiel(s.profiel_tekst(), terug) && terug.vlet.plekken.size() == v.plekken.size(), "de schade wordt bewaard");
	kijk(!s.schade().punten.empty(), "en is te zien op de romp", static_cast<double>(s.schade().punten.size() / 9));
	const size_t was = v.plekken.size();
	s.zet_boot(s.boot_nr() == 0 ? 1 : 0);
	Klap k;
	for (int i = 0; i < 600; i++) s.verder(1.0 / 60.0, in);
	kijk(v.plekken.size() == was, "een boot van de club houdt niets over", static_cast<double>(was));
}
}

int main(int argc, char** argv) {
	if (argc < 3) return 1;
	const std::string spel = argv[1];
	Huid huid;
	kijk(huid.lees(vletspel::lees_los(spel, "vlet_huid.json")), "vlet_huid.json is te lezen");
	std::ifstream g(spel + "/unreal/LelievletUnreal/Bron/vlet_romp.glb", std::ios::binary);
	std::ostringstream t;
	t << g.rdbuf();
	Romp romp;
	kijk(romp.lees_glb(t.str()) && !romp.lees_glb(t.str().substr(0, 5000)) && romp.er(), "vlet_romp.glb is te lezen, een half bestand niet");
	std::vector<Regel> r;
	std::ifstream f(std::string(argv[2]) + "/schade_godot.txt");
	for (std::string regel; std::getline(f, regel);) {
		std::istringstream q(regel);
		Regel n;
		q >> n.naam;
		for (double w; q >> w;) n.w.push_back(w);
		r.push_back(n);
	}
	std::vector<Deuk> deuken(2);
	deuken[0] = {1, {0.5, 0.33, 0.84}, {0.1, 0.0, 1.0}, 0.27, 0.035, 311, 0};
	deuken[1] = {2, {2.3, 0.4, -0.36}, {0.4, 0.0, -0.9}, 0.33, 0.05, 77, 0};
	const std::vector<Kuil> kuil = kuilen(deuken);
	Ergst duw_af;
	for (size_t i = 0; i < r.size(); i++) {
		const std::vector<double>& w = r[i].w;
		if (r[i].naam == "meter") meter(r, i);
		else if (r[i].naam == "staat") regels(r, i, huid);
		else if (r[i].naam == "klus") klussen(r, i);
		else if (r[i].naam == "duw") {
			Plaats q = drie(w, 0), n = drie(w, 3);
			duw(q, n, kuil);
			duw_af.met(ver(q, drie(w, 6)), 0.0), duw_af.met(ver(n, drie(w, 9)), 0.0);
		} else if (r[i].naam == "romp") {
			const double n = static_cast<double>(romp.buitenkant(static_cast<Zone>(static_cast<int>(w[0]))).p.size() / 3);
			kijk(std::fabs(n - w[1]) < 0.02 * w[1], "evenveel buitenkant als in Godot, onderdeel " + std::to_string(static_cast<int>(w[0])), n, w[1]);
		} else if (r[i].naam == "vel") {
			const Vel onder = romp.onder(static_cast<Zone>(static_cast<int>(w[0])), drie(w, 1), drie(w, 4), 0.2);
			const VelOpRomp vel = op_huid(onder, kuil, 0.003);
			Plaats som{};
			for (const Plaats& q : vel.p) som = som + q * (1.0 / static_cast<double>(vel.p.size()));
			// het glb is elders in driehoeken geknipt dan Godots eigen mesh: aan de rand schelen er een paar
			kijk(std::fabs(static_cast<double>(onder.p.size() / 3) - w[7]) <= 8 && std::fabs(static_cast<double>(vel.p.size() / 3) - w[8]) < 0.03 * w[8] && ver(som, drie(w, 9)) < 0.006, "het vel over een deuk", static_cast<double>(vel.p.size() / 3), w[8]);
		} else if (r[i].naam == "vervorm") {
			for (const RompDeel& d : romp.delen()) {
				if (d.stof.rfind(w[0] == 0.0 ? "lak" : "berghout", 0) != 0) continue;
				Mesh uit;
				vervorm(d.mesh, kuil, true, uit);
				kijk(std::fabs(static_cast<double>(uit.hoek.size() / 3) - w[2]) < 0.01 * w[2], "de deuk in " + d.stof, static_cast<double>(uit.hoek.size() / 3), w[2]);
			}
		}
	}
	kijk(!r.empty() && duw_af.wat < 1e-5, "een deuk duwt elk punt even ver", duw_af.wat);

	Schade s = alles_stuk(huid);
	BootSchade b(romp, huid);
	b.neem_over(s);
	const SchadeBeeld& beeld = b.beeld();
	bool goed = !beeld.punten.empty() && beeld.uv.size() / 2 == beeld.punten.size() / 3;
	for (const float w : beeld.punten) goed = goed && std::isfinite(w) && std::fabs(w) < 3.2f;
	for (const float w : beeld.uv) goed = goed && w >= 0.0f && w <= 1.0f;
	kijk(goed && s.deuken.size() > 4, "een vlet vol schade tekent netjes", static_cast<double>(s.plekken.size()), static_cast<double>(s.deuken.size()));
	const int versie = beeld.plaat_versie;
	b.beeld();
	kijk(beeld.plaat_versie == versie, "zonder verandering geen nieuw plaatje");
	const Romp::Raak h = romp.raak({0.1, 0.4, 2.0}, {0.0, 0.0, -1.0}, 2.0);
	kijk(h.er && h.normaal.z > 0.7, "je kunt op de romp mikken", h.punt.z);
	const Deuk d = s.deuken[0];
	BootSchade::Stook u = b.sla(s, d.p, 0.1);
	kijk(u == BootSchade::KOUD, "koud staal geeft niet mee");
	int beurten = 0;
	while (b.stook(s, d.p, 0.1, 5) != BootSchade::HEET && beurten < 100) beurten++;
	const size_t was = s.deuken.size();
	for (int i = 0; i < 400 && u != BootSchade::DEUK_ERUIT; i++) {
		b.verder(1.0 / 60.0);
		u = b.sla(s, d.p, 1.0 / 60.0);
		if (u == BootSchade::KOUD) while (b.stook(s, d.p, 0.1, 5) != BootSchade::HEET) {}
	}
	kijk(u == BootSchade::DEUK_ERUIT && s.deuken.size() == was - 1, "heet stoken en kloppen: de deuk is eruit", beurten);
	in_het_spel(spel, t.str());
	std::printf("%d fout\n", mis);
	return mis ? 1 : 0;
}
