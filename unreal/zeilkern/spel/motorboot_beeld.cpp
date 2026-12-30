// De motorboten inlezen (motorboot_beeld.json uit gereedschap/export/motorboten.gd), hoe hun delen staan, en hun getallen voor de meters.
#include "botser.h"
#include "meevaren.h"
#include "langszij.h"
#include "slepen.h"
#include "zeilbeeld.h"
#include "../boten/zeeschouw.h"

#include <iterator>

namespace vletspel {

namespace {
const char* const WAARDE_NAAM[] = {"roer", "trim", "schroef", "hendel", "toeren", "koers", "hang", "deur",      // boten::Waarde
	"dak", "dak_op", "raam", "zak", "zak_in", "deur_sb", "plank_weg", "vertrokken", "olie", "ampere", "temperatuur", "blok_op", "blok_in", "mast", "want_weg", "riem_weg", "riem_hoek", "riem_bb", "riem_sb", "anker", "anker_weg", "lier",
	"roer2", "giek", "gaffel", "gaffel_op", "spriet_neer", "spriet_op", "groot_op", "fok_op", "kluiver_op", "zwaard_bb", "zwaard_sb"};      // Beeldwaarde in vlet_binnen.h
int waarde(const std::string& naam) {
	int i = 0;
	for (const char* w : WAARDE_NAAM) {
		if (naam == w) return i;
		i++;
	}
	return -1;
}
constexpr int HOOGUIT = 8;      // motorboten in een gebied, net als net::MOTORBOTEN; wat over is zijn extra RIB's, voor samen zeilen
Vector2 paar(const Variant& v, int i = 0) { return Vector2(getal(v[i]), getal(v[i + 1])); }
}

/// beeld: motorboot_beeld.json, maten: motorboten.json. Leeg als het lukte.
bool VletSpel::Binnen::lees_motorboten(const Variant& beeld_, const Variant& maten) {
	static_assert(std::size(WAARDE_NAAM) == BEELDWAARDEN);
	if (!beeld_.has("boten") || !beeld_.has("water")) return false;
	insteek.nul = paar(beeld_["nul"]);
	insteek.langs = paar(beeld_["langs"]);
	insteek.uit = paar(beeld_["uit"]);
	for (const Variant& v : beeld_["water"]) insteek.vakken.push_back({paar(v), paar(v, 2)});
	std::vector<Variant> lijst;
	for (const Variant& b : beeld_["boten"]) lijst.push_back(b);
	const size_t eigen = lijst.size();
	while (eigen > 0 && lijst.size() < HOOGUIT) lijst.push_back(Variant(lijst[0]));
	for (const Variant& b : lijst) {
		Motorplek m;
		MotorBeeld uit;
		m.sleutel = uit.sleutel = b["sleutel"].tekst();
		m.extra = motorboten.size() >= eigen;
		m.naam = uit.naam = b["naam"].tekst();
		m.boot = boten::maak_motorboot(m.sleutel, insteek, maten);
		if (!m.boot || b["ligplaats"].size() != 3) return false;
		const Variant& maat = maten[m.sleutel.c_str()];
		uit.romp.breedte = 0.0;
		if (maat.has("romp")) {
			const Variant& r = maat["romp"];
			uit.romp = {getal(r["x0"]), getal(r["y0"]), getal(r["w"]), getal(r["h"]), getal(r["breedte"])};
		}
		m.sleepmaten(maat);
		if (maat.has("dek")) {
			auto dek = std::make_unique<Scheepsdek>();
			if (!dek->lees(maat["dek"])) return false;
			m.dek = std::move(dek);
		} else if (maat.has("steiger")) {
			auto dek = std::make_unique<Avontuurdek>(getal(maat["steiger"]));
			m.hut = dek.get();
			m.dek = std::move(dek);
		}
		m.lig = paar(b["ligplaats"]);
		m.koers = getal(b["ligplaats"][2]);
		m.achter = getal(b["vorm"][0]);
		m.voor = getal(b["vorm"][1]);
		m.breed = getal(b["vorm"][2]);
		uit.oog = punt(vec(b["oog"]));
		uit.kijk = getal(b["kijk"]);
		for (const Variant& d : b["delen"]) {
			Motorplek::Deel deel;
			const std::string naam = d["deel"].tekst(), ouder = d["ouder"].tekst();
			deel.plek = vec(d["plek"]);
			for (int k = 0; k < static_cast<int>(m.delen.size()); k++) if (m.delen[k].naam == ouder) deel.ouder = k;
			deel.naam = naam;
			for (const Variant& q : d["draai"]) {
				const int wat = waarde(q["wat"].tekst());
				if (wat < 0) return false;
				deel.draai.push_back({vec(q["as"]).normalized(), wat, getal(q["maal"])});
			}
			if (d.has("schuif")) for (const Variant& q : d["schuif"]) {
				const int wat = waarde(q["wat"].tekst());
				if (wat < 0) return false;
				deel.schuif.push_back({vec(q["langs"]), wat});
			}
			if (d.has("weg")) deel.weg = waarde(d["weg"].tekst());
			m.delen.push_back(deel);
			uit.delen.push_back({m.sleutel + "_" + naam, Houding(), naam == "man"});
		}
		motorboten.push_back(std::move(m));
		motor_beeld.push_back(uit);
	}
	for (Motorplek& m : motorboten) {
		// zijn vaste vorm in de haven telt niet meer mee: hij vaart zelf
		std::erase_if(vormen, [&](const Vorm& v) { return absf(v.r - m.breed) < 0.05 && ((v.a + v.b) * 0.5).distance_to(m.lig) < 0.5; });
		leg_motorboot(m);
	}
	return !motorboten.empty();
}

void VletSpel::Binnen::meng_motorboten(double t, double dt) {
	slepen->toon(t);
	for (size_t i = 0; i < motorboten.size(); i++) {
		const Motorplek& m = motorboten[i];
		motor_beeld[i].zichtbaar = !m.weg;
		if (m.weg) continue;
		boten::Motorboot::Stand s = m.boot->stand(t);
		double w[BEELDWAARDEN] = {};
		std::copy(std::begin(s.w), std::end(s.w), w);
		if (m.dek) w[boten::W_DEUR] = smoothstep(0.0, 1.0, m.dek->deur[0]);
		if (m.hut) hut_waarden(m, s.w[boten::W_HUT], w);
		volg_riemen(i, dt, {s.basis, s.plek}, w);
		MotorBeeld& uit = motor_beeld[i];
		if (uit.zeilen) {
			static_assert(BEELDWAARDEN - B_ROER2 == Zeilbeeld::WAARDEN);
			const auto tuig = uit.zeilen->volg(dt, w);
			std::copy(tuig.begin(), tuig.end(), w + B_ROER2);
		}
		if (m.hut) anker_beeld(m, {s.basis, s.plek}, t, w, uit.ketting);
		uit.boot = houding({s.basis, s.plek});
		uit.touwen.clear();
		if (m.hut) maak_trossen(m, {s.basis, s.plek}, uit.touwen);
		else maak_meerlijnen(m, {s.basis, s.plek}, uit.touwen);
		slepen->teken(static_cast<int>(i), {s.basis, s.plek}, t, uit.touwen);
		langszij->teken(static_cast<int>(i), {s.basis, s.plek}, t, uit.touwen);
		slepen->teken_zelf(Slepen::MOTOR + static_cast<int>(i), {s.basis, s.plek}, t, uit.touwen);
		uit.bemand = static_cast<int>(i) == aan_stuur || m.volgt || slepen->stuurt(static_cast<int>(i)) || (film && !m.boot->vast);
		std::vector<Stand3> st(m.delen.size());
		for (size_t k = 0; k < m.delen.size(); k++) {
			const Motorplek::Deel& d = m.delen[k];
			Stand3 q{Basis(), d.plek};
			for (const auto& r : d.draai) q.basis = q.basis * Basis(r.as, r.maal * w[r.wat]);
			for (const auto& r : d.schuif) q.plek = q.plek + r.langs * w[r.wat];
			st[k] = d.ouder >= 0 ? st[d.ouder] * q : q;
			uit.delen[k].stand = houding(st[k]);
			uit.delen[k].stand.zichtbaar = d.weg < 0 || w[d.weg] < 0.999;
		}
		if (uit.zeilen) {
			const auto waar = [&](const std::string& naam) {
				for (size_t k = 0; k < m.delen.size(); k++) if (m.delen[k].naam == naam) return st[k];
				return Stand3{Basis(), Vector3()};
			};
			const size_t landvasten = uit.touwen.size();
			uit.zeilen->maak(uit.doeken, waar, [&](const Vector3& a, const Vector3& b, double r) { maak_lijn(uit.touwen, a, b, r); });
			uit.lopend = uit.touwen.size() - landvasten;
		}
		uit.vol = uit.bemand || mee->iemand(static_cast<int>(i));
		uit.ik = mee->motor == static_cast<int>(i) ? mee->zitje + 1 : aan_stuur == static_cast<int>(i) ? 0 : -1;
		if (uit.vol) zet_schipper(uit, static_cast<int>(i), dt, st, w);
	}
}

void VletSpel::Binnen::meters_motorboot() {
	meters_sleep();
	meters_dek();
	meters_avontuur();
	meters_anker();
	const int kan = kan_motorboot();
	meters.kan_motorboot = kan >= 0 ? motorboten[kan].naam : "";
	meters.motorboot = aan_stuur >= 0 ? motorboten[aan_stuur].naam : "";
	meters.motor_soort = aan_stuur >= 0 ? motorboten[aan_stuur].sleutel : "";
	meters.toeren = meters.motor_roer = 0.0;
	meters.motor_klem = 0;
	meters.gas_hoe = meters.kan_afduwen = false;
	if (aan_stuur < 0) return;
	const boten::Motorboot& b = *motorboten[aan_stuur].boot;
	double x = 0.0, z = 0.0;
	meters.toeren = b.toeren();
	meters.vaart_ms = b.vaart();
	meters.vaart_kn = meters.vaart_ms * 1.943844;
	meters.koers = fposmod(rad_to_deg(b.koers()), 360.0);
	meters.gas = b.gas();
	meters.neutraal = absf(meters.gas) < b.neutraal();
	meters.motor_roer = clampf(b.stand(1.0).w[boten::W_ROER] / b.roer_vol(), -1.0, 1.0);
	meters.motortrim = b.stand(1.0).w[boten::W_TRIM];
	const boten::Roeiboot* riemen = motorboten[aan_stuur].boot->roeiboot();
	meters.kan_roeien = riemen;
	meters.roeit = riemen && riemen->roeien;
	meters.motor_vast = b.vast;
	const boten::Zeeschouw* zeilt = motorboten[aan_stuur].boot->zeeschouw();
	meters.kan_zeilen = zeilt;
	meters.zeilt = zeilt && zeilt->zeilen_op;
	meters.vliegt_s = b.vliegt_s();
	meters.planeert = motor_tips.planeert();
	meters.motor_klem = motor_tips.klem();
	meters.gas_hoe = motor_tips.gas_hoe();
	meters.kan_afduwen = botser->ligt_ergens();
	meters.slaat_om = b.slaat_om();
	meters.op_schip = motorboten[aan_stuur].dek != nullptr;
	meters.kan_uit = meters.op_schip || uit_motorboot(x, z);
	meters.klap_ms = b.klap_ms;
	const Vector3 v = b.snelheid();
	const Vector2 wind = env.wind_vec();
	meters.schijn_ms = std::hypot(wind.x * env.wind_speed - v.x, wind.y * env.wind_speed - v.z);
}

int VletSpel::aan_stuur() const { return b->aan_stuur; }
const std::vector<MotorBeeld>& VletSpel::motorboten() const { return b->motor_beeld; }
Houding VletSpel::vaartuig() const { return b->aan_stuur >= 0 ? b->motor_beeld[b->aan_stuur].boot : b->beeld.boot; }

}  // namespace vletspel
