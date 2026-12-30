// Wat de anderen doen bij samen zeilen: hun boten in beeld en in de weg, wie er loopt, wie welke motorboot vaart, en de sluizen.
#include "botser.h"
#include "meevaren.h"
#include "samen.h"
#include "langszij.h"
#include "slepen.h"
#include "uiterlijk.h"
#include "voordek.h"

#include "../boten/volgboot.h"
#include "../boten/zeeschouw.h"

namespace vletspel {

namespace {
constexpr boten::Massa ZEILBOOT{1050.0, 1800.0, 2600.0};      // van een ander: vlet of schouw met drie scouts
constexpr double HIJSTIJD = 2.0;             // s
constexpr double VAART_WRIK = 0.2;           // m/s
constexpr double THUIS = 3.0;                // m: zover van zijn ligplaats ligt een motorboot niet meer thuis
constexpr double SCHEEF = 0.3;               // m: ligt een motorboot verder van de plek die de server noemt, dan leggen we hem goed
/// Hoeveel scouts er meevaren reist mee op de plek van de deur: die doet ieder zelf open.
int maten_van(const net::MotorStaat& s) { return static_cast<int>(std::lround(clampf(s.w[boten::W_DEUR], 0.0, ZITJES_MEEST))); }
}

/// Waar iedereen is: vloeiend voor het beeld, en zo goed mogelijk geraden voor de botsingen.
void VletSpel::Binnen::Samen::kijk(double dt) {
	std::erase_if(anderen, [&](const Ander& a) { return !klant.zoek(a.id); });
	const double t = klant.klok(beeld_nu);
	for (const net::Speler& s : klant.spelers) {
		if (s.id == klant.welkom.id) continue;
		auto a = std::find_if(anderen.begin(), anderen.end(), [&](const Ander& q) { return q.id == s.id; });
		if (a == anderen.end()) {
			anderen.push_back({});
			a = anderen.end() - 1;
			a->id = s.id;
		}
		const bool nieuw = !a->er;
		a->er = klant.zien(s.id, t, a->toen) && klant.nu(s.id, t, a->nu);
		if (!a->er) continue;
		const bool op[2] = {a->toen.boot.groot_op, a->toen.boot.fok_op};
		for (int i = 0; i < 2; i++) a->hijs[i] = nieuw ? op[i] : move_toward(a->hijs[i], op[i] ? 1.0 : 0.0, dt / HIJSTIJD);
		if (a->toen.te_voet) {
			if (!a->lijf) a->lijf = std::make_unique<Lijf>(b.lijf);
			a->lijf->word(500u + static_cast<uint32_t>(s.id));
			a->lijf->volg(dt, {static_cast<LijfStand::Soort>(a->toen.loper.soort), a->toen.loper.vaart, a->toen.loper.buk});
			if (a->toen.loper.soort == LijfStand::TREK) a->lijf->grijp(-1.0);      // de voorste plaats aan het touw
			b.voordek->pak(*a->lijf, a->tros, a->toen.loper.tros >= 0, dt);
		}
	}
}

int VletSpel::Binnen::Samen::vloot_nr(const net::BootStaat& s) const { return race() && (*b.vloot)[s.nr].schouw ? boten::DRAAK : s.nr; }

void VletSpel::Binnen::Samen::maak_boten(std::vector<AndereBoot>& uit, double dt) {
	size_t n = 0;
	uit.resize(anderen.size());
	for (Ander& a : anderen) {
		const net::Speler* s = klant.zoek(a.id);
		a.boot_nr = -1;
		if (!a.er || !s || a.toen.boot.nr >= b.vloot->aantal) continue;
		const net::BootStaat& q = a.toen.boot;
		a.boot_nr = static_cast<int>(n);
		AndereBoot& u = uit[n++];
		u.vloot = vloot_nr(q);
		u.roept = a.roept;
		u.naam = a.toen.te_voet ? "" : s->naam;      // dan staat zijn naam boven hemzelf
		u.bemand = !q.onbemand && !a.toen.droog;
		u.scouts = a.toen.droog ? 1 : q.scouts;      // op het droge zit er niemand in
		u.kaal = a.toen.kaal;
		u.motor = a.toen.motor;
		u.uiterlijk = a.uiterlijk;
		// hij is van een tel geleden, het water van nu: dan zou hij net naast zijn golf liggen
		const double hoger = a.toen.droog ? 0.0 : b.plas.water_y(b.env, q.x, q.z, b.env.sim_time) - b.plas.water_y(b.env, q.x, q.z, b.env.sim_time - klant.achter(a.id));
		b.maak_ander(u, {Vector2(q.x, q.z), q.yaw, q.y + hoger, q.duik, q.helling, q.giek, q.fok, q.roer, q.wind}, b.tuigen[(*b.vloot)[u.vloot].schouw ? 1 : 0], {{a.hijs[0], a.hijs[1]}, q.mast, q.rif, q.stormfok});
		// hoe hard hij wrikt of roeit staat niet in zijn bericht, wel dat hij het doet: vooruit of achteruit zie je aan zijn vaart
		const double vooruit = q.vx * std::cos(q.yaw) - q.vz * std::sin(q.yaw);
		const bool riemen = maxf(a.hijs[0], a.hijs[1]) < 0.05 && !q.vast && b.slepen->achter_wie(Slepen::SPELER + a.id) < 0 && a.toen.motor < 0 && !a.toen.te_voet && !a.toen.droog;
		u.wrikt = riemen && q.wrikt;
		u.roeit = riemen && q.roeit && !u.schouw;
		if (u.roeit) u.aan_stuurboord = true;
		u.wrik = absf(vooruit) > VAART_WRIK ? signf(vooruit) * 0.7 : 0.0;
		b.stuur_ander(u, q.roer, dt);
		maak_sleeplijn(u, a, b.tuigen[u.schouw ? 1 : 0]);
		if (q.vast && u.sleeplijn.empty()) b.kolk_lijnen(u.sleeplijn, vletspel::stand(u.boot), b.tuigen[u.schouw ? 1 : 0]);
	}
	uit.resize(n);
}

void VletSpel::Binnen::Samen::maak_sleeplijn(AndereBoot& uit, const Ander& a, const Tuig& t) const {
	uit.sleeplijn.clear();
	const int voor = b.slepen->achter_wie(Slepen::SPELER + a.id), nr = voor - Slepen::MOTOR;
	if (voor < 0) return;
	if (voor == Slepen::EIGEN || nr >= static_cast<int>(b.motorboten.size()) || a.toen.motor != nr) return b.span_lijn(uit.sleeplijn, vletspel::stand(uit.boot), t.boeg, b.slepen->haakpunt(voor, 0.5), 0.0, 0.0);
	const Motorplek& m = b.motorboten[nr];
	boten::Motorboot::Stand s = m.boot->los();
	const net::MotorStaat& v = a.toen.vaartuig;      // op hetzelfde moment als zijn vlet
	const Vector3 x(v.ax[0], v.ax[1], v.ax[2]), y(v.ay[0], v.ay[1], v.ay[2]);
	s.plek = Vector3(v.x, v.y, v.z);
	s.basis = Basis(x, y, x.cross(y)).orthonormalized();
	b.span_lijn(uit.sleeplijn, vletspel::stand(uit.boot), t.boeg, s.basis * m.sleep.beting + s.plek, 0.0, 0.0);
}

/// De zeilboten van de anderen. Ieder rekent zijn eigen kant van een botsing uit; hier telt alleen hoe zwaar de ander is.
void VletSpel::Binnen::Samen::hinder(Botser& bij) const {
	if (!aan()) return;
	for (const Ander& a : anderen) {
		if (!a.er || a.nu.droog || b.langszij->sla_over(Slepen::SPELER + a.id)) continue;
		const net::BootStaat& q = a.nu.boot;
		boten::Lichaam l;
		l.rand = &bij.zeilromp(q.nr < b.vloot->aantal && (*b.vloot)[vloot_nr(q)].schouw);
		l.vaart = Vector2(q.vx, q.vz);
		l.naar = Vector2(q.x, q.z);
		l.van = l.naar - l.vaart * STAP;
		l.koers_van = l.koers = -q.yaw;
		l.massa = ZEILBOOT;
		Botser::Klaar klaar;
		const bool schim = b.langszij->zet_schim(Slepen::SPELER + a.id, l, klaar);
		bij.erbij(std::move(l), std::move(klaar));
		if (!schim) bij.van_ander(Slepen::SPELER + a.id);
	}
}

std::vector<wedstrijd::Vaartuig> VletSpel::Binnen::Samen::vaartuigen() const {
	std::vector<wedstrijd::Vaartuig> uit;
	for (const Ander& a : anderen) {
		const net::Speler* s = klant.zoek(a.id);
		if (a.er && s) uit.push_back({s->naam, Vector2(a.nu.boot.x, a.nu.boot.z), Vector2(a.nu.boot.vx, a.nu.boot.vz), a.nu.boot.yaw});
	}
	return uit;
}

// ---- motorboten ----

const net::Speler* VletSpel::Binnen::Samen::schipper(int nr) const {
	if (!aan() || nr < 0 || nr >= static_cast<int>(klant.vaartuigen.size())) return nullptr;
	const int wie = klant.vaartuigen[nr].schipper;
	if (wie == 0 || wie == klant.welkom.id) return nullptr;
	for (const Ander& a : anderen) if (a.id == wie && a.er && a.nu.te_voet && a.nu.motor == nr) return nullptr;      // hij liet het stuur los en staat nog op het dek: dan mag jij verder
	return klant.zoek(wie);
}

bool VletSpel::Binnen::Samen::vraag_motor(int nr) {
	if (!aan()) return true;
	if (const net::Speler* s = schipper(nr)) {
		b.meters.bericht = s->naam + " vaart al met de " + b.motorboten[nr].naam;
		return false;
	}
	was_te_voet = b.te_voet;
	mijn_motor = nr;
	motor_vraag = klant.vaartuigen_versie;
	klant.wens({net::Wens::MOTOR, nr, 0.0, 0.0, 0});
	return true;
}

int VletSpel::Binnen::Samen::vrije_rib() const {
	if (!aan()) return 0;
	std::vector<int> ribben;
	for (int i = 0; i < static_cast<int>(b.motorboten.size()); i++) if (b.motorboten[i].sleutel == b.motorboten[0].sleutel) ribben.push_back(i);
	const size_t begin = klant.ik() ? static_cast<size_t>(klant.ik()->plek) : 0;      // ieder begint bij een andere, dan vraag je nooit tegelijk om dezelfde
	int anders = -1;
	for (size_t k = 0; k < ribben.size(); k++) {
		const int i = ribben[(begin + k) % ribben.size()];
		const Motorplek& m = b.motorboten[i];
		if (m.volgt || (i < static_cast<int>(klant.vaartuigen.size()) && klant.vaartuigen[i].rekent != 0)) continue;
		if (m.weg || Vector2(m.boot->plek().x, m.boot->plek().z).distance_to(m.lig) < THUIS) return i;
		if (anders < 0) anders = i;      // deze liet iemand ergens achter
	}
	return anders;
}

void VletSpel::Binnen::Samen::laat_motor() {
	const Motorplek& m = b.motorboten[mijn_motor];
	const bool thuis = Vector2(m.boot->plek().x, m.boot->plek().z).distance_to(m.lig) < THUIS;      // teruggestuurd: de server kent alleen de plek van net daarvoor
	mijn_motor = -1;
	klant.wens({net::Wens::LAAT_MOTOR, thuis ? 1 : 0, 0.0, 0.0, 0});
}

/// Neemt over wie welke motorboot vaart, en waar de boten liggen die niemand heeft.
void VletSpel::Binnen::Samen::volg_motorboten() {
	const bool nieuws = aan() && klant.vaartuigen_versie != motor_gezien;
	motor_gezien = klant.vaartuigen_versie;
	for (int i = 0; i < static_cast<int>(b.motorboten.size()); i++) {
		Motorplek& m = b.motorboten[i];
		const net::Vaartuig v = aan() && i < static_cast<int>(klant.vaartuigen.size()) ? klant.vaartuigen[i] : net::Vaartuig();
		const bool bezet = v.schipper != 0 && v.schipper != klant.welkom.id, ander = van_ander(i), mij = van_mij(i);
		if (bezet && i == mijn_motor && klant.vaartuigen_versie > motor_vraag) {      // net te laat
			mijn_motor = -1;
			if (b.aan_stuur == i) {
				b.aan_stuur = -1;
				b.te_voet = was_te_voet;
			}
		}
		if (ander && !m.volgt && i != mijn_motor) {
			auto volg = std::make_unique<boten::VolgBoot>();
			volg->doel = m.boot->los();
			volg->leg(0.0, 0.0, 0.0);
			volg->vast = m.boot->vast;
			m.boot->sleept = false;
			m.boot->sleeplijn = Variant::lijst({});
			m.echt = std::move(m.boot);
			m.boot = std::move(volg);
			m.volgt = true;
			m.weg = false;
		} else if (!ander && m.volgt) {
			const Vector3 p = m.boot->plek();
			const double koers = m.boot->koers();
			const bool vast = m.boot->vast;
			const Vector3 vaart = m.boot->snelheid();
			const boten::Motorboot::Stand stond = m.boot->stand(1.0);
			const std::vector<boten::Trossen::Lijn> lijnen = m.wacht() ? m.wacht()->trossen.lijnen : std::vector<boten::Trossen::Lijn>();
			m.boot = std::move(m.echt);
			m.volgt = false;
			const net::AnkerStaat anker = m.boot->wachtschip() ? motor_staat(*m.boot).anker : net::AnkerStaat();
			b.leg_neer(m, p.x, p.z, koers);
			if (m.wacht()) m.wacht()->trossen.lijnen = lijnen;      // die lagen er al
			neem_anker(m.boot->wachtschip(), anker);
			if ((i == mijn_motor || mij) && !vast) {      // je nam het stuur over terwijl hij vaart, of je sleept hem nu
				m.boot->vast = false;
				m.boot->drijft = i != mijn_motor && anker.fase == 0;
				m.boot->neem_vaart(vaart);
				if (boten::Zeeschouw* z = m.boot->zeeschouw()) z->neem_tuig(stond.w[boten::W_TRIM], stond.w[boten::W_DEUR]);
			}
			m.vormen_bij = Vector2(1e9, 1e9);
			m.hek.vergeet();
		}
		if (nieuws && v.rekent == 0 && !mij && !v.bekend && i != mijn_motor && !m.volgt) {      // van niemand: op zijn ligplaats, ook als de beheerder hem terughaalde
			const Vector3 p = m.boot->plek();
			if (m.extra || std::hypot(p.x - m.lig.x, p.z - m.lig.y) > THUIS) b.leg_motorboot(m);
		}
		if (nieuws && v.rekent == 0 && !mij && v.bekend && i != mijn_motor && !m.volgt) {
			const Vector3 p = m.boot->plek();
			m.maten = maten_van(v.staat);
			m.weg = m.extra && std::hypot(v.staat.x - m.lig.x, v.staat.z - m.lig.y) < THUIS;      // teruggestuurd, of ergens achtergelaten
			const bool goed = std::hypot(p.x - v.staat.x, p.z - v.staat.z) < SCHEEF;
			if (!goed) b.leg_neer(m, v.staat.x, v.staat.z, std::atan2(v.staat.ax[0], -v.staat.ax[2]));
			lijnen_van(i, v.staat);
			neem_anker(m.boot->wachtschip(), v.staat.anker);
			if (goed) continue;
			m.vormen_bij = Vector2(1e9, 1e9);
			m.hek.vergeet();
		}
	}
}

/// Legt de motorboot van een ander waar hij na deze rekenstap ligt.
void VletSpel::Binnen::Samen::zet_volgboot(int nr) {
	auto& boot = static_cast<boten::VolgBoot&>(*b.motorboten[nr].boot);
	net::MotorStaat s;
	// geeft de een hem net aan een ander, dan stuurt even niemand hem: blijf dan liggen, want de plek die de server eerder noemde is oud
	if (!vaart_daar(nr, s) && (boot.versie == klant.vaartuigen_versie || !stand_van(nr, s))) return;
	boot.versie = klant.vaartuigen_versie;
	boot.doel.plek = Vector3(s.x, s.y, s.z);
	const Vector3 x(s.ax[0], s.ax[1], s.ax[2]), y(s.ay[0], s.ay[1], s.ay[2]);
	boot.doel.basis = Basis(x, y, x.cross(y)).orthonormalized();
	std::copy(s.w, s.w + boten::WAARDEN, boot.doel.w);
	b.motorboten[nr].maten = maten_van(s);
	boot.snel = Vector3(s.vx, s.vy, s.vz);
	boot.vast = s.vast;
	lijnen_van(nr, s);
	neem_anker(b.motorboten[nr].wacht(), s.anker);
}

// ---- sluizen ----

/// Er is op de knop gedrukt en hier begon het schutten: zeg het de anderen.
void VletSpel::Binnen::Samen::druk_sluis() {
	if (!aan() || !b.plas.route) return;
	for (int i = 0; i < 2; i++) {
		const route::Sluizen::Stand& s = b.plas.route->sluizen.stand[i];
		if (s.toen == b.env.sim_time) klant.wens({net::Wens::SLUIS, i, s.toen, static_cast<double>(s.kant), 0});
	}
}

/// De tijd waarop jij alleen schutte is van een andere klok: begin zoals de server, tot die zegt hoe ze staan.
void VletSpel::Binnen::Samen::nieuwe_sluizen() {
	if (!b.plas.route) return;
	const route::Sluizen begin;
	std::copy(std::begin(begin.stand), std::end(begin.stand), b.plas.route->sluizen.stand);
	sluis_gezien = 0;
}

void VletSpel::Binnen::Samen::neem_sluizen() {
	if (!b.plas.route || klant.sluizen_versie == sluis_gezien) return;
	sluis_gezien = klant.sluizen_versie;
	for (size_t i = 0; i < klant.sluizen.size() && i < 2; i++)
		if (klant.sluizen[i].toen > -1000.0) b.plas.route->sluizen.stand[i] = {klant.sluizen[i].kant, klant.sluizen[i].toen};
}

}  // namespace vletspel
