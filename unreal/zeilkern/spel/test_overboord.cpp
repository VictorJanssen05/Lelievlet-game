// In- en uitstappen bij de vlet aan de steiger en bij elke open motorboot: niets schokt, zijn voeten gaan over het boord heen en hij komt op zijn plek.
#include <array>
#include <cmath>
#include <cstdio>

#include "bemanning.h"
#include "lees_los.h"
#include "stand3.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
struct Wie { Stand3 boot, plek; const Lijf* lijf = nullptr; };
/// Waar je nu bent; m: de motorboot, -1 je eigen boot.
Wie ik(const VletSpel& s, int m) {
	Wie w;
	w.boot = stand(m < 0 ? s.boot() : s.motorboten()[static_cast<size_t>(m)].boot);
	if (s.te_voet()) {
		w.plek = {draai_y(GD_PI * 0.5 - s.loper_koers()), vec(s.loper())};
		w.lijf = &s.lijf();
	} else if (m < 0) {
		w.plek = w.boot;
		w.lijf = s.opvarenden()[0].lijf.get();
	} else {
		const MotorBeeld& b = s.motorboten()[static_cast<size_t>(m)];
		for (const auto& d : b.delen) if (d.man) w.plek = w.boot * stand(d.stand);
		w.lijf = b.mensen->wie[0].lijf.get();
	}
	return w;
}
using Punten = std::array<Vector3, 5>;      // enkels, handen, hoofd, op de kaart
Punten punten(const Wie& w) {
	const std::vector<float>& h = w.lijf->stand_nu();
	const auto p = [&](const std::array<double, 3>& a) { return w.plek * Vector3(a[0], a[1], a[2]); };
	return {p(w.lijf->enkel_in(h, 0)), p(w.lijf->enkel_in(h, 1)), p(w.lijf->palm_in(h, 0)), p(w.lijf->palm_in(h, 1)), p(w.lijf->hoofd_in(h))};
}
}

int test_overboord(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s overboord: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	for (const int kaart : {0, 1}) {
		VletSpel s;
		const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, kaart);
		if (!fout.empty()) {
			meld(false, "bestand " + fout, 0.0, 0.0);
			return mis;
		}
		const auto tik = [&](const Invoer& in, int n = 1) { for (int i = 0; i < n; i++) s.verder(1.0 / 60.0, in); };
		for (int m = kaart == 0 ? -1 : 0; m < static_cast<int>(s.motorboten().size()); m++) {
			const std::string naam = m < 0 ? "vlet" : s.motorboten()[static_cast<size_t>(m)].naam, sleutel = m < 0 ? "" : s.motorboten()[static_cast<size_t>(m)].sleutel;
			if (m >= 0 && (sleutel == "thor" || sleutel == "avontuur" || !s.motorboten()[static_cast<size_t>(m)].zichtbaar)) continue;
			const double hoog = m < 0 ? 0.50 : sleutel == "rib" ? 0.24 : sleutel == "baldur" ? 0.40 : sleutel == "whaly" ? 0.44 : sleutel == "jeugd" ? 0.38 : sleutel == "aphrodite" ? 0.76 : 0.34, breed = m < 0 ? 0.80 : sleutel == "aphrodite" ? 1.40 : 0.70, spiegel = m < 0 ? -2.6 : sleutel == "aphrodite" ? -3.6 : sleutel == "baldur" ? -1.9 : -1.2;
			if (m < 0) {
				s.zet_start(-530.6, -61.6, 335.6);
				Invoer zeil;
				zeil.hijs_groot = zeil.hijs_fok = true;
				tik(zeil);
				tik({}, 60);
				for (int i = 0; i < 900 && s.meters().vast == 0; i++) {
					Invoer q;
					q.vastmaken = s.meters().kan_vast == 1;
					tik(q);
				}
			} else s.neem_motorboot(m);
			tik({}, 120);
			const auto in_boot = [&] {
				const Wie w = ik(s, m);
				Punten p = punten(w);
				for (Vector3& q : p) q = w.boot.basis.transposed() * (q - w.boot.plek);
				return p;
			};
			const Punten zat = in_boot();
			for (const bool uit : {true, false}) {
				Invoer wissel;
				wissel.in_uit = true;
				Punten was = punten(ik(s, m));
				double sprong = 0.0, laagst = 9.0;
				for (int i = 0; i < 300; i++) {
					tik(i == 0 ? wissel : Invoer{});
					const Wie w = ik(s, m);
					const Punten nu = punten(w);
					const Basis om = w.boot.basis.transposed();
					for (size_t k = 0; k < nu.size(); k++) {
						sprong = std::fmax(sprong, (nu[k] - was[k]).length());
						if (k >= 2) continue;
						const Vector3 a = om * (was[k] - w.boot.plek), b = om * (nu[k] - w.boot.plek);
						const auto binnen = [&](const Vector3& p) { return std::fabs(p.z) < breed && p.x > spiegel; };
						if (binnen(a) != binnen(b)) laagst = std::fmin(laagst, 0.5 * (a.y + b.y) - hoog);
					}
					was = nu;
				}
				meld(s.te_voet() == uit && sprong < 0.16, naam + (uit ? ", uitstappen" : ", instappen") + ": niets schiet weg, m per beeld", sprong, 0.0);
				meld(laagst > 0.05 && laagst < 9.0, naam + (uit ? ", uitstappen" : ", instappen") + ": zijn enkels gaan boven het boord langs (m erboven)", laagst, 0.0);
			}
			if (m < 0) {      // en nu vanuit het water: om de steiger heen naar de andere kant van de boot
				Invoer wissel;
				wissel.in_uit = true;
				tik(wissel);
				tik({}, 240);
				for (int i = 0; i < 60 * 40; i++) {
					const Vector3 b = vec(s.boot().plek) - stand(s.boot()).basis.kolom(2) * 2.6, l = vec(s.loper());
					const Vector3 doel = i < 60 * 12 ? Vector3(-526.0, 0.0, -62.0) : b;
					if (i > 60 * 12 && s.meters().zwemt && std::hypot(b.x - l.x, b.z - l.z) < 0.3) break;
					Invoer q;
					q.lopen.vooruit = 1.0;
					q.lopen.kijk = std::atan2(doel.z - l.z, l.x - doel.x);
					tik(q);
				}
				tik({}, 60);
				const bool zwom = s.meters().zwemt;
				Punten was = punten(ik(s, m));
				double sprong = 0.0;
				for (int i = 0; i < 400; i++) {
					tik(i == 0 ? wissel : Invoer{});
					const Punten nu = punten(ik(s, m));
					for (size_t k = 0; k < nu.size(); k++) sprong = std::fmax(sprong, (nu[k] - was[k]).length());
					was = nu;
				}
				meld(zwom && !s.te_voet() && sprong < 0.18, naam + ": vanuit het water hijst hij zich erin, m per beeld", sprong, 0.0);
			}
			const Punten zit = in_boot();
			double ernaast = 0.0;
			for (size_t k = 0; k < 2; k++) ernaast = std::fmax(ernaast, (zit[k] - zat[k]).length());
			meld(ernaast < 0.25, naam + ": hij zit weer op zijn plek (m)", ernaast, 0.0);
		}
	}
	return mis;
}
