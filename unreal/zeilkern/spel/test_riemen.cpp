// Het jeugdbestuursbootje in het spel: van varen naar roeien en terug, met de handen van de schipper aan de riemen, en slepen en gesleept worden.
//   test_riemen <map van het spel>
#include <cmath>
#include <cstdio>

#include "bemanning.h"
#include "lees_los.h"
#include "stand3.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s jeugdbestuur: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const std::string map = argv[1];
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(map, n); }, 0).empty()) return 2;
	int nr = -1, baldur = -1;
	for (size_t i = 0; i < s.motorboten().size(); i++) {
		if (s.motorboten()[i].sleutel == "jeugd") nr = static_cast<int>(i);
		if (s.motorboten()[i].sleutel == "baldur") baldur = static_cast<int>(i);
	}
	if (nr < 0) return 2;
	const auto boot = [&]() -> const MotorBeeld& { return s.motorboten()[static_cast<size_t>(nr)]; };
	const auto deel = [&](const char* naam) {
		for (const auto& d : boot().delen) if (d.model == naam || (d.man && std::string(naam) == "man")) return stand(d.stand);
		return Stand3();
	};
	const auto handen = [&](Vector3 (&p)[2]) {
		const Lijf& l = *boot().mensen->wie[0].lijf;
		for (int k = 0; k < 2; k++) {
			const std::array<double, 3> h = l.palm_in(l.stand_nu(), k);
			p[k] = deel("man") * Vector3(h[0], h[1], h[2]);
		}
	};
	s.neem_motorboot(nr);
	s.leg_motorboot(nr, -283.0, -351.0, 73.0);
	Invoer in;
	double sprong = 0.0, ernaast = 0.0, laagst = 9.0, hoogst = -9.0;
	Vector3 was[2];
	bool eerste = true;
	const auto vaar = [&](double sec, bool roeit) {
		for (int i = 0; i < static_cast<int>(sec * 60.0); i++) {
			s.verder(1.0 / 60.0, in);
			in.roeien = in.scouts = false;
			Vector3 p[2];
			handen(p);
			for (int k = 0; k < 2; k++) {
				if (!eerste) sprong = std::fmax(sprong, p[k].distance_to(was[k]));
				was[k] = p[k];
				if (roeit) ernaast = std::fmax(ernaast, p[k].distance_to(deel(k == 0 ? "jeugd_riem_bb" : "jeugd_riem_sb") * Vector3(0.0, 0.0, k == 0 ? 0.44 : -0.44)));
			}
			eerste = false;
			const double y = (deel("jeugd_riem_sb") * Vector3(0.0, 0.0, 1.225)).y;
			if (roeit) laagst = std::fmin(laagst, y), hoogst = std::fmax(hoogst, y);
		}
	};
	in.gas = 1.0;
	vaar(10.0, false);
	kijk(s.meters().vaart_ms > 1.7 && s.meters().kan_roeien && !s.meters().roeit, "vaart op de motor (m/s)", s.meters().vaart_ms);
	in.gas = -1.0;
	vaar(1.0, false);
	in.gas = 0.0;
	in.roeien = true;
	vaar(2.0, false);
	kijk(s.meters().roeit && s.meters().toeren < 300.0, "de motor is uit en de riemen zijn uit (toeren)", s.meters().toeren);
	const double schroef = deel("jeugd_schroef").plek.y;
	kijk(schroef > 0.05, "de schroef is uit het water (m erboven)", schroef);
	vaar(8.0, true);
	in.gas = 1.0;
	vaar(15.0, true);
	kijk(s.meters().vaart_ms > 0.6, "roeit vooruit (m/s)", s.meters().vaart_ms);
	kijk(ernaast < 0.05, "zijn handen blijven aan de riemen (m ernaast)", ernaast);
	kijk(laagst < 0.0 && hoogst > 0.10, "de bladen gaan het water in en eruit (m)", laagst, hoogst);
	const double vooraf = ernaast;
	in.gas = 0.0;
	in.roeien = true;
	vaar(3.0, false);
	in.gas = 1.0;
	vaar(8.0, false);
	kijk(!s.meters().roeit && s.meters().vaart_ms > 1.5 && s.meters().toeren > 2000.0, "vaart weer op de motor (m/s)", s.meters().vaart_ms, vooraf);
	kijk(sprong < 0.06, "zijn handen schieten nergens heen (m per beeld)", sprong);

	// de Baldur sleept hem, en daarna hij de Baldur
	for (const bool andersom : {false, true}) {
		const int trekt = andersom ? nr : baldur, hangt = andersom ? baldur : nr;
		s.leg_motorboot(hangt, -283.0, -351.0, 73.0);
		const double k = 73.0 * 3.14159265358979 / 180.0;
		s.leg_motorboot(trekt, -283.0 + 7.0 * std::sin(k), -351.0 - 7.0 * std::cos(k), 73.0);
		const std::string kop = andersom ? "sleept de Baldur" : "achter de Baldur";
		Invoer q;
		s.verder(1.0 / 60.0, q);
		q.vastmaken = true;
		s.verder(1.0 / 60.0, q);
		q.vastmaken = false;
		q.gas = 1.0;
		const Punt van = s.motorboten()[static_cast<size_t>(hangt)].boot.plek;
		double recht = 1.0;
		for (int i = 0; i < 60 * 15; i++) {
			s.verder(1.0 / 60.0, q);
			recht = std::fmin(recht, s.motorboten()[static_cast<size_t>(hangt)].boot.y.y);
		}
		const Punt &a = s.motorboten()[static_cast<size_t>(hangt)].boot.plek, &b = s.motorboten()[static_cast<size_t>(trekt)].boot.plek;
		kijk(!s.meters().sleep_wie.empty(), kop + ": de lijn zit vast");
		kijk(std::hypot(a.x - van.x, a.z - van.z) > 8.0 && std::hypot(a.x - b.x, a.z - b.z) < 14.0, kop + ": de sleep komt mee (m gevaren, m ertussen)", std::hypot(a.x - van.x, a.z - van.z), std::hypot(a.x - b.x, a.z - b.z));
		kijk(recht > 0.9, kop + ": de sleep blijft recht liggen", recht);
	}
	std::printf(mis ? "%d fout\n" : "Het jeugdbestuursbootje roeit, vaart en sleept.\n", mis);
	return mis ? 1 : 0;
}
