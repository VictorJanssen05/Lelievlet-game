// Wat spelers op de server delen: de botenkar (de boten staan in server_boten.cpp). En iemand die terugkomt nadat zijn verbinding wegviel.
#include "server.h"

namespace net {

/// De botenkar pakken of teruggeven. Vragen er twee tegelijk, dan heeft de eerste hem; de ander ziet dat aan het antwoord.
void Server::neem_kar(int id, const Wens& w) {
	if (inst.race || inst.gebied != 0) return;
	if (w.nr == 1 && kar.wie == 0) kar.wie = id;
	else if (w.nr != 1 && kar.wie == id) kar = {0, std::isfinite(w.a) ? std::clamp(w.a, -20.0, Kar().d) : Kar().d};
	else if (w.nr != 1) return;
	allen(pak_kar(kar));
}

/// De sloepen van andere mensen: alleen de eerste speler rekent ze uit (spel/samen_sloepen.cpp), de rest krijgt ze van hem.
void Server::neem_sloepen(int id, const Bytes& b, double nu) {
	SloepenStaat v;
	if (inst.race || spelers.empty() || spelers.front().id != id || !lees_sloepen(b, v) || std::fabs(v.t - tijd(nu)) > 3.0) return;
	const Bytes uit = pak_sloepen(SLOEPEN_VAN, v);
	for (const Speler& s : spelers) if (s.id != id) lijn.stuur(verbinding_van[s.id], uit, false);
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

/// Een bamischijf van het balkon: iedereen ziet hem vliegen. De worpen van de laatste vijf minuten blijven hier, voor wie later binnenkomt.
void Server::gooi(int id, Worp w, double nu) {
	Klant& k = klanten[verbinding_van[id]];
	if (inst.race || inst.gebied != 0 || nu < k.gooi_t) return;
	k.gooi_t = nu + WORP_RUST;
	w.wie = id;
	w.oud = 0.0;
	allen(pak_worp(GOOI_VAN, w));
	w.oud = tijd(nu);
	worpen.push_back(w);
	if (worpen.size() > WORPEN_MEEST) worpen.pop_front();
}

void Server::oude_worpen(int van, double nu) {
	std::erase_if(worpen, [&](const Worp& w) { return tijd(nu) - w.oud >= WORP_BLIJFT; });
	for (Worp w : worpen) {
		w.oud = tijd(nu) - w.oud;
		lijn.stuur(van, pak_worp(GOOI_VAN, w), true);
	}
}

}  // namespace net
