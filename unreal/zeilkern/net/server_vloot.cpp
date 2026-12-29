// De zeilboten van de club zijn van iedereen. Wie in een andere stapt laat de zijne liggen waar hij lag, en een boot waar niemand in zit mag je
// nemen, ook als een ander hem net achterliet: die krijgt dan de jouwe. Alleen iemands eigen vlet blijft van hem.
#include <cmath>

#include "server.h"

namespace net {

namespace {
/// Hoe een lege boot erbij ligt, zoals een Vaartuig.
MotorStaat leeg(const BootStaat& b) {
	MotorStaat m;
	m.x = b.x;
	m.y = b.y;
	m.z = b.z;
	m.ax[0] = std::cos(b.yaw);
	m.ax[2] = -std::sin(b.yaw);
	m.vast = b.vast;
	return m;
}
}

/// Zit er niemand in de zeilboot van deze speler, en is het geen eigen vlet?
bool Server::boot_vrij(const Speler& s) const {
	const Staat* v = staat_van(s.id);
	return !inst.race && !eigen_vlet(s.id) && v && v->boot.nr == s.boot && v->boot.onbemand && !v->droog && v->loods < 0;
}

/// Deze speler gaat uit zijn zeilboot. blijft: die ligt nu voor iedereen waar hij hem achterliet; anders gaat hij terug naar zijn box.
void Server::laat_boot(const Speler& s, bool blijft) {
	const int nr = MOTORBOTEN + s.boot;
	if (s.boot >= CLUBBOTEN) return;
	if (const int zeil = zeilboot(s.id); zeil >= 0) {      // de sleep hoort bij de boot waar hij uit gaat
		lijn_los(erachter(zeil));
		lijn_los(zeil);
	}
	zet_thuis(nr);
	const Staat* v = staat_van(s.id);
	if (!blijft || inst.race || eigen_vlet(s.id) || !v || v->boot.nr != s.boot || v->droog || v->loods >= 0) return;
	vaartuigen[static_cast<size_t>(nr)].bekend = true;
	vaartuigen[static_cast<size_t>(nr)].staat = leeg(v->boot);
}

void Server::neem_boot(Speler& s, const Wens& w) {
	int nr = std::clamp(w.nr, 0, inst.boten - 1);
	Speler* van = nullptr;
	for (Speler& p : spelers) if (p.id != s.id && p.boot == nr) van = &p;
	if (van && !boot_vrij(*van)) {
		if (w.a < 0.5) {
			zeg(s.id, eigen_vlet(van->id) ? "Dat is de eigen vlet van " + van->naam : van->naam + " vaart al in die boot");
			return allen(pak_spelers(spelers));
		}
		nr = vrije_boot(nr, s.id);
		van = nullptr;
	}
	if (nr == s.boot) return allen(pak_spelers(spelers));
	const int oud = s.boot;
	laat_boot(s, w.b > 0.5);
	if (van) {
		laat_boot(*van, false);
		van->boot = oud;
	} else if (nr < CLUBBOTEN) zet_thuis(MOTORBOTEN + nr);
	s.boot = nr;
	allen(pak_vaartuigen(vaartuigen));      // eerst: daar leest wie zijn boot kwijt is waar zijn nieuwe ligt
	allen(pak_spelers(spelers));
}

/// Vanaf de kant de boot van een ander vastmaken of losgooien: dat doet zijn eigen spel.
void Server::landvast(const Speler& s, int van) {
	if (inst.race || van == s.id || !zoek(van)) return;
	if (eigen_vlet(van)) return zeg(s.id, "Dat is de eigen vlet van " + zoek(van)->naam);
	lijn.stuur(verbinding_van[van], pak_landvast(s.id), true);
}

}  // namespace net
