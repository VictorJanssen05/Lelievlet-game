// Waar de boten van Maasgroep 18 liggen, welke er nu zijn, en hoe ze aan de steiger vastliggen en deinen.
#include "botser.h"
#include "ligplaatsen.h"

#include "eigen.h"
#include "helling.h"
#include "samen.h"
#include "slepen.h"
#include "vrij.h"

namespace vletspel {

namespace {
constexpr double STEIGER_A = 12.0, STEIGER_HALF = 0.9, TAK_D = 37.5;      // m op het terrein: het hart van de lange steiger, en van de dwarse tak
constexpr double RAND = 0.69, PAALTOP = 1.5;                               // m boven het water: waar de lijnen vastzitten
constexpr double DIEP[2] = {0.01, 0.05};                                   // m: zo hoog ligt een stille vlet en een schouw in de rekenkern (test_ligplaatsen)
constexpr double PAAL_VER = 3.0, SPELING = 0.05;                           // m
constexpr double DICHTBIJ = 25.0, WEG = 40.0;                              // m: verder weg hoeft de botsing het niet te weten; zo ver moet jij weg zijn voor een boot terugkomt
enum Hoe { DWARS, AAN_TAK, LANGSZIJ };                                     // met de spiegel naar de lange steiger, langs de dwarse tak, of langs de lange steiger aan de andere kant
struct Box { double a, d; Hoe hoe = DWARS; };                              // het midden van de boot
constexpr Box BOXEN[] = {      // Maasgroep 18
	{8.05, 18.0}, {8.05, 20.4}, {8.05, 22.8}, {8.05, 25.2}, {8.05, 27.6}, {8.05, 30.0}, {7.7, 32.4}, {7.7, 35.1}, {9.0, 39.8, AAN_TAK}, {8.05, 11.0},
};
constexpr Box SCHOOLBOXEN[] = {      // de zeilschool: de Bootjes waar ze in Godot ook liggen, de schouwen aan de lege kant van de steiger
	{8.05, 15.6}, {8.05, 18.5}, {8.05, 21.4}, {8.05, 24.3}, {8.05, 27.2}, {8.05, 30.1}, {8.05, 33.0}, {8.05, 35.9}, {8.05, 38.8},
	{14.3, 19.0, LANGSZIJ}, {14.3, 25.5, LANGSZIJ}, {14.3, 32.0, LANGSZIJ},
};
constexpr double SCHOOL_NUL[2] = {-352.034, -436.685}, SCHOOL_LANGS[2] = {-0.83512, 0.55007}, SCHOOL_UIT[2] = {0.55007, 0.83512};      // assen als helling::Terrein, van de steiger in Bron/harderhaven/scene.json
}

bool VletSpel::Binnen::samen_mee() const { return samen->doet_mee(); }
bool VletSpel::Binnen::Ligplaatsen::kan() const { return mag && (b.helling->er || !plas()); }

const helling::Terrein& VletSpel::Binnen::Ligplaatsen::grond() const {
	static const helling::Terrein SCHOOL = [] {
		helling::Terrein t;
		for (int i = 0; i < 2; i++) t.nul[i] = SCHOOL_NUL[i], t.langs[i] = SCHOOL_LANGS[i], t.uit[i] = SCHOOL_UIT[i];
		return t;
	}();
	return plas() ? b.helling->t : SCHOOL;
}

int VletSpel::Binnen::Ligplaatsen::mijn() const {
	if (!plas()) return b.boot_nr;
	if (b.boot_nr >= EIGEN) return -1;
	return !b.samen->doet_mee() && b.eigen->vaart() ? EIGEN : b.boot_nr;
}

int VletSpel::Binnen::Ligplaatsen::tweede() const {
	const Loods::Tweede& t = b.loods->tweede;
	if (!plas() || t.nr >= EIGEN) return -1;
	return b.loods->eigen_tweede() ? EIGEN : t.nr;
}

VletSpel::Binnen::Ligplaatsen::Ligt VletSpel::Binnen::Ligplaatsen::box(int nr) const {
	const helling::Terrein& t = grond();
	const Box& hier = plas() ? BOXEN[nr] : SCHOOLBOXEN[nr];
	Ligt uit;
	double x = 0.0, z = 0.0;
	t.naar_kaart({hier.a, hier.d}, x, z);
	uit.p = Vector2(x, z);
	uit.yaw = GD_PI * 0.5 - (hier.hoe == LANGSZIJ ? t.koers(0.0, 1.0) : t.koers(-1.0, 0.0));
	uit.diep = DIEP[is_schouw(nr) ? 1 : 0];
	const Tuig& tuig_ = tuig(nr);
	const auto oog_plek = [&](const Vector3& oog) { const Vector3 w = draai_y(uit.yaw) * oog; return Vector2(uit.p.x + w.x, uit.p.y + w.z); };
	const auto lijn = [&](const Vector3& oog, const Vector2& wal, double hoog) {
		const Vector2 o = oog_plek(oog);
		const Vector3 aan(wal.x, hoog, wal.y);
		uit.lijnen.push_back({oog, aan, maxf(0.4, Vector3(o.x, uit.diep + oog.y, o.y).distance_to(aan) + SPELING), 0.0, Vector3()});
	};
	const auto op_rand = [&](double a, double d) { t.naar_kaart({a, d}, x, z); return Vector2(x, z); };
	if (hier.hoe == LANGSZIJ) {
		for (const Vector3& oog : {tuig_.boeg, tuig_.hek_oog}) lijn(oog, op_rand(STEIGER_A + STEIGER_HALF - 0.05, hier.d + oog.x * 1.1), RAND);
		return uit;
	}
	if (hier.hoe == AAN_TAK) {
		for (const Vector3& oog : {tuig_.boeg, tuig_.hek_oog}) lijn(oog, op_rand(hier.a - oog.x * 1.1, TAK_D + STEIGER_HALF - 0.05), RAND);
		return uit;
	}
	for (const double opzij : {-0.7, 0.7}) lijn(tuig_.hek_oog, op_rand(STEIGER_A - STEIGER_HALF + 0.05, hier.d + opzij), RAND);
	// de neus aan de paal aan elke kant, als die er staat
	const Vector2 neus = oog_plek(tuig_.boeg);
	const Vorm* paal[2] = {};
	double ver[2] = {PAAL_VER, PAAL_VER};
	for (size_t i = 0; i < b.vormen.size(); i++) {
		const Vorm& v = b.vormen[i];
		if (v.boot || v.a.distance_to(v.b) > 0.01) continue;
		const double l = v.a.distance_to(neus);
		const int kant = t.naar_terrein(v.a.x, v.a.y).d > hier.d ? 1 : 0;
		if (l < ver[kant]) ver[kant] = l, paal[kant] = &v;
	}
	for (const Vorm* v : paal) if (v) lijn(tuig_.boeg, v->a, PAALTOP);
	return uit;
}

Vector2 VletSpel::Binnen::Ligplaatsen::half(int nr, double yaw) const {
	return Vector2(std::cos(yaw), -std::sin(yaw)) * (tuig(nr).half_lang - tuig(nr).half_breed);
}

double VletSpel::Binnen::Ligplaatsen::tot(int nr, const Ligt& l) const {
	const Vector2 h = half(nr, l.yaw), p = l.p;
	return wedstrijd::afstand_lijnstuk(Vector2(b.loper.x, b.loper.z), p - h, p + h);
}

void VletSpel::Binnen::Ligplaatsen::leg_neer(int nr, const Ligt& waar) {
	ligt[static_cast<size_t>(nr)] = waar;
	was[static_cast<size_t>(nr)] = false;      // opnieuw neerzetten in beeld
	oud = true;
}

/// Ligt deze boot hier nu, als jij hem niet in de weg zit?
bool VletSpel::Binnen::Ligplaatsen::hoort_er(int nr) const {
	if (!kan() || !gelegd || b.bezig() || b.film || nr == mijn() || nr == tweede()) return false;
	const bool samen = b.samen->doet_mee();
	if (!plas()) for (const Vrij::Boot& a : b.vrij->boten) if (a.vloot == nr) return false;      // dit Bootje vaart rond
	if (is_eigen(nr)) return b.eigen->p.vlet.er && !samen;      // bij samen zeilen ziet ieder dezelfde steiger, met alleen de boten van de club
	if (!samen) return true;
	for (const net::Speler& s : b.samen->klant.spelers) if (s.boot == nr) return false;
	return elders[static_cast<size_t>(nr)] || vrij_voor(nr);
}

bool VletSpel::Binnen::Ligplaatsen::vrij_voor(int nr) const {
	const Vector2 p = box(nr).p;
	for (const Samen::Ander& a : b.samen->anderen) if (a.er && !a.nu.droog && p.distance_to(Vector2(a.nu.boot.x, a.nu.boot.z)) < 2.0) return false;
	return true;
}

/// Jouw boot ligt op zijn plek, bijvoorbeeld als je in het menu een andere kiest terwijl je vastligt.
bool VletSpel::Binnen::Ligplaatsen::onder_mij(int nr) const {
	const Vector2 v = Vector2(b.vlet.pos.x, b.vlet.pos.z) - ligt[static_cast<size_t>(nr)].p, h = half(nr).normalized();
	return absf(v.dot(h)) < 5.0 && absf(v.x * h.y - v.y * h.x) < 1.7;
}

bool VletSpel::Binnen::Ligplaatsen::in_box() const {
	const int nr = mijn();
	return kan() && nr >= 0 && b.vast == 1 && box(nr).p.distance_to(Vector2(b.vlet.pos.x, b.vlet.pos.z)) < 1.2;
}

void VletSpel::Binnen::Ligplaatsen::verder(double dt) {
	if (!kan()) return;
	if (!gelegd) {
		gelegd = true;
		for (int i = 0; i < aantal(); i++) leg_neer(i, box(i));
	}
	const bool samen = b.samen->doet_mee();
	if (samen) volg_server();
	if (wil >= 0) {
		wil_t -= dt;
		if (!samen || wil_t <= 0.0 || !b.te_voet) wil = -1;
		else if (b.boot_nr == wil) {
			const int nr = wil;
			wil = -1;
			leeg(nr, wil_ligt);      // hij kan intussen verder gedreven zijn
			neem(nr);
		}
	}
	for (int i = 0; i < aantal(); i++) {
		const size_t k = static_cast<size_t>(i);
		const bool hoort = hoort_er(i);
		if (hoort && !was[k]) {
			opzij[k] = onder_mij(i);
			teken(i);
		}
		if (opzij[k] && ligt[k].p.distance_to(Vector2(b.vlet.pos.x, b.vlet.pos.z)) > WEG) opzij[k] = false;
		if (hoort && is_eigen(i)) teken(i);      // naam en kleur kunnen net veranderd zijn
		was[k] = hoort;
		ziet[k] = hoort && !opzij[k];
	}
}

/// Hoe hij eruitziet. Het doek is alleen de eerste keer rekenwerk.
void VletSpel::Binnen::Ligplaatsen::teken(int nr) {
	AndereBoot& uit = beeld[static_cast<size_t>(nr)];
	const Ligt& l = ligt[static_cast<size_t>(nr)];
	if (is_eigen(nr)) {
		if (!uit.uiterlijk) uit.uiterlijk = std::make_shared<Uiterlijk>(b.eigen->romp, b.eigen->huid);
		uit.uiterlijk->leen = &b.eigen->schade;
		uit.uiterlijk->boot = b.eigen->scherm.uiterlijk();
		uit.uiterlijk->vuil = b.eigen->p.vlet.vuil;
		uit.vloot = b.eigen->p.vlet.plek;
	} else uit.vloot = nr;
	if (was[static_cast<size_t>(nr)]) return;
	uit.bemand = false;
	uit.scouts = 1;
	uit.stil = true;
	b.meet_tuigen();
	b.maak_ander(uit, {l.p, l.yaw, b.plas.water_y(b.env, l.p.x, l.p.y, b.env.sim_time) + l.diep}, tuig(nr), {{0.0, 0.0}});
	lijnen(nr);
}

void VletSpel::Binnen::Ligplaatsen::lijnen(int nr) {
	AndereBoot& uit = beeld[static_cast<size_t>(nr)];
	const Stand3 st = stand(uit.boot);
	const Basis om = st.basis.inverse();
	uit.sleeplijn.clear();
	for (const Landvast& l : ligt[static_cast<size_t>(nr)].lijnen) maak_lijn(uit.sleeplijn, l.oog, om * (l.wal - st.plek), 0.008);
}

void VletSpel::Binnen::Ligplaatsen::deinen(const Vector3& oog, const Deining::Hoogte& water, const Deining::Hoogte& hek, double dt) {
	if (!kan() || !gelegd) return;
	if (oud) {
		oud = false;
		deining = Deining();
		for (const Ligt& l : ligt) deining.erbij(l.p.x, l.p.y, l.yaw);
	}
	deining.verder(water, hek, Vector2(oog.x, oog.z), dt);
	for (int i = 0; i < aantal(); i++) {
		if (!te_zien(i) || los[static_cast<size_t>(i)]) continue;
		const Deining::Ligger& l = deining.liggers()[static_cast<size_t>(i)];
		beeld[static_cast<size_t>(i)].boot = houding({draai_y(l.yaw) * Deining::kantel(l), Vector3(l.p.x, l.y + l.h.x + ligt[static_cast<size_t>(i)].diep, l.p.y)});
		if (Vector2(oog.x, oog.z).distance_to(l.p) < WEG) lijnen(i);
	}
}

void VletSpel::Binnen::Ligplaatsen::hinder(Botser& bij) {
	const bool samen = b.samen->doet_mee();      // dan heeft elke boot een vaste plek
	for (int i = 0; i < aantal(); i++) {
		if (!te_zien(i) || b.slepen->drijft(i)) continue;      // wat drijft of aan de sleep hangt: Slepen::hinder
		Ligt& l = ligt[static_cast<size_t>(i)];
		if (samen && los[static_cast<size_t>(i)]) {      // die rekent een ander uit
			bij.gesleept(l.p, l.yaw, is_schouw(i), vaart[static_cast<size_t>(i)]);
			bij.van_ander(Slepen::LIGGER + i);
			continue;
		}
		if (elders[static_cast<size_t>(i)] && bij.losse(i, l.p, l.yaw, is_schouw(i))) continue;      // die liet iemand achter op open water
		bij.afgemeerd(l.p, l.yaw, is_schouw(i), samen ? Botser::Klaar() : [this, i](const boten::Lichaam& q) {
			Ligt& hier = ligt[static_cast<size_t>(i)];
			if (q.d_plek == Vector2() && q.d_koers == 0.0) return;
			hier.p += q.d_plek;
			hier.yaw -= q.d_koers;
			if (!oud) deining.schuif(static_cast<size_t>(i), hier.p, hier.yaw);
		});
	}
}

void VletSpel::Binnen::Ligplaatsen::in_de_weg(const Vector2& bij, Variant& uit) const {
	for (int i = 0; i < aantal(); i++) {
		const Vector2 p = ligt[static_cast<size_t>(i)].p, h = half(i);
		if (te_zien(i) && p.distance_to(bij) < DICHTBIJ) uit.append(Variant::boek({{"a", p - h}, {"b", p + h}, {"r", tuig(i).half_breed}, {"v", vaart[static_cast<size_t>(i)]}, {"boot", true}}));
	}
}

void VletSpel::Binnen::Ligplaatsen::romp(std::vector<Loper::Romp>& uit) const {
	for (int i = 0; i < aantal(); i++) {
		if (!te_zien(i) || tot(i) > DICHTBIJ) continue;
		const Vector2 h = half(i), a = ligt[static_cast<size_t>(i)].p - h, c = ligt[static_cast<size_t>(i)].p + h;
		uit.push_back({a.x, a.y, c.x, c.y, tuig(i).half_breed});
	}
}

bool VletSpel::ligplaats_te_zien(int nr) const { return b->ligplaatsen->te_zien(nr); }
const AndereBoot& VletSpel::ligplaats_boot(int nr) const { return b->ligplaatsen->boot(nr); }
int VletSpel::ligplaatsen() { return Binnen::Ligplaatsen::AANTAL; }
void VletSpel::vul_haven(bool aan) {
	b->ligplaatsen->vul(aan);
	if (!aan || b->ligplaatsen->plas()) return;
	// de Bootjes die in het level aan deze steiger liggen maken plaats voor de echte
	for (const Deining::Ligger& l : b->deining.liggers()) std::erase_if(b->vormen, [&](const Binnen::Vorm& v) { return absf(v.r - 0.9) < 0.05 && ((v.a + v.b) * 0.5).distance_to(l.p) < 0.5; });
	b->vormen_bij = Vector2(1e9, 1e9);
}

}  // namespace vletspel
