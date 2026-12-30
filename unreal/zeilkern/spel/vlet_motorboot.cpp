// De motorboten waar je in kunt stappen (RIB, Baldur, Thor, Avontuur): instappen vanaf de wal, varen, oproepen en weer uitstappen.
// Varen zelf: boten/motorboten.cpp. Inlezen en tekenen: motorboot_beeld.cpp.
#include "botser.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "meevaren.h"
#include "samen.h"
#include "slepen.h"
#include "sluisgast.h"
#include "vrij.h"
#include "voorkeuren.h"

namespace vletspel {

namespace {
constexpr double INSTAP = 1.9, HOOG = 2.6, UIT_V = 1.0;           // m vanaf de romp, hoogteverschil, en m/s waarbij je er nog rustig uit stapt
constexpr double UIT_HARD = 2.5, UITGEVAREN = 0.4;                // m/s: tot zo hard haal je de kant nog; en zo langzaam blijft een lege boot liggen
constexpr double DRAAIT = 0.05;                                   // gas: minder is stationair
constexpr double MOTOR = 0.55;                                    // m naast het midden
}

/// De romp op de kaart: hartlijn van a naar b, halve breedte r.
VletSpel::Binnen::Vorm VletSpel::Binnen::Motorplek::vorm() const {
	const Vector3 p = boot->plek(), x = boot->houding().kolom(0);
	const double l = maxf(1e-6, std::hypot(x.x, x.z));
	const Vector2 f(x.x / l, x.z / l), m(p.x, p.z);
	return {m + f * achter, m + f * voor, breed, true};
}

double VletSpel::Binnen::Motorplek::tot(double x, double z) const {
	if (weg) return 1e9;
	const Vorm v = vorm();
	const Vector2 p(x, z), ab = v.b - v.a;
	return p.distance_to(v.a + ab * clampf((p - v.a).dot(ab) / maxf(ab.dot(ab), 1e-6), 0.0, 1.0)) - v.r;
}

/// Terug op zijn ligplaats.
void VletSpel::Binnen::leg_motorboot(Motorplek& m) {
	const int nr = static_cast<int>(&m - motorboten.data());
	langszij->maak_vrij(Slepen::MOTOR + nr);
	slepen->los(Slepen::MOTOR + nr);
	slepen->laat_los(Slepen::MOTOR + nr);
	if (slepen->stuurt(nr)) slepen->hulp.doet = Slepen::Hulp::WEG;
	leg_neer(m, m.lig.x, m.lig.y, m.koers);
	m.weg = m.extra && !m.volgt;
	if (nr != aan_stuur) m.maten = 0;
	m.vormen_bij = Vector2(1e9, 1e9);
	m.hek.vergeet();
}

/// De motorboot waar je nu bij kunt instappen, of -1.
int VletSpel::Binnen::kan_motorboot() const {
	int beste = -1;
	double ver = INSTAP;
	if (mee->zit()) return -1;
	for (const Motorplek& m : motorboten) if (te_voet && m.dek && m.dek->aan_boord) return m.dek->bij_wiel() ? static_cast<int>(&m - motorboten.data()) : -1;
	for (int i = 0; te_voet && i < static_cast<int>(motorboten.size()); i++) {
		if (motorboten[i].weg) continue;
		const double d = motorboten[i].tot(loper.x, loper.z);
		if (d < ver && absf(loper.y - motorboten[i].boot->plek().y) < HOOG) {
			ver = d;
			beste = i;
		}
	}
	return beste;
}

void VletSpel::Binnen::in_motorboot_stappen(int nr) {
	if (samen->race()) {
		meters.bericht = "Niet tijdens een wedstrijd";
		return;
	}
	if (!mee->zit() && mee->stap_in(nr)) return;
	if (!samen->vraag_motor(nr)) return;
	if (aan_stuur >= 0 && aan_stuur != nr) laat_varen();
	const bool vanaf_wal = te_voet && !mee->zit() && motorboten[nr].tot(loper.x, loper.z) < INSTAP;
	te_voet = false;
	mee->los();
	aan_stuur = nr;
	if (vanaf_wal) begin_overboord(false, nr);
	motorboten[nr].weg = false;
	meters.bericht = "Je vaart de " + motorboten[nr].naam;
}

/// De droge plek naast de boot die het dichtst bij het stuur is.
bool VletSpel::Binnen::uit_motorboot(double& x, double& z, double hoogstens, int nr) const {
	const Motorplek& m = motorboten[nr < 0 ? aan_stuur : nr];
	if (m.boot->vaart() > hoogstens) return false;
	const Vorm v = m.vorm();
	const Vector2 ik = mijn_zitplek();
	double beste = 1e9;
	for (const double r : {0.5, 1.0, 1.6, 2.1}) {
		for (const double langs : {0.5, 0.25, 0.75, 0.0, 1.0}) {
			const Vector2 c = v.a + (v.b - v.a) * langs;
			for (int a = 0; a < 24; a++) {
				const Vector2 p(c.x + std::cos(a * GD_TAU / 24.0) * (v.r + r), c.y + std::sin(a * GD_TAU / 24.0) * (v.r + r));
				const Vector3 q = m.boot->houding().transposed() * (Vector3(p.x, 0.0, p.y) - Vector3(m.boot->plek().x, 0.0, m.boot->plek().z));
				const double ver = p.distance_to(ik) + (q.x < m.achter && absf(q.z) < MOTOR ? 1.0 : 0.0);      // liever niet over de buitenboordmotor heen
				if (ver >= beste || !kaart.droog(p.x, p.y) || m.tot(p.x, p.y) <= 0.2) continue;
				beste = ver;
				x = p.x;
				z = p.y;
			}
		}
		if (beste < 1e9) return true;
	}
	return false;
}

/// Je gaat van het stuur af: de motor blijft draaien zoals hij stond. Alleen in zijn vrij vaart de boot uit.
void VletSpel::Binnen::laat_draaien(Motorplek& m) const {
	const bool hand = m.sleutel == "rib";      // daar is gas wat je indrukt; bij de andere boten blijft de hendel zelf staan
	m.door_gas = hand ? motor_in.gas : 0.0;
	m.door = !m.boot->vast && m.boot->toeren() > 0.0 && absf(hand ? motor_in.gas : m.boot->gas()) > DRAAIT;
}

/// Meteen over in een andere boot: deze vaart door zoals hij voer.
void VletSpel::Binnen::laat_varen() {
	Motorplek& m = motorboten[aan_stuur];
	laat_draaien(m);
	m.drijft = !m.boot->vast;
	aan_stuur = -1;
}

void VletSpel::Binnen::uit_motorboot_stappen() {
	Motorplek& m = motorboten[aan_stuur];
	laat_draaien(m);
	if (m.dek) return laat_stuur_los();
	double x = 0.0, z = 0.0;
	const int was = aan_stuur;
	const bool rustig = m.boot->vaart() <= UIT_V;
	if (!uit_motorboot(x, z, UIT_HARD)) {
		if (spring_af(was)) {
			m.drijft = !m.boot->vast;
			meters.bericht = m.drijft ? "Overboord! De " + m.naam + (m.door ? " vaart door zonder jou" : " vaart zonder jou uit") : "Je ligt in het water";
		} else meters.bericht = "Hier kun je niet uitstappen";
		return;
	}
	const Vector3 p = m.boot->plek();
	aan_stuur = -1;
	te_voet = true;
	loper.zet(kaart, x, z, std::atan2(x - p.x, -(z - p.z)), 0.0);
	lijf.volg(0.0, loper.stand());
	if (rustig) begin_overboord(true, was);
	else overboord.stop();
	m.drijft = !rustig || m.door;
	meters.bericht = "De " + m.naam + (m.door ? " vaart door zonder jou" : rustig ? " ligt vast" : " vaart zonder jou uit");
}

void VletSpel::neem_motorboot(int nr) {
	if (nr < 0 || nr >= static_cast<int>(b->motorboten.size())) return;
	const int id = Binnen::Slepen::MOTOR + nr;
	const Binnen::Motorplek& m = b->motorboten[nr];
	const bool in_gebruik = !b->slepen->leeg(id) || b->slepen->achter_wie(id) >= 0 || b->langszij->vast(id) || (m.wacht() && m.wacht()->anker.uit()) || (nr != b->aan_stuur && (m.door || m.boot->vaart() > UITGEVAREN));
	if (!b->samen->schipper(nr) && !in_gebruik) b->leg_motorboot(b->motorboten[nr]);      // vaart hij, of zit er een lijn aan of ligt hij voor anker, dan stap je in waar hij is
	b->in_motorboot_stappen(nr);
}

void VletSpel::stap_over(int nr) {
	if (nr >= 0) return b->in_motorboot_stappen(nr);
	if (b->aan_stuur >= 0) b->laat_varen();
	b->te_voet = false;
}

void VletSpel::leg_motorboot(int nr, double x, double z, double koers) {
	if (nr < 0 || nr >= static_cast<int>(b->motorboten.size())) return;
	if (!b->samen->schipper(nr)) b->leg_motorboot(b->motorboten[nr]);
	neem_motorboot(nr);
	if (b->aan_stuur != nr) return;
	Binnen::Motorplek& m = b->motorboten[nr];
	b->leg_neer(m, x, z, deg_to_rad(koers));
	m.boot->vast = false;
	m.vormen_bij = Vector2(1e9, 1e9);
}

void VletSpel::neem_sleper(int nr) {
	Binnen::Motorplek& m = b->motorboten[nr];
	const double k = b->vlet.get_compass_heading(), ver = b->boeg.x + 4.5 - m.achter;
	b->leg_motorboot(m);
	b->leg_neer(m, b->vlet.pos.x + std::sin(k) * ver, b->vlet.pos.z - std::cos(k) * ver, k);
	m.vormen_bij = Vector2(1e9, 1e9);
	b->in_motorboot_stappen(nr);
}

/// Vanaf elke plek: een RIB komt naast je op open water liggen en je zit er meteen in. Nog een keer: weer in de vlet.
void VletSpel::Binnen::roep_motorboot() {
	if (aan_stuur >= 0) {
		const int id = Slepen::MOTOR + aan_stuur;
		if (motorboten[aan_stuur].sleutel == "rib" && slepen->leeg(id) && slepen->achter_wie(id) < 0) {      // die ruim je op; een andere boot blijft waar hij is, met zijn lijnen
			leg_motorboot(motorboten[aan_stuur]);
			aan_stuur = -1;
		} else laat_varen();
		meters.bericht = "Weer in de vlet";
		return;
	}
	const int nr = samen->vrije_rib();
	if (nr < 0) {
		meters.bericht = "Alle RIB's zijn al bezet";
		return;
	}
	Motorplek& m = motorboten[nr];
	const double mx = te_voet ? loper.x : vlet.pos.x, mz = te_voet ? loper.z : vlet.pos.z;
	for (const double r : {5.0, 8.0, 12.0, 16.0, 22.0, 30.0, 42.0, 60.0}) {
		for (int a = 0; a < 16; a++) {
			const Vector2 p(mx + std::cos(a * GD_TAU / 16.0) * r, mz + std::sin(a * GD_TAU / 16.0) * r);
			if (plas.land_sdf(p.x, p.y) > -3.0 || p.distance_to(Vector2(vlet.pos.x, vlet.pos.z)) < 4.9 || vormen_rond(p, 2.2).size() > 0) continue;
			const Vector2 g = plas.land_grad(p.x, p.y);
			leg_neer(m, p.x, p.y, g.length() < 1e-4 ? vlet.get_compass_heading() : std::atan2(-g.x, g.y));      // boeg van de kant af
			m.vormen_bij = Vector2(1e9, 1e9);
			m.hek.vergeet();
			in_motorboot_stappen(nr);
			return;
		}
	}
	meters.bericht = "Hier is geen plek voor de " + m.naam;
}

/// Een beeld aan het stuur van een motorboot. De vlet ligt onbemand.
void VletSpel::Binnen::vaar_motorboot(const Invoer& in) {
	meters.bericht.clear();
	laat_vlet_los();
	motor_in.gas = in.gas;
	motor_in.stuur = in.roer + in.stick;
	motor_in.roer_naar = in.roer_naar;
	motor_in.trim = in.motortrim;
	motor_in.trim_naar = in.motortrim_naar;
	motor_in.turbo = wil_aan(ONTWIKKEL) && wil_aan(RIB_TURBO) && !samen->doet_mee();
	motor_in.neutraal = in.motortrim < -0.5;
	botser->duw = in.afduwen ? 1.0 : 0.0;
	botser->duw_stuur = in.roer + in.stick;
	boten::Motorboot& b = *motorboten[aan_stuur].boot;
	meters.turbo = motor_in.turbo && motorboten[aan_stuur].sleutel == "rib";
	if (boten::Wachtschip* w = b.wachtschip()) bestuur_avontuur(*w, in);
	else if (in.vastmaken) meters.bericht = slepen->wissel(aan_stuur);
	if (in.scouts) mee->wissel();
	if (in.roeien) wissel_riemen(motorboten[aan_stuur]);
	if (in.hijs_groot) wissel_zeilen(motorboten[aan_stuur]);
	if (b.rechtgezet) meters.bericht = "Omgeslagen! De boot ligt weer rechtop";
	b.rechtgezet = false;
}

/// Aan welke kant ligt de wal: 1 stuurboord, -1 bakboord, 0 geen van beide of allebei.
double VletSpel::Binnen::wal_kant(const Motorplek& m) const {
	const Vector3 p = m.boot->plek(), s = m.boot->houding().kolom(2);
	double uit = 0.0;
	for (const double zij : {-1.0, 1.0}) {
		for (const double ver : {0.5, 1.0, 1.5}) {
			const double d = zij * (m.breed + ver);
			if (kaart.droog(p.x + s.x * d, p.z + s.z * d)) {
				uit += zij;
				break;
			}
		}
	}
	return uit;
}

/// Alle motorboten een rekenstap verder. Wat ze raken komt daarna (vlet_botsen.cpp).
void VletSpel::Binnen::stap_motorboten() {
	for (int i = 0; i < static_cast<int>(motorboten.size()); i++) {
		Motorplek& m = motorboten[i];
		if (m.weg) continue;
		if (m.volgt) samen->zet_volgboot(i);
		const boten::MotorInvoer* mee = film && !m.extra ? film->stuur(m.sleutel, *m.boot) : slepen->stuurt(i);      // in de film vaart iedereen
		const bool bemand = i == aan_stuur || m.volgt || mee;
		// bij samen zeilen reken jij hem alleen uit zolang je te voet bent en nog geen andere motorboot nam; vaart er een speler mee, dan gaat de motor uit en krijgt die het stuur
		const bool mee_ander = samen->aan() && std::any_of(samen->anderen.begin(), samen->anderen.end(), [&](const Samen::Ander& a) { return Samen::vaart_mee(a) == i; });
		if (mee_ander || bemand || m.boot->vast || bezig() || samen->race() || (samen->aan() && !samen->van_mij(i))) m.door = false;
		boten::MotorInvoer alleen;
		alleen.gas = m.door_gas;
		alleen.turbo = motor_in.turbo;
		if (m.drijft) m.boot->iemand = m.drijft = !bemand && !m.boot->vast && (m.door || m.boot->vaart() > UITGEVAREN);
		if (!bemand && !bezig() && !m.boot->vast && !m.boot->iemand && m.boot->vaart() > UITGEVAREN && !(m.wacht() && m.wacht()->anker.uit())) m.boot->drijft = true;      // je stapte varend over in een andere boot: hij drijft uit (Slepen::trek)
		m.boot->lading = m.volgt ? Variant::lijst({}) : this->mee->lading(i);
		m.boot->stap(mee ? *mee : m.door ? alleen : motor_in, bemand || m.door, bemand && !m.volgt && m.boot->vast ? wal_kant(m) : 0.0, env, &plas);
		if (boten::Wachtschip* s = m.boot->wachtschip(); s && s->vast && s->trossen.aantal_vast() == 0) s->lijnen_aan(ligging(m));      // de bemanning maakte hem vast
	}
}

}  // namespace vletspel
