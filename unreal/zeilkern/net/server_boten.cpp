// De boten die van iedereen zijn: wie welke motorboot vaart, en wat er achter wat hangt. De server rekent niets uit; hij zegt wie dat doet:
// de schipper, en voor een boot zonder schipper wie hem sleept, tot die hem los heeft en hij stilligt.
#include <algorithm>
#include <functional>

#include "server.h"

namespace net {

namespace {
constexpr double TROS_REIK = 25.0;      // m van het midden van het schip tot de paal: zijn halve lengte en een worp
}

/// Wat er zonder schipper achter of langszij deze boot hangt wordt door dezelfde speler uitgerekend.
void Server::geef(int nr, int id) {
	for (int n = 0; nr >= 0 && n < BOTEN; n++) {
		vaartuigen[static_cast<size_t>(nr)].rekent = id;
		for (const int m : buren(nr)) if (const Vaartuig& v = vaartuigen[static_cast<size_t>(m)]; v.schipper == 0 && v.achter < 0 && v.rekent != id) geef(m, id);
		nr = erachter(nr);
		if (nr >= 0 && vaartuigen[static_cast<size_t>(nr)].schipper != 0) return;
	}
}

/// Wat er langszij deze boot vastligt: het schip waar hij aanlegde, en wie er bij hem aanlegde.
std::vector<int> Server::buren(int nr) const {
	std::vector<int> uit;
	for (int i = 0; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].langs == nr || vaartuigen[static_cast<size_t>(nr)].langs == i) uit.push_back(i);
	return uit;
}

/// Een buur waar iemand in vaart, of -1.
int Server::buur_met_schipper(int nr) const {
	for (const int m : buren(nr)) if (vaartuigen[static_cast<size_t>(m)].schipper != 0) return m;
	return -1;
}

/// Wie deze boot uitrekent; 0 niemand.
int Server::baas(int nr) const { return nr < 0 ? 0 : vaartuigen[static_cast<size_t>(nr)].rekent; }

int Server::erachter(int nr) const {
	for (int i = 0; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].achter == nr) return i;
	return -1;
}

/// Het Vaartuig van de zeilboot van deze speler, of -1.
int Server::zeilboot(int id) const {
	for (int i = ZEILERS; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].schipper == id) return i;
	return -1;
}

void Server::zeiler_erbij(int id) {
	const int nr = zeilboot(0);      // een vrije
	if (nr < 0) return;
	vaartuigen[static_cast<size_t>(nr)] = {};
	vaartuigen[static_cast<size_t>(nr)].schipper = vaartuigen[static_cast<size_t>(nr)].rekent = id;
}

/// Is een ander met deze zeilboot aan het zeilen, of staat hij op het droge? Dan haak je hem niet zomaar aan.
bool Server::zeilt(const Speler& s, int nr) const {
	const Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (nr < ZEILERS || v.schipper == s.id || v.achter >= 0) return false;
	const Staat* q = staat_van(v.schipper);
	return !q || q->droog || ((q->boot.groot_op || q->boot.fok_op) && !q->boot.vast);
}

/// De lijn naar voren los; wat achter hem hangt blijft aan hem vast.
void Server::lijn_los(int nr) {
	if (nr < 0) return;
	vaartuigen[static_cast<size_t>(nr)].achter = -1;
	vaartuigen[static_cast<size_t>(nr)].andersom = false;
}

/// Weer op zijn eigen plek, los van alles.
void Server::zet_thuis(int nr) {
	lijn_los(nr);
	lijn_los(erachter(nr));
	for (Vaartuig& v : vaartuigen) if (v.langs == nr) v.langs = -1;
	vaartuigen[static_cast<size_t>(nr)] = {};
}

void Server::neem_motor(Speler& s, const Wens& w) {
	if (inst.race || w.nr >= MOTORBOTEN) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(w.nr)];
	if (v.schipper != 0 && v.schipper != s.id && !stuur_vrij(v.schipper, w.nr)) zeg(s.id, "Daar vaart al iemand anders in.");
	else {
		for (int i = 0; i < MOTORBOTEN; i++) if (Vaartuig& ander = vaartuigen[static_cast<size_t>(i)]; ander.schipper == s.id && i != w.nr) {
			if (ander.achter >= 0) van_boord(ander);
			else ander.schipper = 0;      // hij kan nog uitdrijven: wie eraf ging rekent door tot hij stilligt
		}
		v.schipper = s.id;
		geef(w.nr, s.id);
	}
	allen(pak_vaartuigen(vaartuigen));
}

/// Niemand meer aan het stuur. Hangt hij aan een lijn, dan rekent de sleper hem verder uit, en ligt hij langszij iets, wie dat uitrekent. Voor anker blijft wie uitstapte dat doen.
void Server::van_boord(Vaartuig& v) {
	v.schipper = 0;
	const int nr = static_cast<int>(&v - vaartuigen.data());
	int naast = baas(buur_met_schipper(nr));
	for (const int m : buren(nr)) if (naast == 0) naast = baas(m);
	if (const int voor = baas(v.achter); voor != 0) geef(nr, voor);
	else if (naast != 0) geef(nr, naast);
	else if (v.achter >= 0 || v.staat.anker.fase == 0) v.rekent = 0;      // wat er leeg achter hangt houdt hij bij tot het stilligt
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

/// Deze speler is weg: wat hij uitrekende gaat naar wie de boot ervoor vaart, en blijft anders liggen.
void Server::zonder(int id) {
	if (const int nr = zeilboot(id); nr >= 0) zet_thuis(nr);      // zijn zeilboot is er niet meer
	for (int i = 0; i < ZEILERS; i++) {
		Vaartuig& v = vaartuigen[static_cast<size_t>(i)];
		if (v.schipper != id && v.rekent != id) continue;
		if (v.schipper == id) v.schipper = 0;
		v.rekent = 0;
		if (v.staat.anker.fase != 0) for (const Speler& p : spelers) if (p.id != id) v.rekent = p.id;      // voor anker: een ander let op hem
	}
	for (int i = 0; i < BOTEN; i++) if (vaartuigen[static_cast<size_t>(i)].rekent != 0) geef(i, vaartuigen[static_cast<size_t>(i)].rekent);
	allen(pak_vaartuigen(vaartuigen));
}

/// Een boot die iemand kan aanhaken: niet de lege van de club waar nu iemand in vaart.
bool Server::is_er(int nr) const {
	if (nr >= ZEILERS) return vaartuigen[static_cast<size_t>(nr)].schipper != 0;
	return std::none_of(spelers.begin(), spelers.end(), [&](const Speler& p) { return MOTORBOTEN + p.boot == nr; });
}

/// Vaartuig nr achter een ander, of los. Iedereen mag elke boot aanhaken, behalve een zeilboot waar een ander mee zeilt.
void Server::doe_lijn(Speler& s, const Wens& w) {
	if (inst.race || w.nr >= BOTEN) return;
	const int nr = w.nr;
	int voor = w.a >= 0.0 && w.a < BOTEN ? static_cast<int>(w.a) : -1;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (voor < 0) lijn_los(nr);
	else if (v.achter < 0 && is_er(nr) && is_er(voor)) {
		if (zeilt(s, nr) || zeilt(s, voor)) zeg(s.id, "Die boot is aan het zeilen.");
		else {
			for (int na = erachter(voor), n = 0; na >= 0 && n < BOTEN; n++, na = erachter(na)) voor = na;      // een ander was je voor: dan achteraan
			bool kring = voor == nr;
			for (int k = voor, n = 0; k >= 0 && n < BOTEN; n++, k = vaartuigen[static_cast<size_t>(k)].achter) kring = kring || k == nr;
			if (!kring) {
				if (baas(voor) == 0) geef(voor, v.schipper != 0 ? v.schipper : s.id);      // een lege boot die stillag: wie eraan hangt houdt hem bij
				v.achter = voor;
				v.andersom = w.b > 0.5;
				if (v.schipper == 0) geef(nr, baas(voor));
			}
		}
	}
	allen(pak_vaartuigen(vaartuigen));
}

/// Vaartuig nr legt langszij een ander aan, of gooit los. Aan een schip mogen er zoveel als er willen; zelf lig je aan een tegelijk.
void Server::doe_langs(Speler& s, const Wens& w) {
	if (inst.race || w.nr >= BOTEN) return;
	const int nr = w.nr, schip = w.a >= 0.0 && w.a < BOTEN ? static_cast<int>(w.a) : -1;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (schip < 0) {
		if (v.langs >= 0 && (v.rekent == s.id || baas(v.langs) == s.id)) v.langs = -1;
	} else if (v.rekent == s.id && v.langs < 0 && is_er(nr) && is_er(schip)) {
		bool kring = false;
		for (int k = schip, n = 0; k >= 0 && n < BOTEN; n++, k = vaartuigen[static_cast<size_t>(k)].langs) kring = kring || k == nr;
		if (zeilt(s, schip)) zeg(s.id, "Die boot is aan het zeilen.");
		else if (!kring) {
			const Vaartuig& t = vaartuigen[static_cast<size_t>(schip)];
			const bool ander = t.rekent != 0 && baas(buur_met_schipper(schip)) == t.rekent;      // een ander ligt er al aan en rekent hem uit
			v.langs = schip;
			if (t.schipper == 0 && t.achter < 0 && !ander) geef(schip, s.id);
		}
	}
	allen(pak_vaartuigen(vaartuigen));
}

/// Wie op het dek staat legt een landvast of gooit hem los; dat gaat naar wie dat schip uitrekent.
void Server::geef_tros(const Speler& s, Tros t) {
	const Staat* ik = staat_van(s.id);
	const Vaartuig& v = vaartuigen[static_cast<size_t>(t.motor)];
	if (inst.race || !ik || !ik->te_voet || ik->loper.dek != t.motor || v.rekent == 0 || v.rekent == s.id) return;
	if ((t.soort == Tros::PAAL || t.soort == Tros::SLUIS) && std::hypot(t.wal[0] - v.staat.x, t.wal[2] - v.staat.z) > TROS_REIK) return;
	t.wie = s.id;
	if (const auto naar = verbinding_van.find(v.rekent); naar != verbinding_van.end()) lijn.stuur(naar->second, pak_tros(TROS_VAN, t), true);
}

void Server::ligt_stil(int id, int nr) {
	if (nr >= BOTEN) return;
	Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	if (v.rekent == id && v.schipper == 0 && v.achter < 0 && buren(nr).empty()) v.rekent = 0;
	allen(pak_vaartuigen(vaartuigen));
}

/// Een lege boot die niemand uitrekent en waar deze speler tegenaan vaart. Zijn er twee tegelijk, dan krijgt de eerste hem.
void Server::weggeduwd(int id, int nr) {
	if (inst.race || nr < 0 || nr >= MOTORBOTEN + CLUBBOTEN) return;
	const Vaartuig& v = vaartuigen[static_cast<size_t>(nr)];
	bool mag = v.schipper == 0 && v.rekent == 0;
	for (const Speler& p : spelers) mag = mag && MOTORBOTEN + p.boot != nr;
	if (mag) geef(nr, id);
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
	if (!v.bekend && v.achter < 0 && buren(MOTORBOTEN + boot).empty() && v.rekent == 0) return;
	zet_thuis(MOTORBOTEN + boot);
	allen(pak_vaartuigen(vaartuigen));
}

}  // namespace net
