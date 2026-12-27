// Uitleg staat in film.h.
#include "film.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double KIJK = 234.0;                       // graden: links de skyline met de zon, rechts Maasgroep 18
constexpr double STIJGEN = 29.0;                     // s doet de drone over de klim
const Vector2 LAAG(13.0, 1.7), HOOG(72.0, 20.0);     // m achter de vlet en boven het water, aan het begin en aan het eind
constexpr double VLET_IN_BEELD = 8.7;                // graden onder het midden: net boven de balk van het laadscherm
constexpr double RUIMTE = 0.10;                      // de vlet vaart naar rechts, dus daar wat meer ruimte
constexpr double WIEL = 0.9;                         // per s: zo snel draait het stuurwiel van de Avontuur

struct Plaats { int vloot; double verder, rechts, koers; };
constexpr Plaats ZEILERS[] = {{5, 64.0, -54.0, 315.0}, {4, 28.0, 132.0, 135.0}, {0, 120.0, -8.0, 316.0}, {1, 34.0, -39.0, 315.0}, {2, 74.0, 62.0, 314.0},
	{6, 40.0, 30.0, 314.0}, {7, 68.0, -20.0, 316.0}, {8, 100.0, 8.0, 316.0}};
constexpr double THOR[] = {100.0, -84.0, 322.0}, AVONTUUR[] = {104.0, 120.0, 142.0};

Vector2 kompas(double graden) { return Vector2(std::sin(deg_to_rad(graden)), -std::cos(deg_to_rad(graden))); }
}

const Vector2 Film::HELD(-17.0, -200.0);

Vector2 Film::plek(double verder, double rechts) { return HELD + kompas(KIJK) * verder + kompas(KIJK + 90.0) * rechts; }

std::vector<Film::Begin> Film::motorboten() {
	return {{"thor", plek(THOR[0], THOR[1]), THOR[2]}, {"avontuur", plek(AVONTUUR[0], AVONTUUR[1]), AVONTUUR[2]}, {"rib", plek(14.0, -40.0), KIJK + 90.0}, {"baldur", plek(-10.0, -140.0), KIJK + 90.0}};
}

Film::Film(EnvState& env) : volg(HELD), vaart(kompas(HELD_KOERS) * 1.8) {
	for (const Plaats& p : ZEILERS) {
		zeilers.emplace_back();
		Zeiler& z = zeilers.back();
		z.vloot = p.vloot;
		const Vector2 van = plek(p.verder, p.rechts);
		z.schipper.boot.leg(van.x, van.y, deg_to_rad(p.koers));
		z.schipper.boot.u = 1.8;      // zonder vaart pakt het roer niet en schieten ze in de wind
		z.schipper.route({van + kompas(p.koers) * 400.0});
		z.vorig = z.nieuw = stand_van(z.schipper);
	}
	Motor thor, avontuur, rib, baldur;
	thor.sleutel = "thor";
	avontuur.sleutel = "avontuur";
	rib.sleutel = "rib";
	baldur.sleutel = "baldur";
	thor.koers = deg_to_rad(THOR[2]);
	thor.hendel = 0.6;
	avontuur.koers = deg_to_rad(AVONTUUR[2]);
	avontuur.hendel = 0.5;
	rib.boeien = {{14.0, -40.0}, {16.0, 22.0}, {36.0, 52.0}, {58.0, 14.0}, {44.0, -36.0}};      // hier scheurt hij langs, tussen de zeilboten door
	rib.rond = true;
	baldur.boeien = {{-10.0, 45.0}, {30.0, 110.0}, {120.0, 125.0}, {170.0, 60.0}, {170.0, -80.0}};      // komt van links voor de eerste vlet langs, en dan achter iedereen om
	baldur.hendel = 0.75;
	motoren = {thor, avontuur, rib, baldur};
}

void Film::stap(double dt, const Vector2& held, const Vector2& held_vaart, EnvState& env, const LakeData& plas) {
	t += dt;
	for (Zeiler& z : zeilers) {
		z.schipper.stap(env, &plas, {}, dt);
		z.vorig = z.nieuw;
		z.nieuw = stand_van(z.schipper);
	}
	// de drone volgt de gemiddelde koers en vaart, niet elke golf of windvlaag
	vaart = vaart + (held_vaart - vaart) * (dt / 5.0);
	volg = volg + vaart * dt + (held - volg) * (dt / 4.0);
}

const boten::MotorInvoer* Film::stuur(const std::string& sleutel, const boten::Motorboot& boot, double dt) {
	for (Motor& m : motoren) {
		if (m.sleutel != sleutel) continue;
		const Vector2 p(boot.plek().x, boot.plek().z);
		double doel = m.koers;
		if (!m.boeien.empty()) {      // de boeien schuiven mee met de eerste vlet, zodat hij in beeld blijft
			const auto boei = [&]() { return plek(m.boeien[m.nu].x, m.boeien[m.nu].y) + volg - HELD; };
			if (p.distance_to(boei()) < 17.0 && (m.rond || m.nu + 1 < m.boeien.size())) m.nu = (m.nu + 1) % m.boeien.size();
			const Vector2 weg = boei() - p;
			doel = std::atan2(weg.x, -weg.y);
		}
		const double bocht = wrapf(doel - boot.koers(), -GD_PI, GD_PI);
		if (sleutel == "rib") {
			m.in.stuur = clampf(1.1 * bocht, -0.7, 0.7);
			m.in.gas = 0.9 - 0.4 * absf(m.in.stuur);
			return &m.in;
		}
		m.in.gas = clampf((m.hendel - boot.gas()) * 8.0, -1.0, 1.0);
		m.in.stuur = clampf((m.boeien.empty() ? 1.5 : 1.2) * bocht, -0.6, 0.6);
		if (sleutel == "avontuur") {      // zijn stuurwiel blijft staan waar je het laat
			m.in.stuur = clampf((m.in.stuur - m.wiel) / (WIEL * dt), -1.0, 1.0);
			m.wiel += m.in.stuur * WIEL * dt;
		}
		return &m.in;
	}
	return nullptr;
}

Film::Oog Film::oog() const {
	double f = clampf((tijd() - 0.5) / STIJGEN, 0.0, 1.0);
	f = f * f * (3.0 - 2.0 * f);
	const Vector2 d = LAAG + (HOOG - LAAG) * f, p = volg - kompas(KIJK) * d.x + kompas(KIJK + 90.0) * (d.x * RUIMTE);
	return {Vector3(p.x, d.y, p.y), deg_to_rad(KIJK), deg_to_rad(VLET_IN_BEELD) - std::atan2(d.y - 0.3, getal(d.x))};
}

// ---------------------------------------------------------------- in het spel

/// Iedereen op zijn plek: jij vaart de eerste vlet, de Draak.
void VletSpel::begin_film() {
	zet_boot(boten::DRAAK);
	b->start["wind"] = 225.0;
	zet_start(Film::HELD.x, Film::HELD.y, Film::HELD_KOERS);
	b->meet_tuigen();      // ook van de schouw, waar je zelf niet in vaart
	b->film = std::make_unique<Film>(b->env);
	b->env.gust_enabled = false;
	zet_windkracht(4.0);
	for (const Film::Begin& w : Film::motorboten())
		for (Binnen::Motorplek& m : b->motorboten) {
			if (m.sleutel != w.sleutel || m.extra) continue;
			b->leg_motorboot(m);
			m.boot->leg(w.plek.x, w.plek.y, deg_to_rad(w.koers));
			if (boten::Wachtschip* s = m.boot->wachtschip()) s->wissel_alles(false);
			break;
		}
}

/// Seconden in de film: onder nul varen ze nog in, en NAN als er geen film loopt.
double VletSpel::film_tijd() const { return b->film ? b->film->tijd() : NAN; }
bool VletSpel::film_klaar() const { return b->film && b->film->tijd() >= Film::DUUR + 0.05; }

/// Waar de drone hangt: x is vooruit, y omhoog en z naar rechts. Niet zichtbaar als er geen film loopt.
Houding VletSpel::film_oog() const {
	Houding uit;
	uit.zichtbaar = false;
	if (!b->film) return uit;
	const Film::Oog o = b->film->oog();
	return houding({draai_y(GD_PI * 0.5 - o.koers) * draai_z(o.helling), o.plek});
}

}  // namespace vletspel
