// De mensen in een sloep en hun spraakwolk.
//   test_sloepen_boord <map van het spel> [bestand om de mensen in te schrijven, om te bekijken]
#include "test_sloepen.h"

using namespace sloepentest;

namespace {
/// Wie erin zit: de handen van de stuurman aan het wiel en de hendel, de gasten op de bank, en de spraakwolk boven wie praat.
int boord(Toets& t, const char* uit) {
	Sloep& s = t.v.zet(0, 2300.0);
	t.leg(s.nu.plek + s.boeg() * 25.0 + Vector2(-s.boeg().y, s.boeg().x) * 10.0, true);
	double wiel = 0.0, hendel = 0.0, bank = 0.0, wolk = 1e9, ver = 0.0, meest = 0.0;
	int beelden = 0;
	const auto kijk = [&] {
		if (t.v.beeld.empty() || ++beelden < 60) return false;
		const SloepBeeld& q = t.v.beeld[0];
		const Stand3 man = stand(q.man), wiel_ = stand(q.wiel);
		const auto op = [&](const std::array<double, 3>& p) { return man * Vector3(p[0], p[1], p[2]); };
		const Lijf& stuurt = *q.mensen->wie[0].lijf;
		wiel = std::fmax(wiel, op(stuurt.palm_in(stuurt.stand_nu(), 0)).distance_to(wiel_.plek));
		hendel = std::fmax(hendel, op(stuurt.palm_in(stuurt.stand_nu(), 1)).distance_to(stand(q.hendel).plek));
		for (int k = 1; k < SloepBeeld::MENSEN; k++) {
			const Lijf& l = *q.mensen->wie[static_cast<size_t>(k)].lijf;
			bank = std::fmax(bank, std::fabs(getal(op(l.heup_in(l.stand_nu())).y) - 0.64));
		}
		const Sloep& w = t.v.lijst[0];
		for (const Wolk& z : t.s.wolken()) {
			if (z.tekst != w.praat.zegt() || z.tekst.empty()) continue;
			const Lijf& l = *q.mensen->wie[static_cast<size_t>(w.praat.wie())].lijf;
			const Vector3 kop = stand(q.boot) * op(l.hoofd_in(l.stand_nu()));
			wolk = std::fmin(wolk, z.plek.y - getal(kop.y));
			meest = std::fmax(meest, z.plek.y - getal(kop.y));
			ver = std::fmax(ver, std::hypot(z.plek.x - getal(kop.x), z.plek.z - getal(kop.z)));
		}
		return false;
	};
	t.vaar(40.0, kijk);
	t.meld(beelden > 2000 && wiel > 0.08 && wiel < 0.26, "de stuurman heeft het wiel vast (m van het midden)", wiel);
	t.meld(hendel < 0.25, "en de gashendel (m van de voet)", hendel);
	t.meld(bank < 0.06, "de gasten zitten op de bank (m ernaast)", bank);
	t.meld(wolk > 0.15 && meest < 0.65 && ver < 0.45, "de spraakwolk staat boven wie praat (m erboven, en opzij)", wolk, ver);
	const auto& vak = t.s.rompen(getal(t.v.lijst[0].nu.plek.x), getal(t.v.lijst[0].nu.plek.y));
	t.meld(static_cast<int>(vak[Rompen::MAX * 4 + 3]) == Rompen::vorm("sloep"), "in de sloep wordt geen water getekend (soort)", vak[Rompen::MAX * 4 + 3]);
	if (FILE* f = uit ? std::fopen(uit, "w") : nullptr) {      // om te bekijken: de mensen in de assen van de boot
		const SloepBeeld& q = t.v.beeld[0];
		for (const Opvarende& o : q.mensen->wie) {
			if (!o.zichtbaar) continue;
			size_t hoek = 0, punt = 0;
			const std::vector<float>& p = o.lijf->punten();
			for (const Lijf::Deel& d : o.lijf->delen) {
				for (int k = 0; k < d.hoeken; k++) {
					const size_t i = (punt + static_cast<size_t>(o.lijf->driehoeken()[hoek + static_cast<size_t>(k)])) * 3;
					const Vector3 w = stand(q.man) * Vector3(p[i], p[i + 1], p[i + 2]);
					std::fprintf(f, "%s %.4f %.4f %.4f\n", d.materiaal.c_str(), getal(w.x), getal(w.y), getal(w.z));
				}
				hoek += static_cast<size_t>(d.hoeken);
				punt += static_cast<size_t>(d.punten);
			}
		}
		std::fclose(f);
	}
	return t.mis;
}
}

int main(int n, char** w) {
	Toets t(w[1]);
	return boord(t, n > 2 ? w[2] : nullptr) ? 1 : 0;
}
