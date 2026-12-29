// Samen zeilen met acht spelers: iedereen stapt tegelijk in en uit zijn boot, en de anderen zien dat voet voor voet, ook op slechte wifi.
//   test_samen_overstap <map van het spel>
#include "test_samen_velen.h"

#include <array>

#include "bemanning.h"
#include "stand3.h"

using namespace velen;

namespace {
using Punten = std::array<Vector3, 5>;      // enkels, handen, hoofd, op de kaart

/// Hoe speler wie er bij een ander of bij zichzelf uitziet; motor: de motorboot waar hij in zit, -1 zijn eigen boot. Onwaar als hij er niet is.
bool zie(int bij, int wie, int motor, Punten& p) {
	const Lijf* l = nullptr;
	Stand3 plek;
	if (bij == wie && s(bij).te_voet()) {
		l = &s(bij).lijf();
		plek = {draai_y(GD_PI * 0.5 - s(bij).loper_koers()), vec(s(bij).loper())};
	} else if (bij == wie && s(bij).aan_stuur() < 0) {
		l = s(bij).opvarenden()[0].lijf.get();
		plek = stand(s(bij).boot());
	} else if (const AndereLoper* a = w.loper(bij, NAMEN[wie])) {
		l = a->lijf;
		plek = {draai_y(GD_PI * 0.5 - a->koers), vec(a->plek)};
	} else if (motor >= 0) {
		const MotorBeeld& m = s(bij).motorboten()[static_cast<size_t>(motor)];
		for (const auto& d : m.delen) if (d.man) plek = stand(m.boot) * stand(d.stand);
		if (m.mensen) l = m.mensen->wie[0].lijf.get();
	} else {
		const AndereBoot* a = w.boot(bij, NAMEN[wie]);
		if (!a || !a->mensen) return false;
		plek = stand(a->boot);
		l = a->mensen->wie[0].lijf.get();
	}
	if (!l) return false;
	const std::vector<float>& h = l->stand_nu();
	const auto op = [&](const std::array<double, 3>& q) { return plek * Vector3(q[0], q[1], q[2]); };
	p = {op(l->enkel_in(h, 0)), op(l->enkel_in(h, 1)), op(l->palm_in(h, 0)), op(l->palm_in(h, 1)), op(l->hoofd_in(h))};
	return true;
}

/// Kijkt een tijd lang naar alle spelers uit wie, bij iedereen. Geeft de grootste stap die een voet, hand of hoofd in een beeld zet.
double grootste_stap(const std::vector<int>& wie, const std::vector<int>& motor, double tijd, std::string& waar) {
	std::vector<Punten> was(ALLEN * ALLEN);
	std::vector<char> er(ALLEN * ALLEN, 0);
	double grootst = 0.0;
	int beeld = 0;
	w.tot(tijd, [&] {
		for (int i = 0; i < ALLEN; i++) for (size_t n = 0; n < wie.size(); n++) {
			const int k = wie[n], m = motor[n] >= 0 && s(k).aan_stuur() >= 0 ? s(k).aan_stuur() : motor[n];      // liggen er twee naast elkaar, dan stapt hij in de dichtstbijzijnde
			const size_t q = static_cast<size_t>(i * ALLEN + k);
			Punten p;
			const bool nu = zie(i, k, m, p);
			for (size_t j = 0; nu && er[q] && j < p.size(); j++) {
				const double d = (p[j] - was[q][j]).length();
				if (d <= grootst && std::isfinite(d)) continue;
				grootst = std::isfinite(d) ? d : 1e9;
				waar = std::string(NAMEN[k]) + " bij " + NAMEN[i] + ", punt " + std::to_string(j) + ", na " + getal(beeld / 60.0) + " s";
			}
			er[q] = nu;
			was[q] = p;
		}
		beeld++;
		return false;
	});
	return grootst;
}

void meld(const std::vector<int>& wie, const std::vector<int>& motor, const std::string& wat, double grens) {
	std::string waar;
	const double d = grootste_stap(wie, motor, 6.0, waar);
	w.kijk(d > 0.02 && d < grens, wat + ", hooguit " + getal(d) + " m per beeld (" + waar + ")");
}

void vletten() {
	// langs de steigers van de haven: om de 7 m een plek, aan twee kanten van de geul; plek 0 is die van test_samen_eigen
	struct Plek { int nr; bool terug; };
	constexpr Plek PLEKKEN[ALLEN] = {{-5, false}, {-5, true}, {-4, false}, {-4, true}, {-3, true}, {-1, true}, {0, false}, {-2, true}};
	constexpr double KOERS = 138.4;
	const double k = KOERS * GD_PI / 180.0, lx = std::sin(k), lz = -std::cos(k);
	for (int i = 0; i < ALLEN; i++) {
		const Plek& p = PLEKKEN[i];
		const double langs = 7.0 * p.nr, opzij = p.terug ? 5.0 : 0.0;
		s(i).zet_start(-541.3 + lx * langs - lz * opzij, -73.7 + lz * langs + lx * opzij, KOERS + (p.terug ? 180.0 : 0.0));
	}
	w.loop(2.0);
	std::vector<int> wie, eigen;
	for (int i = 0; i < ALLEN; i++) {
		in(i).in_uit = true;
		wie.push_back(i);
		eigen.push_back(-1);
	}
	std::string waar;
	const double uit = grootste_stap(wie, eigen, 6.0, waar);
	int n = 0;
	for (int i = 0; i < ALLEN; i++) {
		n += s(i).te_voet();
		if (!s(i).te_voet()) std::printf("       %s: %s\n", NAMEN[i], s(i).meters().bericht.c_str());
	}
	w.kijk(n == ALLEN, std::to_string(n) + " van de acht staan aan wal");
	w.kijk(uit > 0.02 && uit < 0.25, "ze stappen tegelijk uit, hooguit " + getal(uit) + " m per beeld (" + waar + ")");
	for (int i = 0; i < ALLEN; i++) in(i).in_uit = true;
	meld(wie, eigen, "ze stappen tegelijk weer in", 0.25);
	// met de zeilen neer staat hij te wrikken: ook dan begint hij zoals hij stond
	in(ANNA).hijs_groot = in(ANNA).hijs_fok = true;
	w.loop(12.0);
	w.kijk(s(ANNA).meters().wrikt, "Anna staat te wrikken");
	in(ANNA).in_uit = true;
	meld({ANNA}, {-1}, "ze stapt zo uit", 0.25);
	w.kijk(s(ANNA).te_voet(), "en staat aan wal: " + s(ANNA).meters().bericht);
}

/// Van elke soort een open motorboot: de een stapt eruit en een ander meteen erin.
void motorboten() {
	const std::vector<MotorBeeld>& m = s(ANNA).motorboten();
	std::string gehad;
	for (int b = 0; b < static_cast<int>(m.size()); b++) {
		const std::string& soort = m[static_cast<size_t>(b)].sleutel;
		if (soort != "rib" && soort != "baldur") continue;
		if (gehad.find(soort) != std::string::npos) continue;
		gehad += soort + " ";
		s(FINN).neem_motorboot(b);
		w.loop(4.0);
		in(FINN).in_uit = true;
		meld({FINN}, {b}, "Finn stapt uit de " + soort, 0.25);
		w.kijk(s(FINN).te_voet(), "hij staat aan wal: " + s(FINN).meters().bericht);
		in(FINN).in_uit = true;
		meld({FINN}, {b}, "en weer in", 0.25);
		w.kijk(!s(FINN).te_voet(), "hij zit weer in de boot");
		in(FINN).in_uit = true;
		w.loop(0.5);
		s(GUUS).neem_motorboot(b);
		meld({FINN}, {b}, "Guus pakt de " + soort + " terwijl Finn nog uitstapt", 0.25);
		in(GUUS).in_uit = true;
		w.loop(3.0);
		s(FINN).neem_motorboot(b);
		w.loop(3.0);
		in(FINN).in_uit = true;
		w.loop(3.0);
	}
}
}

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	w.map = argc > 1 ? argv[1] : ".";
	w.p.reserve(ALLEN);
	for (const char* naam : NAMEN) w.erbij(naam);
	if (!w.open(48964, false)) return 1;
	for (int i = 0; i < ALLEN; i++) w.doe_mee(w.p[static_cast<size_t>(i)], i == BRAM ? 48965 : i == EVA ? 48966 : 0, 0.05, 0.08);
	w.kijk(w.tot(8.0, [] { for (int i = 0; i < ALLEN; i++) if (!s(i).samen()) return false; return true; }), "acht spelers doen mee, Bram en Eva op slechte wifi");
	w.loop(3.0);
	vletten();
	motorboten();
	std::printf("samen overstappen: %d fout\n", w.mis);
	const int mis = w.mis;
	w.p.clear();
	return mis;
}
