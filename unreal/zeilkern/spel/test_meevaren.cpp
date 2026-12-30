// Met meer mensen in een motorboot als je alleen speelt: iedereen zit op een echte plek, ze wegen mee, en op de Thor kun je zelf gaan zitten.
//   test_meevaren <map van het spel> [bestand voor de standen]
#include <cmath>
#include <cstdio>
#include <fstream>

#include "bemanning.h"
#include "lees_los.h"
#include "overboord.h"
#include "stand3.h"
#include "vlet_spel.h"
#include "zitjes.h"

using namespace vletspel;

namespace {
int mis = 0;
std::string dump;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s meevaren: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
void tik(VletSpel& s, const Invoer& in = {}, int n = 1) { for (int i = 0; i < n; i++) s.verder(1.0 / 60.0, i == 0 ? in : Invoer{}); }
const MotorBeeld& boot(const VletSpel& s, int nr) { return s.motorboten()[static_cast<size_t>(nr)]; }
Stand3 man(const MotorBeeld& m) {
	for (const auto& d : m.delen) if (d.man) return stand(d.stand);
	return {};
}
int zichtbaar(const MotorBeeld& m) {
	int n = 0;
	if (m.vol && m.mensen) for (const Opvarende& o : m.mensen->wie) n += o.zichtbaar;
	return n;
}
Vector3 v3(const std::array<double, 3>& p) { return Vector3(p[0], p[1], p[2]); }

/// Zit iedereen waar hij hoort, los van de anderen en met zijn voeten op de vloer?
void zitten(VletSpel& s, int nr) {
	const MotorBeeld& m = boot(s, nr);
	const std::span<const Zitje> p = zitjes(m.sleutel);
	std::vector<Vector3> hoofden;
	double heup = 0.0, voet = 0.0, samen = 9.0;
	for (size_t i = 0; i < m.mensen->wie.size(); i++) {
		const Opvarende& o = m.mensen->wie[i];
		if (!o.zichtbaar) continue;
		const std::vector<float> h = in_assen_van(o.lijf->stand_nu(), man(m));
		const Vector3 kop = v3(o.lijf->hoofd_in(h));
		for (const Vector3& q : hoofden) samen = std::fmin(samen, (q - kop).length());
		hoofden.push_back(kop);
		if (!dump.empty()) {
			std::ofstream f(dump + "/" + m.sleutel + "_" + std::to_string(i) + ".bin", std::ios::binary);
			f.write(reinterpret_cast<const char*>(h.data()), static_cast<std::streamsize>(h.size() * sizeof(float)));
		}
		if (i == 0) continue;
		const Zitje& z = p[i - 1];
		const Vector3 mid = v3(o.lijf->heup_in(h));
		heup = std::fmax(heup, (mid - z.plek - Vector3(0.0, 0.10, 0.0)).length());
		for (int k = 0; k < 2; k++) voet = std::fmax(voet, std::fabs(o.lijf->enkel_in(h, k)[1] - z.vloer - 0.08));
	}
	kijk(hoofden.size() == p.size() + 1 && heup < 0.02 && voet < 0.05, m.naam + ": iedereen zit op zijn plek met zijn voeten op de vloer (m ernaast)", heup, voet);
	kijk(samen > 0.38, m.naam + ": niemand zit in een ander (m tussen de hoofden)", samen);
}

/// Een rondje vol gas, met een bocht. Geeft de vaart; laagst: hoe scheef hij het ergst lag (1 = recht).
double vaar(VletSpel& s, int nr, double& laagst) {
	Invoer gas;
	gas.gas = 1.0;
	laagst = 1.0;
	double v = 0.0;
	for (int i = 0; i < 60 * 16; i++) {
		gas.roer = i > 60 * 12 ? 0.6 : 0.0;
		s.verder(1.0 / 60.0, gas);
		if (i == 60 * 12) v = s.meters().vaart_ms;
		laagst = std::fmin(laagst, boot(s, nr).boot.y.y);
	}
	return v;
}

void gebied(const std::string& spel, int kaart) {
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, kaart);
	if (!fout.empty()) return kijk(false, "bestand " + fout);
	Invoer erbij, enter, terug;
	erbij.scouts = enter.in_uit = terug.opnieuw = true;
	for (int nr = 0; nr < static_cast<int>(s.motorboten().size()); nr++) {
		const std::string naam = boot(s, nr).naam, sleutel = boot(s, nr).sleutel;
		const bool zwaar = sleutel == "thor" || sleutel == "aphrodite";
		const int plekken = static_cast<int>(zitjes(sleutel).size());
		if (!boot(s, nr).zichtbaar || (sleutel == "rib" && kaart == 1)) continue;
		s.neem_motorboot(nr);
		tik(s, {}, 90);
		kijk(zichtbaar(boot(s, nr)) == 1 && s.meters().aan_boord == 1 && s.meters().aan_boord_max == plekken + 1, naam + ": je begint alleen", s.meters().aan_boord, s.meters().aan_boord_max);
		if (plekken == 0) {
			tik(s, erbij, 5);
			kijk(zichtbaar(boot(s, nr)) == 1, naam + ": hier zijn geen banken");
			continue;
		}
		const double leeg = boot(s, nr).boot.plek.y;
		for (int i = 0; i < plekken; i++) tik(s, erbij, 5);
		kijk(zichtbaar(boot(s, nr)) == plekken + 1 && s.meters().aan_boord == plekken + 1, naam + ": elke druk een erbij tot hij vol is", s.meters().aan_boord);
		tik(s, {}, 300);
		zitten(s, nr);
		double diep = 0.0;
		for (int i = 0; i < 120; i++) tik(s), diep += (leeg - boot(s, nr).boot.plek.y) / 120.0;
		kijk(diep > (zwaar ? 0.002 : 0.015) && diep < 0.20 && boot(s, nr).boot.y.y > 0.98, naam + ": vol ligt hij dieper (m, en hoe recht)", diep, boot(s, nr).boot.y.y);
		tik(s, erbij, 5);
		kijk(zichtbaar(boot(s, nr)) == 1 && s.meters().bericht.empty(), naam + ": nog een keer en je vaart weer alleen", s.meters().aan_boord);

		double v[2] = {}, recht[2] = {};
		for (const int vol : {0, 1}) {
			s.leg_motorboot(nr, kaart == 0 ? -283.0 : s.motorboten()[static_cast<size_t>(nr)].boot.plek.x, kaart == 0 ? -351.0 : s.motorboten()[static_cast<size_t>(nr)].boot.plek.z, 73.0);
			if (kaart == 1) continue;
			for (int i = 0; vol && i < plekken; i++) tik(s, erbij, 2);
			v[vol] = vaar(s, nr, recht[vol]);
		}
		if (kaart == 0) {
			kijk(v[1] < v[0] + (zwaar ? 0.02 : 0.0) && v[1] > v[0] * 0.35, naam + ": met iedereen aan boord gaat hij langzamer (m/s leeg, vol)", v[0], v[1]);
			kijk(recht[1] > 0.80 && std::isfinite(recht[1]), naam + ": en hij slaat ook in een bocht niet om (hoe recht, leeg en vol)", recht[0], recht[1]);
			kijk(zichtbaar(boot(s, nr)) == plekken + 1, naam + ": iedereen is er nog", zichtbaar(boot(s, nr)));
		}
		s.neem_motorboot(nr);
		if (kaart == 0) tik(s, erbij, 5);      // hij was nog vol
		tik(s, erbij, 30);
		if (sleutel != "thor") {
			tik(s, enter, 240);
			kijk(s.te_voet() && zichtbaar(boot(s, nr)) == 1, naam + ": stap je uit, dan blijft de ander zitten", zichtbaar(boot(s, nr)));
			tik(s, enter, 240);
			kijk(s.aan_stuur() == nr && zichtbaar(boot(s, nr)) == 2, naam + ": en stap je weer in, dan zijn jullie met zijn tweeen", zichtbaar(boot(s, nr)));
			continue;
		}
		// van het stuur door de deur naar de bank in de kuip
		tik(s, enter, 5);
		const auto lok = [&] { return stand(boot(s, nr).boot).basis.transposed() * (vec(s.loper()) - vec(boot(s, nr).boot.plek)); };
		for (const auto& [x, z] : {std::pair{0.25, -0.68}, {-0.75, -0.68}, {-1.6, -0.35}}) for (int i = 0; i < 400; i++) {
			const Vector3 l = lok(), d = stand(boot(s, nr).boot).basis * Vector3(x - l.x, 0.0, z - l.z);
			if (std::hypot(x - l.x, z - l.z) < 0.12) break;
			Invoer in;
			in.lopen.vooruit = 0.6;
			in.lopen.kijk = std::atan2(d.z, -d.x);
			tik(s, in);
		}
		kijk(s.meters().op_dek && s.meters().kan_zitten && !s.meters().in_kajuit, naam + ": in de kuip kun je gaan zitten", lok().x, lok().z);
		tik(s, enter, 30);
		kijk(s.meters().mee_motor == nr && zichtbaar(boot(s, nr)) == 2 && boot(s, nr).ik > 0, naam + ": je zit op de bank", lok().x, lok().z);
		Invoer loop;
		loop.lopen.vooruit = 1.0;
		const Vector3 zat = lok();
		for (int i = 0; i < 60; i++) tik(s, loop);
		kijk((lok() - zat).length() < 0.02, naam + ": en blijft zitten", (lok() - zat).length());
		tik(s, enter, 30);
		kijk(s.te_voet() && s.meters().mee_motor < 0 && s.meters().op_dek, naam + ": en je staat weer op", lok().x, lok().z);
	}
	tik(s, terug, 30);
}
}

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	const std::string spel = argc > 1 ? argv[1] : ".";
	if (argc > 2) dump = argv[2];
	for (const int kaart : {0, 1}) gebied(spel, kaart);
	std::printf("%s\n", mis ? "FOUT" : "Alles goed.");
	return mis;
}
