// Overstag gaan en gijpen met vier mensen aan boord: iedereen komt aan de andere kant, bukt voor de giek, blijft van een ander af en houdt vast wat hij vast moet houden.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

#include "../wal/lijf_reken.h"
#include "bemanning.h"
#include "test_bemanning.h"

namespace vletspel {

int toets_overstap(const AanBoord& houding, const Lijf& mal) {
	int fouten = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) fouten++;
		std::printf("%s overstap: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	constexpr double SLAG = 10.0, DT = 1.0 / 60.0, KRUIN = 0.12;
	for (int soort = 0; soort < 2; soort++) {
		std::printf("  %s\n", soort == 0 ? "vlet" : "schouw");
		Bemanning m;
		Omgeving om;
		om.giek[0] = soort == 0 ? 0.895 : 1.116;
		om.giek[1] = soort == 0 ? 1.027 : 0.982;
		om.giek[3] = 2.88;
		om.roer = {soort == 0 ? -2.56 : -2.9715, soort == 0 ? 0.319 : 0.286, 0.0};
		om.roer_as = {soort == 0 ? -0.5969 : -0.3077, soort == 0 ? 0.8023 : 0.9515, 0.0};
		const Helmstok helm = soort == 0 ? Helmstok{} : Helmstok{0.50, 0.80, 0.420, 0.0};
		const double hout = soort == 0 ? 0.622 : 0.843;      // m voor de as: daar houdt hij op
		double giek = 0.22, roer = 0.0, schok = 0.0, los = 0.0, langst = 0.0, raakt = 9.0, mast = 9.0, dichtbij = 9.0, klaar = 0.0, gebukt = 0.0, laag = 9.0, uit_ = 9.0, schoot = 0.0;
		std::array<double, 3> eind{};
		std::vector<float> was[4];
		for (int i = 0; i < static_cast<int>(SLAG * 4.0 / DT); i++) {
			const double t = i * DT, x = std::fmod(t, SLAG);
			const int kant = static_cast<int>(t / SLAG) % 2;
			const double loef = kant == 1 ? 1.0 : -1.0;
			// het roer gaat om voor de boot door de wind is, en daarna weer recht; de vlaag komt later
			roer += std::clamp((x > SLAG - 1.5 ? -loef * 0.6 : x < 1.0 ? loef * 0.6 : 0.05) - roer, -1.6 * DT, 1.6 * DT);
			giek += std::clamp(-loef * 0.22 - giek, -0.9 * DT, 0.9 * DT);
			Gevoel g{x > 4.0 && x < 8.0 ? -loef * 0.30 : 0.0, 0.0, 0.0};
			om.giek[2] = giek;
			om.roer_hoek = roer * 1.4835;
			om.schoot[0] = x > 1.0 && x < 2.0 ? 0.4 + 0.3 * x : 0.7;
			g.om = om;
			m.volg(DT, houding, mal, soort == 1, roer, kant, 4, g, 3);
			double ver_uit = 0.0;
			for (size_t w = 0; w < 4; w++) {
				const std::vector<float>&p = m.wie[w].lijf->punten(), &s = m.wie[w].lijf->stand_nu();
				if (!was[w].empty()) for (size_t k = 0; k < p.size(); k++) schok = std::fmax(schok, std::fabs(p[k] - was[w][k]));
				was[w] = p;
				const auto h = mal.heup_in(s);
				for (size_t a = 0; a < w; a++) {
					const auto n = mal.heup_in(m.wie[a].lijf->stand_nu());
					dichtbij = std::fmin(dichtbij, std::hypot(h[0] - n[0], h[2] - n[2]));
				}
				if (x > 4.0) gebukt = std::fmax(gebukt, m.gang(static_cast<int>(w)).duikt());
				if (x > 3.4) klaar = std::fmax(klaar, std::fabs(m.gang(static_cast<int>(w)).waar() - kant));
				for (int voet = 0; voet < 2; voet++) laag = std::fmin(laag, mal.enkel_in(s, voet)[1]);
				ver_uit = std::fmax(w == 0 ? 0.0 : ver_uit, h[2] * loef);
				// zijn hoofd boven de giek uit en er vlak naast: dan raakt de giek hem
				const auto midden = mal.hoofd_in(s);
				const double achter = om.giek[0] - midden[0];
				mast = std::fmin(mast, std::hypot(achter + 0.06, midden[2]) - KRUIN);
				if (midden[1] + KRUIN > om.giek[1] - 0.03 && achter > 0.0 && achter < om.giek[3] * std::cos(giek)) raakt = std::fmin(raakt, std::fabs(midden[2] - achter * std::tan(giek)) - KRUIN);
			}
			if (x > 6.5 && x < 8.0) uit_ = std::fmin(uit_, ver_uit);
			// een van zijn handen is altijd aan de helmstok
			const std::vector<float>& s = m.wie[0].lijf->stand_nu();
			const lijf_reken::Draai terug(om.roer_as, -om.roer_hoek, om.roer);
			double ernaast = 9.0;
			for (int hand = 0; hand < 2; hand++) {
				const auto p = mal.palm_in(s, hand);
				float b[12] = {};
				for (size_t k = 0; k < 3; k++) b[9 + k] = static_cast<float>(p[k]);
				terug.zet(b);
				const double lang = b[9] - om.roer[0], op = std::clamp(lang, 0.2, hout);
				ernaast = std::fmin(ernaast, std::hypot(lang - op, b[10] - om.roer[1] - helm.punt(op)[1], b[11]));
			}
			los = ernaast > 0.18 ? los + DT : 0.0;      // onder de giek door kan hij er even niet bij
			langst = std::fmax(langst, los);
			const auto& e = m.gang(0).schoot();
			if (i > 0) schoot = std::fmax(schoot, std::hypot(e[0] - eind[0], e[1] - eind[1], e[2] - eind[2]));
			eind = e;
		}
		kijk(schok < 0.20, "niemand schokt, grootste stap per beeld in m", schok);
		kijk(klaar == 0.0, "binnen drie en een halve tel zit iedereen aan de andere kant", klaar);
		kijk(gebukt < 0.35, "daarna zit niemand meer gebukt", gebukt);
		kijk(raakt > 0.02, "de giek raakt niemands hoofd, kleinste afstand in m", raakt);
		kijk(mast > 0.04, "niemand stoot zijn hoofd aan de mast, kleinste afstand in m", mast);
		kijk(dichtbij > 0.33, "niemand gaat door een ander heen, kleinste afstand tussen twee heupen in m", dichtbij);
		kijk(langst < 1.0, "er is altijd een hand aan de helmstok; terwijl hij bukt hooguit zoveel tellen niet", langst);
		kijk(schoot < 0.12, "de grootschoot springt niet van de ene hand naar de andere, grootste stap in m", schoot);
		kijk(laag > -0.25, "niemand zakt door de vloer, laagste enkel in m", laag);
		kijk(uit_ > 0.78, "in een vlaag zit er iemand op het boord, zoveel m uit het midden", uit_);
	}
	return fouten;
}

}  // namespace vletspel
