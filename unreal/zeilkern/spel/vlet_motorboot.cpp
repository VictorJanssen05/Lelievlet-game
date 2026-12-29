// De motorboten waar je in kunt stappen (RIB, Baldur, Thor, Avontuur): instappen vanaf de wal, varen, oproepen en weer uitstappen.
// Varen zelf: boten/motorboten.cpp. Inlezen en tekenen: motorboot_beeld.cpp.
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
constexpr double VLET_HALF = 2.2, VLET_R = 0.9;                   // m: de vlet als langwerpige vorm
constexpr double MOTOR = 0.55;                                    // m naast het midden
constexpr double RUIM = 12.0, STUK = 3.0;                         // m: zo ver zoeken we steigers, en zo ver mag hij varen voor we opnieuw zoeken
constexpr double DICHTBIJ = 25.0;                                 // m: dichterbij kunnen boten elkaar raken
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
	slepen->los(nr);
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

void VletSpel::Binnen::uit_motorboot_stappen() {
	Motorplek& m = motorboten[aan_stuur];
	if (m.dek) return laat_stuur_los();
	double x = 0.0, z = 0.0;
	const int was = aan_stuur;
	const bool rustig = m.boot->vaart() <= UIT_V;
	if (!uit_motorboot(x, z, UIT_HARD)) {
		if (spring_af(was)) {
			m.drijft = !m.boot->vast;
			meters.bericht = m.drijft ? "Overboord! De " + m.naam + " vaart zonder jou uit" : "Je ligt in het water";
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
	m.drijft = !rustig;
	meters.bericht = "De " + m.naam + (rustig ? " ligt vast" : " vaart zonder jou uit");
}

void VletSpel::neem_motorboot(int nr) {
	if (nr < 0 || nr >= static_cast<int>(b->motorboten.size())) return;
	b->leg_motorboot(b->motorboten[nr]);
	b->in_motorboot_stappen(nr);
}

void VletSpel::stap_over(int nr) {
	if (nr >= 0) return b->in_motorboot_stappen(nr);
	b->aan_stuur = -1;
	b->te_voet = false;
}

void VletSpel::leg_motorboot(int nr, double x, double z, double koers) {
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
		leg_motorboot(motorboten[aan_stuur]);
		aan_stuur = -1;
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
	motor_in.trim = in.motortrim;
	motor_in.trim_naar = in.motortrim_naar;
	motor_in.turbo = wil_aan(ONTWIKKEL) && wil_aan(RIB_TURBO) && !samen->doet_mee();
	motor_in.neutraal = in.motortrim < -0.5;
	boten::Motorboot& b = *motorboten[aan_stuur].boot;
	meters.turbo = motor_in.turbo && motorboten[aan_stuur].sleutel == "rib";
	if (boten::Wachtschip* w = b.wachtschip()) bestuur_avontuur(*w, in);
	else if (in.vastmaken) meters.bericht = slepen->wissel(aan_stuur, false);
	if (in.scouts) mee->wissel();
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

/// Alle motorboten een rekenstap verder; ze raken elkaar, de vlet en de steigers.
void VletSpel::Binnen::stap_motorboten() {
	const Vector3 f = vlet.get_boat_basis() * Vector3(VLET_HALF, 0.0, 0.0), w = vlet.get_world_velocity();
	const Vorm eigen{Vector2(vlet.pos.x - f.x, vlet.pos.z - f.z), Vector2(vlet.pos.x + f.x, vlet.pos.z + f.z), VLET_R, true};
	const auto boek = [](const Vorm& v, const Vector3& vaart) { return Variant::boek({{"a", v.a}, {"b", v.b}, {"r", v.r}, {"v", Vector2(vaart.x, vaart.z)}}); };
	Variant om_vlet = Variant::lijst({});
	for (int i = 0; i < static_cast<int>(motorboten.size()); i++) {
		Motorplek& m = motorboten[i];
		if (m.weg) continue;
		if (m.volgt) samen->zet_volgboot(i);
		const boten::MotorInvoer* mee = film && !m.extra ? film->stuur(m.sleutel, *m.boot) : slepen->stuurt(i);      // in de film vaart iedereen
		const bool bemand = i == aan_stuur || m.volgt || mee;
		if (m.drijft) m.boot->iemand = m.drijft = !bemand && te_voet && !m.boot->vast && m.boot->vaart() > UITGEVAREN;
		Variant bij = Variant::lijst({});
		if (!m.volgt && (bemand || !m.boot->vast)) {      // ook als hij uitdrijft terwijl jij op het dek loopt
			const Vector2 p(m.boot->plek().x, m.boot->plek().z);
			if (p.distance_to(m.vormen_bij) > STUK) {
				m.vormen_bij = p;
				m.vormen = vormen_rond(p, RUIM + maxf(0.0, m.voor - 6.0));      // een lang schip raakt ook verder weg nog iets
			}
			bij = m.vormen.duplicate();
			bij.append(boek(eigen, w));
			plas.deuren(p.x, p.y, env.sim_time, bij);
			samen->hinder(p, bij);
			vrij->hinder(p, bij);
			gast->hinder(p, bij);
			loods->hinder(p, bij);
			ligplaatsen->hinder(p, bij);
			for (int k = 0; k < static_cast<int>(motorboten.size()); k++) if (k != i && motorboten[k].tot(p.x, p.y) < DICHTBIJ) bij.append(boek(motorboten[k].vorm(), motorboten[k].boot->snelheid()));
		}
		m.boot->lading = m.volgt ? Variant::lijst({}) : this->mee->lading(i);
		m.boot->stap(mee ? *mee : motor_in, bemand, bemand && !m.volgt && m.boot->vast ? wal_kant(m) : 0.0, env, &plas, bij);
		if (boten::Wachtschip* s = m.boot->wachtschip(); s && s->vast && s->trossen.aantal_vast() == 0) s->lijnen_aan(ligging(m));      // de bemanning maakte hem vast
		if (m.tot(vlet.pos.x, vlet.pos.z) < DICHTBIJ) {
			om_vlet.append(boek(m.vorm(), m.boot->snelheid()));
			om_vlet[om_vlet.size() - 1].bk->emplace("mat", m.sleutel == "rib" ? "rubber" : "staal");
		}
	}
	plas.deuren(vlet.pos.x, vlet.pos.z, env.sim_time, om_vlet);
	samen->hinder(Vector2(vlet.pos.x, vlet.pos.z), om_vlet);
	vrij->hinder(Vector2(vlet.pos.x, vlet.pos.z), om_vlet);
	gast->hinder(Vector2(vlet.pos.x, vlet.pos.z), om_vlet);
	loods->hinder(Vector2(vlet.pos.x, vlet.pos.z), om_vlet);
	ligplaatsen->hinder(Vector2(vlet.pos.x, vlet.pos.z), om_vlet);
	vlet.obstacles = om_vlet;
}

}  // namespace vletspel
