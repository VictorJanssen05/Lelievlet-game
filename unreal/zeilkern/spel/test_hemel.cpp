// De zon staat op het goede uur op de goede plek, en de wolken horen bij het weer.
#include <cmath>
#include <cstdio>

#include "hemel.h"

using namespace vletspel;

int test_hemel() {
	int mis = 0;
	const auto kijk = [&](bool ok, const char* wat) {
		std::printf("%s %s\n", ok ? "PASS" : "FAIL", wat);
		mis += ok ? 0 : 1;
	};
	// Rotterdam, 15 juli: op om ongeveer 5.41, onder om 21.54, het hoogst om 13.48 op 59,5 graden; door de breking lijkt de zon bij opkomst en ondergang 0,8 graad hoger
	kijk(std::fabs(zonstand(5.68).hoogte + 0.83) < 0.8 && std::fabs(zonstand(21.9).hoogte + 0.83) < 0.8, "de zon gaat op tijd op en onder");
	kijk(std::fabs(zonstand(13.8).hoogte - 59.5) < 0.5 && std::fabs(zonstand(13.8).kant - 180.0) < 2.0, "midden op de dag staat hij in het zuiden");
	kijk(zonstand(8.5).kant < 100.0 && zonstand(20.5).kant > 280.0, "'s ochtends in het oosten, 's avonds in het westen");
	const Wolkkleur dag = wolkkleur(zonstand(17.2).hoogte), avond = wolkkleur(zonstand(20.55).hoogte), rood = wolkkleur(zonstand(6.35).hoogte), schemer = wolkkleur(zonstand(21.48).hoogte);
	std::printf("     overdag %.2f %.2f %.2f, avondzon %.2f %.2f %.2f\n", dag.r, dag.g, dag.b, avond.r, avond.g, avond.b);
	kijk(std::fabs(rood.b - 1.0) < 1e-9 && std::fabs(schemer.b - 1.0) < 1e-9 && dag.b > dag.r && avond.b > dag.b && avond.b < 3.0, "wolken bijna wit bij hoge zon, warm bij zonsopkomst en schemering");
	const Wolkkleur lucht = luchtkleur(zonstand(20.55).hoogte), vroeg = luchtkleur(zonstand(21.48).hoogte), middag = luchtkleur(zonstand(14.0).hoogte), uit = luchtkleur(zonstand(20.55).hoogte, 0.0);
	std::printf("lucht bij avondzon %.2f/%.2f/%.2f\n", lucht.r, lucht.g, lucht.b);
	kijk(lucht.g < 0.92 && lucht.r > 1.1 && vroeg.g == 1.0 && middag.g == 1.0 && uit.g == 1.0, "avondlucht minder groen, middag en schemering gelijk gebleven");
	bool op = true;
	for (double b = 1.0; b < 8.0; b += 0.25) {
		const Wolkendek p = wolkendek(b), q = wolkendek(b + 0.25);
		op = op && q.bedekking > p.bedekking && q.bedekking < 1.0 && q.onder <= p.onder && q.dik >= p.dik;
	}
	kijk(op && wolkendek(0.0).bedekking > 0.0 && wolkendek(12.0).bedekking == wolkendek(8.0).bedekking, "meer wind, meer wolken");
	Punt w;
	drijf(w, 270.0, 8.0, 60.0);      // westenwind
	kijk(w.x > 600.0 && std::fabs(w.z) < 0.5 * w.x && w.y > 0.0, "met westenwind drijven de wolken naar het oosten");
	Plantenwind zacht, hard;
	for (int i = 0; i < 600; i++) {
		waai(zacht, 225.0, 2.0, 2.4, 1.0 / 30.0);
		waai(hard, 225.0, 6.0, 12.3, 1.0 / 30.0);
	}
	kijk(zacht.x > 0.7 && zacht.z < -0.7 && zacht.sterk < 0.5 && hard.sterk > 1.5 && hard.weg > zacht.weg, "bij zuidwest buigt het gras naar het noordoosten, en bij harde wind verder");
	return mis;
}
