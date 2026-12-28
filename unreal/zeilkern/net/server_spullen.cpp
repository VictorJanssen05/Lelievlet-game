// Wat spelers op de server delen: de motorboten en de botenkar. En iemand die terugkomt nadat zijn verbinding wegviel.
#include "server.h"

namespace net {

void Server::laat_motor(int id, bool thuis) {
	bool anders = false;
	for (Vaartuig& v : vaartuigen) {
		if (v.schipper != id) continue;
		v.schipper = 0;
		if (thuis) v = {};
		anders = true;
	}
	if (anders) allen(pak_vaartuigen(vaartuigen));
}

/// De botenkar pakken of teruggeven. Vragen er twee tegelijk, dan heeft de eerste hem; de ander ziet dat aan het antwoord.
void Server::neem_kar(int id, const Wens& w) {
	if (inst.race || inst.gebied != 0) return;
	if (w.nr == 1 && kar.wie == 0) kar.wie = id;
	else if (w.nr != 1 && kar.wie == id) kar = {0, std::isfinite(w.a) ? std::clamp(w.a, -20.0, Kar().d) : Kar().d};
	else if (w.nr != 1) return;
	allen(pak_kar(kar));
}

bool Server::stuur_vrij(int schipper, int motorboot) const {
	const Staat* v = staat_van(schipper);
	return v && v->te_voet && v->motor == motorboot;
}

/// Viel iemands wifi weg of liep zijn spel vast, dan staat hij hier nog tot dertig seconden in de lijst. Komt hij eerder terug, dan gaat die
/// oude speler eruit: anders vaart hij naast een stilliggende dubbelganger en zijn zijn boot en zijn naam bezet. Geeft zijn oude naam terug.
std::string Server::ruim_oude(const std::string& zelfde) {
	if (zelfde.empty()) return "";
	for (const auto& [van, k] : klanten) {
		if (!k.binnen || k.zelfde != zelfde) continue;
		const int oud = van;
		Speler* s = zoek(id_van(oud));
		const std::string naam = s ? s->naam : "";
		if (s) s->beheerder = false;      // hij is zo terug, dus er hoeft geen ander de baas te worden
		lijn.verbreek(oud);
		weg(oud);
		return naam;
	}
	return "";
}

/// Iedereen hoort het, hijzelf ook: dan weet hij dat het aankwam.
void Server::roep(int id, int nr, double nu) {
	constexpr double RUST = 1.5;      // s, tegen iemand die blijft drukken
	Klant& k = klanten[verbinding_van[id]];
	if (nr >= ROEPEN_MEEST || nu < k.roep_t) return;
	k.roep_t = nu + RUST;
	allen(pak_roep(id, nr));
}

}  // namespace net
