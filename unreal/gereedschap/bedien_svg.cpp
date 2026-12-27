// Tekent het scherm tijdens het varen met de schuiven voor de muis als svg, om het zonder Unreal te bekijken. In deze map:
// g++ -std=c++20 -O2 bedien_svg.cpp $(ls ../zeilkern/*/*.cpp | grep -v 'test_\|server_main') -o /tmp/bedien && /tmp/bedien ../.. 2 ontwikkel > /tmp/bedien.svg
// Getal: de grootte van de tekst, 0 tot 2. Daarna: muis, ontwikkel, geen, rib (met turbo), les of baan. Dan de breedte bij 1080 hoog, en 0 tot 2 voor het kaartje.
#include <cstdlib>
#include <cstring>

#include "../zeilkern/spel/bedien_paneel.h"
#include "../zeilkern/spel/lees_los.h"
#include "../zeilkern/spel/meterbeeld.h"
#include "../zeilkern/spel/voorkeuren.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 4) return 2;
	const std::string spel = argv[1], wat = argv[3];
	const double breed = argc > 4 ? std::atof(argv[4]) : 1920.0;
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 2;
	zet_voorkeur(TEKST_MAAT, std::atof(argv[2]));
	zet_voorkeur(MUIS_STUREN, wat != "geen");
	zet_voorkeur(ONTWIKKEL, wat == "ontwikkel" || wat == "rib");
	zet_voorkeur(RIB_TURBO, 1.0);
	if (argc > 5) zet_voorkeur(KAARTJE, std::atof(argv[5]));
	if (wat == "les") s.begin_les("W1-07", true);
	if (wat == "baan") s.begin_parkoers("R-UPDOWN", true);
	if (wat == "rib") s.neem_sleper(0);
	BedienPaneel p;
	Invoer in;
	in.gas = wat == "rib" ? 1.0 : 0.0;
	std::vector<MeterDing> les;
	for (int i = 0; i < 600; i++) {
		p.werk(breed, true, {}, s.meters());
		s.verder(1.0 / 60.0, in);
		if (s.lessen_open()) les = s.scherm(breed, 1.0 / 60.0, {}, false, 1.0, 0.0);
	}
	MeterVraag v;
	v.breed = breed;
	v.uitleg = true;
	v.les = s.lessen_open();
	v.schuiven = p.aan();
	v.bericht = "Zwaard omlaag";
	Doek d;
	for (const auto& deel : {s.kaartje(breed), meterbeeld(s.meters(), v), p.beeld(s.meters()), les}) d.uit.insert(d.uit.end(), deel.begin(), deel.end());
	schrijf_svg(stdout, d.uit);
	return 0;
}
