// De twee sluiswachters: waar ze staan, wanneer ze naar de deuren lopen en wat ze zeggen.
#include "sluiswacht.h"
#include "../eigen/zeiler.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double ZICHT = 90.0, ZWAAI = 30.0, ROEP = 14.0;  // m tot de sluis waarop je hem ziet, en tot hemzelf waarop hij zwaait en iets zegt
constexpr double LOOP = 1.5, DRAF = 3.0, DRAAI = 5.0;     // m/s, rad/s
constexpr double NAAST = 0.45, BIJ_DEUR = 1.6;            // m van de rand van de kade, en van de deur
constexpr double OPZIJ = 3.6;                             // m van de deur als hij klaar is: dichterbij hangt wat hij zegt voor het sein
constexpr double NABLIJF = 12.0;                          // s dat hij nog bij de open deuren blijft staan
constexpr double POST[2] = {11.0, 40.0};                  // m van deur a: hier staat hij als er niets te doen is
constexpr int HUID[2] = {1, 2}, HAAR[2] = {3, 0}, JAS[2] = {6, 6};
}

void SluisWacht::stap(double dt, const route::Sluizen& s, const Vector2& ik, double t, const Lijf& model, int vloot, std::vector<AndereLoper>& uit) {
	for (int nr = 0; nr < 2 && nr < static_cast<int>(s.lijst.size()); nr++) {
		const route::Sluis& sl = s.lijst[static_cast<size_t>(nr)];
		Wachter& w = wie[nr];
		const double mijn = (ik - sl.a).dot(sl.r), opzij = (ik - sl.a).dot(sl.q);
		if (std::hypot(mijn - clampf(mijn, 0.0, sl.lang), opzij) > ZICHT) {
			w.langs = -1.0;
			continue;
		}
		const double bezig = s.bezig(nr, t);
		const bool werk = s.bezig(nr, t - NABLIJF) > 0.0;
		const double af_deur = bezig > 0.0 ? BIJ_DEUR : OPZIJ, doel = !werk ? POST[nr] : s.stand[nr].kant == 0 ? af_deur : sl.lang - af_deur;
		if (w.langs < 0.0) w.langs = doel;
		if (!w.lijf) w.lijf = std::make_unique<Lijf>(model);
		w.lijf->word(400u + static_cast<uint32_t>(nr));
		const double nog = doel - w.langs, hard = werk && absf(nog) > 20.0 ? DRAF : LOOP;
		const double wil = absf(nog) < 0.05 ? 0.0 : clampf(nog * 1.5, -hard, hard);
		w.vaart = move_toward(w.vaart, wil, dt * 3.0);
		w.langs += w.vaart * dt;
		// lopend kijkt hij vooruit, bij de deur naar het windwerk en anders over de kolk
		const Vector2 kijk = absf(w.vaart) > 0.15 ? sl.r * (w.vaart > 0.0 ? 1.0 : -1.0) : werk ? sl.r * (s.stand[nr].kant == 0 ? -1.0 : 1.0) - sl.q : sl.q * -1.0;
		const double af = std::remainder(std::atan2(kijk.x, -getal(kijk.y)) - w.koers, GD_TAU);
		w.koers += clampf(af, -DRAAI * dt, DRAAI * dt);
		const Vector2 p = sl.a + sl.r * w.langs + sl.q * (sl.half + NAAST), naar = ik - p;
		w.lijf->volg(dt, {LijfStand::GANG, absf(w.vaart), 0.0, naar.length() < ROEP && absf(w.vaart) < 0.15});
		// hij zwaait een keer als je dichterbij komt en een keer als de deuren open zijn; moet hij lopen, dan laat hij zijn arm zakken
		const bool staat = absf(w.vaart) < 0.15, dichtbij = naar.length() < ZWAAI;
		const int zegt = !dichtbij ? 0 : bezig > 0.0 ? 2 : werk ? 3 : 1;
		if (staat || zegt == 0) {
			if (zegt != w.zei && (zegt == 1 || zegt == 3) && w.zwaait < 0.0) {
				w.zwaait = 0.0;
				w.zwaai_f = 1.0;
			}
			w.zei = zegt;
		}
		if (w.zwaait >= 0.0) {
			w.zwaait += dt;
			if (!staat || zegt == 2) w.zwaai_f = maxf(0.0, w.zwaai_f - dt * 3.0);
			if (w.zwaai_f <= 0.0 || w.zwaait >= w.lijf->groet(1, w.zwaait, static_cast<uint32_t>(nr), smoothstep(0.0, 1.0, w.zwaai_f))) w.zwaait = -1.0;
		}
		w.let_t -= dt;
		if (w.let_t <= 0.0) {      // hij houdt jou in de gaten, en soms de deuren of het water
			w.let_op = !w.let_op;
			w.let_t = w.let_op ? 4.0 + std::fmod(t * 7.3, 5.0) : 1.0 + std::fmod(t * 5.1, 2.0);
		}
		const double opzij_kop = std::remainder(w.koers - std::atan2(naar.x, -getal(naar.y)), GD_TAU);
		const bool ziet = w.let_op && absf(opzij_kop) < 1.9;
		const auto veer = [&](double& x, double& v, double wil_x) {
			v += (16.0 * (wil_x - x) - 8.0 * v) * minf(dt, 0.05);
			x += v * minf(dt, 0.05);
		};
		veer(w.kop, w.kop_v, ziet ? clampf(opzij_kop, -1.15, 1.15) : 0.0);
		veer(w.op, w.op_v, ziet ? clampf(-1.6 / maxf(2.0, naar.length()), -0.45, 0.0) : 0.0);
		w.lijf->kijk(w.kop, w.op);
		AndereLoper l;
		l.plek = {p.x, route::Sluizen::KADE[nr], p.y};
		l.koers = w.koers;
		l.lijf = w.lijf.get();
		if (naar.length() < ROEP) l.naam = zegt == 2 ? "Hou je lijnen in de gaten" : zegt == 3 ? "Goede vaart!" : "Hoi! Wil je schutten?";
		l.vloot = vloot;
		l.zegt = true;
		l.kleren.huid = HUID[nr];
		l.kleren.haar = HAAR[nr];
		l.kleren.jas = l.kleren.broek = JAS[nr];
		l.kleren.gekozen = true;
		uit.push_back(l);
	}
}

}  // namespace vletspel
