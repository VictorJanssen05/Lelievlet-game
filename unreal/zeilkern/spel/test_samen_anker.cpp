// Samen zeilen: de Avontuur voor anker. Iedereen ziet de ketting en de lier, het blijft liggen als een ander het stuur pakt of weggaat, en wie op het
// voordek staat haalt het anker op terwijl een ander vaart.
//   test_samen_anker <map van het spel>
#include "test_samen_velen.h"

using namespace velen;

namespace {
const MotorBeeld& schip(int bij) { return s(bij).motorboten()[AVONTUUR]; }
size_t schakels(int bij) { return schip(bij).ketting.size(); }
double lier(int bij) {
	for (const MotorBeeld::Deel& d : schip(bij).delen) if (d.model == "avontuur_lier_boven") return d.stand.x.x;
	return 9.0;
}
bool in_kluis(int bij) {
	for (const MotorBeeld::Deel& d : schip(bij).delen) if (d.model == "avontuur_anker") return d.stand.zichtbaar && std::fabs(d.stand.plek.y) < 0.01;
	return false;
}
net::Vaartuig server() { return w.huis.spellen[0]->motorboten()[AVONTUUR]; }
double mis() { return std::fmax(ver(schip(ANNA).boot.plek, schip(BRAM).boot.plek), ver(schip(ANNA).boot.plek, schip(CASPER).boot.plek)); }

/// Loopt over het dek naar een plek in de assen van het schip.
bool loop(int wie, double x, double z, double tijd) {
	const bool er = w.tot(tijd, [&] {
		const Houding& h = schip(wie).boot;
		const Punt l = in_boot(h, s(wie).loper());
		if (std::hypot(x - l.x, z - l.z) < 0.15) return true;
		in(wie).lopen.vooruit = 0.6;
		in(wie).lopen.kijk = std::atan2((x - l.x) * h.x.z + (z - l.z) * h.z.z, -((x - l.x) * h.x.x + (z - l.z) * h.z.x));
		return false;
	});
	in(wie).lopen = {};
	return er;
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	w.kijk(w.open(48976, false), "de server is open");
	for (int i = 0; i < 4; i++) w.erbij(NAMEN[i]);
	for (int i = 0; i < 3; i++) w.doe_mee(w.p[static_cast<size_t>(i)]);
	w.kijk(w.tot(12.0, [] { for (int i = 0; i < 3; i++) if (!s(i).samen() || s(i).anderen().size() < 2) return false; return true; }), "drie spelers doen mee");
	w.loop(1.0);
	s(BRAM).neem_motorboot(AVONTUUR);
	w.loop(0.5);
	s(BRAM).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	const size_t dek = schakels(CASPER);
	const double stond = lier(CASPER);
	w.kijk(in_kluis(CASPER) && dek > 4, "Casper ziet het anker in de kluis");
	in(BRAM).anker = 1;
	bool draait = false;
	w.tot(4.0, [&] { return draait = draait || std::fabs(lier(CASPER) - stond) > 0.2, false; });
	w.kijk(draait && schakels(CASPER) > dek + 10 && !in_kluis(CASPER), "Bram laat het zakken: Casper ziet de lier draaien en " + std::to_string(schakels(CASPER)) + " schakels");
	w.loop(60.0);
	w.kijk(s(BRAM).meters().anker == 2 && std::labs(static_cast<long>(schakels(BRAM)) - static_cast<long>(schakels(CASPER))) < 6 && mis() < 0.5, "het schip ligt bij iedereen op dezelfde plek, " + getal(mis()) + " m mis, " + std::to_string(schakels(BRAM)) + " en " + std::to_string(schakels(CASPER)) + " schakels");

	in(BRAM).in_uit = true;
	w.loop(0.7);
	w.kijk(s(BRAM).te_voet() && server().staat.anker.fase == 2, "Bram laat het stuur los, het anker blijft liggen");
	Punt daar = schip(ANNA).boot.plek;
	s(CASPER).neem_motorboot(AVONTUUR);
	w.loop(2.0);
	w.kijk(s(CASPER).aan_stuur() == AVONTUUR && s(CASPER).meters().anker == 2 && ver(daar, schip(ANNA).boot.plek) < 1.5, "Casper pakt het stuur en ligt nog voor hetzelfde anker, " + getal(ver(daar, schip(ANNA).boot.plek)) + " m verder");
	const bool voor = loop(BRAM, -6.755, 0.7, 8.0) && loop(BRAM, -6.755, 1.46, 8.0) && loop(BRAM, 9.0, 1.6, 60.0) && loop(BRAM, 9.0, 1.0, 8.0) && loop(BRAM, 9.9, 0.55, 8.0);
	w.loop(0.1);
	w.kijk(voor && s(BRAM).meters().lier == "Anker ophalen", "Bram staat bij de lier: " + s(BRAM).meters().lier);
	in(BRAM).gebruiken = true;
	w.loop(1.0);
	w.kijk(s(CASPER).meters().anker == 3, "hij haalt op, terwijl Casper aan het stuur staat");
	w.kijk(w.tot(200.0, [] { return s(CASPER).meters().anker == 0; }), "tot het anker thuis is");
	w.loop(1.0);
	w.kijk(in_kluis(ANNA) && in_kluis(BRAM) && in_kluis(CASPER) && s(BRAM).meters().lier == "Anker laten zakken", "en iedereen ziet het weer in de kluis");

	in(CASPER).anker = 1;
	w.loop(60.0);
	s(CASPER).neem_motorboot(BALDUR);
	w.loop(2.0);
	w.kijk(server().schipper == 0 && server().rekent != 0 && server().staat.anker.fase == 2, "Casper stapt over op de Baldur, het schip blijft voor anker en wordt nog uitgerekend");
	w.loop(20.0);
	w.kijk(mis() < 0.5, "iedereen ziet het nog op dezelfde plek, " + getal(mis()) + " m mis");
	s(CASPER).neem_motorboot(AVONTUUR);
	w.loop(2.0);
	w.kijk(s(CASPER).aan_stuur() == AVONTUUR && s(CASPER).meters().anker == 2 && schakels(ANNA) > dek + 10, "Casper stapt terug: het anker ligt er nog");
	s(CASPER).neem_motorboot(0);
	w.loop(2.0);
	w.doe_mee(w.p[DAAN]);
	w.loop(5.0);
	w.kijk(s(DAAN).samen() && schakels(DAAN) > dek + 10 && ver(schip(DAAN).boot.plek, schip(CASPER).boot.plek) < 0.5, "Casper pakt de RIB, en Daan komt later binnen en ziet het schip voor anker, " + std::to_string(schakels(DAAN)) + " schakels");
	daar = schip(ANNA).boot.plek;
	s(CASPER).sluit_samen();
	w.loop(5.0);
	const double af = ver(schip(ANNA).boot.plek, schip(BRAM).boot.plek);
	w.kijk(server().rekent != 0 && server().staat.anker.fase == 2 && af < 0.5 && ver(daar, schip(ANNA).boot.plek) < 3.0 && schakels(ANNA) > dek + 10 && schakels(BRAM) > dek + 10, "Casper gaat weg: een ander let op het schip, " + getal(af) + " m mis");
	in(BRAM).gebruiken = true;
	w.loop(1.0);
	w.kijk(server().staat.anker.fase == 3, "en Bram haalt het anker op zonder iemand aan het stuur");
	w.kijk(w.tot(200.0, [] { return server().staat.anker.fase == 0; }), "tot het in de kluis zit");
	s(BRAM).neem_motorboot(0);
	w.kijk(w.tot(60.0, [] { return server().rekent == 0; }), "hij stapt over op de RIB: het schip ligt stil en is weer van niemand");
	w.p.clear();
	std::printf("samen voor anker: %d fout\n", w.mis);
	return w.mis != 0;
}
