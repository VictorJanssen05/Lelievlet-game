// Ankeren met de Avontuur: laten zakken aan het stuur, zwaaien op de wind, en vanaf het voordek weer ophalen. test_spel ... ankeren
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_ankeren(VletSpel& s) {
	constexpr int NR = 3;
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s ankeren, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	const auto schip = [&]() -> const MotorBeeld& { return s.motorboten()[NR]; };
	const auto deel = [&](const std::string& naam) -> const Houding& {
		for (const MotorBeeld::Deel& d : schip().delen) if (d.model == "avontuur_" + naam) return d.stand;
		meld(false, "geen deel " + naam);
		return schip().boot;
	};
	double uit = 0.0, op = 0.0, sprong = 0.0;
	int plons = 0;
	const auto tik = [&](const Invoer& in, int keer = 1) {
		for (int i = 0; i < keer; i++) {
			const double was = deel("anker").plek.y;
			s.verder(1.0 / 60.0, in);
			const Punt p = schip().boot.plek;
			const Klanken& k = s.klanken({p.x, p.y + 3.0, p.z}, 0);
			uit = std::fmax(uit, k.lus(L_ANKER_UIT).sterkte);
			op = std::fmax(op, k.lus(L_ANKER_OP).sterkte);
			for (const EenKlank& e : k.los()) plons += std::string(e.naam) == "plons" ? 1 : 0;
			if (deel("anker").zichtbaar) sprong = std::fmax(sprong, std::fabs(deel("anker").plek.y - was));
		}
	};
	const auto keten = [&](double& grootst) {      // hoeveel schakels buitenboord, en het grootste gat ertussen
		const std::vector<Houding>& k = schip().ketting;
		int n = 0;
		grootst = 0.0;
		for (size_t i = 1; i < k.size(); i++) {
			if (k[i].plek.y > 1.2) continue;
			n++;
			if (k[i - 1].plek.y < 1.2) grootst = std::fmax(grootst, std::hypot(k[i].plek.x - k[i - 1].plek.x, k[i].plek.y - k[i - 1].plek.y, k[i].plek.z - k[i - 1].plek.z));
		}
		return n;
	};
	const auto lok = [&] {
		const Houding& h = schip().boot;
		const Punt p = s.loper();
		const double x = p.x - h.plek.x, z = p.z - h.plek.z;
		return Punt{x * h.x.x + z * h.x.z, p.y - h.plek.y, x * h.z.x + z * h.z.z};
	};
	const auto loop = [&](double x, double z, double tijd) {
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			const Punt l = lok();
			if (std::hypot(x - l.x, z - l.z) < 0.12) return true;
			const Houding& h = schip().boot;
			Invoer in;
			in.lopen.vooruit = 0.6;
			in.lopen.kijk = std::atan2((x - l.x) * h.x.z + (z - l.z) * h.z.z, -((x - l.x) * h.x.x + (z - l.z) * h.z.x));
			s.verder(1.0 / 60.0, in);
		}
		return false;
	};
	Invoer niets, anker, ketting, los, gebruik;
	anker.anker = 1;
	ketting.anker = 2;
	los.in_uit = gebruik.gebruiken = true;
	s.zet_windkracht(5.0);
	s.neem_motorboot(NR);
	s.leg_motorboot(NR, 0.0, 0.0, 120.0);
	Invoer weg;
	weg.vastmaken = true;
	tik(niets, 5);
	if (s.meters().motor_vast) tik(weg);
	tik(niets, 60);
	const double lier = deel("lier_boven").x.x;
	double gat = 0.0;
	meld(s.aan_stuur() == NR && s.meters().anker == 0 && deel("anker").zichtbaar && deel("anker").plek.y == 0.0 && keten(gat) == 0 && schip().ketting.size() > 4, "het anker zit in de kluis (schakels aan dek)", static_cast<double>(schip().ketting.size()));
	tik(anker);
	meld(s.meters().bericht == "Anker zakt", "melding: " + s.meters().bericht);
	tik(niets, 50);
	meld(deel("anker").zichtbaar && deel("anker").plek.y < -0.8 && std::fabs(deel("lier_boven").x.x - lier) > 0.05, "het anker zakt en de lier draait (m)", deel("anker").plek.y, deel("lier_boven").x.x - lier);
	tik(niets, 60 * 5);
	meld(uit > 0.3 && plons == 1 && s.meters().anker == 1, "de ketting ratelt (sterkte), en een keer een plons", uit, plons);
	tik(niets, 60 * 30);
	const Punt daar = schip().boot.plek;
	uit = 0.0;
	tik(niets, 60 * 120);
	double hoek = 0.0;      // gemiddeld over twee minuten, want hij giert heen en weer
	for (int i = 0; i < 120; i++) {
		tik(niets, 60);
		const Houding& h = schip().boot;
		const double wind = s.meters().wind_uit * 3.14159265 / 180.0;
		hoek += std::acos(std::fmin(1.0, h.x.x * std::sin(wind) - h.x.z * std::cos(wind))) * 57.3 / 120.0;
	}
	const Punt p = schip().boot.plek;
	const int n = keten(gat);
	meld(s.meters().anker == 2 && s.meters().ketting >= 12.0 && !deel("anker").zichtbaar, "voor anker (m ketting)", s.meters().ketting);
	meld(n > 20 && gat < 0.045, "de ketting is een geheel (schakels buitenboord, grootste stap in m)", n, gat);
	meld(std::hypot(p.x - daar.x, p.z - daar.z) < 45.0 && hoek < 35.0, "hij blijft liggen met de neus in de wind (m, graden gemiddeld)", std::hypot(p.x - daar.x, p.z - daar.z), hoek);
	meld(uit < 0.35 && !s.meters().krabt, "en het is weer stil (sterkte)", uit);
	const double was = s.meters().ketting;
	tik(ketting);
	tik(niets, 60 * 10);
	meld(std::fabs(s.meters().ketting - was - 5.0) < 0.1, "vijf meter ketting erbij (m)", s.meters().ketting - was);
	tik(los);
	const bool voor = loop(-6.755, 0.7, 5.0) && loop(-6.755, 1.46, 5.0) && loop(9.0, 1.6, 40.0) && loop(9.0, 1.0, 5.0) && loop(9.9, 0.55, 8.0);
	tik(niets, 2);
	meld(voor && s.meters().lier == "Anker ophalen", "op het voordek bij de lier: " + s.meters().lier, lok().x, lok().z);
	op = sprong = 0.0;
	tik(gebruik);
	tik(niets, 60 * 5);
	meld(op > 0.3 && s.te_voet(), "de lier haalt op (sterkte)", op);
	tik(niets, 60 * 240);
	meld(s.meters().lier == "Anker laten zakken" && deel("anker").zichtbaar && std::fabs(deel("anker").plek.y) < 0.01 && keten(gat) == 0, "het anker zit weer in de kluis (m)", deel("anker").plek.y);
	meld(sprong < 0.05, "zonder sprong omhoog (m per beeld)", sprong);
	return mis;
}
