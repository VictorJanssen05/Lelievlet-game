// Wat de beheerder met een spel op de server kan: wind, wedstrijd, namen, spelers wegsturen, motorboten terug en sluiten.
#include "server.h"

namespace net {

void Server::wens(const Wens& w) {
	if (inst.race) leider.wens(w, spelers);
}

/// Wie het spel op de server opende is weg: wie er daarna het eerst bij kwam neemt het over, anders kan niemand de wedstrijd nog starten.
void Server::nieuwe_baas() {
	if (inst.stop_zonder_beheerder || spelers.empty()) return;
	spelers.front().beheerder = true;
	if (inst.race) zeg(spelers.front().id, "Jij bent nu de baas: jij start de wedstrijd.");
}

/// Een speler kiest een andere wind, voor iedereen. In een wedstrijd kan alleen de baas dat.
void Server::waai(const Speler& s, const Wind& w) {
	if (inst.race && !s.beheerder) return zeg(s.id, "In een wedstrijd ligt de wind vast.");
	const Wind gewoon = wind_gewoon;
	zet_wind(w);
	wind_gewoon = gewoon;
}

/// De wind waar dit spel mee begint. Hij komt terug als iedereen weg is.
void Server::zet_wind(const Wind& w) {
	wind_gewoon = inst.wind = {std::clamp(w.bft, 0.0, HARDSTE_WIND), std::fmod(std::fmod(w.van, 360.0) + 360.0, 360.0)};
	allen(pak_wind(inst.wind));
}

void Server::hernoem(int id, const std::string& naam) {
	Speler* s = zoek(id);
	if (!s) return;
	const std::string nieuw = vrije_naam(nette_naam(naam), id);
	noteer(s->naam + " heet nu " + nieuw);
	s->naam = nieuw;
	leider.hernoem(id, nieuw);
	allen(pak_spelers(spelers));
	zeg(id, "De beheerder heeft je naam veranderd in " + nieuw + ".");
}

void Server::stuur_weg(int id, double minuten, double nu, const std::string& reden) {
	const Speler* s = zoek(id);
	if (!s) return;
	const int van = verbinding_van[id];
	if (minuten > 0.0) gedeeld.geblokkeerd[klanten[van].ip] = {nu + minuten * 60.0, s->naam};
	noteer(s->naam + " is weggestuurd");
	Klant k = klanten[van];
	weg(van);
	klanten[van] = k;
	klanten[van].binnen = false;
	weiger(van, !reden.empty() ? reden : minuten > 0.0 ? "De beheerder heeft je van deze server gehaald. Probeer het later nog eens." : "De beheerder heeft je uit dit spel gehaald.", nu);
}

void Server::sluit(double nu) {
	inst.hooguit = 0;
	inst.stop_als_leeg = true;
	sluit_t = nu + 2.0;
	while (!spelers.empty()) stuur_weg(spelers.front().id, 0.0, nu, "De beheerder heeft dit spel gesloten.");
}

void Server::keur_opnieuw() {
	const std::vector<Speler> toen = spelers;
	for (const Speler& s : toen) if (gedeeld.keur && !gedeeld.keur(s.naam).empty()) hernoem(s.id, "Zeiler");
	keur_bootnamen();
}

bool Server::naar_huis(int motorboot) {
	if (motorboot < 0 || motorboot >= static_cast<int>(vaartuigen.size()) || vaartuigen[static_cast<size_t>(motorboot)].schipper != 0) return false;
	vaartuigen[static_cast<size_t>(motorboot)] = {};
	allen(pak_vaartuigen(vaartuigen));
	return true;
}

double Server::binnen_sinds(int id) const {
	const auto v = verbinding_van.find(id);
	const auto k = v == verbinding_van.end() ? klanten.end() : klanten.find(v->second);
	return k == klanten.end() ? 0.0 : k->second.sinds;
}

const Staat* Server::staat_van(int id) const {
	const auto v = verbinding_van.find(id);
	const auto k = v == verbinding_van.end() ? klanten.end() : klanten.find(v->second);
	return k == klanten.end() || !k->second.heeft_staat ? nullptr : &k->second.staat;
}

}  // namespace net
