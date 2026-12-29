// De boten die van iedereen zijn: wie welke motorboot vaart, en wat er achter wat hangt. De server rekent niets uit; hij zegt wie dat doet:
// de schipper, en voor een boot zonder schipper wie hem sleept, tot die hem los heeft en hij stilligt.
#include <algorithm>
#include <functional>

#include "server.h"

namespace net {

/// Wat er zonder schipper achter of langszij deze boot hangt wordt door dezelfde speler uitgerekend.
void Server::geef(int nr, int id) {
	vaartuigen[static_cast<size_t>(nr)].rekent = id;
	for (int i = 0; i < BOTEN; i++) if (const Vaartuig& v = vaartuigen[static_cast<size_t>(i)]; v.achter == nr && v.schipper == 0) geef(i, id);
	if (const int m = maat(nr); m >= 0) if (const Vaartuig& v = vaartuigen[static_cast<size_t>(m)]; v.schipper == 0 && v.achter < 0 && v.rekent != id) geef(m, id);
}

/// Wat er langszij deze boot vastligt, of -1.
int Server::maat(int nr) const {
	for (int i = 0; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].langs == nr) return i;
	return vaartuigen[static_cast<size_t>(nr)].langs;
}

/// Wie de boot uitrekent die sleept: een motorboot, of vanaf MOTORBOTEN de zeilboot van een speler.
int Server::baas(int sleper) const { return sleper < 0 ? 0 : sleper < MOTORBOTEN ? vaartuigen[static_cast<size_t>(sleper)].rekent : sleper - MOTORBOTEN; }

/// Deze boot los van zijn sleper, met alles wat daarachter aan dezelfde sleep hangt.
void Server::lijn_los(int nr) {
	const Vaartuig v = vaartuigen[static_cast<size_t>(nr)];
	if (v.achter < 0) return;
	for (Vaartuig& w : vaartuigen) if (w.achter == v.achter && w.plaats >= v.plaats) w.achter = -1, w.plaats = 0, w.andersom = false;
}

/// Weer op zijn eigen plek, los van alles.
void Server::zet_thuis(int nr) {
	lijn_los(nr);
	for (int i = 0; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].achter == nr) lijn_los(i);
	if (const int m = maat(nr); m >= 0) vaartuigen[static_cast<size_t>(m)].langs = -1;
	vaartuigen[static_cast<size_t>(nr)] = {};
}

void Server::neem_motor(Speler& s, const Wens& w) {
	if (inst.race || w.nr >= MOTORBOTEN) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(w.nr)];
	if (v.schipper != 0 && v.schipper != s.id && !stuur_vrij(v.schipper, w.nr)) zeg(s.id, "Daar vaart al iemand anders in.");
	else {
		for (Vaartuig& ander : vaartuigen) if (ander.schipper == s.id && &ander != &v) van_boord(ander);
		v.schipper = s.id;
		geef(w.nr, s.id);
	}
	allen(pak_vaartuigen(vaartuigen));
}

/// Niemand meer aan het stuur. Hangt hij aan een lijn, dan rekent de sleper hem verder uit, en ligt hij langszij iets, wie dat uitrekent. Voor anker blijft wie uitstapte dat doen.
void Server::van_boord(Vaartuig& v) {
	v.schipper = 0;
	if (v.achter >= 0 || v.staat.anker.fase == 0) v.rekent = baas(v.achter);
	const int nr = static_cast<int>(&v - vaartuigen.data()), m = maat(nr);
	if (v.rekent == 0 && m >= 0) v.rekent = vaartuigen[static_cast<size_t>(m)].rekent;
	for (const Speler& p : spelers) if (const Staat* q = staat_van(p.id); v.rekent == 0 && q && q->langs == nr) v.rekent = p.id;
}

void Server::laat_motor(int id, bool thuis) {
	bool anders = false;
	for (int i = 0; i < MOTORBOTEN; i++) {
		Vaartuig& v = vaartuigen[static_cast<size_t>(i)];
		if (v.schipper != id) continue;
		if (thuis) zet_thuis(i);
		else van_boord(v);
		anders = true;
	}
	if (anders) allen(pak_vaartuigen(vaartuigen));
}

/// Deze speler is weg: wat hij uitrekende gaat naar wie de sleper vaart, en blijft anders liggen.
void Server::zonder(int id) {
	bool anders = false;
	for (int i = 0; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].achter == MOTORBOTEN + id) lijn_los(i), anders = true;      // zijn zeilboot is er niet meer
	for (Vaartuig& v : vaartuigen) {
		if (v.schipper != id && v.rekent != id) continue;
		if (v.schipper == id) v.schipper = 0;
		v.rekent = 0;
		if (v.staat.anker.fase != 0) for (const Speler& p : spelers) if (p.id != id) v.rekent = p.id;      // voor anker: een ander let op hem
		anders = true;
	}
	if (!anders) return;
	for (int i = 0; i < MOTORBOTEN; i++) if (const Vaartuig v = vaartuigen[static_cast<size_t>(i)]; v.rekent != 0) geef(i, v.rekent);
	allen(pak_vaartuigen(vaartuigen));
}

void Server::doe_lijn(Speler& s, const Wens& w) {
	if (inst.race) return;
	const bool los = !(w.a >= 0.0);
	const int nr = w.nr, sleper = los ? -1 : static_cast<int>(std::min(w.a, 999.0));
	const bool zelf = nr < MOTORBOTEN && vaartuigen[static_cast<size_t>(nr)].schipper == s.id;      // die hangt zichzelf ergens achter
	if (!los && ((sleper >= MOTORBOTEN && !staat_van(sleper - MOTORBOTEN)) || (!zelf && baas(sleper) != s.id))) return allen(pak_vaartuigen(vaartuigen));
	if (nr == Wens::EEN_SPELER) {      // een zeilboot rekent zijn eigen schipper uit: die haakt hem zelf aan
		const Staat* ander = staat_van(w.ronde);
		if (!ander || w.ronde == s.id || (los && (ander->sleper < 0 || baas(ander->sleper) != s.id))) return;
		return lijn.stuur(verbinding_van[w.ronde], pak_lijn(s.id, sleper), true);
	}
	if (nr >= BOTEN) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (los) {
		if (v.achter >= 0 && (v.rekent == s.id || baas(v.achter) == s.id)) lijn_los(nr);
	} else {
		bool mag = v.achter < 0;
		for (int k = sleper, n = 0; k >= 0 && n < 2 * BOTEN; n++) {      // geen kring
			mag = mag && k != nr;
			const Staat* zeilt = k < MOTORBOTEN ? nullptr : staat_van(k - MOTORBOTEN);
			k = k < MOTORBOTEN ? vaartuigen[static_cast<size_t>(k)].achter : zeilt ? zeilt->sleper : -1;
		}
		for (const Speler& p : spelers) mag = mag && MOTORBOTEN + p.boot != nr;
		if (mag) {
			int plaats = 0;
			for (const Vaartuig& q : vaartuigen) if (q.achter == sleper) plaats = std::max(plaats, q.plaats + 1);
			v.achter = sleper;
			v.plaats = plaats;
			v.andersom = w.b > 0.5;
			if (v.schipper == 0) geef(nr, s.id);
			if (baas(sleper) == 0) geef(sleper, s.id);      // een lege boot: wie eraan hangt houdt hem bij
		}
	}
	allen(pak_vaartuigen(vaartuigen));
}

/// Een motorboot maakt langszij iets vast, of een van de twee gooit los.
void Server::doe_langs(Speler& s, const Wens& w) {
	if (inst.race) return;
	const bool los = !(w.a >= 0.0);
	const int nr = w.nr, motor = los ? -1 : static_cast<int>(std::min(w.a, 999.0));
	if (nr == Wens::EEN_SPELER) {      // een zeilboot rekent zijn eigen schipper uit: die maakt hem zelf vast
		const Staat* ander = staat_van(w.ronde);
		if (!ander || w.ronde == s.id || motor >= MOTORBOTEN || baas(los ? ander->langs : motor) != s.id || (!los && maat(motor) >= 0)) return;
		return lijn.stuur(verbinding_van[w.ronde], pak_langs(s.id, motor), true);
	}
	if (nr >= BOTEN) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (los) {
		if (const int m = maat(nr); m >= 0 && (v.rekent == s.id || vaartuigen[static_cast<size_t>(m)].rekent == s.id)) v.langs = vaartuigen[static_cast<size_t>(m)].langs = -1;
	} else if (motor < MOTORBOTEN && motor != nr && baas(motor) == s.id && maat(nr) < 0 && maat(motor) < 0 && std::none_of(spelers.begin(), spelers.end(), [&](const Speler& p) { return MOTORBOTEN + p.boot == nr; })) {
		v.langs = motor;
		if (v.schipper == 0 && v.achter < 0) geef(nr, s.id);
	}
	allen(pak_vaartuigen(vaartuigen));
}

void Server::ligt_stil(int id, int nr) {
	if (nr >= BOTEN) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (v.rekent == id && v.schipper == 0 && v.achter < 0 && maat(nr) < 0) v.rekent = 0;
	allen(pak_vaartuigen(vaartuigen));
}

/// Iemand op het voordek bedient de ankerlier. Rekent een ander het schip uit, dan hoort die het; is het van niemand, dan doet hij dat voortaan zelf.
void Server::bij_anker(int id, int nr) {
	if (nr >= MOTORBOTEN || inst.race) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (v.rekent != 0 && v.rekent != id) return lijn.stuur(verbinding_van[v.rekent], pak_anker(id, nr), true);
	if (v.rekent == 0) geef(nr, id);
	allen(pak_vaartuigen(vaartuigen));
}

/// Iemand vaart nu in deze boot van de club: de lege is er niet meer.
void Server::in_gebruik(int boot) {
	if (boot < 0 || boot >= CLUBBOTEN) return;
	const Vaartuig& v = vaartuigen[static_cast<size_t>(MOTORBOTEN + boot)];
	if (!v.bekend && v.achter < 0 && v.langs < 0 && v.rekent == 0) return;
	zet_thuis(MOTORBOTEN + boot);
	allen(pak_vaartuigen(vaartuigen));
}

}  // namespace net
