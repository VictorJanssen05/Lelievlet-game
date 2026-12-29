// Met vol gas tegen dichte sluisdeuren en de voorkant van de kade: geen enkele motorboot komt erdoor. De RIB voer hier eerst dwars doorheen.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>

#include "../route/sluizen.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;
using zeil::Vector2;

int test_sluisram(const std::string& spel) {
	constexpr double DT = 1.0 / 60.0, DUUR = 11.0, AANLOOP = 8.0, NAAST = 2.5, ERIN = 0.3;      // s, m tot het vlak, m naast de kolk, en zover mag het midden van de boot hooguit komen
	const char* NAAM[] = {"RIB", "Baldur", "Thor"};
	int mis = 0;
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	// aan het begin zijn bij het Kralingseverlaat deur a dicht en bij de Bergsluis deur b; zin 1 is varen van a naar b
	const auto ram = [&](VletSpel& s, const std::string& wat, int nr, double vlak, double zin, double dwars, int boot) {
		const route::Sluis& l = kaart.lijst[static_cast<size_t>(nr)];
		const Vector2 p = l.a + l.r * (vlak - zin * AANLOOP) + l.q * dwars, r = l.r * zin;
		s.leg_motorboot(boot, p.x, p.y, std::atan2(zeil::getal(r.x), -zeil::getal(r.y)) * 180.0 / GD_PI);
		double ver = -99.0;
		for (int i = 0; i < DUUR / DT; i++) {
			Invoer in;
			in.gas = s.meters().gas < 0.95 ? 1.0 : 0.0;
			s.verder(DT, in);
			const auto h = s.motorboten()[static_cast<size_t>(boot)].boot;
			const Vector2 d = Vector2(h.plek.x, h.plek.z) - l.a;
			const double opzij = std::abs(d.dot(l.q));
			if (opzij < l.half + 4.0 && (dwars == 0.0 || opzij > l.half)) ver = std::max(ver, (d.dot(l.r) - vlak) * zin);
		}
		const bool goed = ver < ERIN && ver > -AANLOOP + 1.0;      // en hij moet er wel gekomen zijn
		if (!goed) mis++;
		std::printf("%s sluisram, %s met de %s: midden tot %.2f m voorbij\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), NAAM[boot], ver);
	};
	for (int boot = 0; boot < 3; boot++) {
		VletSpel s;      // telkens een nieuwe, anders ligt de vorige boot nog voor de deur
		s.laad([&](const char* n) { return lees_los(spel, n); });
		s.zet_windkracht(0.0);
		for (int nr = 0; nr < 2; nr++) {
			const route::Sluis& l = kaart.lijst[static_cast<size_t>(nr)];
			const double vlak = nr == 0 ? 0.0 : l.lang, punt = (nr == 0 ? -1.0 : 1.0) * l.half * 0.331;
			ram(s, l.naam + ", dichte deur van de kant van a", nr, vlak + std::max(punt, 0.0), 1.0, 0.0, boot);
			ram(s, l.naam + ", dichte deur van de kant van b", nr, vlak + std::min(punt, 0.0), -1.0, 0.0, boot);
		}
		const route::Sluis& berg = kaart.lijst[1];
		for (const double kant : {-1.0, 1.0}) ram(s, "Bergsluis, voorkant van de kade", 1, berg.lang + 6.1, -1.0, kant * (berg.half + NAAST), boot);
	}
	return mis;
}
