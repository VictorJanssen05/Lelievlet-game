// Op de Avontuur: over de loopplank aan boord, een landvast los bij de bolder, achteruit wegvaren, de stuurhut omlaag, en terug op zijn plek.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_wachtschip(VletSpel& s) {
	constexpr int NR = 3;
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s Avontuur, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const auto schip = [&]() -> const MotorBeeld& { return s.motorboten()[NR]; };
	const auto deel = [&](const std::string& naam) -> const Houding& {
		for (const MotorBeeld::Deel& d : schip().delen) if (d.model == "avontuur_" + naam) return d.stand;
		std::printf("[FOUT] Avontuur, geen deel %s\n", naam.c_str());
		mis++;
		return schip().boot;
	};
	const auto lok = [&] {      // waar hij staat, in de assen van het schip
		const Houding& h = schip().boot;
		const Punt p = s.loper();
		const double x = p.x - h.plek.x, z = p.z - h.plek.z;
		return Punt{x * h.x.x + z * h.x.z, p.y - h.plek.y, x * h.z.x + z * h.z.z};
	};
	const auto loop = [&](double x, double z, double tijd) {      // langs en dwars, m
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			const Punt l = lok();
			if (std::hypot(x - l.x, z - l.z) < 0.12) return true;
			const Houding& h = schip().boot;
			const double dx = (x - l.x) * h.x.x + (z - l.z) * h.z.x, dz = (x - l.x) * h.x.z + (z - l.z) * h.z.z;
			Invoer in;
			in.lopen.vooruit = 0.6;
			in.lopen.kijk = std::atan2(dz, -dx);
			s.verder(1.0 / 60.0, in);
		}
		return false;
	};
	const auto tik = [&](const Invoer& in, int keer = 1) { for (int i = 0; i < keer; i++) s.verder(1.0 / 60.0, in); };
	Invoer niets, wissel, vast, terug, hut, koplijn;
	wissel.in_uit = vast.vastmaken = terug.opnieuw = hut.stuurhut = true;
	koplijn.landvast = 1;
	if (static_cast<int>(s.motorboten().size()) <= NR || schip().sleutel != "avontuur") {
		meld(false, "hij is er", 0.0, 0.0);
		return mis;
	}
	s.neem_motorboot(NR);
	tik(terug);      // wie hem eerder losgooide liet hem ergens op de plas liggen, en daar blijft hij
	tik(niets, 30);
	const Punt box = schip().boot.plek;
	const size_t touw = schip().touwen.size();
	meld(s.aan_stuur() == NR && s.meters().motor_vast && touw > 100 && deel("plank").zichtbaar && deel("kussens").zichtbaar, "ligt vast met vier lijnen (stukjes touw, graden roer)", static_cast<double>(touw), s.meters().motor_roer);
	tik(wissel);
	meld(s.te_voet() && s.meters().op_dek && s.meters().in_kajuit && s.meters().bij_wiel, "stuur losgelaten: in de stuurhut (langs, hoogte)", lok().x, lok().y);
	const bool uit = loop(-6.755, 0.7, 4.0) && loop(-6.755, 1.46, 5.0);
	meld(uit && s.meters().op_dek && !s.meters().in_kajuit, "door de deur naar het gangboord (dwars, hoogte)", lok().z, lok().y);
	meld(loop(-5.9, 1.46, 4.0) && loop(-5.9, 3.06, 6.0) && !s.meters().op_dek && !s.meters().zwemt, "over de loopplank de steiger op (dwars, hoogte)", lok().z, s.loper().y);
	meld(loop(-5.9, 1.46, 6.0) && s.meters().op_dek, "en weer aan boord (dwars, hoogte)", lok().z, lok().y);
	loop(9.2, 1.6, 40.0);
	const std::string bolder = s.meters().bolder;
	meld(bolder == "voorspring losgooien", ("bij de bolder voor: " + bolder).c_str(), lok().x, lok().z);
	tik(vast);
	tik(niets);
	meld(s.meters().bolder == "voorspring vastmaken" && schip().touwen.size() < touw && !schip().touwen.empty(), "voorspring los (stukjes touw)", static_cast<double>(schip().touwen.size()), static_cast<double>(touw));
	tik(niets, 600);
	Punt p = schip().boot.plek;
	meld(std::hypot(p.x - box.x, p.z - box.z) < 0.6 && s.meters().op_dek, "de andere drie houden hem op zijn plek (m)", std::hypot(p.x - box.x, p.z - box.z), 0.0);
	loop(-6.755, 1.46, 40.0);
	const bool binnen = loop(-6.755, 0.7, 5.0) && loop(-6.94, 0.0, 5.0);
	meld(binnen && s.meters().bij_wiel && s.meters().kan_motorboot == "Avontuur", "terug bij het stuurwiel (langs, dwars)", lok().x, lok().z);
	tik(wissel);
	meld(s.aan_stuur() == NR && s.meters().landvasten.find("koplijn") == 0, ("aan het stuur, vast: " + s.meters().landvasten).c_str(), 0.0, 0.0);
	tik(koplijn);
	meld(!s.meters().landvast_vast[0] && s.meters().landvast_vast[3], "koplijn los met de toets", 0.0, 0.0);
	tik(vast);
	meld(s.meters().landvasten.empty() && !s.meters().motor_vast, "alles los", 0.0, 0.0);
	Invoer achteruit;
	achteruit.gas = -1.0;
	double klap = 0.0, snel = 0.0;
	for (int i = 0; i < 60 * 30; i++) {      // de kop ligt naar de wal
		tik(achteruit);
		klap = std::fmax(klap, s.meters().klap_ms);
		snel = std::fmax(snel, s.meters().vaart_ms);
	}
	p = schip().boot.plek;
	const double weg = std::hypot(p.x - box.x, p.z - box.z);
	meld(weg > 12.0 && schip().touwen.size() < 100 && !deel("plank").zichtbaar && !deel("kussens").zichtbaar, "achteruit van de steiger (m, m per s)", weg, snel);      // Ole heeft een tros in zijn handen
	meld(s.meters().toeren > 1200.0 && deel("naald_olie").zichtbaar, "de motor draait (toeren, klap)", s.meters().toeren, klap);
	const double dak = deel("dak").plek.x;
	tik(hut);
	tik(niets, 60 * 9);
	meld(s.meters().stuurhut_laag && deel("dak").plek.x - dak > 2.2 && deel("dak").plek.y < 2.5 && !deel("zijwand_bb").zichtbaar && !deel("bovendeur_sb_glas").zichtbaar && deel("deur_sb").zichtbaar, "stuurhut omlaag (m dat het dak naar voren schuift, hoogte)", deel("dak").plek.x - dak, deel("dak").plek.y);
	meld(deel("mast").y.x < -0.9 && !deel("want").zichtbaar, "en de mast ligt ook plat (naar achteren)", deel("mast").y.x, 0.0);
	tik(hut);
	tik(niets, 60 * 9);
	meld(deel("mast").y.x > -0.1 && deel("want").zichtbaar, "stuurhut omhoog: de mast staat weer", deel("mast").y.x, 0.0);
	tik(hut);
	tik(niets, 60 * 9);
	tik(terug);
	tik(niets, 30);
	p = schip().boot.plek;
	meld(std::hypot(p.x - box.x, p.z - box.z) < 0.1 && s.meters().motor_vast && schip().touwen.size() == touw, "opnieuw: terug op zijn plek (m, stukjes touw)", std::hypot(p.x - box.x, p.z - box.z), static_cast<double>(schip().touwen.size()));
	// naar een lage brug over het Schiekanaal: ver ervoor staat de mast, dichtbij ligt hij plat, en de stuurhut moet omlaag
	const auto bij_brug = [&](double m) {      // m tot het midden van de brug, in de vaarrichting
		s.leg_motorboot(static_cast<int>(NR), -4306.0 + 0.862 * m, 112.0 - 0.507 * m, 239.5);
		tik(niets, 5);
	};
	const auto top = [&] { const Houding& h = deel("mast"); return h.plek.y - h.x.y * 0.59 + h.y.y * 5.64; };      // hij helt zelf al 6 graden naar achteren
	tik(hut);      // weer omhoog
	tik(niets, 60 * 9);
	bij_brug(75.0);
	meld(top() > 7.5 && deel("want").zichtbaar && s.meters().brug.empty(), "ver van de brug staat de mast (m hoog)", top(), 0.0);
	bij_brug(20.0);
	meld(top() < 2.8 && deel("mast").y.x < -0.9 && !deel("want").zichtbaar, "voor de brug ligt de mast plat naar achteren (m hoog)", top(), 0.0);
	meld(s.meters().brug.ends_with("Stuurhut omlaag"), ("melding: " + s.meters().brug).c_str(), 0.0, 0.0);
	tik(hut);
	tik(niets, 60 * 9);
	meld(s.meters().stuurhut_laag && s.meters().brug.empty(), "met de stuurhut omlaag zegt het spel niets meer", 0.0, 0.0);
	tik(hut);
	tik(terug);
	tik(niets, 60 * 9);
	return mis;
}
