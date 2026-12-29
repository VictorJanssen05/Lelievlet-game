// Schroefwater, spetters, deinende havenvletten en stootwillen.
#include <chrono>
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

static double nu_ms() { return std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now().time_since_epoch()).count(); }

/// plaat: hier komt het schroefwater als plaatje (ppm), of leeg.
int test_effect(VletSpel& s, const std::string& plaat) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	Punt oog;
	double duur = 0.0, ergst = 0.0;
	int keer = 0;
	const auto tik = [&](const Invoer& in) {
		s.verder(1.0 / 60.0, in);
		const Punt p = s.vaartuig().plek;
		oog = {p.x - 8.0, 3.0, p.z};
		s.hekgolf();      // volgt de boot; het veld zelf is hier niet nodig
		s.effecten(oog);
		const double toen = nu_ms();
		if (s.schroefwater().begin(p.x, p.z)) {
			for (int i = 0; i < Schroefwater::BANEN; i++) s.schroefwater().baan(i);
			duur += nu_ms() - toen;
			ergst = std::fmax(ergst, nu_ms() - toen);
			keer++;
		}
	};
	const auto dekking = [&](int kanaal) {
		double som = 0.0;
		const auto& k = s.schroefwater().kaart();
		for (size_t i = static_cast<size_t>(kanaal); i < k.size(); i += 4) som += k[i] / 255.0;
		return som * Schroefwater::TEXEL * Schroefwater::TEXEL;
	};
	// natuurkunde van de straal
	{
		const SchroefSoort& r = *schroefsoort("rib");
		const Straal stil = straal(r, 0, 0, kracht_buitenboord(r, 1.0, 0.0), 1.0, 0.0, 0.0), snel = straal(r, 0, 0, kracht_buitenboord(r, 1.0, 10.0), 1.0, 0.0, 10.0), terug = straal(r, 0, 0, kracht_buitenboord(r, -1.0, 0.0), 1.0, 0.0, 0.0);
		meld(stil.vx < -6.0 && stil.vx > -7.5 && stil.wit == 1.0, "vol gas en stil spuit het water naar achteren (m/s, wit)", stil.vx, stil.wit);
		meld(snel.vx > stil.vx * 0.5 && snel.vx < 0.0 && snel.wit > 0.9, "met vaart blijft het bijna liggen (m/s, wit)", snel.vx, snel.wit);
		meld(terug.vx > 3.0 && terug.terug, "achteruit gaat het naar voren (m/s)", terug.vx);
		meld(schroefsoort("vlet") == nullptr, "de vlet heeft geen schroef");
	}
	s.zet_start(-250.0, -300.0, 90.0);
	Invoer niets, rib;
	for (int i = 0; i < 60; i++) tik(niets);
	{      // verderop varen er anderen rond, die mogen dat wel
		const Punt p = s.vaartuig().plek;
		const Schroefwater& w = s.schroefwater();
		double wit = 0.0;
		for (int j = -30; j <= 30; j++) {
			for (int i = -30; i <= 30; i++) {
				const int x = static_cast<int>((p.x - w.hoek_x()) / Schroefwater::TEXEL) + i, z = static_cast<int>((p.z - w.hoek_z()) / Schroefwater::TEXEL) + j;
				if (keer > 0 && x >= 0 && z >= 0 && x < Schroefwater::N && z < Schroefwater::N) wit += w.kaart()[(static_cast<size_t>(z) * Schroefwater::N + x) * 4];
			}
		}
		wit *= Schroefwater::TEXEL * Schroefwater::TEXEL / 255.0;
		meld(wit < 0.02, "een boot die nog bijna stil ligt laat geen spoor achter (m2 wit)", wit);
	}
	int druppels = 0;
	s.zet_windkracht(5.0);
	for (int i = 0; i < 900; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 80.0;
		tik(in);
		druppels = std::max(druppels, static_cast<int>(s.effect().spatten.size()));
	}
	meld(druppels > 3 && druppels <= 160, "spetters bij de boeg van de vlet", druppels);
	{      // het kielzog: hoeveel wit er voor en achter het midden van de boot ligt
		const Houding b = s.vaartuig();
		const Schroefwater& w = s.schroefwater();
		double voor = 0.0, achter = 0.0, ver_opzij = 0.0;
		for (int j = 0; j < Schroefwater::N; j++) {
			for (int i = 0; i < Schroefwater::N; i++) {
				const double wit = w.kaart()[(static_cast<size_t>(j) * Schroefwater::N + i) * 4] / 255.0;
				if (wit < 0.05) continue;
				const double dx = w.hoek_x() + (i + 0.5) * Schroefwater::TEXEL - b.plek.x, dz = w.hoek_z() + (j + 0.5) * Schroefwater::TEXEL - b.plek.z;
				(dx * b.x.x + dz * b.x.z > 2.6 ? voor : achter) += wit * Schroefwater::TEXEL * Schroefwater::TEXEL;
				ver_opzij = std::fmax(ver_opzij, std::fabs(dx * b.z.x + dz * b.z.z));
			}
		}
		meld(w.aan() && achter > 1.0 && achter < 25.0 && voor < 0.05, "de vlet laat een spoor achter en niets voor zich uit (m2 wit achter, voor)", achter, voor);
		meld(ver_opzij > 0.8 && ver_opzij < 6.0, "het rolt opzij weg bij de boeg (m)", ver_opzij);
	}
	meld(s.effect().strepen.size() == 200, "windstrepen", static_cast<double>(s.effect().strepen.size()), s.effect().streep_dekking);
	double ver = 0.0;
	for (const Windstreep& w : s.effect().strepen) ver = std::fmax(ver, std::fmax(std::fabs(w.a.x - oog.x), std::fabs(w.a.z - oog.z)));
	meld(ver <= 40.01, "strepen blijven rond de camera (m)", ver);
	Invoer wil;
	wil.stootwillen = true;
	const auto ver_uit = [&](double min, double max) {
		bool goed = true;
		for (int i = 0; i < 4; i++) goed &= s.deel(static_cast<Deel>(STOOTWIL + i)).zichtbaar && std::fabs(s.deel(static_cast<Deel>(STOOTWIL + i)).plek.z) > min && std::fabs(s.deel(static_cast<Deel>(STOOTWIL + i)).plek.z) < max;
		return goed;
	};
	meld(!s.deel(STOOTWIL).zichtbaar, "stootwillen beginnen opgeborgen");
	tik(wil);
	for (int i = 0; i < 60 * 20; i++) tik(niets);
	meld(ver_uit(0.85, 1.0) && s.meters().stootwillen, "stootwillen buitenboord");
	tik(wil);
	for (int i = 0; i < 60 * 20; i++) tik(niets);
	meld(ver_uit(0.6, 0.75), "stootwillen binnenboord");

	rib.roep_motorboot = true;
	tik(rib);
	Invoer gas;
	gas.gas = 1.0;
	druppels = 0;
	for (int i = 0; i < 60 * 9; i++) {
		gas.roer = i > 300 && i < 420 ? 1.0 : 0.0;
		tik(gas);
		druppels = std::max(druppels, static_cast<int>(s.effect().spatten.size()));
	}
	const double wit = dekking(0), glad = dekking(1), kolk = dekking(2);
	meld(wit > 15.0 && wit < 400.0, "de RIB laat wit water achter (m2 wit, m2 glad)", wit, glad);
	meld(kolk > 3.0, "en kolken (m2)", kolk);
	meld(druppels > 20 && druppels <= 1060, "spetters onder de RIB", druppels);
	{      // schuim opzij van de romp, aan allebei de kanten, en voor de boot niets
		const Houding b = s.vaartuig();
		const Schroefwater& w = s.schroefwater();
		double kant[2] = {}, voor = 0.0;
		for (int j = 0; j < Schroefwater::N; j++) {
			for (int i = 0; i < Schroefwater::N; i++) {
				const double wit = w.kaart()[(static_cast<size_t>(j) * Schroefwater::N + i) * 4] / 255.0 * Schroefwater::TEXEL * Schroefwater::TEXEL;
				const double dx = w.hoek_x() + (i + 0.5) * Schroefwater::TEXEL - b.plek.x, dz = w.hoek_z() + (j + 0.5) * Schroefwater::TEXEL - b.plek.z;
				const double langs = dx * b.x.x + dz * b.x.z, dwars = dx * b.z.x + dz * b.z.z;
				if (langs > 2.2) voor += langs < 6.0 && std::fabs(dwars) < 3.0 ? wit : 0.0;      // verderop ligt nog zijn eigen bocht
				else if (langs > -6.0 && std::fabs(dwars) > 0.75) kant[dwars > 0.0] += wit;
			}
		}
		meld(std::fmin(kant[0], kant[1]) > 0.4 && std::fmax(kant[0], kant[1]) < 12.0 && voor < 0.1, "de RIB gooit aan twee kanten schuim op (m2 wit, minste en meeste)", std::fmin(kant[0], kant[1]), std::fmax(kant[0], kant[1]));
	}
	meld(ergst < 60.0, "tekenen van de kaart op een kern (ms gemiddeld, ergst)", duur / keer, ergst);
	if (!plaat.empty()) {
		FILE* f = std::fopen(plaat.c_str(), "wb");
		std::fprintf(f, "P6\n%d %d\n255\n", Schroefwater::N, Schroefwater::N);
		for (size_t i = 0; i < s.schroefwater().kaart().size(); i += 4) std::fwrite(&s.schroefwater().kaart()[i], 1, 3, f);
		std::fclose(f);
	}
	tik(niets);      // eerst het gas los, anders vaart de RIB leeg door
	tik(rib);      // terug in de vlet: na een kwart minuut is er van de schroef niets meer over; de vlet zeilt intussen zelf door en houdt zijn eigen smalle spoor
	for (int i = 0; i < 60 * 17; i++) tik(niets);
	meld(dekking(0) < 0.2 * wit && dekking(2) < 0.15 * kolk, "daarna trekt het weg (m2 wit, kolken)", dekking(0), dekking(2));

	// de afgemeerde vletten: rustig deinen, en rollen als er een boot langs vaart
	const auto rol = [&] { double r = 0.0; for (const Houding& h : s.liggers()) r = std::fmax(r, std::fabs(h.z.y)); return r; };
	s.zet_start(-541.3, -73.7, 138.4);
	double stil = 0.0, langs = 0.0, hoog = 0.0, laag = 9.0;
	for (int i = 0; i < 300; i++) {
		tik(niets);
		stil = std::fmax(stil, rol());
		hoog = std::fmax(hoog, s.liggers()[0].plek.y);
		laag = std::fmin(laag, s.liggers()[0].plek.y);
	}
	tik(rib);
	for (int i = 0; i < 60 * 14; i++) {
		gas.gas = 0.6;
		gas.roer = 0.4;
		tik(gas);
		langs = std::fmax(langs, rol());
	}
	meld(s.liggers().size() == 6 && hoog - laag > 0.0005 && hoog < 0.4, "vijf vletten en de Aphrodite deinen op de golven (m laagste, hoogste)", laag, hoog);
	meld(langs > stil + 0.003 && langs < 0.24, "ze rollen als de RIB langs vaart (rad stil, langs)", stil, langs);
	// waar geen water hoort: in alle boten, op volgorde van afstand
	const auto bij = [&](double x, double z, int vorm, double& ver) {
		const std::vector<float> r = s.rompen(x, z);
		int n = 0;
		ver = 0.0;
		for (int k = 0; k < Rompen::MAX && r[k * 4 + 3] > 0.5f; k++) {
			const double d = std::hypot(r[k * 4], r[k * 4 + 2]);
			if (d < ver) return -1;
			ver = d;
			if (static_cast<int>(r[(Rompen::MAX + k) * 4 + 3]) == vorm) n++;
		}
		return n;
	};
	double ver_romp = 0.0;
	const Punt lig = s.liggers()[0].plek;
	int vletten = bij(lig.x, lig.z, Rompen::vorm("vlet"), ver_romp);
	meld(bij(lig.x, lig.z, Rompen::vorm("aphrodite"), ver_romp) == 1, "en ook niet in de Aphrodite");
	meld(vletten >= 5, "geen water in de vletten die er liggen (aantal, m tot de verste)", vletten, ver_romp);
	meld(bij(lig.x, lig.z, Rompen::vorm("thor"), ver_romp) == 2, "en niet in de Thor en de sleper van Stella Maris");
	const Houding& rubber = s.motorboten()[0].boot;
	meld(bij(rubber.plek.x, rubber.plek.z, Rompen::vorm("rib"), ver_romp) >= 1 && s.motorboten()[0].romp.breedte > 0.5, "ook niet in de RIB waarmee je vaart");
	int zonder = 0, samen_ = 0;
	for (const MotorBeeld& m : s.motorboten()) zonder += m.zichtbaar && (Rompen::vorm(m.sleutel) < 0 || m.romp.breedte <= 0.0);
	for (int v = 0; v < Rompen::ATLAS_RIJEN; v++) samen_ += bij(lig.x, lig.z, v, ver_romp);
	meld(zonder == 0 && samen_ >= 10, "elke boot in de haven staat in de tabel, ook na de achtste (boten zonder romp, in de tabel)", zonder, samen_);
	meld(bij(lig.x + 5000.0, lig.z, 0, ver_romp) == 0 && ver_romp == 0.0, "ver weg staat er niets in de tabel");
	s.zet_windkracht(4.0);
	return mis;
}
