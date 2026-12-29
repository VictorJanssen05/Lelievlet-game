// Samen zeilen vanaf de steiger van Maasgroep 18: ieder begint naast zijn eigen boot, en stapt over in een boot die niemand heeft.
//   test_samen_steiger <map van het spel>
#include "test_samen.h"

namespace {
constexpr int POORT_HIER = 48983;
int te_zien(const VletSpel& s) {
	int n = 0;
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) n += s.ligplaats_te_zien(i) ? 1 : 0;
	return n;
}
/// Lopen naar een plek op de kaart.
bool naar(VletSpel& s, const Punt& doel, double ruim) {
	for (int i = 0; i < 1500; i++) {
		if (ver(s.loper(), doel) < ruim) return true;
		Invoer in;
		in.lopen.kijk = std::atan2(doel.z - s.loper().z, -(doel.x - s.loper().x));
		in.lopen.vooruit = 1.0;
		tot(1.0 / 60.0, [] { return false; }, &s == &a ? in : Invoer(), &s == &b ? in : Invoer());
	}
	return false;
}
/// De wind is van iedereen, ook van wie het spel niet opende.
void wind() {
	Invoer meer, om;
	meer.windkracht = om.wind_draai = 1;
	std::string las;
	const auto lees = [&] { las += a.meters().bericht; return false; };
	a.verder(0.0, meer);
	loop(0.5);
	b.verder(0.0, om);
	tot(0.5, lees);
	const net::Wind w = huis.spellen[0]->wind();
	kijk(w.bft == 4.0 && w.van == 270.0 && a.meters().windkracht == 4.0 && b.meters().windkracht == 4.0 && a.meters().wind_uit == b.meters().wind_uit, "iedereen kan de wind harder zetten en draaien, en iedereen heeft dezelfde");
	kijk(las == "Windkracht 4 uit het westen", "dat staat er ook bij: " + las);
	for (int i = 0; i < 4; i++) a.verder(0.0, meer), loop(0.3);
	kijk(b.meters().windkracht == 6.0, "harder dan 6 waait het niet");
	huis.spellen[0]->zet_wind({3.0, 225.0});
	loop(0.5);
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	for (VletSpel* s : {&a, &b}) {
		const std::string fout = s->laad([&](const char* n) { return lees_los(map, n); }, 0);
		if (!fout.empty()) kijk(false, fout);
		s->samen_klok([] { return nu; });
		s->vul_haven(true);
	}
	net::Instellingen i;
	i.naam = "Steiger";
	i.spelversie = net::SPELVERSIE;
	i.poort = POORT_HIER;
	i.wind = {3.0, 225.0};
	kijk(huis.begin(i, false, nu), "de server draait");
	a.zet_samen_keuze("0 4 5 0 1 0 60 Anna");
	b.zet_samen_keuze("0 4 5 0 1 0 60 Bram");
	a.samen_verder("127.0.0.1," + std::to_string(POORT_HIER) + ",");
	tot(4.0, [] { return a.samen(); });
	b.samen_verder("127.0.0.1," + std::to_string(POORT_HIER) + ",");
	kijk(tot(4.0, [] { return a.samen() && b.samen(); }), "allebei binnen");
	loop(1.0);
	kijk(a.te_voet() && b.te_voet() && a.meters().vast == 1 && b.meters().vast == 1, "allebei op de steiger, met een boot die vastligt");
	kijk(a.boot_nr() != b.boot_nr() && ver(a.boot().plek, b.boot().plek) > 1.9, "ieder zijn eigen box");
	kijk(te_zien(a) == 7 && te_zien(b) == 7, "de andere zeven boten liggen er bij allebei: " + std::to_string(te_zien(a)) + " en " + std::to_string(te_zien(b)));
	kijk(!a.ligplaats_te_zien(b.boot_nr()) && !b.ligplaats_te_zien(a.boot_nr()), "en niet dubbel met die van de ander");
	loop(10.0);
	kijk(ver(a.anderen()[0].boot.plek, b.boot().plek) < 0.5, "Anna ziet de boot van Bram op zijn plek");

	wind();
	// Anna stapt over naar een boot die niemand heeft
	int doel = 0;
	while (doel == a.boot_nr() || doel == b.boot_nr()) doel++;
	const int was = a.boot_nr();
	const Punt lig = a.ligplaats_boot(doel).boot.plek;
	const Houding h = a.ligplaats_boot(doel).boot;
	const Punt achter{lig.x - h.x.x * 3.6, lig.y, lig.z - h.x.z * 3.6};
	kijk(naar(a, achter, 0.4) && naar(a, lig, 3.6), "Anna loopt over de steiger");
	Invoer e;
	e.in_uit = true;
	loop(0.1, e);
	kijk(tot(3.0, [&] { return !a.te_voet(); }) && a.boot_nr() == doel && ver(a.boot().plek, lig) < 0.6, std::string("en stapt in de ") + boten::VLOOT[doel].naam + ": " + a.meters().bericht);
	loop(1.0);
	kijk(a.ligplaats_te_zien(was) && b.ligplaats_te_zien(was) && !b.ligplaats_te_zien(doel), "haar vorige boot ligt er weer, ook bij Bram");
	kijk(ver(b.anderen()[0].boot.plek, lig) < 0.6, "Bram ziet haar in de nieuwe boot");

	// samen ergens anders beginnen: naast elkaar, in een zeilboot en een motorboot
	a.begin_op(4);
	loop(1.5);
	b.begin_op(4);
	loop(1.5);
	kijk(!a.te_voet() && !b.te_voet() && ver(a.boot().plek, b.boot().plek) > 5.0 && ver(a.boot().plek, b.boot().plek) < 30.0, "allebei op de Schie, naast elkaar (m): " + std::to_string(ver(a.boot().plek, b.boot().plek)));
	b.begin_op(4, 1);
	loop(1.5);
	kijk(b.aan_stuur() == 1 && a.motorboten()[1].bemand && ver(a.motorboten()[1].boot.plek, b.vaartuig().plek) < 3.0, "Anna ziet Bram in de Baldur (m): " + std::to_string(ver(a.motorboten()[1].boot.plek, b.vaartuig().plek)));
	a.begin_op(4, 1);
	loop(1.0);
	kijk(a.aan_stuur() < 0 && b.aan_stuur() == 1, "de Baldur is van Bram, Anna krijgt hem niet");
	a.begin_op(4, 0);
	loop(1.5);
	kijk(a.aan_stuur() >= 0 && a.motorboten()[a.aan_stuur()].sleutel == "rib" && ver(a.vaartuig().plek, b.vaartuig().plek) > 4.0, "Anna krijgt een RIB, naast Bram (m): " + std::to_string(ver(a.vaartuig().plek, b.vaartuig().plek)));
	b.begin_op(1);
	loop(1.5);
	kijk(b.te_voet() && b.aan_stuur() < 0, "Bram staat weer op de steiger");
	a.sluit_samen();
	b.sluit_samen();
	loop(0.5);
	huis.stop();
	std::printf("%s\n", mis == 0 ? "Alles goed." : "Er ging iets mis.");
	return mis == 0 ? 0 : 1;
}
