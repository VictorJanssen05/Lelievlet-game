// De uitleg over het zeilen: aan en uit, op de goede plek, en met hoeveel je aan boord bent.
#include <chrono>
#include <cmath>
#include <cstdio>

#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_uitleg(const std::string& spel) {
	VletSpel s;      // een eigen boot, op de startplek
	if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 1;
	int mis = 0;
	const auto kijk = [&](bool goed, const std::string& wat) {
		if (!goed) mis++;
		std::printf("%s uitleg: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
	};
	Invoer stil;
	stil.automaat = true;
	stil.koers_doel = s.meters().wind_uit + 70.0;
	const auto vaar = [&](int beelden) { for (int i = 0; i < beelden; i++) s.verder(1.0 / 60.0, stil); };
	const auto druk = [&](uint32_t toon) {
		Invoer in = stil;
		in.toon = toon;
		s.verder(1.0 / 60.0, in);
	};
	vaar(600);
	kijk(s.uitleg().merken.empty() && s.uitleg().meting.regels.empty() && s.zeil(0).kleuren.empty(), "eerst staat alles uit");
	kijk(s.uitleg().wol[0].size() == 4 && s.uitleg().wol[1].size() == 4 && s.uitleg().wol[0][0].size() == 5, "wolletjes: twee per zeil, aan elke kant");
	double dichtst = 9.0, vast = 0.0;      // m van het doek, aan de goede kant
	for (int i = 0; i < 300; i++) {
		vaar(1);
		for (int kant = 0; kant < 2; kant++) for (size_t w = 0; w < s.uitleg().wol[kant].size(); w++) for (const Punt& p : s.uitleg().wol[kant][w]) {
			const Zeil& z = s.zeil(w < 2 ? 0 : 1);
			double ver = 1e9, af = 0.0;
			for (size_t k = 0; k < z.punten.size(); k++) {
				const double x = p.x - z.punten[k].x, y = p.y - z.punten[k].y, h = p.z - z.punten[k].z, d = x * x + y * y + h * h;
				if (d < ver) ver = d, af = (x * z.normalen[k].x + y * z.normalen[k].y + h * z.normalen[k].z) * (kant == 1 ? -1.0 : 1.0);
			}
			dichtst = std::fmin(dichtst, af);
			if (&p == &s.uitleg().wol[kant][w][0]) vast = std::fmax(vast, af);
		}
	}
	kijk(dichtst > 0.008 && vast < 0.02 && s.zeil(0).normalen[200].z < 0.0, "de wolletjes zitten aan hun kant vast op het doek, dichtst bij " + std::to_string(dichtst) + " m, vast op " + std::to_string(vast) + " m");

	druk(TOON_PIJLEN);
	kijk(s.meters().bericht == "Krachtpijlen: aan" && s.meters().toon == TOON_PIJLEN, "krachtpijlen aan");
	const Merk* wind = nullptr;
	bool dichtbij = true;
	const Punt b = s.boot().plek;
	for (const Merk& m : s.uitleg().merken) {
		if (m.tekst.rfind("Ware wind", 0) == 0) wind = &m;
		for (const Punt& p : m.punten) dichtbij = dichtbij && std::hypot(p.x - b.x, p.y - b.y, p.z - b.z) < 13.0;
	}
	kijk(dichtbij && s.uitleg().merken.size() >= 6, std::to_string(s.uitleg().merken.size()) + " pijlen, allemaal bij de boot");
	if (wind) {      // de wind waait van de windroos naar de boot
		const Punt &v = wind->punten[0], &n = wind->punten[1];
		const double van = std::atan2(v.x - n.x, -(v.z - n.z)) * 57.2957795, scheef = std::remainder(van - s.meters().wind_van, 360.0);
		kijk(std::fabs(scheef) < 3.0, "de windpijl klopt met de windroos: " + std::to_string(scheef) + " graden ernaast");
	} else kijk(false, "geen pijl voor de ware wind");

	druk(TOON_DRUK | TOON_STROOM | TOON_PUNTEN);
	kijk(s.zeil(0).kleuren.size() == s.zeil(0).punten.size() && s.zeil(1).kleuren.size() == s.zeil(1).punten.size(), "elk punt van het zeil heeft een kleur");
	vaar(20);
	size_t lijnen = 0;
	for (const Merk& m : s.uitleg().merken) lijnen += m.soort == Merk::LIJN;
	kijk(lijnen >= 11, "de luchtstroom staat er na 20 beelden: " + std::to_string(lijnen) + " stukken");
	const auto toen = std::chrono::steady_clock::now();
	vaar(120);
	const double met = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - toen).count() / 120.0;
	kijk(met < 16.0, "alles aan kost " + std::to_string(met) + " ms per beeld, met de berekening erbij");

	druk(TOON_METEN);
	kijk(s.uitleg().meting.regels.size() > 20 && !meetpaneel(s.uitleg(), 1920.0).empty(), "de meetgegevens staan er");
	druk(TOON_GRAFIEKEN);
	kijk((s.meters().toon & (TOON_METEN | TOON_GRAFIEKEN)) == TOON_GRAFIEKEN && !meetpaneel(s.uitleg(), 1920.0).empty(), "de grafieken komen ervoor in de plaats");
	// een camera die nergens iets ziet, en een die alles achter zich heeft op een punt na
	Oog oog;
	oog.op_scherm = [](const Punt&, double&, double&) { return false; };
	bool raar = false;
	for (const MeterDing& d : uitlegbeeld(s.uitleg(), oog)) raar = raar || d.soort == MeterDing::LIJN;
	oog.op_scherm = [&](const Punt& p, double& x, double& y) { x = p.x; y = p.y; return p.x < b.x; };
	for (const MeterDing& d : uitlegbeeld(s.uitleg(), oog)) for (const float w : d.punten) raar = raar || !std::isfinite(w);
	kijk(!raar, "wat achter de camera ligt, blijft weg");

	Invoer in = stil;
	in.scouts = true;
	const auto tel = [&] { int n = 0; for (const Opvarende& o : s.opvarenden()) n += o.zichtbaar; return n; };
	std::string rij;
	for (int i = 0; i < 3; i++) {
		s.verder(1.0 / 60.0, in);
		vaar(3);
		rij += std::to_string(s.meters().scouts) + std::to_string(tel()) + " ";
	}
	kijk(rij == "44 33 44 ", "vier en drie aan boord, nooit twee in de vlet, en zoveel zie je er: " + rij);
	return mis;
}
