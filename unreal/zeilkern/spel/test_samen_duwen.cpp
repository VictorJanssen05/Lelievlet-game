// Samen zeilen: Anna duwt met de Baldur tegen een schip waar Bram aan het roer staat. Dat moet net zo goed gaan als trekken, en bij iedereen hetzelfde.
//   test_samen_duwen <map van het spel> zij|achter|thor|vast [wifi]
#include <algorithm>
#include "test_samen_velen.h"

using namespace velen;

namespace {
constexpr int DUWER = 1;
constexpr double GRADEN = 57.29577951308232, ACHTER = -11.75, NEUS = 3.2;      // m: achterkant van de Avontuur, en de boeg van de Baldur met wat ruimte

Houding stand(int bij, int boot) { return s(bij).motorboten()[static_cast<size_t>(boot)].boot; }
Punt plek(int bij, int boot) { return stand(bij, boot).plek; }
double koers(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * GRADEN; }

/// Anna geeft 40 seconden vol gas en houdt haar koers. Hoeveel m schuift het schip bij Bram, en hoeveel ligt het bij Anna ergens anders?
void duw(int schip, double& weg, double& mis, double& schok) {
	const Punt was = plek(BRAM, schip);
	const double recht = koers(stand(ANNA, DUWER));
	Punt een = plek(ANNA, DUWER), twee = een;
	int tel = 0;
	mis = schok = 0.0;
	in(ANNA).gas = 1.0;
	w.tot(40.0, [&] {
		in(ANNA).roer = std::clamp(-std::remainder(koers(stand(ANNA, DUWER)) - recht, 360.0) / 20.0, -1.0, 1.0);
		mis = std::fmax(mis, ver(plek(BRAM, schip), plek(ANNA, schip)));
		const Punt nu = plek(ANNA, DUWER);
		if (++tel > 15 * 60) schok = std::fmax(schok, std::hypot(nu.x - 2.0 * een.x + twee.x, nu.z - 2.0 * een.z + twee.z) * 3600.0);      // m/s2, als hij er al tegenaan ligt
		twee = een, een = nu;
		return false;
	});
	in(ANNA).gas = 0.0;
	weg = ver(plek(BRAM, schip), was);
}
}  // namespace

int main(int n, char** arg) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (n < 3) return 2;
	w.map = arg[1];
	const std::string deel = arg[2];
	const bool slecht = n > 3;
	w.open(48974, false, 0.0);
	for (int i = 0; i < 3; i++) {
		w.erbij(NAMEN[i]);
		if (slecht) w.doe_mee(w.p[static_cast<size_t>(i)], 49051 + i, 0.05, 0.045);
		else w.doe_mee(w.p[static_cast<size_t>(i)]);
	}
	w.kijk(w.tot(12.0, [] { for (int i = 0; i < 3; i++) if (!s(i).samen() || s(i).anderen().size() < 2) return false; return true; }), "drie zeilers bij elkaar");
	w.loop(1.0);
	const int schip = deel == "thor" ? THOR : AVONTUUR;
	if (deel == "vast") s(BRAM).neem_motorboot(schip);      // aan zijn eigen steiger, met de landvasten vast
	else s(BRAM).leg_motorboot(schip, 0.0, 60.0, 90.0);
	w.loop(1.0);
	const Houding h = stand(ANNA, schip);
	if (deel == "achter") s(ANNA).leg_motorboot(DUWER, h.plek.x + ACHTER - NEUS, h.plek.z, 90.0);
	else if (deel == "vast") s(ANNA).leg_motorboot(DUWER, h.plek.x - h.x.x * (-ACHTER + NEUS), h.plek.z - h.x.z * (-ACHTER + NEUS), koers(h));
	else s(ANNA).leg_motorboot(DUWER, h.plek.x, h.plek.z + (schip == THOR ? 1.5 : 2.0) + NEUS, 0.0);
	w.loop(0.3);
	double weg, mis, schok;
	duw(schip, weg, mis, schok);
	std::printf("%s: %.2f m in 40 s, %.2f m verschil, schok %.1f m/s2\n", deel.c_str(), weg, mis, schok);
	// Alleen spelen, 40 s vol gas: slepen 18,9 m, van achteren duwen 19,6 m, haaks 11 m en de Thor haaks 25 m of meer.
	const double minst = deel == "achter" ? 17.0 : deel == "zij" ? 10.0 : 24.0;
	if (deel == "vast") w.kijk(weg < 1.0, "de landvasten houden het schip, " + getal(weg) + " m");
	else w.kijk(weg > minst, "het schip met Bram aan het roer gaat " + getal(weg) + " m mee, minstens " + getal(minst));
	w.kijk(mis < (slecht ? 0.6 : 0.3), "bij Bram en Anna op dezelfde plek, hooguit " + getal(mis) + " m verschil");
	w.kijk(schok < (slecht ? 12.0 : 3.0), "de Baldur ligt er rustig tegenaan (m/s2 " + getal(schok) + ")");
	std::printf("%d fout\n", w.mis);
	return w.mis ? 1 : 0;
}
