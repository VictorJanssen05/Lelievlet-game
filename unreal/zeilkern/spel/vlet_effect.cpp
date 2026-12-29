// Wat elk beeld meebeweegt zonder dat de boot er iets van voelt: schroefwater, spetters, windstrepen en de afgemeerde vletten.
#include "ligplaatsen.h"
#include "sloepen.h"
#include "vlet_binnen.h"
#include "voorkeuren.h"

namespace vletspel {

/// De schroef van een motorboot. Rekent met wat iedereen van een boot weet (hendel, toeren en vaart), dus ook bij de boten van anderen.
void VletSpel::Binnen::volg_schroef(int nr, double dt) {
	const Motorplek& m = motorboten[nr];
	const SchroefSoort* gewoon = schroefsoort(m.sleutel);
	if (!gewoon) return;
	SchroefSoort s = *gewoon;
	if (m.boot->romp() && m.boot->romp()->turbo) s.vol = zeil::RibPhysics::T_TURBO;
	const boten::Motorboot::Stand w = m.boot->stand(1.0);
	const Basis& bas = w.basis;
	const Vector3 voor = bas.kolom(0), zij = bas.kolom(2);
	const double vaart = m.boot->snelheid().dot(voor), hendel = w.w[boten::W_HENDEL], roer = w.w[boten::W_ROER];
	double kracht = 0.0, hoek = roer;
	const auto van_schip = [&]<class T>(const T*) {
		kracht = kracht_schip(hendel, T::NEUTRAL, w.w[boten::W_TOEREN] / 60.0 / T::GEAR, vaart * (1.0 - T::WAKE), T::PROP_D, T::KT0, T::J_T);
		hoek = kracht > 0.0 ? m.hut ? boten::Vaarwater::buigt(roer) : roer * 0.6 : 0.0;      // vooruit staat het roer in de straal en buigt hem om, achteruit niet
	};
	if (m.sleutel == "thor") van_schip(static_cast<const ThorPhysics*>(nullptr));
	else if (m.hut) van_schip(static_cast<const WachtschipPhysics*>(nullptr));
	else if (m.boot->vliegt_s() <= 0.0) kracht = kracht_buitenboord(s, hendel, vaart);
	if (m.boot->vast || m.weg) kracht = 0.0;
	Vector3 plek = w.plek;
	for (const MotorBeeld::Deel& d : motor_beeld[nr].delen) if (d.model.ends_with("_schroef")) plek = w.plek + bas * vec(d.stand.plek);
	const Vector3 r = voor * std::cos(hoek) - zij * std::sin(hoek);
	if (!m.hut) return schroef.volg(nr, s, straal(s, plek.x, plek.z, kracht, r.x, r.z, vaart), dt);
	// Het roer van de Avontuur vangt de helft van het water; de andere helft gaat aan de andere kant rechtdoor. Elk een smal lint, met het roer recht samen net zo breed als een.
	const double kant = roer < 0.0 ? -1.0 : 1.0, naast = 0.35 * s.half;
	s.half *= 0.65;
	const Vector3 recht = plek - zij * (kant * naast), om = plek + zij * (kant * naast);
	schroef.volg(nr, s, straal(s, recht.x, recht.z, kracht, voor.x, voor.z, vaart), dt);
	schroef.volg(Schroefwater::ROEREN + nr, s, straal(s, om.x, om.z, kracht, r.x, r.z, vaart), dt);
}

/// Elke vlag naar zijn stok, en de wind erin. Op een varende boot is dat de schijnbare wind.
void VletSpel::Binnen::zet_vlaggen(double dt) {
	for (size_t k = 0; k < vlaggen.lijst().size(); k++) {
		const Vlaggen::Vlag& v = vlaggen.lijst()[k];
		if (v.aan == Vlaggen::PONTON && v.nr < static_cast<int>(vlot_beeld.size())) vlaggen.zet(k, vlot_beeld[v.nr], {});
		if (v.aan == Vlaggen::APHRODITE) vlaggen.zet(k, liggers[static_cast<size_t>(aphrodite.nr)], {});
		for (size_t m = 0; (v.aan == Vlaggen::AVONTUUR || v.aan == Vlaggen::BALDUR) && m < motorboten.size(); m++) {
			if (motorboten[m].sleutel != (v.aan == Vlaggen::BALDUR ? "baldur" : "avontuur")) continue;
			Houding h = motor_beeld[m].boot;
			h.zichtbaar = motor_beeld[m].zichtbaar;
			vlaggen.zet(k, h, punt(motorboten[m].boot->snelheid()));
		}
	}
	// zonder de luwte van de oever: ze hangen boven de bomen
	vlaggen.verder([this](const Punt& p) {
		const Vector2 w = env.wind_vec_at(p.x, p.z, beeld.tijd) * (env.wind_speed * clampf(env.gust_raw(p.x, p.z, beeld.tijd), 0.3, 1.8));
		return Punt{w.x, 0.0, w.y};
	}, dt);
}

/// oog: de camera, m op de kaart.
void VletSpel::effecten(const Punt& oog) {
	Binnen& i = *b;
	double dt = i.beeld.tijd - i.effect_tijd;
	i.effect_tijd = i.beeld.tijd;
	if (dt < 0.0 || dt > 2.0) dt = 0.0;      // opnieuw begonnen
	const auto water = [&](double x, double z) { return i.plas.water_y(i.env, x, z, i.beeld.tijd); };
	for (int k = 0; k < static_cast<int>(i.motorboten.size()); k++) {
		i.volg_schroef(k, dt);
		i.volg_boeg(k, dt);
	}
	i.volg_kielzog(0, i.beeld.boot, i.half_lang, i.half_breed, dt);
	for (int k = 1; k < Schroefwater::ZEILERS; k++) {
		if (k > static_cast<int>(i.anderen.size())) i.zog[k].er = false;
		else i.volg_kielzog(k, i.anderen[k - 1].boot, i.tuigen[i.anderen[k - 1].schouw ? 1 : 0].half_lang, i.tuigen[i.anderen[k - 1].schouw ? 1 : 0].half_breed, dt);
	}
	i.sloepen->zog(dt);
	i.woel_sluis(vec(oog), wil_aan(SPETTERS), dt);
	i.schroef.verder(dt);

	const Hekgolf& hek = i.aan_stuur >= 0 ? i.motorboten[i.aan_stuur].hek : i.hek;
	i.deining.verder(water, [&](double x, double z) { return hek.hoogte(x, z); }, Vector2(oog.x, oog.z), dt);
	for (size_t k = 0; k < i.liggers.size(); k++) {
		const Deining::Ligger& l = i.deining.liggers()[k];
		i.liggers[k] = houding({draai_y(l.yaw) * Deining::kantel(l), Vector3(l.p.x, l.y + l.h.x + (static_cast<int>(k) == i.aphrodite.nr ? 0.0 : Binnen::LIG_Y), l.p.y)});
		i.liggers[k].zichtbaar = i.ligplaatsen->plas() || !i.ligplaatsen->kan();      // in Harderhaven liggen dan de echte Bootjes daar
	}

	i.ligplaatsen->deinen(vec(oog), water, [&](double x, double z) { return hek.hoogte(x, z); }, dt);
	i.zet_vlaggen(dt);
	i.zet_zwanen(oog, dt);

	const Vector2 wind = i.env.wind_vec() * i.env.wind_speed;
	const bool spat = wil_aan(SPETTERS) && dt > 0.0;
	if (spat && i.aan_stuur >= 0) {
		const RibPhysics* r = i.motorboten[i.aan_stuur].boot->romp();
		if (r) i.spetters.romp(*r, i.env, water, dt);
	} else if (spat && !i.te_voet) {
		const Punt &p = i.beeld.boot.plek, &x = i.beeld.boot.x;
		const double l = maxf(std::hypot(x.x, x.z), 1e-6);
		i.spetters.boeg(vec(p), Vector2(x.x / l, x.z / l), i.meters.vaart_ms, clampf((p.y - i.boot_y) / dt, -5.0, 5.0), water, dt);
		i.boot_y = p.y;
	}
	i.spetters.verder(wind, vec(oog), water, dt);
	EffectBeeld& uit = i.effect;
	uit.spatten.clear();
	uit.strepen.clear();
	for (const Druppel& d : i.spetters.druppels()) {
		if (d.oud >= 1.0 || !wil_aan(SPETTERS)) continue;
		if (d.wind) uit.spatten.push_back({punt(d.plek), d.maat * (1.0 + 2.0 * d.oud), (1.0 - d.oud) * 0.55});
		else uit.spatten.push_back({punt(d.plek), d.maat * clampf((1.0 - d.oud) * d.duur * 1.2, 0.15, 1.0) * 1.6, 0.48});
	}
	if (!wil_aan(WINDSTREPEN)) return;
	// van hoog boven het water zie je ze niet meer
	uit.streep_dekking = clampf(i.env.wind_speed / 95.0, 0.03, 0.10) * (1.0 - smoothstep(8.0, 30.0, oog.y));
	if (uit.streep_dekking < 0.001) return;
	for (const Spetters::Streep& s : i.spetters.strepen()) {
		const double f = s.lang / 5.0;
		uit.strepen.push_back({{s.x, s.y, s.z}, {s.x - wind.x * f, s.y, s.z - wind.y * f}});
	}
}

const std::vector<float>& VletSpel::rompen(double x, double z) {
	Binnen& i = *b;
	i.rompen.begin(x, z);
	static const int VLET = Rompen::vorm("vlet"), SCHOUW = Rompen::vorm("schouw"), APHRODITE = Rompen::vorm("aphrodite");
	i.rompen.erbij(i.schouw ? SCHOUW : VLET, i.beeld.boot, i.vak);
	for (const MotorBeeld& m : i.motor_beeld) if (m.zichtbaar) i.rompen.erbij(Rompen::vorm(m.sleutel), m.boot, m.romp);
	for (const AndereBoot& a : i.anderen) i.rompen.erbij(a.schouw ? SCHOUW : VLET, a.boot, i.tuigen[a.schouw ? 1 : 0].vak);
	i.sloepen->romp(i.rompen);
	if (const AndereBoot& a = i.loods->beeld; i.loods->ligt()) i.rompen.erbij(a.schouw ? SCHOUW : VLET, a.boot, i.tuigen[a.schouw ? 1 : 0].vak);
	for (int k = 0; k < ligplaatsen(); k++) if (const AndereBoot& a = i.ligplaatsen->boot(k); i.ligplaatsen->te_zien(k)) i.rompen.erbij(a.schouw ? SCHOUW : VLET, a.boot, i.tuigen[a.schouw ? 1 : 0].vak);
	for (size_t k = 0; k < i.liggers.size(); k++) {
		if (static_cast<int>(k) == i.aphrodite.nr) i.rompen.erbij(APHRODITE, i.liggers[k], i.aphrodite.vak);
		else i.rompen.erbij(VLET, i.liggers[k], i.tuigen[0].vak);
	}
	for (const Binnen::Schip& s : i.schepen) {
		for (const MotorBeeld& m : i.motor_beeld) {
			if (m.sleutel != s.soort) continue;
			i.rompen.erbij(Rompen::vorm(s.soort), s.boot, m.romp);
			break;      // van de RIB zijn er meer
		}
	}
	return i.rompen.klaar();
}

const Groei& VletSpel::groei() const { return b->groei; }
Schroefwater& VletSpel::schroefwater() { return b->schroef; }
const EffectBeeld& VletSpel::effect() const { return b->effect; }
const std::vector<VlagBeeld>& VletSpel::vlaggen() const { return b->vlaggen.beeld(); }
const std::vector<Houding>& VletSpel::liggers() const { return b->liggers; }

}  // namespace vletspel
