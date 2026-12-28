// Wat de vogels op het water doen: waar ze beginnen, wat ze kiezen en hoe ze zwemmen.
#include "zwanen.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

using namespace zeil;

static constexpr double GEBIED = 45.0;                                 // m, zo ver gaan ze van hun plek
static constexpr double RUIMTE = 0.9;                                  // m tussen het midden van een zwaan en een boord

static constexpr double POOTDIEP = 0.12;                               // m, zo diep staat een reiger in het water

static Vector2 richting(double k) { return Vector2(std::cos(k), std::sin(k)); }

/// Waar het land is, met stap m ernaast gemeten.
static Vector2 helling(const Zwanen::Water& water, const Vector2& p, double stap) {
	return Vector2(water.oever(p.x + stap, p.y) - water.oever(p.x - stap, p.y), water.oever(p.x, p.y + stap) - water.oever(p.x, p.y - stap));
}

/// Water langs een oever, met open water ernaast en zonder steigers. Een reiger staat vlak bij de kant.
bool Zwanen::plek_vrij(const Water& water, int soort, const Vector2& p) {
	const bool staat = soort == WaterVogel::REIGER;
	const double d = water.oever(p.x, p.y);
	if (staat ? d > -0.8 || d < -1.4 : d > -8.0 || d < -30.0) return false;
	// de oever wijkt: volg het water tot het echt open is, dan is het geen sloot
	Vector2 q = p;
	for (int s = 0; s < 16 && water.oever(q.x, q.y) > -45.0; s++) {
		const Vector2 af = helling(water, q, 3.0);
		if (af.length() < 1e-6) break;
		q = q - af.normalized() * 6.0;
	}
	if (water.oever(q.x, q.y) > -45.0) return false;
	std::vector<Vector2> palen;
	water.palen(p, staat ? 8.0 : 25.0, palen);
	if (!palen.empty()) return false;
	for (const Zwaan& z : zwanen) if (z.thuis.distance_to(p) < (z.soort == soort ? 70.0 : 25.0)) return false;
	return true;
}

/// Zoekt een plek voor een groep en zet hem neer.
bool Zwanen::zet(const Water& water, int soort, const Vector2& bij, double van, double tot) {
	const WaterVogel& s = WaterVogel::van(soort);
	const bool staat = soort == WaterVogel::REIGER;
	for (int k = 0; k < (staat ? 6000 : 400); k++) {      // zo'n smalle strook raak je niet vaak
		const double hoek = tussen(0.0, GD_TAU), ver = std::sqrt(tussen(van * van, tot * tot));
		const Vector2 p = bij + richting(hoek) * ver;
		if (!plek_vrij(water, soort, p)) continue;
		const int eerste = static_cast<int>(zwanen.size());
		for (int i = 0; i < s.groep; i++) {
			Zwaan z;
			z.soort = soort == WaterVogel::EEND && zwanen.size() % 2 == 1 ? static_cast<int>(WaterVogel::EEND_VROUW) : soort;      // mannetjes en vrouwtjes om en om
			z.plek = p + richting(hoek + (i % 2 == 0 ? 0.0 : 1.0)) * (s.samen * i * 0.8);
			z.thuis = p;
			z.partner = i == 0 ? -1 : i < 3 ? eerste : eerste + i - 2;      // in een V: om en om links en rechts
			z.achter = i % 2 == 1 ? 2.6 : -2.6;
			z.koers = z.wil_koers = hoek + 1.0;
			if (staat) {      // met zijn snavel naar het water
				const Vector2 af = helling(water, p, 2.0);
				z.koers = std::atan2(-af.y, -af.x) + tussen(-0.9, 0.9);
			}
			z.slag = tussen(0.0, GD_TAU);
			z.kant = kans() < 0.5 ? -1 : 1;
			kies(z);
			z.houding = z.onderweg = z.stand(z.doet);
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
	for (int soort = 0; soort < WaterVogel::SOORTEN; soort++) {
		if (WaterVogel::van(soort).groepen == 0) continue;
		zet(water, soort, start, 40.0, 130.0 + 25.0 * soort);
		for (int i = 1; i < WaterVogel::van(soort).groepen; i++) zet(water, soort, Vector2(), 0.0, half);
	}
	uit.resize(zwanen.size());
	for (size_t i = 0; i < uit.size(); i++) uit[i].soort = zwanen[i].soort;
}

void Zwanen::kies(Zwaan& z) {
	const double k = kans();
	const WaterVogel& s = WaterVogel::van(z.soort);
	if (z.soort == WaterVogel::REIGER) {      // die staat vooral te wachten tot er een vis langskomt
		z.doet = k < 0.35 ? Zwaan::ZWEMT : k < 0.65 ? Zwaan::RUST : k < 0.9 ? Zwaan::EET : k < 0.95 ? Zwaan::POETST : Zwaan::KIJKT_OP;
		z.nog = z.doet == Zwaan::KIJKT_OP ? tussen(5.0, 15.0) : tussen(25.0, 90.0);
		z.wil_vaart = 0.0;
		return;
	}
	z.doet = k < 0.45 ? Zwaan::ZWEMT : k < 0.70 ? Zwaan::EET : k < 0.85 ? Zwaan::RUST : k < 0.95 ? Zwaan::POETST : Zwaan::KIJKT_OP;
	z.nog = z.doet == Zwaan::RUST ? tussen(40.0, 100.0) : z.doet == Zwaan::KIJKT_OP ? tussen(3.0, 8.0) : tussen(15.0, 45.0);
	z.wil_vaart = z.doet == Zwaan::ZWEMT ? s.rustig * tussen(0.7, 1.35) : z.doet == Zwaan::EET ? 0.07 : 0.0;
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
		z.wil_vaart = t < 4.0 ? WaterVogel::van(z.soort).vlucht : WaterVogel::van(z.soort).haast;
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
		const Vector2 af = helling(water, z.plek, 2.0);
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
	const int kop = WaterVogel::van(z.soort).gewrichten - 1;
	const Zwaan::Doet nu = z.schrik > 0.0 ? Zwaan::KIJKT_OP : z.doet;
	if (nu == Zwaan::EET) {      // een hap onder water, en dan even met de kop erboven
		z.duik -= dt;
		if (z.duik < -tussen(1.5, 5.0)) z.duik = tussen(4.0, 11.0);
	}
	ZwaanHouding wil = z.stand(nu);
	if (nu == Zwaan::POETST) {
		const double wrijf = std::sin(tijd * 5.0 + z.slag);
		for (int i = 0; i < 7; i++) wil.opzij[i] *= z.kant;
		wil.omhoog[kop - 1] += 5.0 * wrijf;
		wil.omhoog[kop] -= 7.0 * wrijf;
	}
	if (nu == Zwaan::ZWEMT) {      // zijn kop gaat een beetje mee met elke slag
		const double knik = 1.6 * std::sin(z.slag) * minf(z.vaart * 2.0, 1.0);
		wil.omhoog[kop / 3] += knik;
		wil.omhoog[kop] -= knik;
	}
	const double tempo = nu == Zwaan::KIJKT_OP ? 3.2 : nu == Zwaan::EET ? 2.6 : nu == Zwaan::POETST ? 2.2 : 1.1;
	const double deel = 1.0 - std::exp(-tempo * 1.7 * dt);
	z.onderweg.naar(wil, deel);
	z.houding.naar(z.onderweg, deel);
	z.voorover += ((nu == Zwaan::EET && z.duik > 0.0 ? 1.0 : 0.0) - z.voorover) * (1.0 - std::exp(-2.0 * dt));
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
	const WaterVogel& soort = WaterVogel::van(z.soort);
	const auto punt = [](const Vector3& p) { return Punt{p.x, p.y, p.z}; };
	z.houding.botten(b.botten, z.kijk, soort);
	if (z.soort == WaterVogel::REIGER) {
		b.stand.x = {v.x, 0.0, v.y};
		b.stand.z = {s.x, 0.0, s.y};
		b.stand.plek = {z.plek.x, -POOTDIEP, z.plek.y};
		return;
	}
	const double half = soort.lang * 0.35, breed = soort.breed * 0.35;
	const double voor = water.hoogte(z.plek.x + v.x * half, z.plek.y + v.y * half), achter = water.hoogte(z.plek.x - v.x * half, z.plek.y - v.y * half);
	const double rechts = water.hoogte(z.plek.x + s.x * breed, z.plek.y + s.y * breed), links = water.hoogte(z.plek.x - s.x * breed, z.plek.y - s.y * breed);
	const Vector3 op = Vector3(v.x * half * 2.0, (voor - achter) * 0.7 - half * 2.0 * std::tan(deg_to_rad(soort.kantel * z.voorover)), v.y * half * 2.0).normalized();
	const Vector3 zij = Vector3(s.x * breed * 2.0, (rechts - links) * 0.6, s.y * breed * 2.0).normalized();
	const Vector3 omhoog = zij.cross(op).normalized(), haaks = op.cross(omhoog);
	b.stand.x = punt(op);
	b.stand.y = punt(omhoog);
	b.stand.z = punt(haaks);
	b.stand.plek = {z.plek.x, (voor + achter + rechts + links) * 0.25 + 0.006 * std::sin(z.slag), z.plek.y};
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
		const WaterVogel& soort = WaterVogel::van(z.soort);
		uit[i].stand.zichtbaar = z.plek.distance_to(oog) < soort.te_zien;
		z.nog -= dt;
		if (z.soort == WaterVogel::REIGER) {      // die blijft staan, en kijkt op als er een boot vlak langs komt
			z.schrik = maxf(z.schrik - dt, 0.0);
			for (const Boot& b : boten) if (b.gang.length() > 0.3 && z.plek.distance_to(b.plek) < 14.0) z.schrik = 4.0;
			if (z.nog <= 0.0) kies(z);
			beweeg(z, dt);
			uit[i].stand.plek = {z.plek.x, 0.0, z.plek.y};
			if (uit[i].stand.zichtbaar) teken(z, water, uit[i]);
			continue;
		}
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
			if (z.schrik > 0.0) z.wil_vaart = minf(z.wil_vaart, soort.haast);
			else if (schrok || z.nog <= 0.0) kies(z);
			if (p && z.schrik <= 0.0) {      // schuin achter de ander aan, zonder hem te raken
				const Vector2 naar = p->plek + richting(p->koers + z.achter) * soort.samen - z.plek;
				const double ver = naar.length();
				if (ver > 1.2 && (p->vaart > 0.15 || ver > 4.0)) {
					z.wil_koers = std::atan2(naar.y, naar.x);
					z.wil_vaart = clampf(p->vaart + (ver - 1.2) * 0.25, 0.1, ver > 15.0 ? soort.haast : 0.9);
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
			const double los = maxf(soort.los, WaterVogel::van(zwanen[j].soort).los);
			if (j != i && l < los && l > 1e-6) z.plek += weg * ((los - l) / l * minf(1.0, 2.5 * dt));
		}
		stuur(z, water);
		zwem(z, boten, dt);
		beweeg(z, dt);
		uit[i].stand.plek = {z.plek.x, 0.0, z.plek.y};
		if (uit[i].stand.zichtbaar) teken(z, water, uit[i]);
	}
}

}  // namespace vletspel
