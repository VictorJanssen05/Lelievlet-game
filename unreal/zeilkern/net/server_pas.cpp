// De eigen vletten op de server: elke pas doorgeven, bootnamen nakijken, en namen melden en afkeuren (scripts/net/net_vletten.gd). De schade
// zelf rekent ieder bij zijn eigen boot uit, net als alleen varen; de server bewaart er niets van.
#include "../eigen/ontvangst.h"
#include "server.h"

namespace net {

namespace {
constexpr int MELDERS = 3;                 // zoveel verschillende spelers melden een naam: dan is hij weg
constexpr int PAS_PER_S = 4;               // een speler stuurt er zelf hooguit een
}

const Server::Eigen* Server::eigen_vlet(int id) const {
	const auto i = passen.find(id);
	return i == passen.end() || !i->second.pas.vlet.er ? nullptr : &i->second;
}

void Server::neem_pas(Klant& k, int id, const Bytes& b) {
	Pas p;
	int niet = 0;
	if (++k.passen > PAS_PER_S || !lees_pas(b, niet, p)) return;
	if (inst.gebied != 0) p.vlet.er = false;      // de Bootjes van de zeilschool zijn van niemand
	Eigen& e = passen[id];
	const std::string was = e.naam;
	const bool verborgen_was = e.verborgen;
	e.pas = p;
	if (p.vlet.er) {
		e.naam = p.vlet.naam;
		if (e.naam != was) e.melders.clear();
	}
	kijk_naam(e);
	if (e.verborgen && (!verborgen_was || e.naam != was)) zeg(id, "De naam van je vlet mag hier niet. Anderen zien Naamloos. Kies een andere naam bij Mijn Vlet.");
	stuur_pas(id, e);
}

/// Mag de naam? Anders heet hij voor de anderen Naamloos.
void Server::kijk_naam(Eigen& e) {
	if (!e.pas.vlet.er) return;
	e.verborgen = gedeeld.afgekeurd.count(platte_naam(e.naam)) > 0 || !(gedeeld.keur_boot ? gedeeld.keur_boot(e.naam) : eigen::bootnaam_oordeel(nullptr, e.naam)).empty();
	e.pas.vlet.naam = e.verborgen ? eigen::NEUTRAAL : e.naam;
}

void Server::stuur_pas(int id, const Eigen& e) {
	const Bytes b = pak_pas(PAS_VAN, id, e.pas);
	for (const auto& [wie, van] : verbinding_van) if (wie != id) lijn.stuur(van, b, true);
}

/// Voor wie net binnenkomt.
void Server::alle_passen(int van) {
	for (const auto& [id, e] : passen) lijn.stuur(van, pak_pas(PAS_VAN, id, e.pas), true);
}

bool Server::keur_bootnaam_af(int id) {
	const auto i = passen.find(id);
	if (i == passen.end() || !i->second.pas.vlet.er || i->second.verborgen) return false;
	gedeeld.afgekeurd.insert(platte_naam(i->second.naam));
	noteer("bootnaam " + i->second.naam + " is afgekeurd");
	keur_bootnamen();
	return true;
}

/// De regels zijn veranderd of er is een naam afgekeurd: kijk ze allemaal nog eens na.
void Server::keur_bootnamen() {
	for (auto& [id, e] : passen) {
		const bool was = e.verborgen;
		kijk_naam(e);
		if (e.verborgen == was) continue;
		if (e.verborgen) zeg(id, "De naam van je vlet is afgekeurd. Anderen zien Naamloos. Kies een andere naam bij Mijn Vlet.");
		stuur_pas(id, e);
	}
}

/// Een speler vindt een bootnaam niet kunnen: de beheerder hoort het, en na een paar meldingen is de naam weg.
void Server::meld_bootnaam(const Speler& wie, int id) {
	if (wie.beheerder) {
		keur_bootnaam_af(id);
		return;
	}
	const auto i = passen.find(id);
	if (id == wie.id || i == passen.end() || !i->second.pas.vlet.er) return;
	zeg(wie.id, "Bedankt voor je melding.");
	Eigen& e = i->second;
	if (e.verborgen || !e.melders.insert(wie.id).second) return;
	noteer(wie.naam + " meldt de bootnaam " + e.naam);
	for (const Speler& s : spelers) if (s.beheerder) zeg(s.id, wie.naam + " meldt de bootnaam " + e.naam + ". Afkeuren kan bij Samen zeilen.");
	if (static_cast<int>(e.melders.size()) >= MELDERS) keur_bootnaam_af(id);
}

}  // namespace net
