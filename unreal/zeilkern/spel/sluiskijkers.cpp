// De wandelaars bij de sluizen: waar ze staan, wanneer ze meelopen, en het kijken en zwaaien dat de sluiswachter ook doet.
#include "sluiskijkers.h"
#include "../eigen/zeiler.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double ZICHT = 90.0, ZWAAI = 24.0;              // m tot de sluis waarop je ze ziet, en tot henzelf waarop ze zwaaien
constexpr double LOOP = 1.3, DRAAI = 3.0;                 // m/s, rad/s
constexpr double BRUG_Y = 2.95, BRUG_L = 0.42;            // m: het dek van de Langepadbrug, en van het hart van de leuning tot hun voeten
constexpr double LEUNING = 2.8;                           // m voorbij deur b (l0 + 0,2 in gereedschap/sluis/brug.py)
constexpr double BRUG_D[2] = {-0.75, 0.15};               // m van het midden van de kolk
constexpr double PAD_D[2] = {-4.52, -4.44}, PAD[2] = {9.0, 80.0};      // m: op de kade van de Bergsluis achter de bolders langs, en van en tot waar
constexpr double MEE[2] = {-1.4, 0.5};                    // m: hoe ver voor of achter jou ze gaan staan
constexpr double PAS_OP = 5.0;                            // m die je weg bent voor ze een stukje meelopen
constexpr int HUID[2][2] = {{0, 3}, {2, 1}}, HAAR[2][2] = {{1, 4}, {0, 5}}, JAS[2][2] = {{2, 8}, {4, 1}}, BROEK[2][2] = {{6, 7}, {7, 6}};
}

void KijktMee::stap(double dt, double t, double koers, const Vector2& naar, Lijf& lijf, double hoger) {
	let_t -= dt;
	if (let_t <= 0.0) {
		let_op = !let_op;
		let_t = let_op ? 4.0 + std::fmod(t * 7.3, 5.0) : 1.0 + std::fmod(t * 5.1, 2.0);
	}
	const double opzij = std::remainder(koers - std::atan2(naar.x, -getal(naar.y)), GD_TAU);
	const bool ziet = let_op && absf(opzij) < 1.9;
	const auto veer = [&](double& x, double& v, double wil) {
		v += (16.0 * (wil - x) - 8.0 * v) * minf(dt, 0.05);
		x += v * minf(dt, 0.05);
	};
	veer(kop, kop_v, ziet ? clampf(opzij, -1.15, 1.15) : 0.0);
	veer(op, op_v, ziet ? clampf(hoger / maxf(2.0, naar.length()), -0.45, 0.45) : 0.0);
	lijf.kijk(kop, op);
}

void Zwaait::stap(double dt, bool kan, uint32_t wie, Lijf& lijf) {
	if (t < 0.0) return;
	t += dt;
	if (!kan) f = maxf(0.0, f - dt * 3.0);
	if (f <= 0.0 || t >= lijf.groet(1, t, wie, smoothstep(0.0, 1.0, f))) t = -1.0;
}

void SluisKijkers::stap(double dt, const route::Sluizen& s, const Vector2& ik, double t, const Lijf& model, std::vector<AndereLoper>& uit) {
	for (int nr = 0; nr < 2 && nr < static_cast<int>(s.lijst.size()); nr++) {
		const route::Sluis& sl = s.lijst[static_cast<size_t>(nr)];
		const double mijn = (ik - sl.a).dot(sl.r), opzij = (ik - sl.a).dot(sl.q);
		const bool ver = std::hypot(mijn - clampf(mijn, 0.0, sl.lang), opzij) > ZICHT;
		for (int i = 0; i < 2; i++) {
			Kijker& w = wie[nr][i];
			if (ver) {
				w.langs = -1.0;
				continue;
			}
			const double doel = nr == 0 ? sl.lang + LEUNING + BRUG_L : clampf(mijn, PAD[0] - MEE[0], PAD[1] - MEE[1]) + MEE[i];
			const double koers_kolk = nr == 0 ? std::atan2(-sl.r.x, getal(sl.r.y)) : std::atan2(sl.q.x, -getal(sl.q.y));
			if (w.langs < 0.0) {
				w.langs = doel;
				w.koers = koers_kolk;
			}
			if (!w.lijf) w.lijf = std::make_unique<Lijf>(model);
			w.lijf->word(420u + static_cast<uint32_t>(nr * 2 + i));
			const double nog = doel - w.langs;
			w.loopt = w.loopt ? absf(nog) > 0.1 : absf(nog) > PAS_OP + i * 0.5;
			w.vaart = move_toward(w.vaart, w.loopt ? clampf(nog * 1.2, -LOOP, LOOP) : 0.0, dt * 2.0);
			w.langs += w.vaart * dt;
			const Vector2 p = sl.a + sl.r * w.langs + sl.q * (nr == 0 ? BRUG_D[i] : PAD_D[i]), naar = ik - p;
			// lopend kijkt hij vooruit, staand naar de kolk en met zijn schouders half naar jou toe
			double wil = w.vaart > 0.15 ? std::atan2(sl.r.x, -getal(sl.r.y)) : w.vaart < -0.15 ? std::atan2(-sl.r.x, getal(sl.r.y)) : koers_kolk;
			if (absf(w.vaart) <= 0.15) wil += clampf(std::remainder(std::atan2(naar.x, -getal(naar.y)) - koers_kolk, GD_TAU) * 0.5, -0.6, 0.6);
			w.koers += clampf(std::remainder(wil - w.koers, GD_TAU), -DRAAI * dt, DRAAI * dt);
			w.lijf->volg(dt, {LijfStand::GANG, absf(w.vaart), 0.0, false});
			// de een zwaait als je eraan komt, de ander een tel later
			const bool dichtbij = naar.length() < ZWAAI, staat = absf(w.vaart) < 0.15;
			w.sinds = dichtbij ? w.sinds + dt : 0.0;
			if (!dichtbij) w.dichtbij = false;
			else if (!w.dichtbij && staat && w.sinds > 0.4 + 1.3 * i) {
				w.dichtbij = true;
				w.zwaait.begin();
			}
			w.zwaait.stap(dt, staat, static_cast<uint32_t>(i), *w.lijf);
			w.kijkt.stap(dt, t + 3.0 * i, w.koers, naar, *w.lijf);
			AndereLoper l;
			l.plek = {p.x, nr == 0 ? BRUG_Y : route::Sluizen::KADE[nr], p.y};
			l.koers = w.koers;
			l.lijf = w.lijf.get();
			l.kleren.huid = HUID[nr][i];
			l.kleren.haar = HAAR[nr][i];
			l.kleren.jas = JAS[nr][i];
			l.kleren.broek = BROEK[nr][i];
			l.kleren.gekozen = true;
			uit.push_back(l);
		}
	}
}

}  // namespace vletspel
