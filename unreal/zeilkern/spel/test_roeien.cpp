// Roeien in de vlet: twee op de voorste doft met hun gezicht naar achteren en hun handen aan de riem, het blad in en uit het water, met de stuurman aan het
// roer of aan de wrikriem; hoe hard dat gaat; en met minder dan drie gaat de vlet niet weg.
#include <array>
#include <cmath>
#include <cstdio>

#include "bemanning.h"
#include "lees_los.h"
#include "stand3.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
constexpr double TIK = 1.0 / 60.0;
Vector3 p3(const std::array<double, 3>& a) { return Vector3(a[0], a[1], a[2]); }
}

int test_roeien(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a) {
		if (!goed) mis++;
		std::printf("%s roeien: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a);
	};
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, 0);
	if (!fout.empty()) {
		meld(false, "bestand " + fout, 0.0);
		return mis;
	}
	const auto tik = [&](const Invoer& in, int n = 1) { for (int i = 0; i < n; i++) s.verder(TIK, in); };
	const auto druk = [&](bool Invoer::*wat) { Invoer in; in.*wat = true; tik(in); };
	s.zet_windkracht(0.0);
	tik({}, 60);

	// de bemanning: drie of vier, in de schouw ook twee
	std::array<bool, 5> er{};
	for (int i = 0; i < 4; i++) {
		druk(&Invoer::scouts);
		er[static_cast<size_t>(s.meters().scouts)] = true;
	}
	meld(er[3] && er[4] && !er[2], "in de vlet kies je drie of vier aan boord", s.meters().scouts);
	Invoer schuif;
	schuif.zet = {{Zet::SCOUTS, 2.0}};
	tik(schuif);
	meld(s.meters().scouts == 3, "met de schuif ook niet minder dan drie", s.meters().scouts);
	s.zet_boot(6);
	schuif.zet = {{Zet::SCOUTS, 2.0}};
	tik({});
	tik(schuif);
	meld(s.schouw() && s.meters().scouts == 2, "in de schouw kan het met zijn tweeen", s.meters().scouts);
	druk(&Invoer::roeien);
	meld(!s.meters().roeit && s.meters().grootzeil_op, "in de schouw wordt niet geroeid", s.meters().roeit);
	s.zet_boot(0);
	tik({});
	meld(!s.schouw() && s.meters().scouts == 3, "terug in de vlet zijn ze weer met zijn drieen", s.meters().scouts);

	for (const int aantal : {3, 4}) {
		const std::string naam = "met zijn " + std::string(aantal == 3 ? "drieen, " : "vieren, ");
		schuif.zet = {{Zet::SCOUTS, static_cast<double>(aantal)}};
		druk(&Invoer::opnieuw);
		tik(schuif);
		tik({}, 60 * 4);
		const Vector3 rust = vec(s.deel(ROEI_SB).plek);
		druk(&Invoer::roeien);
		meld(s.meters().roeit && !s.meters().grootzeil_op && !s.meters().fok_op && !s.meters().wrikt, naam + "zeilen neer, de stuurman stuurt", s.meters().roeit);
		double schok = 0.0, naast = 0.0, zit = 0.0, dol = 0.0, nat = -9.0, droog = 9.0, heen = -9.0, terug = 9.0, dichtst = 9.0, voeten = 0.0, wie_schok = 0.0, wie_dicht = 0.0;
		std::array<std::array<Vector3, 6>, 4> was;
		std::array<Vector3, 4> voet;
		int klaar = -1;
		for (int i = 0; i < 60 * 32; i++) {
			Invoer in;
			in.grootschoot = i > 60 * 14 ? -1.0 : 0.0;
			tik(in);
			for (size_t k = 0; k < static_cast<size_t>(aantal); k++) {
				const Lijf& l = *s.opvarenden()[k].lijf;
				const std::vector<float>& h = l.stand_nu();
				const std::array<Vector3, 6> nu = {p3(l.palm_in(h, 0)), p3(l.palm_in(h, 1)), p3(l.enkel_in(h, 0)), p3(l.enkel_in(h, 1)), p3(l.hoofd_in(h)), p3(l.heup_in(h))};
				if (i > 0) for (size_t q = 0; q < 6; q++) if (const double d = nu[q].distance_to(was[k][q]); d > schok) {
					schok = d;
					wie_schok = static_cast<double>(k * 10 + q) + i * 0.0001;
				}
				was[k] = nu;
			}
			for (size_t a = 0; a < static_cast<size_t>(aantal); a++) for (size_t b = 0; b < a; b++) if (const double d = was[a][4].distance_to(was[b][4]); d < dichtst) {
				dichtst = d;
				wie_dicht = static_cast<double>(a * 10 + b) + i * 0.0001;
			}
			if (i == 60 * 13) for (size_t q = 0; q < 4; q++) voet[q] = was[1 + q / 2][2 + q % 2];
			if (i < 60 * 13) continue;
			if (klaar < 0) klaar = i;
			for (int k = 0; k < 2; k++) {
				const Stand3 riem = stand(s.deel(k == 0 ? ROEI_BB : ROEI_SB));
				const auto& mens = was[k == 1 ? 1 : 2];
				for (size_t q = 0; q < 2; q++) {
					const Vector3 los = riem.basis.transposed() * (mens[q] - riem.plek);
					naast = maxf(naast, std::hypot(los.y, los.z));
				}
				const Vector3 d = riem.basis.transposed() * (vec(s.deel(k == 0 ? DOL_BB : DOL_SB).plek) - riem.plek);
				dol = maxf(dol, std::hypot(d.y, d.z));
				zit = maxf(zit, mens[5].distance_to(Vector3(0.41, 0.51, k == 1 ? 0.36 : -0.36)));
				if (i < 60 * 17) continue;
				const Vector3 blad = stand(s.boot()) * (riem * Vector3(-2.78, 0.0, 0.0));
				const double hoog = blad.y - s.waterhoogte(blad.x, blad.z);
				nat = maxf(nat, -hoog);
				droog = minf(droog, -hoog);
				heen = maxf(heen, riem.plek.x);
				terug = minf(terug, riem.plek.x);
			}
			for (size_t q = 0; q < 4; q++) voeten = maxf(voeten, voet[q].distance_to(was[1 + q / 2][2 + q % 2]));
		}
		meld(schok < 0.07, naam + "niets schokt, grootste stap per beeld in m (wie en wat: " + std::to_string(wie_schok) + ")", schok);
		meld(naast < 0.04, naam + "hun handen zitten aan de riem, verste afstand in m", naast);
		meld(zit < 0.03, naam + "ze blijven op de doft zitten, verste afstand in m", zit);
		meld(voeten < 0.03, naam + "hun voeten blijven staan, verste stap in m", voeten);
		meld(dol < 0.01, naam + "de riem ligt in de dol, afstand in m", dol);
		meld(nat > 0.03 && nat < 0.20 && droog < -0.08, naam + "het blad gaat door het water, diepste punt in m", nat);
		meld(droog < -0.08 && droog > -0.45, naam + "en komt er weer uit, hoogste punt in m", droog);
		meld(heen - terug > 0.50 && heen - terug < 0.95, naam + "slag aan het handvat in m", heen - terug);
		meld(dichtst > 0.30, naam + "hoofden komen niet bij elkaar, dichtstbij in m (wie: " + std::to_string(wie_dicht) + ")", dichtst);
		const double roeit = s.meters().vaart_ms;
		meld(roeit > 1.05 && roeit < 1.5, naam + "vaart met roeien in m/s", roeit);
		druk(&Invoer::wrikken);
		tik({});
		meld(s.meters().roeit && s.meters().wrikt, naam + "de stuurman wrikt mee", s.meters().wrikt);
		Invoer in;
		in.grootschoot = -1.0;
		tik(in, 60 * 20);
		const double samen = s.meters().vaart_ms;
		meld(samen > roeit + 0.03 && samen < roeit + 0.35, naam + "met wrikken erbij iets harder, m/s", samen);
		druk(&Invoer::roeien);
		tik(in, 60 * 25);
		const double wrikt = s.meters().vaart_ms;
		meld(!s.meters().roeit && s.meters().wrikt && wrikt < roeit - 0.1, naam + "alleen wrikken gaat langzamer, m/s", wrikt);
		druk(&Invoer::roeien);
		tik({}, 60 * 8);
		druk(&Invoer::hijs_groot);
		tik({}, 60 * 8);
		meld(!s.meters().roeit && s.meters().grootzeil_op, naam + "met een zeil op wordt er niet geroeid", s.meters().roeit);
		meld(vec(s.deel(ROEI_SB).plek).distance_to(rust) < 1e-6 && !s.deel(DOL_SB).zichtbaar, naam + "daarna liggen de riemen weer op de banken", s.deel(ROEI_SB).plek.x);
		druk(&Invoer::hijs_fok);
		tik({}, 60 * 5);
	}
	return mis;
}
