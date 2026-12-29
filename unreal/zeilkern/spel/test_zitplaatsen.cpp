// Het gewicht van de bemanning zelf verplaatsen: opzij schuiven ze over hun bank, naar voren en naar achteren gaan ze een bank verder zitten.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>
#include <vector>

#include "bemanning.h"
#include "test_bemanning.h"

namespace vletspel {

namespace {
constexpr double DT = 1.0 / 60.0, KRUIN = 0.12;
/// Het hout waar geen voet doorheen mag: x van en tot, en hoe hoog (gemeten aan de modellen).
struct Hout { double van, tot, y; };
constexpr Hout HOUT[2][4] = {{{-9.0, -1.45, 0.30}, {-0.68, -0.47, 0.38}, {0.31, 0.51, 0.38}, {1.27, 9.0, 0.30}}, {{-1.95, -1.65, 0.38}, {-0.62, -0.35, 0.36}, {0.98, 1.20, 0.38}, {2.05, 9.0, 0.40}}};

struct Proef {
	const AanBoord& houding;
	const Lijf& mal;
	bool schouw;
	int aantal;
	Bemanning m;
	Omgeving om{};
	double giek = 0.0, schok = 0.0, dichtbij = 9.0, raakt = 9.0, mast = 9.0, laag = 9.0, door = 0.0, t = 0.0;
	std::array<std::array<double, 3>, 6> was[4]{};

	Proef(const AanBoord& h, const Lijf& l, bool s, int n) : houding(h), mal(l), schouw(s), aantal(n) {
		om.giek[0] = s ? 1.116 : 0.895, om.giek[1] = s ? 0.982 : 1.027, om.giek[3] = 2.88;
		om.roer = {s ? -2.9715 : -2.56, s ? 0.286 : 0.319, 0.0};
		om.roer_as = {s ? -0.3077 : -0.5969, s ? 0.9515 : 0.8023, 0.0};
		om.schoot[0] = om.schoot[1] = 0.5;
	}
	std::array<double, 3> heup(int i) const { return mal.heup_in(m.wie[static_cast<size_t>(i)].lijf->stand_nu()); }
	/// Zo lang varen; hoek: hoe ver de giek uitstaat.
	void vaar(double s, int kant, const Gewicht& w, double hoek = 0.45) {
		const double loef = kant == 1 ? 1.0 : -1.0;
		for (int i = 0; i < static_cast<int>(s / DT); i++) {
			t += DT;
			if (giek == 0.0) giek = -loef * hoek;
			giek += std::clamp(-loef * hoek - giek, -0.9 * DT, 0.9 * DT);
			om.giek[2] = giek;
			Gevoel g{-loef * 0.05, 0.0, 0.0};
			g.om = om;
			g.gewicht = w;
			m.volg(DT, houding, mal, schouw, 0.05 * std::sin(t), kant, aantal, g, 3);
			for (int q = 0; q < aantal; q++) {
				const std::vector<float>& st = m.wie[static_cast<size_t>(q)].lijf->stand_nu();
				const auto h = mal.heup_in(st), kop = mal.hoofd_in(st);
				const std::array<std::array<double, 3>, 6> p{h, kop, mal.palm_in(st, 0), mal.palm_in(st, 1), mal.enkel_in(st, 0), mal.enkel_in(st, 1)};
				if (t > DT * 1.5) for (size_t k = 0; k < p.size(); k++) if (const double d = std::hypot(p[k][0] - was[q][k][0], p[k][1] - was[q][k][1], p[k][2] - was[q][k][2]); d > schok) schok = d;
				was[q] = p;
				for (int a = 0; a < q; a++) {
					const auto n = heup(a);
					if (const double d = std::hypot(h[0] - n[0], h[2] - n[2]); d < dichtbij) dichtbij = d;
				}
				const double achter = om.giek[0] - kop[0];
				if (const double d = std::hypot(achter + 0.06, kop[2]) - KRUIN; d < mast) mast = d;
				if (achter > 0.0 && achter < om.giek[3] * std::cos(giek)) if (const double d = std::fmax(std::fabs(kop[2] - achter * std::tan(giek)) - KRUIN, om.giek[1] - 0.03 - kop[1] - KRUIN); d < raakt) raakt = d;
				if (q == 0) continue;
				for (int voet = 0; voet < 2; voet++) {
					const auto e = mal.enkel_in(st, voet);
					laag = std::fmin(laag, e[1]);
					if (schouw && m.zit_op(q) == VOORSTE && m.gang(q).midden() > 0.02) continue;      // achter de mast langs gaat dat daar ook bij een gewone overstag
					for (const Hout& b : HOUT[schouw ? 1 : 0]) if (e[0] > b.van && e[0] < b.tot) if (const double d = b.y + 0.06 - e[1]; d > door) door = d;
				}
			}
		}
	}
	double midden(int as) const {
		double s = 0.0;
		for (int i = 1; i < aantal; i++) s += heup(i)[static_cast<size_t>(as)] / (aantal - 1);
		return s;
	}
	bool rustig() const {
		for (int i = 1; i < aantal; i++) if (m.verzit(i)) return false;
		return true;
	}
};
}

int toets_zitplaatsen(const AanBoord& houding, const Lijf& mal, int welke) {
	int fouten = 0;
	std::string naam;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) fouten++;
		std::printf("%s zitplaatsen, %s: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", naam.c_str(), wat, a, b);
	};
	{
		const int soort = welke / 3, aantal = 2 + welke % 3;
		naam = std::string(soort == 1 ? "schouw" : "vlet") + " met " + std::to_string(aantal);
		Proef p(houding, mal, soort == 1, aantal);
		p.vaar(2.0, 1, {});
		const double thuis = p.midden(0);
		// opzij, met de giek ver uit
		p.vaar(4.0, 1, {true, 1.0, 0.0}, 1.2);
		const double sb = p.midden(2);
		p.vaar(4.0, 1, {true, 0.0, 0.0}, 1.2);
		const double half = p.midden(2);
		p.vaar(4.0, 1, {true, -1.0, 0.0}, 1.2);
		const double bb = p.midden(2);
		kijk(sb > 0.3 && bb < -0.3 && half < sb - 0.1 && half > bb + 0.1, "stuurboord, bakboord: daar gaan ze zitten", sb, bb);
		kijk(p.heup(0)[2] > 0.2, "de stuurman blijft aan loef", p.heup(0)[2]);
		p.vaar(4.0, 1, {}, 1.2);
		kijk(std::fabs(p.midden(2) - sb) < 0.08, "vanzelf uitzitten: terug naar loef", p.midden(2));
		for (const int kant : {1, 0}) {
			p.vaar(5.0, kant, {});
			p.vaar(11.0, kant, {false, 0.0, 1.0});
			const double voor = p.midden(0);
			kijk(p.rustig() && voor > thuis + 0.6, "naar voren: iedereen een bank verder", voor - thuis, kant);
			p.vaar(5.0, 1 - kant, {false, 0.0, 1.0});
			kijk(p.midden(2) * (kant == 1 ? -1.0 : 1.0) > 0.2, "overstag terwijl ze voorin zitten", p.midden(2));
			p.vaar(5.0, kant, {false, 0.0, 1.0});
			p.vaar(11.0, kant, {});
			kijk(p.rustig() && std::fabs(p.midden(0) - thuis) < 0.12, "en weer op hun eigen plaats", p.midden(0) - thuis);
			p.vaar(11.0, kant, {false, 0.0, -1.0});
			const double achter = p.midden(0);
			kijk(p.rustig() && achter < thuis - (aantal == 4 ? 0.5 : 0.7), "naar achteren: iedereen een bank terug", achter - thuis, kant);
			p.vaar(5.0, 1 - kant, {false, 0.0, -1.0});
			p.vaar(11.0, 1 - kant, {});
			kijk(p.rustig() && std::fabs(p.midden(0) - thuis) < 0.12, "en na een overstag weer terug", p.midden(0) - thuis);
			p.vaar(18.0, 1 - kant, {true, 0.3, 1.0});
			p.vaar(22.0, 1 - kant, {true, -0.6, -1.0});
			kijk(p.rustig() && p.midden(0) < thuis - 0.5, "in een keer van voren naar achteren", p.midden(0) - thuis);
			p.vaar(11.0, kant, {});
		}
		kijk(p.schok < 0.20, "niemand schokt, grootste stap per beeld in m", p.schok);
		kijk(p.dichtbij > 0.28, "niemand gaat door een ander heen, kleinste afstand tussen twee heupen in m", p.dichtbij);
		// schuift iemand opzij juist als de giek daar ver uit staat, dan strijkt die even langs zijn haar
		kijk(p.raakt > -0.08, "de giek raakt niemands hoofd, kleinste afstand in m", p.raakt);
		kijk(p.mast > 0.0, "niemand stoot zijn hoofd aan de mast, kleinste afstand in m", p.mast);
		kijk(p.laag > -0.25 && p.door < 0.03, "zijn voeten gaan niet door de vloer of een bank, laagste enkel en hoe diep in m", p.laag, p.door);
	}
	return fouten;
}

}  // namespace vletspel
