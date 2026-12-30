// Lopen de landvasten van elke motorboot van zijn boord naar de wal, aan de kant waar die echt ligt en niet dwars door de boot heen? Ook als
// de Avontuur andersom ligt.   test_meerlijnen <map van het spel> [bestand voor een tekening]
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "../wal/loopkaart.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
int mis = 0;
FILE* tekening = nullptr;
Loopkaart kaart;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s meerlijnen: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
void tik(VletSpel& s, const Invoer& in, int keer = 1) { for (int i = 0; i < keer; i++) s.verder(1.0 / 60.0, in); }

struct Eind { double x, y, z; };      // in de assen van de boot
struct Touw { Eind oog, wal; };
/// Elk touw is een rij stukjes die op elkaar aansluiten, dus het verst van het midden ligt de wal. half: m, de halve breedte van de romp.
struct Uitkomst { int stukjes = 0; double buiten[2] = {}, door = 0.0, op_wal = 0.0, los = 0.0; };
Uitkomst meet(const MotorBeeld& m, double half, double lang) {
	Uitkomst uit;
	const Houding& b = m.boot;
	for (size_t i = 0; i + m.lopend < m.touwen.size(); i++) {
		const Houding& t = m.touwen[i];
		if (!t.zichtbaar) continue;
		uit.stukjes++;
		const double x = t.plek.x, z = t.plek.z;
		if (std::fabs(z) > half) uit.buiten[z > 0.0 ? 1 : 0] = std::fmax(uit.buiten[z > 0.0 ? 1 : 0], std::fabs(z) - half);
		if (std::fabs(z) < half * 0.4 && std::fabs(x) < lang * 0.6) uit.door += 1.0;
		const double wx = b.plek.x + x * b.x.x + t.plek.y * b.y.x + z * b.z.x, wz = b.plek.z + x * b.x.z + t.plek.y * b.y.z + z * b.z.z;
		if (kaart.droog(wx, wz)) uit.op_wal += 1.0;
	}
	return uit;
}
void teken(const std::string& naam, const MotorBeeld& m, double half, double voor, double achter) {
	if (!tekening) return;
	const Houding& b = m.boot;
	std::fprintf(tekening, "boot|%s|%f %f %f %f %f %f %f\n", naam.c_str(), b.plek.x, b.plek.z, b.x.x, b.x.z, half, voor, achter);
	for (const Houding& t : m.touwen) {
		const double l = std::sqrt(t.y.x * t.y.x + t.y.y * t.y.y + t.y.z * t.y.z);
		const auto op = [&](const Punt& p) { std::fprintf(tekening, " %f %f", b.plek.x + p.x * b.x.x + p.y * b.y.x + p.z * b.z.x, b.plek.z + p.x * b.x.z + p.y * b.y.z + p.z * b.z.z); };
		std::fprintf(tekening, "touw");
		op({t.plek.x - t.y.x * 0.5, t.plek.y - t.y.y * 0.5, t.plek.z - t.y.z * 0.5});
		op({t.plek.x + t.y.x * 0.5, t.plek.y + t.y.y * 0.5, t.plek.z + t.y.z * 0.5});
		std::fprintf(tekening, "\n");
	}
	for (double x = -20.0; x <= 20.0; x += 0.25) for (double z = -20.0; z <= 20.0; z += 0.25) if (kaart.droog(b.plek.x + x, b.plek.z + z)) std::fprintf(tekening, "land %f %f\n", b.plek.x + x, b.plek.z + z);
}
struct Maat { const char* sleutel; double half, voor, achter; };
constexpr Maat MATEN[] = {{"rib", 0.78, 1.7, -1.05}, {"baldur", 0.81, 2.3, -1.9}, {"thor", 1.5, 4.0, -3.8}, {"whaly", 0.87, 2.95, -1.4}, {"animal", 0.8, 3.85, -1.2}, {"aphrodite", 1.5, 4.3, -3.8}, {"jeugd", 0.72, 2.03, -1.17}, {"avontuur", 1.95, 11.5, -11.5}};
const Maat& maat(const std::string& sleutel) { return *std::find_if(std::begin(MATEN), std::end(MATEN), [&](const Maat& m) { return sleutel == m.sleutel; }); }

void alle_boten(const std::string& spel, int gebied, const std::string& naam) {
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, gebied);
	kijk(fout.empty(), naam + " laden " + fout);
	if (!fout.empty()) return;
	kaart = Loopkaart();
	kaart.lees(lees_los(spel, gebied == 0 ? "loopkaart.bin" : "harderhaven/loopkaart.bin"));
	tik(s, Invoer(), 5);
	for (const MotorBeeld& m : s.motorboten()) {
		if (!m.zichtbaar) continue;
		const Maat& q = maat(m.sleutel);
		const Uitkomst u = meet(m, q.half, std::fmin(q.voor, -q.achter));
		kijk(u.stukjes >= 38 && u.op_wal > 8.0, naam + ", " + m.naam + ": ligt met touw aan de wal (stukjes, daarvan op de wal)", u.stukjes, u.op_wal);
		kijk(u.door == 0.0, naam + ", " + m.naam + ": geen touw dwars over de boot (stukjes; m buiten boord)", u.door, std::fmax(u.buiten[0], u.buiten[1]));
		teken(naam + " " + m.naam, m, q.half, q.voor, q.achter);
	}
}

/// De Avontuur op een plek langs de wal, met de kop de ene of de andere kant op: vastmaken, en de lijnen horen aan de kant van de wal.
void avontuur(const std::string& spel) {
	constexpr int NR = 3;
	VletSpel s;
	if (const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }); !fout.empty()) return kijk(false, fout);
	kaart = Loopkaart();
	kaart.lees(lees_los(spel, "loopkaart.bin"));
	tik(s, Invoer(), 3);
	const MotorBeeld& m = s.motorboten()[NR];
	const Punt thuis = m.boot.plek;
	const double koers = std::atan2(m.boot.x.x, -m.boot.x.z) * 180.0 / 3.141592653589793;
	s.leg_motorboot(2, 0.0, 0.0, 0.0);      // de Thor ligt aan de andere kant van de steiger in de weg
	Invoer vast, een;
	vast.vastmaken = true;
	een.landvast = 1;
	struct Plek { const char* naam; double langs, dwars, om; int kant; };
	for (const Plek& p : {Plek{"thuis", 0.0, 0.0, 0.0, 1}, Plek{"thuis, andersom", 0.0, 0.0, 180.0, 0}, Plek{"thuis andersom, 2 m verschoven", 2.0, -0.3, 180.0, 0}, Plek{"buiten zijn plek", -8.0, 0.0, 0.0, 1}, Plek{"buiten zijn plek, andersom", -8.0, 0.0, 180.0, 0}, Plek{"andere kant van de steiger", 0.0, 7.0, 0.0, 0}, Plek{"andere kant van de steiger, andersom", 0.0, 7.0, 180.0, 1}}) {
		const Houding& h = m.boot;
		static Houding ref = h;
		s.leg_motorboot(NR, thuis.x + ref.x.x * p.langs + ref.z.x * p.dwars, thuis.z + ref.x.z * p.langs + ref.z.z * p.dwars, koers + p.om);
		tik(s, Invoer(), 5);
		const std::string naam = std::string("Avontuur ") + p.naam;
		if (!s.meters().landvasten.empty() || s.meters().motor_vast) tik(s, vast);      // op zijn eigen plek begint hij vast
		tik(s, Invoer(), 3);
		kijk(s.meters().landvasten.empty() && !s.meters().motor_vast, naam + ": is eerst los", static_cast<double>(m.touwen.size()));
		tik(s, vast);
		const std::string zei = s.meters().bericht;
		tik(s, Invoer(), 3);
		const Uitkomst u = meet(m, 1.95, 9.0);
		kijk(u.buiten[p.kant] > 0.4 && u.buiten[1 - p.kant] < 0.05 && u.door == 0.0, naam + ": alle lijnen aan de kant van de wal (m buiten boord aan bakboord, stuurboord) " + zei, u.buiten[0], u.buiten[1]);
		kijk(s.meters().landvast_vast[0] && s.meters().landvast_vast[3] && (std::string(p.naam).find("buiten") == 0 ? u.op_wal > 0.0 && u.stukjes > 80 : u.op_wal > 20.0), naam + ": koplijn en achterlandvast vast (stukjes op de wal)", u.op_wal, u.stukjes);
		teken(naam, m, 1.95, 11.5, -11.5);
		const Punt hier = m.boot.plek;
		tik(s, Invoer(), 60 * 30);
		kijk(std::hypot(m.boot.plek.x - hier.x, m.boot.plek.z - hier.z) < 2.5, naam + ": blijft liggen (m; ligt hij stil)", std::hypot(m.boot.plek.x - hier.x, m.boot.plek.z - hier.z), s.meters().motor_vast);
		kijk(s.meters().motor_vast, naam + ": is ingehaald en ligt vast (m van zijn plek)", std::hypot(m.boot.plek.x - thuis.x, m.boot.plek.z - thuis.z));
		const Uitkomst na = meet(m, 1.95, 9.0);
		tik(s, een);
		tik(s, Invoer(), 3);
		const Uitkomst drie = meet(m, 1.95, 9.0);
		kijk(!s.meters().landvast_vast[0] && s.meters().landvast_vast[3] && drie.stukjes < na.stukjes, naam + ": alleen de koplijn los (stukjes)", drie.stukjes, na.stukjes);
		const Punt toen = m.boot.plek;
		tik(s, Invoer(), 60 * 20);
		kijk(std::hypot(m.boot.plek.x - toen.x, m.boot.plek.z - toen.z) < 1.5, naam + ": de andere houden hem (m)", std::hypot(m.boot.plek.x - toen.x, m.boot.plek.z - toen.z));
		tik(s, een);
		tik(s, Invoer(), 3);
		const Uitkomst weer = meet(m, 1.95, 9.0);
		kijk(s.meters().landvast_vast[0] && weer.buiten[1 - p.kant] < 0.05, naam + ": koplijn weer vast, zelfde kant", weer.buiten[0], weer.buiten[1]);
		tik(s, vast);
		tik(s, Invoer(), 3);
		kijk(s.meters().landvasten.empty() && !s.meters().motor_vast, naam + ": alles los", static_cast<double>(m.touwen.size()));
	}
	// midden op de plas is er geen wal
	s.leg_motorboot(NR, 0.0, 0.0, 0.0);
	tik(s, Invoer(), 5);
	tik(s, vast);
	const std::string zei = s.meters().bericht;
	tik(s, Invoer(), 3);
	kijk(m.touwen.empty() && !s.meters().motor_vast, "Avontuur op open water: " + zei);
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	if (argc > 2) tekening = std::fopen(argv[2], "w");
	alle_boten(argv[1], 0, "de plas");
	alle_boten(argv[1], 1, "Harderhaven");
	avontuur(argv[1]);
	if (tekening) std::fclose(tekening);
	std::printf(mis ? "%d FOUT\n" : "Alle landvasten lopen naar de wal.\n", mis);
	return mis ? 1 : 0;
}
