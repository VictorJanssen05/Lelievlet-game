// VletSpel aan je profiel: jouw zeiler en jouw eigen vlet (eigen/eigen_staat.h).
#include "../eigen/zeiler.h"
#include "eigen.h"
#include "loods.h"
#include "samen.h"

namespace vletspel {

bool VletSpel::Binnen::Eigen::vaart() const {
	if (!p.vlet.er || b.samen->gebied != 0) return false;
	return b.samen->doet_mee() ? b.samen->in_eigen() : b.boot_nr == p.vlet.plek && !b.als_club;
}

const net::NaamFilter* VletSpel::Binnen::Eigen::filter() const { return b.samen->filter.get(); }

/// Een nieuwe vlet komt op de plek van de boot die je gekozen had, met zijn nummer en beslag als voorstel.
eigen::EigenVlet VletSpel::Binnen::Eigen::voorstel() const {
	eigen::EigenVlet v;
	v.plek = b.samen->gebied == 0 && b.gekozen < boten::VLETTEN ? b.gekozen : boten::DRAAK;
	const boten::ClubBoot& boot = boten::VLOOT[v.plek];
	v.nummer = boot.nummer;
	for (int i = 0; i < eigen::KLEUR_AANTAL; i++) if (eigen::KLEUREN[i].rgb == boot.beslag) v.beslag = i;
	return v;
}

std::vector<std::string> VletSpel::Binnen::Eigen::lessen() const {
	std::vector<std::string> uit;
	for (int n = 1; n <= lessen::Leerlijn::NIVEAUS; n++) {
		int af = 0, alle = 0;
		const Variant rij = b.les.lijn.lessen_van(n);
		for (const Variant& l : rij) {
			if (lessen::Leerlijn::is_examen(l)) continue;
			alle++;
			if (b.les.lijn.sterren(l["id"].tekst()) > 0) af++;
		}
		if (af > 0) uit.push_back("WSA " + std::to_string(n) + ": " + std::to_string(af) + " van de " + std::to_string(alle) + " lessen");
	}
	return uit;
}

std::string VletSpel::Binnen::Eigen::diplomas() const {
	std::string uit;
	for (int n = 1; n <= lessen::Leerlijn::NIVEAUS; n++) if (b.les.lijn.heeft_diploma(n)) uit += (uit.empty() ? "WSA " : ", ") + std::to_string(n);
	return uit;
}

void VletSpel::open_samen() {
	std::string& naam = b->samen->keuze.naam;
	if (naam.empty()) naam = b->eigen->p.zeiler.naam;      // die koos je al bij Jouw zeiler
	b->samen->scherm.open();
}

void VletSpel::open_mijn_vlet(bool erin) {
	b->eigen->scherm.open();
	if (!erin || samen() || b->samen->gebied != 0) return;
	b->gekozen = b->eigen->scherm.uiterlijk().plek;
	b->als_club = false;
	b->neem_boot(b->gekozen);
}
void VletSpel::open_zeiler() { b->eigen->zeiler.open(); }
bool VletSpel::eigen_open() const { return b->eigen->open(); }
bool VletSpel::in_eigen_vlet() const { return b->eigen->vaart(); }
EigenBeeld VletSpel::eigen_beeld() const {
	EigenBeeld e = b->eigen->scherm.uiterlijk();
	if (b->eigen->p.vlet.er && samen()) e.plek = b->samen->eigen_plek();
	else if (b->als_club && b->boot_nr == e.plek) e.plek = -1;      // hier vaar je in de boot van de club
	if (b->eigen->zeiler.wat != ZeilerScherm::DICHT) e.kijk = EigenBeeld::ZEILER;
	return e;
}

const eigen::Profiel& VletSpel::profiel(int* versie) const {
	if (versie) *versie = b->eigen->versie;
	return b->eigen->p;
}
std::string VletSpel::profiel_tekst() const {
	eigen::Profiel p = b->eigen->p;
	b->loods->bewaar(p);
	return eigen::profiel_tekst(p);
}
bool VletSpel::zet_profiel(const std::string& tekst) {
	if (!eigen::lees_profiel(tekst, b->eigen->p)) return false;
	eigen::geef_id(b->eigen->p);      // een profiel van voor er een id was
	b->eigen->neem_over();
	b->loods->neem_over(b->eigen->p);
	b->eigen->veranderd();
	return true;
}

/// Wie nog niets koos, krijgt huid, haar en kleren van een van de scouts. Zo ziet bij samen zeilen niet iedereen er hetzelfde uit.
bool VletSpel::kleed_nieuweling(int toeval) {
	eigen::Zeiler& z = b->eigen->p.zeiler;
	if (z.gekozen) return false;
	const std::string naam = z.naam;
	z = eigen::iemand(toeval);
	z.naam = naam;
	b->eigen->veranderd();
	return true;
}

}  // namespace vletspel
