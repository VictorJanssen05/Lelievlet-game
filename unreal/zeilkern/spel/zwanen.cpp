// Wat de zwanen doen: waar ze beginnen, wat ze kiezen en hoe ze zwemmen.
#include "zwanen.h"

#include <algorithm>
#include <cmath>

#include "zwaan_botten.h"

namespace vletspel {

using namespace zeil;

static constexpr double RUSTIG = 0.42, HAAST = 1.5, VLUCHT = 2.4;      // m/s; een zwaan haalt ongeveer 2,5 m/s zonder te vliegen
static constexpr double SAMEN = 1.7;                                   // m tussen twee die bij elkaar horen
static constexpr double GEBIED = 45.0;                                 // m, zo ver gaan ze van hun plek
static constexpr double TE_ZIEN = 500.0;                               // m, verder weg is hun hals niet te zien
static constexpr double RUIMTE = 0.9;                                  // m tussen het midden van een zwaan en een boord

static Vector2 richting(double k) { return Vector2(std::cos(k), std::sin(k)); }

/// Zoekt een plek voor een stel: water langs een oever, met open water ernaast en zonder steigers.
bool Zwanen::zet(const Water& water, const Vector2& bij, double van, double tot) {
	for (int k = 0; k < 400; k++) {
		const double hoek = tussen(0.0, GD_TAU), ver = std::sqrt(tussen(van * van, tot * tot));
		const Vector2 p = bij + richting(hoek) * ver;
		const double d = water.oever(p.x, p.y);
		if (d > -8.0 || d < -30.0) continue;
		// de oever wijkt: volg het water tot het echt open is, dan is het geen sloot
		Vector2 q = p;
		for (int s = 0; s < 12 && water.oever(q.x, q.y) > -45.0; s++) {
			const Vector2 af(water.oever(q.x + 3.0, q.y) - water.oever(q.x - 3.0, q.y), water.oever(q.x, q.y + 3.0) - water.oever(q.x, q.y - 3.0));
			if (af.length() < 1e-6) break;
			q = q - af.normalized() * 6.0;
		}
		if (water.oever(q.x, q.y) > -45.0) continue;
		std::vector<Vector2> palen;
		water.palen(p, 25.0, palen);
		if (!palen.empty()) continue;
		bool alleen = true;
		for (const Zwaan& z : zwanen) alleen = alleen && z.thuis.distance_to(p) > 70.0;
		if (!alleen) continue;
		const int eerste = static_cast<int>(zwanen.size());
		for (int i = 0; i < 2; i++) {
			Zwaan z;
			z.plek = p + richting(hoek) * (SAMEN * i);
			z.thuis = p;
			z.partner = i == 0 ? -1 : eerste;
			z.koers = z.wil_koers = hoek + 1.0;
			z.slag = tussen(0.0, GD_TAU);
			z.kant = kans() < 0.5 ? -1 : 1;
			kies(z);
			z.houding = z.onderweg = Zwaan::stand(z.doet, 0.0);
			zwanen.push_back(z);
		}
		return true;
	}
	return false;
}

void Zwanen::begin(const Water& water, const Vector2& start, double half, uint32_t zaad) {
	leeg();
	dobbel = zaad;
	tijd = 1e-6;
	zet(water, start, 40.0, 130.0);
	for (int i = 0; i < 5; i++) zet(water, Vector2(), 0.0, half);
	uit.resize(zwanen.size());
}

void Zwanen::kies(Zwaan& z) {
	const double k = kans();
	z.doet = k < 0.45 ? Zwaan::ZWEMT : k < 0.70 ? Zwaan::EET : k < 0.85 ? Zwaan::RUST : k < 0.95 ? Zwaan::POETST : Zwaan::KIJKT_OP;
	z.nog = z.doet == Zwaan::RUST ? tussen(40.0, 100.0) : z.doet == Zwaan::KIJKT_OP ? tussen(3.0, 8.0) : tussen(15.0, 45.0);
	z.wil_vaart = z.doet == Zwaan::ZWEMT ? RUSTIG * tussen(0.7, 1.35) : z.doet == Zwaan::EET ? 0.07 : 0.0;
	z.duik = 0.0;
	if (z.doet == Zwaan::ZWEMT) z.wil_koers = z.koers + tussen(-1.6, 1.6);
	if (z.doet == Zwaan::POETST) z.kant = kans() < 0.5 ? -1 : 1;
}

bool Zwanen::wijk(Zwaan& z, const std::vector<Boot>& boten) {
	for (const Boot& b : boten) {
		const Vector2 heen = z.plek - b.plek;
		if (heen.length() > 45.0) continue;
		const double snel = b.gang.length();
		if (snel < 0.3 || heen.length() > b.half + 5.0 + snel * 9.0) continue;      // een boot die bijna stil ligt, mag dichtbij komen
		// waar is de boot het dichtst bij, de komende 9 s?
		const double t = clampf(heen.dot(b.gang) / (snel * snel), 0.0, 9.0);
		const Vector2 mis = heen - b.gang * t;
		const double ruim = b.breed + 4.0;
		if (t <= 0.0 && heen.length() > b.half + 4.0) continue;      // hij is al voorbij
		if (mis.length() > ruim + b.half * 0.5) continue;
		const Vector2 r = b.gang * (1.0 / snel), dwars(-r.y, r.x);
		const double kant = heen.dot(dwars) >= 0.0 ? 1.0 : -1.0;
		const Vector2 weg = (dwars * kant + r * 0.35).normalized();
		z.wil_koers = std::atan2(weg.y, weg.x);
		z.wil_vaart = t < 4.0 ? VLUCHT : HAAST;
		z.schrik = 5.0;
		return true;
	}
	return false;
}

/// Bij de kant, een paal of te ver van huis draait hij bij; anders houdt hij zijn eigen koers.
void Zwanen::stuur(Zwaan& z, const Water& water) {
	Vector2 duw;
	const double d = -water.oever(z.plek.x, z.plek.y);
	if (d < DIEP_GENOEG + 5.0) {
		const Vector2 af(water.oever(z.plek.x + 2.0, z.plek.y) - water.oever(z.plek.x - 2.0, z.plek.y), water.oever(z.plek.x, z.plek.y + 2.0) - water.oever(z.plek.x, z.plek.y - 2.0));
		if (af.length() > 1e-6) duw = duw - af.normalized() * ((DIEP_GENOEG + 5.0 - d) * 0.35);
	}
	for (const Vector2& p : z.palen) {
		const Vector2 weg = z.plek - p;
		const double l = weg.length();
		if (l < 5.0 && l > 1e-6) duw += weg * ((5.0 - l) / l * 0.5);
	}
	if (z.plek.distance_to(z.thuis) > GEBIED * (z.schrik > 0.0 ? 1.4 : 1.0)) duw += (z.thuis - z.plek).normalized() * 0.8;
	if (duw.length() < 0.05) return;
	const Vector2 naar = richting(z.wil_koers) + duw;
	z.wil_koers = std::atan2(naar.y, naar.x);
	if (z.schrik <= 0.0) z.wil_vaart = maxf(z.wil_vaart, 0.2);
}

void Zwanen::zwem(Zwaan& z, const std::vector<Boot>& boten, double dt) {
	const double haast = z.schrik > 0.0 ? 1.0 : 0.0;
	z.vaart += clampf(z.wil_vaart - z.vaart, -0.35 * dt, (0.3 + 1.2 * haast) * dt);
	// stilliggend draait hij ook, maar langzaam
	const double draai = (0.25 + 0.5 * minf(z.vaart, 1.0) + 0.9 * haast) * dt;
	z.koers = wrapf(z.koers + clampf(wrapf(z.wil_koers - z.koers, -GD_PI, GD_PI) * 1.2 * dt, -draai, draai), -GD_PI, GD_PI);
	z.slag = fmod(z.slag + GD_TAU * (0.5 + 0.9 * minf(z.vaart, 1.6)) * dt, GD_TAU);
	z.plek += richting(z.koers) * (z.vaart * (1.0 + 0.10 * std::sin(z.slag)) * dt);
	for (const Boot& b : boten) {      // nooit door een romp heen: de boeggolf duwt hem opzij
		const Vector2 heen = z.plek - b.plek, dwars(-b.voor.y, b.voor.x);
		const double langs = heen.dot(b.voor), naast = heen.dot(dwars), over = b.breed + RUIMTE - absf(naast);
		if (absf(langs) > b.half + RUIMTE || over <= 0.0) continue;
		z.plek += dwars * ((naast >= 0.0 ? 1.0 : -1.0) * minf(over, (b.gang.length() + 2.5) * dt));
	}
}

/// Zijn hals en waar hij heen kijkt.
void Zwanen::beweeg(Zwaan& z, double dt) {
	const Zwaan::Doet nu = z.schrik > 0.0 ? Zwaan::KIJKT_OP : z.doet;
	if (nu == Zwaan::EET) {      // een hap onder water, en dan even met de kop erboven
		z.duik -= dt;
		if (z.duik < -tussen(1.5, 5.0)) z.duik = tussen(4.0, 11.0);
	}
	ZwaanHouding wil = Zwaan::stand(nu, z.duik);
	if (nu == Zwaan::POETST) {
		const double wrijf = std::sin(tijd * 5.0 + z.slag);
		for (int i = 0; i < 7; i++) wil.opzij[i] *= z.kant;
		wil.omhoog[5] += 5.0 * wrijf;
		wil.omhoog[6] -= 7.0 * wrijf;
	}
	if (nu == Zwaan::ZWEMT) {      // zijn kop gaat een beetje mee met elke slag
		const double knik = 1.6 * std::sin(z.slag) * minf(z.vaart * 2.0, 1.0);
		wil.omhoog[2] += knik;
		wil.omhoog[6] -= knik;
	}
	const double tempo = nu == Zwaan::KIJKT_OP ? 3.2 : nu == Zwaan::EET ? 2.6 : nu == Zwaan::POETST ? 2.2 : 1.1;
	const double deel = 1.0 - std::exp(-tempo * 1.7 * dt);
	z.onderweg.naar(wil, deel);
	z.houding.naar(z.onderweg, deel);
	z.kijk_nog -= dt;
	if (z.kijk_nog <= 0.0) {
		z.kijk_nog = tussen(1.5, 7.0);
		const double hoe = nu == Zwaan::KIJKT_OP ? 65.0 : nu == Zwaan::ZWEMT ? 35.0 : nu == Zwaan::RUST ? 12.0 : 0.0;
		z.wil_kijk = kans() < 0.4 ? 0.0 : tussen(-hoe, hoe);
	}
	z.kijk += clampf((z.wil_kijk - z.kijk) * 5.0 * dt, -90.0 * dt, 90.0 * dt);
}

void Zwanen::teken(const Zwaan& z, const Water& water, ZwaanBeeld& b) const {
	const Vector2 v = richting(z.koers), s(-v.y, v.x);
	const double half = ZWAAN_LANG * 0.35, breed = ZWAAN_BREED * 0.35;
	const double voor = water.hoogte(z.plek.x + v.x * half, z.plek.y + v.y * half), achter = water.hoogte(z.plek.x - v.x * half, z.plek.y - v.y * half);
	const double rechts = water.hoogte(z.plek.x + s.x * breed, z.plek.y + s.y * breed), links = water.hoogte(z.plek.x - s.x * breed, z.plek.y - s.y * breed);
	const Vector3 op = Vector3(v.x * half * 2.0, (voor - achter) * 0.7, v.y * half * 2.0).normalized();
	const Vector3 zij = Vector3(s.x * breed * 2.0, (rechts - links) * 0.6, s.y * breed * 2.0).normalized();
	const Vector3 omhoog = zij.cross(op).normalized(), haaks = op.cross(omhoog);
	const auto punt = [](const Vector3& p) { return Punt{p.x, p.y, p.z}; };
	b.stand.x = punt(op);
	b.stand.y = punt(omhoog);
	b.stand.z = punt(haaks);
	b.stand.plek = {z.plek.x, (voor + achter + rechts + links) * 0.25 + 0.006 * std::sin(z.slag), z.plek.y};
	z.houding.botten(b.botten, z.kijk);
}

void Zwanen::verder(const Water& water, const std::vector<Boot>& nu, const Vector2& oog, double dt) {
	std::vector<Boot> boten = nu;
	for (size_t i = 0; i < boten.size(); i++) {      // hoe hard ze gaan; wie ergens anders is neergezet, telt niet
		if (vorig.size() != boten.size() || dt <= 0.0) continue;
		const Vector2 stap = (boten[i].plek - vorig[i].plek) * (1.0 / dt);
		boten[i].gang = stap.length() < 45.0 ? stap : Vector2();
	}
	vorig = nu;
	dt = minf(dt, 0.1);
	tijd += dt;
	for (size_t i = 0; i < zwanen.size(); i++) {
		Zwaan& z = zwanen[i];
		z.nog -= dt;
		z.zoek -= dt;
		if (z.zoek <= 0.0) {
			z.palen.clear();
			water.palen(z.plek, 12.0, z.palen);
			z.zoek = tussen(1.5, 2.5);
		}
		const bool schrok = z.schrik > 0.0;
		z.schrik = maxf(z.schrik - dt, 0.0);
		const Zwaan* p = z.partner >= 0 ? &zwanen[static_cast<size_t>(z.partner)] : nullptr;
		if (!wijk(z, boten)) {
			if (z.schrik > 0.0) z.wil_vaart = minf(z.wil_vaart, HAAST);
			else if (schrok || z.nog <= 0.0) kies(z);
			if (p && z.schrik <= 0.0) {      // schuin achter de ander aan, zonder hem te raken
				const Vector2 naar = p->plek + richting(p->koers + 2.6) * SAMEN - z.plek;
				const double ver = naar.length();
				if (ver > 1.2 && (p->vaart > 0.15 || ver > 4.0)) {
					z.wil_koers = std::atan2(naar.y, naar.x);
					z.wil_vaart = clampf(p->vaart + (ver - 1.2) * 0.25, 0.1, ver > 15.0 ? HAAST : 0.9);
					if (z.doet != Zwaan::ZWEMT) z.doet = Zwaan::ZWEMT, z.nog = tussen(8.0, 20.0);
				} else if (z.doet == Zwaan::ZWEMT) {
					z.wil_koers = p->koers;
					z.wil_vaart = p->vaart;
				}
			}
		}
		for (size_t j = 0; j < zwanen.size(); j++) {      // niet in elkaar
			const Vector2 weg = z.plek - zwanen[j].plek;
			const double l = weg.length();
			if (j != i && l < 1.2 && l > 1e-6) z.plek += weg * ((1.2 - l) / l * minf(1.0, dt));
		}
		stuur(z, water);
		zwem(z, boten, dt);
		beweeg(z, dt);
		uit[i].stand.zichtbaar = z.plek.distance_to(oog) < TE_ZIEN;
		uit[i].stand.plek = {z.plek.x, 0.0, z.plek.y};
		if (uit[i].stand.zichtbaar) teken(z, water, uit[i]);
	}
}

}  // namespace vletspel
